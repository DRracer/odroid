# Patched Ubuntu packages for zero-copy video

Ubuntu 26.04 (Armbian 26.11 Kubuntu "resolute") source packages rebuilt with patches, as drop-in
replacements: the library sonames and ABI stay the same, so every program that uses them keeps
working.

| Package | Base | Our version | Patches |
|---|---|---|---|
| [`ffmpeg/`](ffmpeg/) | 7:8.0.1-3ubuntu2 | +v4l2req3 | V4L2 Request API hwaccel: Jonas Karlman's (Kwiboo) series, the same content as his [`v4l2-request-n8.0.1`](https://github.com/Kwiboo/FFmpeg/tree/v4l2-request-n8.0.1) branch (0001–0013, authors Jonas Karlman, Jernej Škrabec and Boris Brezillon), Detlev Casanova's HEVC `sps_st_rps` control (0014, from LibreELEC), our wait on dma-buf readers (0015, also on [DRracer/Kwiboo-FFmpeg](https://github.com/DRracer/Kwiboo-FFmpeg/tree/v4l2request-fence-wait)); John Cox's V4L2 M2M scale/deinterlace filters from the Raspberry Pi fork, changed to find the RGA (0016); nyanmisaka's Rockchip MPP hwcontext, decoders and `h264_rkmpp`/`hevc_rkmpp` encoders from [ffmpeg-rockchip](https://github.com/nyanmisaka/ffmpeg-rockchip) branch 8.0 (0017–0022) and our libx264 fix for its NV20 change (0023) |
| [`rockchip-mpp/`](rockchip-mpp/) | nyanmisaka/mpp `jellyfin-mpp` e5f505a2 | 1.3.9+git20250704.e5f505a2-1 | not an Ubuntu package: Rockchip's MPP library, which the rkmpp encoders use (with the kernel driver from [`../kernel/rkvenc-mpp/`](../kernel/rkvenc-mpp/)) |
| [`mpv/`](mpv/) | 0.41.0-2ubuntu4 | +v4l2req1 | Kwiboo's v4l2request hwdec ([mpv-player/mpv#14511](https://github.com/mpv-player/mpv/pull/14511), closed RFC) adapted to 0.41 |
| [`kwin/`](kwin/) | 4:6.6.7-0ubuntu0.1 | +overlays1 | ours: YUV video on overlay planes on hardware without plane colour pipelines |

GStreamer needs no change. FFmpeg's `--enable-v4l2-request` also needs `libudev`; its
`--enable-rkmpp` (arm64 only) needs `librockchip-mpp-dev`, so build and install `rockchip-mpp`
first. FFmpeg's libraries then depend on `librockchip-mpp1`.

Differences from Ubuntu's FFmpeg that other programs can notice:

- On arm64 the libraries are GPL-3.0-or-later (`--enable-version3`, needed for the Apache-2.0
  MPP library) and libavutil links `librockchip_mpp`; other architectures stay GPL-2.0-or-later.
- New enum values, appended after Ubuntu's (`AV_HWDEVICE_TYPE_V4L2REQUEST`, `AV_HWDEVICE_TYPE_RKMPP`,
  `AV_PIX_FMT_NV15`, `AV_PIX_FMT_NV20`): programs built against Ubuntu's headers keep working.
  The library version numbers are not raised, so a program built against our `-dev` packages that
  uses the new values also installs next to Ubuntu's libraries, where they do not exist.
- `AV_PIX_FMT_NV20` and the name `nv20` now mean the packed 10-bit format of the RKMPP series;
  `nv20le`/`nv20be` are unchanged (patch 0023 keeps libx264 on them).
- Patch 0020 (RGA filters through Rockchip's librga) is carried but not enabled: librga needs
  Rockchip's own RGA driver, while this board uses the mainline one (`scale_v4l2m2m`). The RKMPP
  decoders are built but need Rockchip's decoder driver, which we do not use (decoding goes
  through `v4l2request`).

## Build

On the board (an ODROID-M1 builds FFmpeg in about an hour, KWin in about three), with `deb-src`
entries enabled and `devscripts`, `dpkg-dev` and `lsb-release` installed:

```sh
packages/rockchip-mpp/build.sh ~/build
sudo apt-get install ~/build/librockchip-mpp1_*.deb ~/build/librockchip-mpp-dev_*.deb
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
for f in *_8.0.1-3ubuntu2+v4l2req3_*.deb; do dpkg -s "${f%%_*}" >/dev/null 2>&1 && echo "./$f"; done |
    xargs sudo apt-get install -y
```

The next Ubuntu update of a package has a higher version and replaces ours: video then falls back
to GPU composition, or to software decoding, until the package is rebuilt on the new base.

## Results (ODROID-M1 8 GB, 2026-12-15)

The FFmpeg +v4l2req3 package was built with the scripts. The older entries (Armbian 6.18.67 with
the patched rockchipdrm) were built by hand with the same patches and `debian/` edits, and the
script was tested with `NOBUILD=1`.

- ffmpeg 7:8.0.1-3ubuntu2+v4l2req3, built with `build-ubuntu-package.sh` after
  `rockchip-mpp/build.sh` (Armbian 7.3.8-edge, 2026-12-15): hardware decoding still bit-identical
  to software (H.264, HEVC, VP9); `scale_v4l2m2m` and `h264_rkmpp`/`hevc_rkmpp` as a normal user,
  1080p VP9 to 720p H.264 at 115 fps (board guide, "Hardware transcoding"); libx264 encodes
  nv20le; mpv +v4l2req1 on it still plays 1080p H.264 in a window on an Esmart plane (drops only
  in the first second).
- ffmpeg 7:8.0.1-3ubuntu2+v4l2req2: hardware decoding bit-identical to software for H.264, HEVC
  and VP9 (MD5 of 120 NV12 frames).
- mpv 0.41.0-2ubuntu4+v4l2req1 with that FFmpeg and kwin 4:6.6.7-0ubuntu0.1+overlays1,
  `mpv --hwdec=v4l2request --vo=dmabuf-wayland`, 1080p30 H.264 in a window: video on an Esmart
  plane, 0 dropped frames, mpv about 10 % of one core, KWin 12 %, GPU idle (an FFmpeg build ran
  at the same time). A window under the KDE panel is composited on the GPU and no longer tears
  (patch 0015).
- With the same series on FFmpeg 9.0.3 and mpv 0.41 built by hand: HEVC and VP9 also play on the
  plane at 30 fps; 1080p H.264 decodes at about 157 fps.
