import http from 'node:http';
import { randomBytes, randomInt, randomUUID } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { SignJWT, jwtVerify } from 'jose';
import { WebSocket, WebSocketServer } from 'ws';

export const PROTOCOL = 1;
export const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
export const MAX_PACKET = 65536;
const HEADER = 8;
const ISSUER = 'wowcopycraft-relay';
const AUDIENCE = 'wcc-relay-v1';
const CODE_PATTERN = /^[A-HJ-NP-Z2-9]{6}$/;

/** The relay routes opaque Godot packets. Only the host simulates the match. */
export function createRelay(options = {}) {
  const suppliedSecret = options.secret ?? process.env.RELAY_SECRET;
  if (suppliedSecret && Buffer.byteLength(suppliedSecret) < 32) throw new Error('RELAY_SECRET needs at least 32 bytes');
  if (!suppliedSecret && process.env.NODE_ENV === 'production') throw new Error('RELAY_SECRET is required in production');
  const secret = suppliedSecret ? Buffer.from(suppliedSecret) : randomBytes(32);
  const graceMs = options.graceMs ?? 120_000;
  const rooms = new Map();
  const closedRooms = new Map();
  const ipLimits = new Map();
  const maxRooms = options.maxRooms ?? 128;
  let stopping = false;
  let operations = Promise.resolve();
  const enqueue = (operation) => {
    operations = operations.then(operation).catch(() => console.error('relay_control_error'));
    return operations;
  };
  const open = (ws) => ws?.readyState === WebSocket.OPEN;
  const send = (ws, message) => { if (open(ws)) ws.send(JSON.stringify(message)); };
  const notify = (room, message, excluded = 0) => {
    for (const member of room.members.values()) if (member.id !== excluded) send(member.ws, message);
  };
  const fail = (ctx, code, retry = false) => {
    send(ctx.ws, { type: 'error', code, retry });
    if (!retry) ctx.ws.close(1008, code);
  };
  const meter = (entry, name, limit, duration) => {
    const now = Date.now();
    let bucket = entry[name];
    if (!bucket || now - bucket.since > duration) bucket = entry[name] = { since: now, count: 0 };
    return ++bucket.count <= limit;
  };

  async function ticket(room, member) {
    const payload = { protocol: PROTOCOL, rid: room.id, code: room.code, pid: member.id, sid: member.session };
    if (member.id === 1) payload.roster = [...room.members.values()].map(m => ({ pid: m.id, sid: m.session }));
    return new SignJWT(payload).setProtectedHeader({ alg: 'HS256' }).setIssuer(ISSUER)
      .setAudience(AUDIENCE).setIssuedAt().setExpirationTime('24h').sign(secret);
  }

  async function refreshHost(room) {
    const host = room.members.get(1);
    if (host && open(host.ws)) {
      host.ticketAt = Date.now();
      send(host.ws, { type: 'session', token: await ticket(room, host) });
    }
  }

  function endRoom(room, reason) {
    if (rooms.get(room.code) !== room) return;
    rooms.delete(room.code); closedRooms.set(room.id, Date.now());
    for (const member of room.members.values()) {
      send(member.ws, { type: 'room_closed', code: reason });
      if (open(member.ws)) member.ws.close(1000, reason);
    }
  }

  async function removeMember(room, id, reason = 'left') {
    if (id === 1) { endRoom(room, 'host_left'); return; }
    const member = room.members.get(id);
    if (!member) return;
    room.members.delete(id);
    notify(room, { type: 'peer_left', id });
    send(member.ws, { type: 'room_closed', code: reason });
    if (open(member.ws)) member.ws.close(1000, reason);
    await refreshHost(room);
  }

  async function attach(ctx, room, member, resumed) {
    if (ctx.ws.readyState !== WebSocket.OPEN) return;
    const previous = member.ws;
    member.ws = ctx.ws; member.offlineAt = 0; member.ticketAt = Date.now();
    ctx.room = room; ctx.member = member;
    if (previous && previous !== ctx.ws) previous.close(1000, 'session_replaced');
    const token = await ticket(room, member);
    if (!open(ctx.ws)) return;
    if (member.id !== 1 && !resumed) {
      await refreshHost(room);
      send(room.members.get(1)?.ws, { type: 'peer_joined', id: member.id });
    }
    send(ctx.ws, {
      type: 'welcome', protocol: PROTOCOL, code: room.code, id: member.id, token, resumed,
      peers: member.id === 1 ? [...room.members.keys()].filter(id => id !== 1) : [1],
      host_online: open(room.members.get(1)?.ws), grace_ms: graceMs,
      suspended: [...room.members.values()].filter(m => !open(m.ws) && m.id !== member.id).map(m => m.id),
    });
    if (resumed) notify(room, { type: 'peer_resumed', id: member.id }, member.id);
  }

  async function control(ctx, data) {
    if (!open(ctx.ws)) return;
    if (!meter(ctx, 'control', 20, 1000)) { fail(ctx, 'rate_limit'); return; }
    if (!data || typeof data !== 'object' || Array.isArray(data) || typeof data.type !== 'string') { fail(ctx, 'bad_request'); return; }
    if (data.type === 'heartbeat') {
      send(ctx.ws, { type: 'heartbeat' });
      if (ctx.member && Date.now() - ctx.member.ticketAt > 600_000) {
        ctx.member.ticketAt = Date.now();
        send(ctx.ws, { type: 'session', token: await ticket(ctx.room, ctx.member) });
      }
      return;
    }
    if (ctx.member) {
      if (ctx.room.members.get(ctx.member.id) !== ctx.member || ctx.member.ws !== ctx.ws) return;
      if (data.type === 'leave') await removeMember(ctx.room, ctx.member.id);
      else if (data.type === 'kick' && ctx.member.id === 1 && Number.isInteger(data.id) && data.id > 1) await removeMember(ctx.room, data.id, 'removed');
      else if (data.type === 'refuse' && ctx.member.id === 1 && typeof data.enabled === 'boolean') ctx.room.refuse = data.enabled;
      else fail(ctx, 'bad_request');
      return;
    }
    if (data.protocol !== PROTOCOL) { fail(ctx, 'version_mismatch'); return; }
    if (data.type === 'create') {
      if (rooms.size >= maxRooms) { fail(ctx, 'service_full'); return; }
      if (!meter(ctx.ipMeter, 'create', 12, 60_000)) { fail(ctx, 'rate_limit'); return; }
      let code;
      do { code = Array.from({ length: 6 }, () => CODE_ALPHABET[randomInt(CODE_ALPHABET.length)]).join(''); } while (rooms.has(code));
      const room = { id: randomUUID(), code, members: new Map(), refuse: false };
      const member = { id: 1, session: randomUUID(), ws: null, offlineAt: 0, ticketAt: 0 };
      room.members.set(1, member); rooms.set(code, room);
      await attach(ctx, room, member, false);
    } else if (data.type === 'join') {
      if (!meter(ctx.ipMeter, 'join', 30, 60_000)) { fail(ctx, 'rate_limit'); return; }
      const code = typeof data.code === 'string' ? data.code.toUpperCase().replace(/[\s-]/g, '') : '';
      if (!CODE_PATTERN.test(code)) { fail(ctx, 'invalid_code'); return; }
      const room = rooms.get(code);
      if (!room) { fail(ctx, 'room_not_found'); return; }
      if (!open(room.members.get(1)?.ws)) { fail(ctx, 'host_reconnecting', true); return; }
      if (room.refuse || room.members.size >= 4) { fail(ctx, 'room_full'); return; }
      let id = 2; while (room.members.has(id)) id++;
      const member = { id, session: randomUUID(), ws: null, offlineAt: 0, ticketAt: 0 };
      room.members.set(id, member); await attach(ctx, room, member, false);
    } else if (data.type === 'resume') {
      let claims;
      try {
        ({ payload: claims } = await jwtVerify(data.token, secret, { algorithms: ['HS256'], issuer: ISSUER, audience: AUDIENCE }));
      } catch { fail(ctx, 'session_expired'); return; }
      if (claims.protocol !== PROTOCOL || !CODE_PATTERN.test(claims.code ?? '') || !Number.isInteger(claims.pid) || claims.pid < 1 || claims.pid > 4 || typeof claims.rid !== 'string' || typeof claims.sid !== 'string') { fail(ctx, 'bad_session'); return; }
      if (closedRooms.has(claims.rid)) { fail(ctx, 'room_closed'); return; }
      let room = rooms.get(claims.code);
      if (!room && claims.pid !== 1) { fail(ctx, 'await_host', true); return; }
      if (!room) {
        if (rooms.size >= maxRooms) { fail(ctx, 'service_full'); return; }
        if (!Array.isArray(claims.roster) || claims.roster.length < 1 || claims.roster.length > 4) { fail(ctx, 'bad_session'); return; }
        room = { id: claims.rid, code: claims.code, members: new Map(), refuse: false };
        for (const item of claims.roster) {
          if (!Number.isInteger(item.pid) || item.pid < 1 || item.pid > 4 || typeof item.sid !== 'string' || room.members.has(item.pid)) { fail(ctx, 'bad_session'); return; }
          room.members.set(item.pid, { id: item.pid, session: item.sid, ws: null, offlineAt: Date.now(), ticketAt: 0 });
        }
        if (room.members.get(1)?.session !== claims.sid) { fail(ctx, 'bad_session'); return; }
        rooms.set(room.code, room);
      }
      const member = room.members.get(claims.pid);
      if (room.id !== claims.rid || !member || member.session !== claims.sid) { fail(ctx, 'bad_session'); return; }
      await attach(ctx, room, member, true);
    } else fail(ctx, 'bad_request');
  }

  function packet(ctx, data) {
    const { room, member, ws } = ctx;
    if (!member || !room || rooms.get(room.code) !== room || room.members.get(member.id) !== member || member.ws !== ws) { fail(ctx, 'not_joined'); return; }
    if (!meter(ctx, 'packets', member.id === 1 ? 1000 : 300, 1000)) { fail(ctx, 'rate_limit'); return; }
    if (data.length <= HEADER || data.length > MAX_PACKET + HEADER || data[0] !== PROTOCOL || data[1] > 2 || data[2] > 7 || data[3] !== 0) { fail(ctx, 'bad_packet'); return; }
    const target = data.readInt32LE(4);
    // A client can only send to the authoritative host. Source IDs are never client-supplied.
    if (member.id !== 1 && target !== 1) { fail(ctx, 'forbidden_target'); return; }
    const destinations = member.id !== 1 ? [room.members.get(1)] : [...room.members.values()].filter(m => m.id !== 1 && (target === 0 || target === m.id || target < 0 && m.id !== -target));
    const outgoing = Buffer.from(data); outgoing.writeInt32LE(member.id, 4);
    for (const destination of destinations) {
      if (!open(destination?.ws)) continue;
      const buffered = destination.ws.bufferedAmount;
      if (buffered > 2 * 1024 * 1024) { destination.ws.close(1013, 'slow_connection'); continue; }
      if (data[1] !== 2 && buffered > 64 * 1024) continue;
      destination.ws.send(outgoing, { binary: true });
    }
  }

  const server = http.createServer((request, response) => {
    response.setHeader('Cache-Control', 'no-store');
    response.setHeader('X-Content-Type-Options', 'nosniff');
    if (request.url === '/health') {
      response.writeHead(stopping ? 503 : 200, { 'Content-Type': 'application/json' });
      response.end(JSON.stringify({ ok: !stopping, protocol: PROTOCOL, rooms: rooms.size, players: [...rooms.values()].reduce((sum, r) => sum + r.members.size, 0) }));
    } else if (request.url === '/') {
      response.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' }); response.end('World of Copycraft relay\n');
    } else { response.writeHead(404); response.end(); }
  });
  const wss = new WebSocketServer({ noServer: true, maxPayload: MAX_PACKET + HEADER, perMessageDeflate: false });
  server.on('upgrade', (request, socket, head) => {
    if (stopping || request.url !== '/relay') { socket.destroy(); return; }
    // Render supplies this header; direct local runs use the actual socket address.
    const forwarded = process.env.RENDER ? request.headers['x-forwarded-for']?.split(',')[0].trim() : null;
    const ip = forwarded || request.socket.remoteAddress || 'unknown';
    let ipMeter = ipLimits.get(ip);
    if (!ipMeter) ipLimits.set(ip, ipMeter = {});
    ipMeter.touched = Date.now();
    if (!meter(ipMeter, 'upgrade', 60, 60_000)) { socket.destroy(); return; }
    wss.handleUpgrade(request, socket, head, ws => wss.emit('connection', ws, ipMeter));
  });
  wss.on('connection', (ws, ipMeter) => {
    const ctx = { ws, ipMeter, room: null, member: null, born: Date.now(), alive: true };
    ws.context = ctx;
    ws.on('pong', () => { ctx.alive = true; });
    ws.on('error', () => {});
    ws.on('message', (data, binary) => {
      if (binary) { packet(ctx, data); return; }
      if (data.length > 4096) { fail(ctx, 'bad_request'); return; }
      let value;
      try { value = JSON.parse(data.toString()); } catch { fail(ctx, 'bad_request'); return; }
      enqueue(() => control(ctx, value));
    });
    ws.on('close', (code, reason) => enqueue(async () => {
      const { room, member } = ctx;
      if (!room || !member || member.ws !== ws || rooms.get(room.code) !== room) return;
      if (code === 1000 && reason.toString() === 'left') { await removeMember(room, member.id); return; }
      member.ws = null; member.offlineAt = Date.now();
      notify(room, { type: 'peer_suspended', id: member.id, grace_ms: graceMs }, member.id);
    }));
  });

  const heartbeat = setInterval(() => {
    for (const ws of wss.clients) {
      const ctx = ws.context;
      if (!ctx.alive || !ctx.member && Date.now() - ctx.born > 15_000) { ws.terminate(); continue; }
      ctx.alive = false; ws.ping();
    }
  }, 25_000);
  const cleanup = setInterval(() => enqueue(async () => {
    const now = Date.now();
    for (const room of rooms.values()) {
      for (const member of [...room.members.values()]) {
        if (!member.ws && member.offlineAt && now - member.offlineAt > graceMs) await removeMember(room, member.id, member.id === 1 ? 'host_left' : 'connection_lost');
      }
    }
    for (const [id, time] of closedRooms) if (now - time > 86_400_000) closedRooms.delete(id);
    for (const [ip, value] of ipLimits) if (now - value.touched > 300_000) ipLimits.delete(ip);
  }), Math.min(5000, graceMs));
  heartbeat.unref(); cleanup.unref();

  async function shutdown({ restart = false } = {}) {
    stopping = true; clearInterval(heartbeat); clearInterval(cleanup);
    for (const ws of wss.clients) { send(ws, { type: restart ? 'server_restart' : 'room_closed', code: 'service_stopped' }); ws.close(restart ? 1012 : 1000); }
    const timer = setTimeout(() => { for (const ws of wss.clients) ws.terminate(); }, 200);
    timer.unref();
    await new Promise(resolve => server.close(resolve));
    await operations;
  }
  return { server, wss, rooms, shutdown };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const relay = createRelay();
  const port = Number(process.env.PORT || 8080);
  relay.server.listen(port, '0.0.0.0', () => console.log(`RELAY_READY ${relay.server.address().port}`));
  let closing = false;
  for (const signal of ['SIGTERM', 'SIGINT']) process.on(signal, async () => {
    if (closing) return; closing = true;
    await relay.shutdown({ restart: true }); process.exit(0);
  });
}
