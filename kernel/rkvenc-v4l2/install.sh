#!/bin/sh
# SPDX-License-Identifier: MIT
# Build and install the RKVENC V4L2 encoder driver as DKMS rkvenc-v4l2/<VERSION>: Daniel Golle's
# driver from OpenWrt (patches/third-party/183-03, only its rkvenc directory) with our patches
# (patches/0*.patch) on top. Removes other rkvenc-v4l2 DKMS versions. Run as root.
set -eu
VERSION=0.1.1
here=$(cd "$(dirname "$0")" && pwd)
src=/usr/src/rkvenc-v4l2-$VERSION
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
cd "$work"
git init -q
git apply --include='drivers/media/platform/rockchip/rkvenc/*' \
	"$here"/patches/third-party/183-03-media-platform-rockchip-add-rkvenc-v1-encoder-driver.patch
for p in "$here"/patches/0*.patch; do
	git apply "$p"
done
for v in $(dkms status rkvenc-v4l2 2>/dev/null | sed -n 's|^rkvenc-v4l2/\([^,]*\),.*|\1|p' | sort -u); do
	dkms remove "rkvenc-v4l2/$v" --all
done
mkdir -p "$src"
cp drivers/media/platform/rockchip/rkvenc/*.c drivers/media/platform/rockchip/rkvenc/*.h \
	drivers/media/platform/rockchip/rkvenc/Makefile "$src"/
sed "s/@VERSION@/$VERSION/" "$here/dkms.conf.in" > "$src/dkms.conf"
cd /
dkms add "rkvenc-v4l2/$VERSION"
dkms install "rkvenc-v4l2/$VERSION" -k "$(uname -r)"
