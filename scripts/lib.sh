# shellcheck shell=bash
# Shared by the installer scripts. Works with the Bash 3.2 on macOS.

# download_verified URL SHA256 FILE
download_verified() {
  curl -fL --retry 3 -o "$3" "$1"
  local got
  # macOS has shasum, most Linux systems have sha256sum.
  if command -v sha256sum >/dev/null 2>&1; then
    got=$(sha256sum "$3" | cut -d' ' -f1)
  else
    got=$(shasum -a 256 "$3" | cut -d' ' -f1)
  fi
  if [ "$got" != "$2" ]; then
    echo "Checksum mismatch for $1: expected $2, got $got" >&2
    return 1
  fi
}
