#!/bin/sh
# SPDX-License-Identifier: MIT
# Boot an Armbian SD card on an ODROID-M1 whose SPI flash still holds Hardkernel's U-Boot 2017.09.
#
# Armbian's boot.cmd loads armbianEnv.txt and the overlays to load_addr 0x9000000. The vendor
# firmware keeps 0x08400000-0x093fffff out of System RAM (TEE), so this script writes a copy of
# /boot/boot.cmd with load_addr 0x20000000 (outside that range; boots on our M1) as
# /boot/boot.scr.uimg. Distro boot tries boot.scr.uimg before boot.scr, and Armbian never writes
# that name, so kernel and BSP upgrades keep it, and also do not update it: run
# "make-boot-scr-uimg.sh --check" after upgrades; it says whether /boot/boot.cmd changed.
#
# Run as root on the M1 (needs mkimage: apt install u-boot-tools). Undo: rm /boot/boot.scr.uimg
set -eu
command -v mkimage >/dev/null || { echo "mkimage is missing (apt install u-boot-tools)" >&2; exit 1; }
CHECK=
if [ "${1:-}" = --check ]; then CHECK=1; shift; fi
B=${1:-/boot}
grep -q '^setenv load_addr "0x9000000"$' "$B/boot.cmd" || {
	echo "$B/boot.cmd: no 'setenv load_addr \"0x9000000\"' line; check it by hand" >&2
	exit 1
}
T=$(mktemp -d)
trap 'rm -rf -- "$T"' EXIT
sed 's/^setenv load_addr "0x9000000"$/setenv load_addr "0x20000000"/' "$B/boot.cmd" > "$T/boot.cmd"
if [ -n "$CHECK" ]; then
	# the script payload follows the 64-byte image header and an 8-byte size table
	if tail -c +73 "$B/boot.scr.uimg" | cmp -s - "$T/boot.cmd"; then
		echo "$B/boot.scr.uimg is up to date"; exit 0
	fi
	echo "$B/boot.scr.uimg differs from $B/boot.cmd: run this script without --check"; exit 1
fi
mkimage -C none -A arm -T script -d "$T/boot.cmd" "$B/boot.scr.uimg"
echo "written $B/boot.scr.uimg; after the next boot /proc/cmdline should show your armbianEnv.txt settings"
