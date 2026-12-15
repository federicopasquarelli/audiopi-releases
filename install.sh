#!/usr/bin/env bash
# Installs AudioPi on Raspberry Pi OS Lite (Trixie, 64-bit; 32-bit on a Pi
# Zero W, from a local build only), or updates it:
# the latest release from GitHub, unpacked and applied by its setup.sh
# (os/setup.sh). Flash Raspberry Pi OS Lite (64-bit) with Raspberry Pi
# Imager (user, Wi-Fi, SSH in its settings), log in, then:
#
#   curl -fsSL https://raw.githubusercontent.com/federicopasquarelli/audiopi-releases/files-latest/install.sh | sudo bash
#
# Run again to update; settings, library and plugins in /data stay.
# To remove it: sudo /opt/audiopi/uninstall.sh [--purge].
#
# AUDIOPI_VERSION=v0.2.0   a given release instead of the latest
# AUDIOPI_REPO=owner/name  another repository's releases
# AUDIOPI_TARBALL=<file>   a release already on the Pi (scripts/release.sh's
#                          audiopi-<arch>.tar.gz, its .sha256 beside it), not
#                          downloaded: ./dev.sh pi-install does this. The only
#                          way onto 32-bit Raspberry Pi OS (armhf): GitHub has
#                          arm64 releases only
set -euo pipefail

REPO="${AUDIOPI_REPO:-federicopasquarelli/audiopi-releases}"
VERSION="${AUDIOPI_VERSION:-latest}"
ARCH="$(dpkg --print-architecture)"
ASSET="audiopi-$ARCH.tar.gz"

die() {
  echo "install.sh: $*" >&2
  exit 1
}

[[ "$(id -u)" == 0 ]] || die "run it as root: curl … | sudo bash"
case "$ARCH" in
  arm64) ;;
  armhf) [[ -n "${AUDIOPI_TARBALL:-}" ]] || die "no releases for the 32-bit Raspberry Pi OS: install the 64-bit one, or a local build (./dev.sh pi-install)" ;;
  *) die "needs the 64-bit Raspberry Pi OS (this is $ARCH)" ;;
esac
# Its last step restarts NetworkManager, which may drop the SSH session this
# runs in for a moment: the install goes on.
trap '' HUP

# A release's files for programs are in a branch of their own, not on its page
# (scripts/publish.sh): files-latest, files-v0.2.0.
url="https://raw.githubusercontent.com/$REPO/files-$VERSION/$ASSET"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
if [[ -n "${AUDIOPI_TARBALL:-}" ]]; then
  [[ -f "$AUDIOPI_TARBALL" && -f "$AUDIOPI_TARBALL.sha256" ]] || die "no $AUDIOPI_TARBALL and .sha256 beside it"
  cp "$AUDIOPI_TARBALL" "$tmp/$ASSET"
  cp "$AUDIOPI_TARBALL.sha256" "$tmp/$ASSET.sha256"
else
  echo "Downloading $url"
  curl -fL --retry 3 -o "$tmp/$ASSET" "$url" || die "no release at $url"
  curl -fsSL --retry 3 -o "$tmp/$ASSET.sha256" "$url.sha256" || die "no checksum at $url.sha256"
fi
(cd "$tmp" && sha256sum --check --quiet "$ASSET.sha256") || die "checksum mismatch: download it again"
tar -C "$tmp" --no-same-owner -xzf "$tmp/$ASSET"
[[ -x "$tmp/audiopi/setup.sh" ]] || die "$ASSET has no audiopi/setup.sh"
echo "Installing AudioPi $(cat "$tmp/audiopi/VERSION")"
bash "$tmp/audiopi/setup.sh"
