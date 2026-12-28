"""Exercise the actual Unix installer without network or real profile writes."""
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import tempfile
from release import OUT, ROOT, TARGETS, VERSION, name, digest


def check_artifacts():
    manifest = (OUT / "SHA256SUMS").read_text()
    for target in TARGETS:
        asset = name(*target)
        value = digest(OUT / asset)
        assert f"{value}  {asset}\n" in manifest
        filename = "install.ps1" if target[0] == "windows" else "install.sh"
        installer = (ROOT / filename).read_text()
        assert (OUT / filename).read_bytes() == (ROOT / filename).read_bytes()
        assert "https://github.com/sushiramenboi/PulseCLI/releases/latest/download/" + filename in (ROOT / "README.md").read_text()
        assert f"version='{VERSION}'" in installer
        assert any(asset in line and value in line for line in installer.splitlines())
    print("PASS   both scripts match the release copies and all six executable digests match")


def run(env, success=True):
    result = subprocess.run(["sh"], input=(ROOT / "install.sh").read_text(),
                            cwd=env["HOME"], env=env, capture_output=True, text=True, timeout=15)
    assert (result.returncode == 0) == success, result.stdout + result.stderr
    return result


def test_unix(system, arch, cpu, login):
    with tempfile.TemporaryDirectory(prefix="pulse user ") as temp:
        home = Path(temp)
        mock = home / "tools"
        mock.mkdir()
        def tool(command, contents):
            p = mock / command
            p.write_text("#!/bin/sh\nset -eu\n" + contents)
            p.chmod(0o755)
        tool("uname", 'case "$1" in -s) echo "$SYSTEM";; -m) echo "$CPU";; esac\n')
        tool("sysctl", "echo 0\n")
        tool("curl", """if [ "$*" = "-fsSL --retry 3 https://github.com/sushiramenboi/PulseCLI/releases/latest/download/install.sh" ]; then
    cat "$INSTALLER"
    exit 0
fi
while [ "$1" != "--output" ]; do shift; done
[ "$3" = "$URL" ] || exit 44
cp "$FILE" "$2"
""")
        asset = name(system, arch)
        binary = OUT / asset
        env = dict(HOME=temp, SYSTEM=system.capitalize(), CPU=cpu, SHELL=f"/bin/{login}",
                   PATH=f"{mock}:/usr/bin:/bin", FILE=str(binary), INSTALLER=str(OUT / "install.sh"),
                   URL=f"https://github.com/sushiramenboi/PulseCLI/releases/download/v{VERSION}/{asset}")
        rc = home / f".{login}rc"
        rc.write_text("# prior settings\n")
        dest = home / ".local/bin/pulsecli"
        bad = home / "corrupt"
        bad.write_text("wrong binary")
        corrupt = run(dict(env, FILE=str(bad)), False)
        assert "mismatch" in corrupt.stderr and not dest.exists()
        assert rc.read_text() == "# prior settings\n"
        run(dict(env, CPU="i686"),False)
        assert not dest.exists()
        dest.write_text("keep me")
        run(env,False)
        assert dest.read_text() == "keep me"
        dest.unlink()
        # Exercise the README command and PATH in the same terminal session.
        # The curl fixture serves both the script and executable locally.
        command = (ROOT / "README.md").read_text().split("```sh\n", 1)[1].splitlines()[0]
        session = subprocess.run(["/bin/" + login, "-c", "set -e\n" + command + "\ncd /\ncommand -v pulsecli"],
                                 cwd=home, env=env, capture_output=True, text=True, timeout=20)
        assert session.returncode == 0 and session.stdout.splitlines()[-1] == str(dest), session.stderr
        assert os.access(dest, os.X_OK) and digest(dest) == digest(binary)
        run(dict(env, FILE="/absent"))
        assert rc.read_text().startswith("# prior settings") and rc.read_text().count("# PulseCLI user bin")==1
        assert not list(dest.parent.glob(".pulsecli.*/*"))
        shell = ["/bin/" + login, "-c", '. "$1"; command -v pulsecli', login, str(rc)]
        assert subprocess.check_output(shell, env=env, text=True).strip() == str(dest)
        # Emulate a managed upgrade. A corrupted download cannot replace it.
        dest.write_text("prior version")
        (dest.parent / ".pulsecli.sha256").write_text(hashlib.sha256(dest.read_bytes()).hexdigest())
        run(dict(env, FILE=str(bad)),False)
        assert dest.read_text() == "prior version"
        run(env)
        assert digest(dest)==digest(binary)
        if system=="darwin" and platform.system()=="Darwin":
            assert subprocess.check_output([dest,"--version"],text=True).strip()==f"pulsecli {VERSION} darwin {arch}"
            lab=json.loads(subprocess.check_output([dest,"lab","--json"],text=True))
            assert lab["incidents"][0]["inspect_path"]==["storefront","catalog","storage"]
        print("PASS  ",asset,"selection, verified install, PATH, rerun, safe upgrade and error cases")


if __name__=="__main__":
    check_artifacts()
    for case in [("darwin","arm64","arm64","zsh"),("darwin","amd64","x86_64","zsh"),
                 ("linux","amd64","x86_64","bash"),("linux","arm64","aarch64","bash")]:
        test_unix(*case)
