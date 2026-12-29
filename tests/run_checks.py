#!/usr/bin/env python3
"""Run combat/session regressions and optional two-process ENet suites."""
import argparse
import fnmatch
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import shutil
import xml.etree.ElementTree as ET

PROJECT = Path(__file__).resolve().parents[1]
LOG_DIR = None
OFFLINE = [
    ('adventure_3d', 'Adventure 3D failures: 0'),
    ('effekseer_3d', 'Effekseer 3D failures: 0'),
    ('optimization_3d', 'Optimization 3D failures: 0'),
    ('rig_deformation_3d', 'Rig deformation 3D failures: 0'),
    ('motion_camera_3d', 'Motion camera 3D failures: 0'),
    ('lulu_skins_3d', 'Lulu skins 3D failures: 0'),
    ('lulu_kits_3d', 'Lulu kits 3D failures: 0'),
    ('charger_kits_3d', 'Charger kits 3D failures: 0'),
    ('charger_skins_3d', 'Charger skins 3D failures: 0'),
    ('aurora_skins_3d', 'Aurora skins 3D failures: 0'),
    ('aurora_kits_3d', 'Aurora kits 3D failures: 0'),
    ('specializations_3d', 'Specialization 3D failures: 0'),
    ('specialization_mechanics_3d', 'Specialization mechanics 3D failures: 0'),
    ('talent_ui_3d', 'Talent UI 3D failures: 0'),
    ('gandalfalo_3d', 'Gandalfalo 3D failures: 0'),
    ('shadow_bolt_3d', 'Shadow Bolt 3D failures: 0'),
    ('cast_bar_3d', 'Cast bar 3D failures: 0'),
    ('skill_icons_3d', 'Skill icons 3D failures: 0'),
    ('dot_timers_3d', 'DoT timers 3D failures: 0'),
    ('health_bars_3d', 'Health bars 3D failures: 0'),
    ('arenas_3d', 'Arenas 3D failures: 0'),
    ('locomotion_3d', 'Locomotion 3D failures: 0'),
    ('jefferson_3d', 'Jefferson 3D failures: 0'),
    ('combat_animations_3d', 'Combat animation 3D failures: 0'),
    ('roster_3d', '3D roster failures: 0'),
    ('arena_3d', 'Arena 3D failures: 0'),
    ('entry_3d', '3D entry failures: 0'),
    ('regression', 'Failures: 0'),
    ('boss_fight', 'Boss fight failures: 0'),
    ('jefferson_tactics', 'Jefferson tactics failures: 0'),
    ('jefferson_animations', 'Jefferson animation failures: 0'),
    ('dot_presentation', 'DoT presentation failures: 0'),
    ('hero_classes', 'Hero class failures: 0'),
    ('session_loop', 'Session loop failures: 0'),
    ('talents_report', 'Talents report failures: 0'),
    ('skill_tooltips', 'Skill tooltip failures: 0'),
    ('selection_carousel', 'Selection carousel failures: 0'),
    ('arena_view', 'Arena view failures: 0'),
    ('arenas', 'Arena failures: 0'),
    ('autoattack_resume', 'Autoattack resume failures: 0'),
    ('warrior_animations', 'Warrior animation failures: 0'),
    ('passive_clarity', 'Passive clarity failures: 0'),
    ('fluid_combat', 'Fluid combat failures: 0'),
    ('engineer', 'Engineer failures: 0'),
    ('masteries_minions', 'Mastery and minion failures: 0'),
    ('dual_warrior', 'Dual warrior failures: 0'),
]
NETWORK = [
    ('snapshot_chunks_3d_network', 'CHUNKS3D_NETWORK'),
    ('lulu_skins_3d_network', 'LULU_SKINS_NETWORK'),
    ('lulu_kits_3d_network', 'LULU_KITS_NETWORK'),
    ('charger_kits_3d_network', 'CHARGER_KITS_NETWORK'),
    ('charger_skins_3d_network', 'CHARGER_SKINS_NETWORK'),
    ('aurora_skins_3d_network', 'AURORA_SKINS_NETWORK'),
    ('aurora_kits_3d_network', 'AURORA_NETWORK'),
    ('specializations_3d_network', 'SPECS3D_NETWORK'),
    ('gandalfalo_3d_network', 'GANDALFALO3D_NETWORK'),
    ('cast_bar_3d_network', 'CAST_BAR3D_NETWORK'),
    ('dot_timers_3d_network', 'DOT_TIMERS3D_NETWORK'),
    ('arenas_3d_network', 'ARENAS3D_NETWORK'),
    ('roster_3d_network', 'ROSTER3D_NETWORK'),
    ('arena_3d_network', 'ARENA3D_NETWORK'),
    ('boss_network', 'NETWORK'),
    ('class_network', 'CLASS_NETWORK'),
    ('session_network', 'SESSION_NETWORK'),
    ('warrior_animation_network', 'WARRIOR_ANIMATION'),
    ('passive_network', 'PASSIVE_NETWORK'),
    ('fluid_network', 'FLUID_NETWORK'),
    ('arena_network', 'ARENA_NETWORK'),
    ('engineer_network', 'ENGINEER_NETWORK'),
]


def validate(output, marker):
    if marker not in output or re.search(r'^(?:ERROR:|SCRIPT ERROR:)', output, re.M):
        raise RuntimeError(output)
    return len(re.findall(r'^PASS:', output, re.M))


def wait_for_server(server, log, marker):
    deadline = time.monotonic() + 15
    while marker not in log.read_text(errors='replace'):
        if server.poll() is not None or time.monotonic() > deadline:
            raise RuntimeError(log.read_text(errors='replace'))
        time.sleep(.1)


def network(godot, scene, prefix, clients=1, late_client_marker=None):
    processes = []
    with tempfile.TemporaryDirectory(prefix='wowcopycraft-tests-') as directory:
        sides = ['client'] if clients == 1 else [f'client{i}' for i in range(1, clients + 1)]
        logs = {side: Path(directory) / f'{side}.log' for side in ['server', *sides]}
        base = [godot, '--headless', '--path', str(PROJECT), f'res://tests/{scene}.tscn', '--', '--graphics=high']
        try:
            with logs['server'].open('w') as so:
                server = subprocess.Popen(base + ['--server'], stdout=so, stderr=subprocess.STDOUT)
                processes.append(server)
                wait_for_server(server, logs['server'], f'{prefix}_SERVER_READY')
                for index, side in enumerate(sides, 1):
                    if late_client_marker and index == clients:
                        wait_for_server(server, logs['server'], late_client_marker)
                    with logs[side].open('w') as co:
                        extra = [f'--slot={index}'] if clients > 1 else []
                        client = subprocess.Popen(base + ['--client', *extra], stdout=co, stderr=subprocess.STDOUT)
                    processes.append(client)
                client_codes = [client.wait(timeout=55) for client in processes[1:]]
                server_code = server.wait(timeout=10)
                if any(client_codes) or server_code:
                    raise RuntimeError('\n'.join(path.read_text(errors='replace') for path in logs.values()))
            count = sum(validate(path.read_text(errors='replace'), f'{prefix}_{"SERVER" if side == "server" else "CLIENT"}_PASS') for side, path in logs.items())
            print(f'{scene}: OK ({count} checks)')
            return count
        except (RuntimeError, subprocess.TimeoutExpired):
            for side, path in logs.items():
                if path.exists():
                    print(f'{side}:\n{path.read_text(errors="replace")}')
            raise
        finally:
            for process in processes:
                if process.poll() is None:
                    process.terminate()
                    try:
                        process.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        process.kill()
                        process.wait()
            # Preserve diagnostics before TemporaryDirectory removes the files.
            if LOG_DIR:
                for side, path in logs.items():
                    if path.exists():shutil.copyfile(path, LOG_DIR / f'{scene}-{side}.log')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=os.environ.get('GODOT_BIN', 'godot'))
    parser.add_argument('--network', action='store_true')
    parser.add_argument('--network-only', action='store_true')
    parser.add_argument('--suite', action='append', default=[], help='Suite name/glob; repeat to select several')
    parser.add_argument('--list', action='store_true', help='List matching suites without running Godot')
    parser.add_argument('--logs-dir', type=Path)
    parser.add_argument('--report', type=Path, help='JSON results, including failures')
    parser.add_argument('--junit', type=Path)
    parser.add_argument('--timeout', type=float, default=50)
    args = parser.parse_args()
    global LOG_DIR
    LOG_DIR = args.logs_dir
    if LOG_DIR:LOG_DIR.mkdir(parents=True, exist_ok=True)
    jobs = []
    if not args.network_only:jobs.extend((scene, marker, None) for scene, marker in OFFLINE)
    if args.network or args.network_only:
        jobs.extend((scene, prefix, {}) for scene, prefix in NETWORK)
        jobs.extend([
            ('adventure_3d_network', 'ADVENTURE3D_NETWORK', {'clients':3,'late_client_marker':'ADVENTURE3D_NETWORK_LATE_READY'}),
            ('party_report_network', 'PARTY_REPORT', {'clients':3}),
            ('conductors_network', 'RUNES_NETWORK', {'clients':3,'late_client_marker':'RUNES_NETWORK_LATE_READY'}),
            ('masteries_minions_network', 'MINIONS_NETWORK', {'clients':3,'late_client_marker':'MINIONS_NETWORK_LATE_READY'}),
            ('dual_warrior_network', 'DUAL_NETWORK', {'clients':2,'late_client_marker':'DUAL_NETWORK_LATE_READY'}),
        ])
    jobs = [job for job in jobs if not args.suite or any(fnmatch.fnmatchcase(job[0], pattern) for pattern in args.suite)]
    if not jobs:parser.error('No suites match the selection')
    if args.list:
        for scene, _, options in jobs:print(f'{scene}\t{"network" if options is not None else "offline"}')
        return
    total = 0
    results = []
    try:
        for scene, marker, options in jobs:
            started = time.monotonic()
            item = {'suite':scene,'network':options is not None,'checks':0,'error':None}
            results.append(item)
            try:
                if options is not None:
                    count = network(args.godot, scene, marker, **options)
                else:
                    result = subprocess.run([args.godot, '--headless', '--path', str(PROJECT), f'res://tests/{scene}.tscn', '--', '--graphics=high'], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=args.timeout)
                    if LOG_DIR:(LOG_DIR / f'{scene}.log').write_text(result.stdout, encoding='utf-8')
                    if result.returncode:raise RuntimeError(result.stdout)
                    count = validate(result.stdout, marker)
                    print(f'{scene}: OK ({count} checks)')
                item['checks'] = count
                total += count
            except Exception as error:
                item['error'] = str(error)
                raise
            finally:item['seconds'] = round(time.monotonic()-started,3)
    finally:
        if args.report:
            args.report.parent.mkdir(parents=True,exist_ok=True)
            args.report.write_text(json.dumps({'godot':args.godot,'results':results,'checks':total},indent=2),encoding='utf-8')
        if args.junit:
            suite = ET.Element('testsuite',name='copycraft',tests=str(len(results)),failures=str(sum(r['error'] is not None for r in results)))
            for item in results:
                case = ET.SubElement(suite,'testcase',name=item['suite'],time=str(item['seconds']))
                if item['error']:ET.SubElement(case,'failure').text=item['error']
            args.junit.parent.mkdir(parents=True,exist_ok=True)
            ET.ElementTree(suite).write(args.junit,encoding='utf-8',xml_declaration=True)
    print(f'Total: {total} checks passed')


if __name__ == '__main__':
    try:
        main()
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
