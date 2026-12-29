"""Guard the shipping 3D entry against dependencies on retired gameplay code."""
import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def inspect(root=ROOT):
    errors = []
    project = (root / 'project.godot').read_text(encoding='utf-8')
    if 'run/main_scene="res://Scenes/3D/Arena3D.tscn"' not in project:
        errors.append('The shipping entry must be Arena3D.tscn')
    for singleton in ['CombatFeedback', 'MultiplayerManager', 'DamageNumbers', 'Constants']:
        if re.search(r'^'+singleton+r'=', project, re.M):
            errors.append(f'Retired singleton bootstrap: {singleton}')
    if (root / 'Main.tscn').exists():
        errors.append('Legacy Main.tscn is still present')
    if not (root / 'Art/.gdignore').is_file():
        errors.append('Legacy artwork must remain outside the Godot resource scan')
    for line in (root / 'export_presets.cfg').read_text(encoding='utf-8').splitlines():
        if line.startswith('exclude_filter=') and 'Art/*' not in line:
            errors.append('Export presets must exclude the legacy artwork archive')
    for scope in ['Scripts/3D', 'Scripts/Data', 'Scenes/3D']:
        for path in (root / scope).rglob('*'):
            if path.suffix not in ['.gd', '.tscn', '.tres']:
                continue
            text = path.read_text(encoding='utf-8')
            for reference in re.findall(r'res://[^"\x27\s)]+', text):
                if reference.startswith(('res://Scripts/', 'res://Scenes/')) and not reference.startswith(('res://Scripts/3D/', 'res://Scripts/Data/', 'res://Scenes/3D/')):
                    errors.append(f'{path.relative_to(root)} references retired code: {reference}')
            if 'return_to_2d' in text or 'Voltar ao jogo 2D' in text:
                errors.append(f'{path.relative_to(root)} restores a retired game route')
    return {'entry': 'res://Scenes/3D/Arena3D.tscn', 'errors': errors}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    report = inspect()
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2), encoding='utf-8')
    for error in report['errors']:
        print(error)
    print('3D-only entry: ' + ('FAILED' if report['errors'] else 'OK'))
    raise SystemExit(bool(report['errors']))


if __name__ == '__main__':
    main()
