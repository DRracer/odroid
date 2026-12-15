#!/bin/sh
# SPDX-License-Identifier: MIT
# Build an Ubuntu source package with the patches of packages/<pkg>/ as .debs.
# Usage: build-ubuntu-package.sh <pkg> [workdir]
#   <pkg>      ffmpeg, mpv or kwin (a directory next to this script)
#   workdir    where the source is unpacked and the .debs end up (default: current directory)
# Needs deb-src entries, sudo (for apt-get build-dep), devscripts, dpkg-dev and lsb-release.
# NOBUILD=1 stops after checking that all patches apply. Build mpv after installing the patched
# FFmpeg -dev packages.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
pkg=${1:?usage: $0 <pkg> [workdir]}
work=${2:-$PWD}
conf="$here/$pkg/package.conf"
[ -f "$conf" ] || { echo "no $conf" >&2; exit 1; }
. "$conf"

v=${BASE_VERSION#*:}
src="$SOURCE-${v%-*}"
cd "$work"
[ ! -e "$src" ] || { echo "$work/$src exists; remove it or use another workdir" >&2; exit 1; }
# Fails if the archive no longer has this version (superseded by an update): see README.md.
apt-get source "$SOURCE=$BASE_VERSION"

# Add our patches after the distribution's own, in the order of our series file.
series="$src/debian/patches/series"
mkdir -p "$src/debian/patches"
[ ! -s "$series" ] || [ -z "$(tail -c 1 "$series")" ] || echo >> "$series"
while read -r p || [ -n "$p" ]; do
	case "$p" in ''|'#'*) continue ;; esac
	mkdir -p "$src/debian/patches/$(dirname "$p")"
	cp "$here/$pkg/patches/$p" "$src/debian/patches/$p"
	echo "$p" >> "$series"
done < "$here/$pkg/series"

cd "$src"
debian_changes || { echo "$conf: the debian/rules or debian/control edit did not apply; did Ubuntu change them?" >&2; exit 1; }
DEBFULLNAME=${DEBFULLNAME:-"Local build"} DEBEMAIL=${DEBEMAIL:-"root@localhost"} \
	dch -v "$BASE_VERSION$SUFFIX" -D "$(lsb_release -cs)" "$CHANGELOG"

if [ "${NOBUILD:-0}" = 1 ]; then
	dpkg-source --before-build .
	dpkg-source --after-build .
	echo "patches apply; NOBUILD=1, not building"
	exit 0
fi
# After debian_changes, so that build dependencies we add are installed too.
sudo apt-get -y build-dep .
DEB_BUILD_OPTIONS="nocheck nodoc parallel=$(nproc)" nice -n 19 dpkg-buildpackage -b -uc -us
