import { test } from 'node:test';
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { setTimeout as delay } from 'node:timers/promises';
import { WebSocket } from 'ws';
import { createRelay, MAX_PACKET } from '../server.mjs';

const secret = 'test-secret-for-room-resume-only-32-bytes';
async function service(t, options = {}) {
  const relay = createRelay({ secret, ...options });
  relay.server.listen(0, '127.0.0.1'); await once(relay.server, 'listening');
  t.after(() => relay.shutdown());
  return { ...relay, url: `ws://127.0.0.1:${relay.server.address().port}/relay` };
}
async function client(t, url) {
  const ws = new WebSocket(url); const queue = []; const waiting = [];
  ws.on('error', () => {});
  ws.on('message', (bytes, binary) => {
    const value = binary ? bytes : JSON.parse(bytes.toString());
    const index = waiting.findIndex(w => w.predicate(value));
    if (index >= 0) waiting.splice(index, 1)[0].resolve(value); else queue.push(value);
  });
  await once(ws, 'open'); t.after(() => ws.terminate());
  return {
    ws, queue, send: value => ws.send(JSON.stringify({ protocol: 1, ...value })),
    next(predicate = () => true) {
      const index = queue.findIndex(predicate);
      if (index >= 0) return Promise.resolve(queue.splice(index, 1)[0]);
      return new Promise((resolve, reject) => {
        const waiter = { predicate, resolve: value => { clearTimeout(timer); resolve(value); } };
        const timer = setTimeout(() => { waiting.splice(waiting.indexOf(waiter), 1); reject(new Error('Relay reply timed out')); }, 2500);
        waiting.push(waiter);
      });
    },
  };
}
const type = name => value => value?.type === name;
function packet(target, text, mode = 2, channel = 0) {
  const body = Buffer.from(text); const result = Buffer.alloc(8 + body.length);
  result[0] = 1; result[1] = mode; result[2] = channel; result.writeInt32LE(target, 4); body.copy(result, 8); return result;
}
async function host(t, url) {
  const peer = await client(t, url); peer.send({ type: 'create' });
  return { ...peer, welcome: await peer.next(type('welcome')) };
}
async function join(t, url, code) {
  const peer = await client(t, url); peer.send({ type: 'join', code });
  return { ...peer, welcome: await peer.next(type('welcome')) };
}

test('four members, normalized codes, full room, host-only routing and source identity', async t => {
  const relay = await service(t); const h = await host(t, relay.url);
  assert.match(h.welcome.code, /^[A-HJ-NP-Z2-9]{6}$/); assert.equal(h.welcome.id, 1);
  const peers = [];
  for (let i = 0; i < 3; i++) peers.push(await join(t, relay.url, h.welcome.code.toLowerCase()));
  assert.deepEqual(peers.map(p => p.welcome.id), [2, 3, 4]);
  const fifth = await client(t, relay.url); fifth.send({ type: 'join', code: h.welcome.code });
  assert.equal((await fifth.next(type('error'))).code, 'room_full');
  peers[0].ws.send(packet(1, 'input', 1, 2));
  const input = await h.next(Buffer.isBuffer); assert.equal(input.readInt32LE(4), 2); assert.equal(input[2], 2);
  h.ws.send(packet(0, 'snapshot', 0, 1));
  for (const peer of peers) { const frame = await peer.next(Buffer.isBuffer); assert.equal(frame.readInt32LE(4), 1); assert.equal(frame.subarray(8).toString(), 'snapshot'); }
  peers[0].ws.send(packet(3, 'forged peer'));
  assert.equal((await peers[0].next(type('error'))).code, 'forbidden_target');
  assert.equal(peers[1].queue.some(Buffer.isBuffer), false);
  const health = await fetch(relay.url.replace('ws:', 'http:').replace('/relay', '/health')).then(r => r.json());
  assert.equal(health.players, 4); assert.equal(JSON.stringify(health).includes('token'), false);
});

test('invalid room, protocol, session and malformed packet are rejected', async t => {
  const relay = await service(t);
  for (const [request, error] of [
    [{ type: 'join', code: '??????' }, 'invalid_code'],
    [{ type: 'join', code: 'AAAAAA' }, 'room_not_found'],
    [{ type: 'create', protocol: 999 }, 'version_mismatch'],
    [{ type: 'resume', token: 'invalid' }, 'session_expired'],
  ]) {
    const peer = await client(t, relay.url); peer.send(request); assert.equal((await peer.next(type('error'))).code, error);
  }
  const h = await host(t, relay.url); const c = await join(t, relay.url, h.welcome.code);
  const malformed = packet(1, 'bad'); malformed[3] = 1; c.ws.send(malformed);
  assert.equal((await c.next(type('error'))).code, 'bad_packet');
  const outsider = await client(t, relay.url); outsider.ws.send(packet(1, 'unjoined'));
  assert.equal((await outsider.next(type('error'))).code, 'not_joined');
  assert.equal(MAX_PACKET, 65536);
});

test('disconnect reserves identity, resume restores it, explicit leave releases the slot', async t => {
  const relay = await service(t); const h = await host(t, relay.url); const c = await join(t, relay.url, h.welcome.code);
  c.ws.terminate(); assert.equal((await h.next(type('peer_suspended'))).id, 2);
  const resumed = await client(t, relay.url); resumed.send({ type: 'resume', token: c.welcome.token });
  assert.equal((await resumed.next(type('welcome'))).id, 2); assert.equal((await h.next(type('peer_resumed'))).id, 2);
  resumed.ws.close(1000, 'left'); assert.equal((await h.next(type('peer_left'))).id, 2);
  const replacement = await join(t, relay.url, h.welcome.code); assert.equal(replacement.welcome.id, 2);
  h.send({ type: 'leave' }); assert.equal((await replacement.next(type('room_closed'))).code, 'host_left');
  assert.equal(relay.rooms.size, 0);
});

test('signed host roster restores the same room and identities after relay restart', async t => {
  const first = await service(t); const h = await host(t, first.url); const c = await join(t, first.url, h.welcome.code);
  const hostToken = (await h.next(type('session'))).token;
  await first.shutdown({ restart: true });
  const second = await service(t);
  const early = await client(t, second.url); early.send({ type: 'resume', token: c.welcome.token });
  assert.equal((await early.next(type('error'))).code, 'await_host');
  const newHost = await client(t, second.url); newHost.send({ type: 'resume', token: hostToken });
  const restored = await newHost.next(type('welcome')); assert.equal(restored.code, h.welcome.code); assert.deepEqual(restored.peers, [2]); assert.deepEqual(restored.suspended, [2]);
  early.send({ type: 'resume', token: c.welcome.token }); assert.equal((await early.next(type('welcome'))).id, 2);
  early.ws.send(packet(1, 'restored')); assert.equal((await newHost.next(Buffer.isBuffer)).subarray(8).toString(), 'restored');
});

test('expired disconnect removes members; host absence ends the room', async t => {
  const relay = await service(t, { graceMs: 60 }); const h = await host(t, relay.url); const c = await join(t, relay.url, h.welcome.code);
  c.ws.terminate(); await h.next(type('peer_left')); assert.equal(relay.rooms.get(h.welcome.code).members.size, 1);
  const other = await join(t, relay.url, h.welcome.code); h.ws.terminate();
  assert.equal((await other.next(type('room_closed'))).code, 'host_left');
  await delay(20); assert.equal(relay.rooms.size, 0);
});
