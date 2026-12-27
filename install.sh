#!/bin/sh
# Download one pinned PulseCLI release as the current user. No sudo.
# The subshell prevents a partial download from starting the installer.
(
set -eu
umask 077
version='0.3.0'
die() { printf '%s\n' "pulsecli: $*" >&2; exit 1; }
case "$(uname -s)" in
  Darwin) system=darwin ;;
  Linux)  system=linux ;;
  *) die "Expected macOS or Linux. On Windows use install.ps1." ;;
esac
case "$(uname -m)" in
  x86_64|amd64) arch=amd64 ;;
  arm64|aarch64) arch=arm64 ;;
  *) die "Only 64-bit Intel/AMD and ARM processors are supported." ;;
esac
if [ "$system" = darwin ] && [ "$arch" = amd64 ] &&
   [ "$(sysctl -in sysctl.proc_translated 2>/dev/null || :)" = 1 ]; then
  arch=arm64
fi
asset="pulsecli-$system-$arch"
case "$asset" in
  pulsecli-darwin-amd64) expected='c1d8c34ebf43a36e4f5db68661018477ba154f08813927feeee2deb047e4c25e' ;;
  pulsecli-darwin-arm64) expected='3c5e1eb41129fae3e05b80268cb7b027ddb47ae61147f9c0e9002283984a2b0f' ;;
  pulsecli-linux-amd64)  expected='3589cab939e67bea7383fb88b6b0bad6270f0895dd2b4e5333eff0a3b640d05c' ;;
  pulsecli-linux-arm64)  expected='563162b3452cd9b62078dcbf9f966bafc1eab4b8f3487044869d49cab127f813' ;;
  *) die "No build available for this platform." ;;
esac
command -v curl >/dev/null 2>&1 || die "curl is required."
if command -v sha256sum >/dev/null 2>&1; then
  checksum() { sha256sum < "$1"; }
elif command -v shasum >/dev/null 2>&1; then
  checksum() { shasum -a 256 < "$1"; }
else
  die "Install sha256sum or shasum to verify the executable."
fi
digest() {
  value=$(checksum "$1") || die "Cannot read $1."
  printf '%s' "${value%% *}"
}
case "${HOME:-}" in /*) ;; *) die "HOME must be an absolute directory." ;; esac
bin="$HOME/.local/bin"
target="$bin/pulsecli"
receipt="$bin/.pulsecli.sha256"
mkdir -p "$bin"
tmp=$(mktemp -d "$bin/.pulsecli.XXXXXXXX") || die "Cannot create a temporary directory."
trap 'rm -f "$tmp/pulsecli" "$tmp/receipt"; rmdir "$tmp" 2>/dev/null || :' EXIT
trap 'exit 1' HUP INT TERM
url="https://github.com/sushiramenboi/PulseCLI/releases/download/v$version/$asset"

if [ -L "$target" ] || [ -L "$receipt" ]; then
  die "Existing installation is a symlink. Move it aside first."
fi
current=''
if [ -e "$target" ]; then
  [ -f "$target" ] || die "Destination is not a regular file."
  current=$(digest "$target")
  if [ "$current" != "$expected" ]; then
    [ -f "$receipt" ] && [ "$(cat "$receipt")" = "$current" ] ||
      die "Refusing to replace an unmanaged or modified file at $target."
  fi
fi
if [ -e "$receipt" ] && [ ! -f "$receipt" ]; then die "Invalid install receipt."; fi
if [ "$current" != "$expected" ] || [ ! -x "$target" ]; then
  printf 'Downloading PulseCLI %s for %s/%s\n' "$version" "$system" "$arch"
  curl -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --retry 2 --connect-timeout 15 --max-time 180 --output "$tmp/pulsecli" "$url"
  [ "$(digest "$tmp/pulsecli")" = "$expected" ] || die "SHA-256 mismatch. Installation stopped."
  chmod 755 "$tmp/pulsecli"
  mv -f "$tmp/pulsecli" "$target"
fi
printf '%s\n' "$expected" > "$tmp/receipt"
mv -f "$tmp/receipt" "$receipt"

# Only add an entry when the install directory is absent from PATH.
add_path() {
  profile=$1
  if [ -L "$profile" ] || { [ -e "$profile" ] && [ ! -f "$profile" ]; }; then
    printf 'Skipped %s. Add %s to PATH manually.\n' "$profile" "$bin" >&2
    return
  fi
  if ! grep -Fqs '# PulseCLI user bin' "$profile"; then
    printf '\n%s\n%s\n' '# PulseCLI user bin' 'case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac' >> "$profile"
    printf 'Added %s to PATH in %s\n' "$bin" "$profile"
  fi
}
case ":${PATH:-}:" in
  *":$bin:"*) ;;
  *)
    if [ "${PULSECLI_NO_PATH:-0}" != 1 ]; then
      case "${SHELL:-}" in
        */zsh) add_path "${ZDOTDIR:-$HOME}/.zshrc" ;;
        */bash)
          add_path "$HOME/.bashrc"
          if [ -f "$HOME/.bash_profile" ]; then add_path "$HOME/.bash_profile"
          elif [ -f "$HOME/.bash_login" ]; then add_path "$HOME/.bash_login"
          else add_path "$HOME/.profile"; fi ;;
        */sh|*/dash|*/ksh) add_path "$HOME/.profile" ;;
        *) printf 'For future terminals, add %s to your PATH.\n' "$bin" ;;
      esac
    fi ;;
esac
printf 'Installed PulseCLI %s at %s\nTry: pulsecli lab\n' "$version" "$target"
)
