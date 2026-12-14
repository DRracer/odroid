#!/bin/sh
# SPDX-License-Identifier: MIT
# Build and install the rknpu 0.9.8 DKMS module for an RK3568 board on Armbian 6.18.
#
# Source: drivers/rknpu of github.com/vitalijborissow/rk3568-npu-ODROID-M1 at a pinned commit,
# with the patches in patches/pr4 (kgrozdanovski's PR #4 to that repository) and patches/local,
# and the Makefile from this directory. Needs git, dkms and the linux-headers package of the
# running kernel. Run as root. Other rknpu DKMS versions are removed (they would install the same
# rknpu.ko). Takes effect at the next boot, together with an NPU overlay (../../overlays/).
# Undo: dkms remove rknpu/<version> --all; rm -r /usr/src/rknpu-<version> /etc/modprobe.d/rknpu.conf
set -eu
REPO=https://github.com/vitalijborissow/rk3568-npu-ODROID-M1.git
BASE=66c96ecbc10d5a639adb88c9b89cfac218371031	# main, 2026-03-12
V=0.9.8-odroid1
HERE=$(cd "$(dirname "$0")" && pwd)

[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
for c in git dkms; do
	command -v "$c" >/dev/null || { echo "$c is missing (apt install $c)" >&2; exit 1; }
done
[ -d "/lib/modules/$(uname -r)/build" ] || {
	echo "no headers for $(uname -r) (apt install linux-headers-current-rockchip64)" >&2; exit 1; }

W=$(mktemp -d)
trap 'rm -rf -- "$W"' EXIT
git -C "$W" init -q src
git -C "$W/src" fetch -q --depth 1 "$REPO" "$BASE"
git -C "$W/src" checkout -q FETCH_HEAD
for p in "$HERE"/patches/pr4/*.patch "$HERE"/patches/local/*.patch; do
	git -C "$W/src" apply "$p"
done

S=/usr/src/rknpu-$V
if dkms status -m rknpu -v "$V" | grep -q .; then
	dkms remove -m rknpu -v "$V" --all
fi
rm -rf -- "$S"
cp -a "$W/src/drivers/rknpu" "$S"
cp "$HERE/Makefile" "$S/Makefile"
sed "s/@VERSION@/$V/" "$HERE/dkms.conf.in" > "$S/dkms.conf"
dkms add -m rknpu -v "$V"
dkms build -m rknpu -v "$V"

# The new version built: drop the others, so a kernel upgrade cannot rebuild an old rknpu.ko.
dkms status -m rknpu | sed -n 's|^rknpu[/,] *\([^,:]*\).*|\1|p' | sort -u | while read -r v; do
	[ "$v" = "$V" ] && continue
	echo "removing rknpu DKMS version $v"
	dkms remove -m rknpu -v "$v" --all
done
dkms install -m rknpu -v "$V"
install -m 0644 "$HERE/rknpu.conf" /etc/modprobe.d/rknpu.conf
modinfo -n rknpu
