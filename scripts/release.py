"""Build six self-contained release executables locally on a Mac.

First run builds into dist. Use --pin to write installer checksums after tests.
This script never uploads files, invokes CI, or contacts any monitored hosts.
"""
import argparse
import hashlib
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
LOCAL = ROOT / ".dev/tools/go/bin/go"
GO = str(LOCAL) if LOCAL.is_file() else (shutil.which("go") or "go")
VERSION = re.search(r'const version = "([0-9]+\.[0-9]+\.[0-9]+)"', (ROOT / "cmd/pulsecli/main.go").read_text()).group(1)
OUT = ROOT / "dist" / ("v" + VERSION)
TARGETS = [(system, arch) for system in ("darwin", "linux", "windows") for arch in ("amd64", "arm64")]


def name(system, arch):
    return f"pulsecli-{system}-{arch}" + (".exe" if system == "windows" else "")


def build(system, arch):
    dest = OUT / name(system, arch)
    env = dict(os.environ, GOOS=system, GOARCH=arch, CGO_ENABLED=str(int(system == "darwin")),
               GOTOOLCHAIN="local", GOFLAGS="", GOWORK="off", GOPROXY="off",
               MACOSX_DEPLOYMENT_TARGET="13.0")
    if LOCAL.is_file():
        env.update(GOCACHE=str(ROOT / ".dev/cache"), GOPATH=str(ROOT / ".dev/gopath"))
    print("Building", dest.name, flush=True)
    subprocess.run([GO, "build", "-buildvcs=false", "-trimpath", "-ldflags=-s -w",
                    "-o", str(dest), "./cmd/pulsecli"], cwd=ROOT, env=env, check=True)
    if system == "darwin":
        subprocess.run(["codesign", "--force", "--sign", "-", "--timestamp=none",
                        "--identifier", "com.github.sushiramenboi.pulsecli", dest], check=True)
        subprocess.run(["codesign", "--verify", dest], check=True)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pin(digests):
    for filename, windows in [("install.sh", False), ("install.ps1", True)]:
        p = ROOT / filename
        text = p.read_text()
        text, hits = re.subn(r"(?m)^(\$?version=')[^']*(')$", lambda m: m[1]+VERSION+m[2], text)
        assert hits == 1, filename
        for asset, sha in digests.items():
            if asset.endswith(".exe") == windows:
                text, hits = re.subn(r"(?m)^([^\n]*\b"+re.escape(asset)+r"[^\n]*?')([0-9a-f]{64})('.*)$",
                                     lambda m: m[1]+sha+m[3], text)
                assert hits == 1, asset
        p.write_text(text)
        shutil.copyfile(p, OUT / filename)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pin", action="store_true", help="pin the existing build in both installers")
    args = parser.parse_args()
    if not args.pin:
        if platform.system() != "Darwin":
            raise SystemExit("The two native macOS releases require a Mac with Xcode command line tools")
        OUT.mkdir(parents=True, exist_ok=True)
        for system, arch in TARGETS:
            build(system, arch)
    digests = {name(*t): digest(OUT / name(*t)) for t in TARGETS}
    manifest = "".join(f"{sha}  {asset}\n" for asset, sha in digests.items())
    if args.pin:
        if (OUT / "SHA256SUMS").read_text() != manifest:
            raise SystemExit("Build changed since checksums were calculated")
        pin(digests)
        print("Pinned", len(digests), "checksums for", VERSION)
    else:
        (OUT / "SHA256SUMS").write_text(manifest)
        print(manifest, end="")


if __name__ == "__main__":
    main()
