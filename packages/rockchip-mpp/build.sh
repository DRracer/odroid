#!/bin/sh
# SPDX-License-Identifier: MIT
# Build the Rockchip MPP userspace library (librockchip-mpp1, -dev, librockchip-vpu0, demos) as .debs
# from nyanmisaka's jellyfin-mpp branch, which ffmpeg's rkmpp encoders are written against.
# Usage: build.sh [workdir]   (default: current directory).
# Needs git, devscripts, dpkg-dev, fakeroot, lsb-release and sudo (for apt-get build-dep).
set -eu
REPO=https://github.com/nyanmisaka/mpp.git
BRANCH=jellyfin-mpp
COMMIT=e5f505a21907a485038870b6d9a6bec97cfceaf3
VERSION=1.3.9+git20250704.e5f505a2-1
work=${1:-$PWD}
cd "$work"
[ ! -e mpp ] || { echo "$work/mpp exists; remove it or use another workdir" >&2; exit 1; }
git clone --filter=blob:none -b "$BRANCH" "$REPO" mpp
cd mpp
git checkout -q "$COMMIT"
# The shipped changelog stops at an unrelated 1.5.0 entry from 2021: start a new one.
rm debian/changelog
DEBFULLNAME=${DEBFULLNAME:-"Local build"} DEBEMAIL=${DEBEMAIL:-"root@localhost"} \
	dch --create --package mpp -v "$VERSION" -D "$(lsb_release -cs)" \
	"nyanmisaka/mpp $BRANCH at ${COMMIT%${COMMIT#????????}} (Rockchip MPP with the fixes ffmpeg-rockchip needs)."
sudo apt-get -y build-dep .
# GCC 15 makes this an error; it trips a unit test (osal/test/mpp_runtime_test.c), not the library.
DEB_CFLAGS_MAINT_APPEND=-Wno-error=incompatible-pointer-types \
	DEB_BUILD_OPTIONS="nocheck parallel=$(nproc)" nice -n 19 dpkg-buildpackage -b -uc -us
