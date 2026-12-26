"""Things that only break in a real build."""

import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def test_android_release_build_may_use_the_network():
    manifest = (ROOT / "app/android/app/src/main/AndroidManifest.xml").read_text()
    assert "android.permission.INTERNET" in manifest


def test_the_api_never_loads_the_play_server():
    code = "import sys, backend.main; sys.exit('backend.devserver' in sys.modules)"
    assert subprocess.run([sys.executable, "-c", code], cwd=ROOT).returncode == 0


def test_the_play_server_stays_out_of_the_image():
    ignored = (ROOT / ".dockerignore").read_text().splitlines()
    assert "backend/devserver.py" in ignored and "backend/.env*" in ignored
