"""Exercise update packaging, native installation and HTTP resume; never exports a binary."""
import argparse
import http.server
import importlib.util
import json
import shutil
import stat
import subprocess
import tempfile
import threading
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("package_windows", ROOT / "tools/release/package_windows.py")
package = importlib.util.module_from_spec(spec)
spec.loader.exec_module(package)


def inert_export(root):
    game, launcher = root / "export-game", root / "export-launcher"
    game.mkdir(); launcher.mkdir()
    # Deliberately inert test data, not PE binaries.
    for name in (package.ENTRY, package.DATA, "libeffekseer.x86_64.dll"):
        (game / name).write_bytes(("INERT UPDATE TEST FIXTURE " + name).encode() * 128)
    (game / "Licencas").mkdir()
    (game / "Licencas/LICENSE.txt").write_text("Test fixture license", encoding="ascii")
    for name in ("WorldOfCopycraft.exe", "WorldOfCopycraft.pck"): (launcher / name).write_bytes(b"INERT LAUNCHER FIXTURE")
    return game, launcher


class PackagingTests(unittest.TestCase):
    def test_versions(self):
        for value in ("1.0.0", "2.12.999", "0.0.1"): self.assertEqual(package.version(value), value)
        for value in ("v1.0.0", "1.0", "1.01.0", "1.0.0-beta", "../1.0.0", "1.0.0\n"):
            with self.assertRaises(ValueError): package.version(value)

    def test_paths(self):
        for value in ("Licencas/Godot-LICENSE.txt", package.ENTRY, "addons/effekseer/bin/windows/libeffekseer.x86_64.dll"): self.assertTrue(package.safe_path(value))
        for value in ("../outside", "a/../b", "/root", "C:/x", "a\\b", "CON.txt", "x. ", "a//b", "a/", "NUL", "COM1.dll", "x:stream"):
            self.assertFalse(package.safe_path(value), value)

    def test_portable_and_no_source_leak(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp); game, launcher = inert_export(root)
            manifest, entries = package.prepare(game, launcher, root / "out", "1.0.1")
            package.portable(launcher, root / "out", manifest, entries)
            with zipfile.ZipFile(root / "out" / manifest["package"]["name"]) as archive:
                self.assertEqual({info.filename for info in archive.infolist()}, {file["path"] for file in manifest["package"]["files"]})
                for info in archive.infolist():
                    self.assertEqual(info.extra, b""); self.assertFalse(info.flag_bits & 8)
                    self.assertEqual(stat.S_IFMT(info.external_attr >> 16), stat.S_IFREG)
            with zipfile.ZipFile(root / "out/WorldOfCopycraft-1.0.1-Windows-x64.zip") as archive:
                self.assertEqual(json.loads(archive.read("WorldOfCopycraft/current.json"))["active"], "1.0.1")
                self.assertIn("WorldOfCopycraft/versions/1.0.1/release.json", archive.namelist())
            (game / "private.pem").write_text("must never be packaged")
            with self.assertRaises(ValueError): package.prepare(game, launcher, root / "leak", "1.0.2")

    def test_missing_runtime_and_refuse_overwrite(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp); game, launcher = inert_export(root)
            package.prepare(game, launcher, root / "out", "1.0.1")
            with self.assertRaises(FileExistsError): package.prepare(game, launcher, root / "out", "1.0.1")
            (game / "libeffekseer.x86_64.dll").unlink()
            with self.assertRaises(ValueError): package.game_files(game)


class Handler(http.server.BaseHTTPRequestHandler):
    body = b""
    root = None

    def log_message(self, *_): pass

    def do_GET(self):
        if self.path == "/signed-manifest":
            body = (self.root / "served-manifest.json").read_bytes()
            self.send_response(200); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body); return
        if self.path == "/redirect":
            self.send_response(302); self.send_header("Location", "/package"); self.end_headers(); return
        if self.path == "/external":
            self.send_response(302); self.send_header("Location", "http://example.com/untrusted"); self.end_headers(); return
        if self.path == "/missing": self.send_error(404); return
        if self.path == "/manifest":
            body = b'{"ok":true}'
            self.send_response(200); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body); return
        start = int(self.headers.get("Range", "bytes=0-").removeprefix("bytes=").split("-")[0])
        if self.path == "/ignore-range": start = 0
        body = self.body[start:]
        self.send_response(206 if start else 200)
        if start: self.send_header("Content-Range", f"bytes {start + (1 if self.path == '/bad-range' else 0)}-{len(self.body)-1}/{len(self.body)}")
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)


def fixtures(root):
    game, launcher = inert_export(root)
    manifest, entries = package.prepare(game, launcher, root / "prepared", "1.0.1")
    (root / "manifest.json").write_bytes(package.json_bytes(manifest))
    shutil.copyfile(root / "prepared" / manifest["package"]["name"], root / "good.zip")
    for name, attribute in (("traversal.zip", None), ("link.zip", (stat.S_IFLNK | 0o777) << 16)):
        with zipfile.ZipFile(root / name, "w") as archive:
            info = zipfile.ZipInfo("../outside.txt" if attribute is None else package.ENTRY)
            if attribute is not None: info.create_system = 3; info.external_attr = attribute
            archive.writestr(info, "untrusted")
    install = root / "install"
    (install / "versions/1.0.0").mkdir(parents=True)
    (install / ".update").mkdir()
    for name, source in entries.items():
        target = install / "versions/1.0.0" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(source if isinstance(source, bytes) else source.read_bytes())
    (install / "versions/1.0.0/release.json").write_bytes(package.json_bytes({"app_id": package.APP_ID, "version": "1.0.0", "update_protocol": 1}))
    (install / "launcher.json").write_bytes(package.json_bytes({"schema": 1, "app_id": package.APP_ID, "bootstrap_version": "1.0.0"}))
    (install / "current.json").write_bytes(package.json_bytes({"schema": 1, "app_id": package.APP_ID, "active": "1.0.0", "previous": "", "pending": {}, "rejected": ""}))
    shutil.copyfile(root / "good.zip", install / ".update/package.zip")
    for name in ("flow-update", "flow-offline", "flow-crash"):
        shutil.copytree(install, root / name)
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--logs-dir", type=Path, default=ROOT / "reports/updater")
    args = parser.parse_args()
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(PackagingTests))
    if not result.wasSuccessful(): raise SystemExit(1)
    args.logs_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="wow-updater-") as temp:
        root = Path(temp); fixtures(root)
        Handler.body = (root / "good.zip").read_bytes()
        Handler.root = root
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True); thread.start()
        try:
            subprocess.run([args.godot, "--headless", "--path", str(ROOT / "tools/windows_launcher"), "--script", "res://tests/update_checks.gd",
                            "--log-file", str(args.logs_dir.resolve() / "launcher.log"), "--", f"--fixtures={root.as_posix()}", f"--server=http://127.0.0.1:{server.server_port}"], check=True, timeout=120)
            subprocess.run([args.godot, "--headless", "--path", str(ROOT), "--script", "res://tests/release_info_3d.gd",
                            "--log-file", str(args.logs_dir.resolve() / "game-handshake.log"), "--", f"--fixtures={root.as_posix()}"], check=True, timeout=90)
            for name, marker in (("launcher.log", "UPDATER_CHECKS:"), ("game-handshake.log", "RELEASE_INFO_CHECKS:")):
                log = (args.logs_dir / name).read_text(encoding="utf-8")
                if marker not in log or "SCRIPT ERROR:" in log or "ERROR:" in log: raise RuntimeError(f"Godot regression failed: {name}")
        finally:
            server.shutdown(); server.server_close(); thread.join(timeout=5)
    print("Windows update regression: PASS (no export performed)")


if __name__ == "__main__": main()
