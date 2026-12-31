#!/usr/bin/env python3
"""Four real Godot processes, production camp RPCs, interruption and relay restart."""
import argparse
import os
from pathlib import Path
import re
import secrets
import socket
import subprocess
import time

PROJECT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=os.environ.get('GODOT_BIN', 'godot'))
    parser.add_argument('--logs-dir', type=Path, default=PROJECT / 'reports/relay')
    parser.add_argument('--url', help='Exercise a deployed relay; skips the local process-restart step')
    parser.add_argument('--capture-ui', type=Path, help='Run the UI test with the native renderer and save screenshots')
    parser.add_argument('--frontier-heroes', action='store_true', help='Also exercise Samira and Rafaelton through the production relay')
    args = parser.parse_args()
    args.logs_dir.mkdir(parents=True, exist_ok=True)
    processes, streams = [], []
    env = {**os.environ, 'RELAY_SECRET': secrets.token_urlsafe(48)}
    with socket.socket() as port_socket:
        port_socket.bind(('127.0.0.1', 0))
        port = port_socket.getsockname()[1]
    env['PORT'] = str(port)

    def start(command, name, environment=None):
        path = args.logs_dir / f'{name}.log'
        stream = path.open('w', encoding='utf-8'); streams.append(stream)
        process = subprocess.Popen(command, cwd=PROJECT, env=environment, stdout=stream, stderr=subprocess.STDOUT)
        processes.append(process)
        return process, path

    def wait_marker(process, path, marker, timeout=35):
        deadline = time.monotonic() + timeout
        while True:
            text = path.read_text(encoding='utf-8', errors='replace')
            if marker in text: return text
            if process.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError(f'{marker} missing in {path}\n{text}')
            time.sleep(.1)

    try:
        if not args.url:
            relay, relay_log = start(['node', 'relay/server.mjs'], 'relay', env)
            wait_marker(relay, relay_log, 'RELAY_READY')
        url = args.url or f'ws://127.0.0.1:{port}/relay'
        ui_command = [args.godot, *([] if args.capture_ui else ['--headless']), '--path', str(PROJECT), 'res://tests/relay_ui_3d.tscn', '--', f'--relay-url={url}']
        if args.capture_ui: ui_command.append(f'--output={args.capture_ui.resolve().as_posix()}')
        ui, ui_log = start(ui_command, 'ui')
        wait_marker(ui, ui_log, 'RELAY_UI_PASS', 240)
        if ui.wait(timeout=10): raise RuntimeError(ui_log.read_text(encoding='utf-8'))
        ui_output = ui_log.read_text(encoding='utf-8', errors='replace')
        if re.search(r'^(?:ERROR:|SCRIPT ERROR:)', ui_output, re.M): raise RuntimeError(ui_output)
        print(f'Relay UI: {len(re.findall(r"^PASS:", ui_output, re.M))} checks passed.')
        base = [args.godot, '--headless', '--path', str(PROJECT), 'res://tests/camp_3d_network.tscn', '--', '--relay', f'--relay-url={url}', '--graphics=high']
        if args.url: base.append('--deployed-relay')
        host, host_log = start(base + ['--server'], 'host')
        text = wait_marker(host, host_log, 'CAMP3D_NETWORK_SERVER_READY', 180)
        code = re.search(r'RELAY_ROOM_CODE:([A-Z2-9]{6})', text).group(1)
        clients = []
        for index in range(1, 4):
            if index == 3: wait_marker(host, host_log, 'CAMP3D_NETWORK_LATE_READY')
            clients.append(start(base + [f'--slot={index}', f'--room={code}'], f'client{index}'))
        if not args.url:
            wait_marker(host, host_log, 'RELAY_RESTART_READY')
            relay.terminate(); relay.wait(timeout=5)
            relay, relay_log = start(['node', 'relay/server.mjs'], 'relay-restarted', env)
            wait_marker(relay, relay_log, 'RELAY_READY')
        total = 0
        for process, log in [*clients, (host, host_log)]:
            result = process.wait(timeout=70)
            output = log.read_text(encoding='utf-8', errors='replace')
            if result or re.search(r'^(?:ERROR:|SCRIPT ERROR:)', output, re.M) or '_PASS' not in output:
                raise RuntimeError(f'{log}\n{output}')
            total += len(re.findall(r'^PASS:', output, re.M))
        print(f'Relay four-player gameplay: {total} checks passed. Logs: {args.logs_dir}')
        if args.frontier_heroes:
            base = [args.godot, '--headless', '--path', str(PROJECT), 'res://tests/frontier_heroes_3d_network.tscn', '--', '--relay', f'--relay-url={url}']
            host, host_log = start(base + ['--server'], 'frontier-host')
            text = wait_marker(host, host_log, 'FRONTIER3D_NETWORK_SERVER_READY', 240)
            code = re.search(r'RELAY_ROOM_CODE:([A-Z2-9]{6})', text).group(1)
            client, client_log = start(base + ['--client', f'--room={code}'], 'frontier-client')
            total = 0
            for process, log in [(client,client_log),(host,host_log)]:
                result = process.wait(timeout=75)
                output = log.read_text(encoding='utf-8', errors='replace')
                if result or re.search(r'^(?:ERROR:|SCRIPT ERROR:)',output,re.M) or 'FRONTIER3D_NETWORK_' not in output or '_PASS' not in output:
                    raise RuntimeError(f'{log}\n{output}')
                total += len(re.findall(r'^PASS:', output, re.M))
            print(f'Relay Samira/Rafaelton: {total} checks passed.')
    finally:
        for process in processes:
            if process.poll() is None:
                process.terminate()
                try: process.wait(timeout=5)
                except subprocess.TimeoutExpired: process.kill(); process.wait()
        for stream in streams: stream.close()


if __name__ == '__main__': main()
