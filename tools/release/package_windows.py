"""Package already exported Windows files. Never exports executables or publishes a release."""
import argparse
import hashlib
import json
import re
import stat
import subprocess
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LAUNCHER = ROOT / "tools/windows_launcher"
APP_ID = "cgcarvalho.WowCopyCraftMultiplayer"
ENTRY = "WorldOfCopycraftGame.exe"
DATA = "WorldOfCopycraftGame.pck"
MAX_PACKAGE = 2_147_483_647
MAX_UNPACKED = 8_589_934_592
MAX_FILES = 2048
VERSION = re.compile(r"(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})", re.ASCII)
RESERVED = {"CON", "PRN", "AUX", "NUL", *(f"COM{i}" for i in range(1, 10)), *(f"LPT{i}" for i in range(1, 10))}


def version(value):
    if not VERSION.fullmatch(value): raise ValueError("Use a stable version such as 1.0.1")
    return value


def safe_path(value):
    if not value or len(value) > 200 or not re.fullmatch(r"[a-zA-Z0-9._ ()/\-]+", value, re.ASCII): return False
    return all(part not in ("", ".", "..") and not part.endswith((".", " ")) and part.split(".")[0].upper() not in RESERVED for part in value.split("/"))


def digest(path):
    with path.open("rb") as stream: return hashlib.file_digest(stream, "sha256").hexdigest()


def is_link(path):
    return path.is_symlink() or (hasattr(path, "is_junction") and path.is_junction())


def game_files(folder):
    if not folder.is_dir() or is_link(folder): raise ValueError("Expected a normal exported game directory")
    result = {}
    for path in sorted(folder.rglob("*")):
        if is_link(path): raise ValueError("Links and junctions are not allowed")
        if path.is_dir(): continue
        name = path.relative_to(folder).as_posix()
        if not safe_path(name) or name.lower() in {item.lower() for item in result}: raise ValueError(f"Unsafe or duplicate filename: {name}")
        legal = name.startswith(("Licencas/", "licenses/")) and path.suffix.lower() in (".txt", ".md", "")
        library = path.suffix.lower() == ".dll" and ("/" not in name or name.startswith("addons/"))
        if name not in (ENTRY, DATA, "LEIA-ME.txt", "SHA256SUMS.txt") and not legal and not library:
            raise ValueError(f"Unexpected export file: {name}. Use a clean export directory.")
        if path.stat().st_size >= MAX_PACKAGE: raise ValueError("A file exceeds the supported ZIP limit")
        result[name] = path
    if ENTRY not in result or DATA not in result: raise ValueError(f"Export the game as {ENTRY} with a separate PCK")
    if not any(path.name.lower() == "libeffekseer.x86_64.dll" for path in result.values()): raise ValueError("The Effekseer runtime DLL is missing")
    if not any(name.startswith(("Licencas/", "licenses/")) for name in result): raise ValueError("Include the engine and third-party licenses")
    if len(result) + 1 > MAX_FILES: raise ValueError("Too many files")
    return result


def json_bytes(value):
    return json.dumps(value, ensure_ascii=True, separators=(",", ":"), sort_keys=True).encode("utf-8")


def write_zip(path, entries):
    # No extra fields, ZIP64, data descriptors, symlinks or implicit directory entries.
    with zipfile.ZipFile(path, "x", zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=False) as archive:
        for name, source in sorted(entries.items()):
            if not safe_path(name): raise ValueError(f"Unsafe ZIP name: {name}")
            info = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = (stat.S_IFREG | 0o644) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            size = len(source) if isinstance(source, bytes) else source.stat().st_size
            info.file_size = size
            with archive.open(info, "w") as target:
                if isinstance(source, bytes): target.write(source)
                else:
                    with source.open("rb") as stream:
                        while block := stream.read(1024 * 1024): target.write(block)
    if path.stat().st_size > MAX_PACKAGE: raise ValueError("Package exceeds the 2 GiB supported limit")


def prepare(game, launcher, output, release_version, notes=""):
    version(release_version)
    files = game_files(game)
    for name in ("WorldOfCopycraft.exe", "WorldOfCopycraft.pck"):
        if not (launcher / name).is_file() or is_link(launcher / name): raise ValueError(f"Missing launcher export: {name}")
    release = json_bytes({"app_id": APP_ID, "version": release_version, "update_protocol": 1})
    entries = dict(files, **{"release.json": release})
    listing = [{"path": name, "bytes": len(source) if isinstance(source, bytes) else source.stat().st_size,
                "sha256": hashlib.sha256(source).hexdigest() if isinstance(source, bytes) else digest(source)} for name, source in sorted(entries.items())]
    unpacked = sum(file["bytes"] for file in listing)
    if unpacked > MAX_UNPACKED: raise ValueError("Installation exceeds the supported size")
    if len(notes) > 4000: raise ValueError("Release notes must be at most 4000 characters")
    output.mkdir(parents=True, exist_ok=False)
    archive = output / f"WorldOfCopycraft-{release_version}-Windows-x64.update.zip"
    write_zip(archive, entries)
    manifest = {"schema": 1, "app_id": APP_ID, "channel": "stable", "version": release_version,
                "min_launcher": "1.0.0", "tag": f"v{release_version}", "notes": notes,
                "package": {"name": archive.name, "bytes": archive.stat().st_size, "sha256": digest(archive),
                            "unpacked_bytes": unpacked, "files": listing}}
    if 4 * ((len(json_bytes(manifest)) + 2) // 3) + 1024 > 524288: raise ValueError("Signed manifest exceeds the launcher's limit")
    return manifest, entries


def portable(launcher, output, manifest, entries):
    release_version = manifest["version"]
    prefix = "WorldOfCopycraft/"
    full = {prefix + f"versions/{release_version}/{name}": source for name, source in entries.items()}
    full[prefix + f"versions/{release_version}/installed-manifest.json"] = json_bytes(manifest)
    for name in ("WorldOfCopycraft.exe", "WorldOfCopycraft.pck"): full[prefix + name] = launcher / name
    full[prefix + "launcher.json"] = json_bytes({"schema": 1, "app_id": APP_ID, "bootstrap_version": release_version})
    full[prefix + "current.json"] = json_bytes({"schema": 1, "app_id": APP_ID, "active": release_version, "previous": "", "pending": {}, "rejected": ""})
    full[prefix + "LEIA-ME.txt"] = ("WORLD OF COPYCRAFT\r\n\r\nExtraia TODO o ZIP para uma pasta com permissao de gravacao.\r\n"
        "Abra WorldOfCopycraft.exe: ele consulta novas versoes antes de iniciar.\r\n"
        "As atualizacoes sao automaticas ao abrir, sem interromper partidas.\r\n"
        "Sem internet, a versao instalada continua disponivel. Saves e opcoes sao preservados.\r\n"
        "Mantenha o iniciador, PCK e a pasta versions juntos. Nao abra o jogo diretamente dentro de versions.\r\n"
        "Projeto: https://github.com/cgcarvalho/WowCopyCraftMultiplayer\r\n").encode("utf-8")
    write_zip(output / f"WorldOfCopycraft-{release_version}-Windows-x64.zip", full)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game-dir", type=Path, required=True)
    parser.add_argument("--launcher-dir", type=Path, required=True)
    parser.add_argument("--version", type=version, required=True)
    parser.add_argument("--output", type=Path, required=True, help="A new directory; existing directories are never replaced")
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--key", type=Path, required=True, help="Private signing key stored outside the repository")
    parser.add_argument("--notes", default="")
    args = parser.parse_args()
    key = args.key.resolve()
    if key.is_relative_to(ROOT) or not key.is_file(): parser.error("Keep the private signing key outside the repository")
    manifest, entries = prepare(args.game_dir.resolve(), args.launcher_dir.resolve(), args.output.resolve(), args.version, args.notes)
    unsigned = args.output.resolve() / "manifest.payload.json"
    unsigned.write_bytes(json_bytes(manifest))
    try:
        subprocess.run([str(args.godot.resolve()), "--headless", "--path", str(LAUNCHER), "--script", "res://tools/release_crypto.gd",
                        "--log-file", str(args.output.resolve() / "signing.log"), "--", f"--key={key}", f"--payload={unsigned}",
                        f"--output={args.output.resolve() / 'update-manifest.json'}"], check=True)
    finally:
        unsigned.unlink(missing_ok=True)
    portable(args.launcher_dir.resolve(), args.output.resolve(), manifest, entries)
    (args.output / "SHA256SUMS.txt").write_text("".join(f"{digest(path)}  {path.name}\n" for path in sorted(args.output.glob("*.zip"))), encoding="ascii")
    print(f"Prepared {args.version}. No release was published.")


if __name__ == "__main__": main()
