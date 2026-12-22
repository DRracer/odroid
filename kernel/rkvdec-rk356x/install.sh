#!/bin/sh
# SPDX-License-Identifier: MIT
# Build the RK3566/RK3568 decoder module (rockchip-vdec) with our patches and install it into
# /lib/modules/<kernel>/updates/: the rkvdec sources of vanilla v$KVER, Armbian's rkvdec patches for
# rockchip64-7.3 (armbian/build at $ARMBIAN), then patches/0*.patch. The assembled sources must match
# the tested ones (checksum) unless FORCE=1. Needs git, curl, make, a C compiler and the kernel headers.
# Run as root. The module replaces the whole rockchip-vdec of the running kernel.
set -eu
# file order and checksum must not depend on the locale
export LC_ALL=C
KVER=${KVER:-7.3.8}
ARMBIAN=${ARMBIAN:-2bf2bfa84162f2f388570a29266877eac49e4041}
SUM=0a5121471b606afd94aad9df8cf3d935ba9526bf310e907a559440162ffd4321
FILES="Kconfig Makefile rkvdec-bitwriter.h rkvdec-cabac.c rkvdec-cabac.h rkvdec-h264-common.c
rkvdec-h264-common.h rkvdec-h264.c rkvdec-hevc-common.c rkvdec-hevc-common.h rkvdec-hevc.c rkvdec-rcb.c
rkvdec-rcb.h rkvdec-regs.h rkvdec-vdpu381-h264.c rkvdec-vdpu381-hevc.c rkvdec-vdpu381-regs.h
rkvdec-vdpu383-h264.c rkvdec-vdpu383-hevc.c rkvdec-vdpu383-regs.h rkvdec-vp9.c rkvdec.c rkvdec.h"
ARMBIAN_PATCHES="media-0002-media-rkvdec-remove-vb2_is_busy-check-in-rkvdec_s_ct.patch
media-0010-rk3588-rkvdec-vp9-vdpu381.patch media-0011-media-rkvdec-leave-the-clocks-to-runtime-PM.patch
rk3562-0030-media-rkvdec-add-VDPU382-decoding.patch"

K=$(uname -r)
case "$K" in
"$KVER"-*) ;;
*)
	[ "${FORCE:-0}" = 1 ] || {
		echo "kernel $K is not $KVER: set KVER and ARMBIAN for it and FORCE=1 (untested)" >&2
		exit 1
	}
	;;
esac
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
cd "$work"
git init -q
d=drivers/media/platform/rockchip/rkvdec
mkdir -p "$d"
for f in $FILES; do
	curl -sSfL -o "$d/$f" "https://raw.githubusercontent.com/gregkh/linux/v$KVER/$d/$f"
done
for p in $ARMBIAN_PATCHES; do
	curl -sSfL -o armbian.patch \
		"https://raw.githubusercontent.com/armbian/build/$ARMBIAN/patch/kernel/archive/rockchip64-7.3/$p"
	git apply --include="$d/*" armbian.patch
done
for p in "$here"/patches/0*.patch; do
	git apply "$p"
done
cd "$d"
sum=$(sha256sum $(ls | sort) | sha256sum | cut -c1-64)
if [ "$sum" != "$SUM" ] && [ "${FORCE:-0}" != 1 ]; then
	echo "the sources differ from the tested ones ($sum); FORCE=1 builds them anyway" >&2
	exit 1
fi
make -C "/lib/modules/$K/build" M="$PWD" CONFIG_VIDEO_ROCKCHIP_VDEC=m modules
install -D -m 644 rockchip-vdec.ko "/lib/modules/$K/updates/rockchip-vdec.ko"
depmod "$K"
echo "installed /lib/modules/$K/updates/rockchip-vdec.ko; reboot, or: rmmod rockchip_vdec; modprobe rockchip_vdec"
