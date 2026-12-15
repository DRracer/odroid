# Patched Ubuntu packages for zero-copy video

Ubuntu 26.04 (Armbian 26.11 Kubuntu "resolute") source packages rebuilt with patches, as drop-in
replacements: the library sonames and ABI stay the same, so every program that uses them keeps
working.

| Package | Base | Our version | Patches |
|---|---|---|---|
| [`ffmpeg/`](ffmpeg/) | 7:8.0.1-3ubuntu2 | +v4l2req2 | V4L2 Request API hwaccel: Jonas Karlman's (Kwiboo) series, the same content as his [`v4l2-request-n8.0.1`](https://github.com/Kwiboo/FFmpeg/tree/v4l2-request-n8.0.1) branch (0001–0013, authors Jonas Karlman, Jernej Škrabec and Boris Brezillon), Detlev Casanova's HEVC `sps_st_rps` control (0014, from LibreELEC), our wait on dma-buf readers (0015, also on [DRracer/Kwiboo-FFmpeg](https://github.com/DRracer/Kwiboo-FFmpeg/tree/v4l2request-fence-wait)) |
| [`mpv/`](mpv/) | 0.41.0-2ubuntu4 | +v4l2req1 | Kwiboo's v4l2request hwdec ([mpv-player/mpv#14511](https://github.com/mpv-player/mpv/pull/14511), closed RFC) adapted to 0.41 |
| [`kwin/`](kwin/) | 4:6.6.7-0ubuntu0.1 | +overlays1 | ours: YUV video on overlay planes on hardware without plane colour pipelines |

GStreamer needs no change. FFmpeg's `--enable-v4l2-request` also needs `libudev`.

## Build

On the board (an ODROID-M1 builds FFmpeg in about an hour, KWin in about three), with `deb-src`
entries enabled and `devscripts`, `dpkg-dev` and `lsb-release` installed:

```sh
packages/build-ubuntu-package.sh ffmpeg ~/build     # then install the built debs that are installed
packages/build-ubuntu-package.sh mpv ~/build        # needs the patched libavutil-dev
packages/build-ubuntu-package.sh kwin ~/build
```

The script fetches the source of the base version, installs the build dependencies, adds the
patches of `<pkg>/series` after the distribution's own, makes the `debian/` changes of
`<pkg>/package.conf` (FFmpeg: `--enable-libudev --enable-v4l2-request`; mpv:
`-Dv4l2request=enabled`), adds a changelog entry, installs the build dependencies and builds the binary packages.
`NOBUILD=1` only checks that the patches apply.

`package.conf` pins the Ubuntu version the patches were made for. When Ubuntu replaces it with an
update, `apt-get source` no longer finds it: move `BASE_VERSION` to the new version and check that
the patches still apply (`NOBUILD=1`).

Install only the packages that are installed already, for example:

```sh
for f in *_8.0.1-3ubuntu2+v4l2req2_*.deb; do dpkg -s "${f%%_*}" >/dev/null 2>&1 && echo "./$f"; done |
    xargs sudo apt-get install -y
```

The next Ubuntu update of a package has a higher version and replaces ours: video then falls back
to GPU composition, or to software decoding, until the package is rebuilt on the new base.

## Results (ODROID-M1 8 GB, Armbian 6.18.67 with the patched rockchipdrm, 2026-12-15)

The packages were built by hand with the same patches and `debian/` edits; the script was tested
with `NOBUILD=1`.

- ffmpeg 7:8.0.1-3ubuntu2+v4l2req2: hardware decoding bit-identical to software for H.264, HEVC
  and VP9 (MD5 of 120 NV12 frames).
- mpv 0.41.0-2ubuntu4+v4l2req1 with that FFmpeg and kwin 4:6.6.7-0ubuntu0.1+overlays1,
  `mpv --hwdec=v4l2request --vo=dmabuf-wayland`, 1080p30 H.264 in a window: video on an Esmart
  plane, 0 dropped frames, mpv about 10 % of one core, KWin 12 %, GPU idle (an FFmpeg build ran
  at the same time). A window under the KDE panel is composited on the GPU and no longer tears
  (patch 0015).
- With the same series on FFmpeg 9.0.3 and mpv 0.41 built by hand: HEVC and VP9 also play on the
  plane at 30 fps; 1080p H.264 decodes at about 157 fps.
