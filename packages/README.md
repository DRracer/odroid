# Patched Ubuntu packages for zero-copy video

Ubuntu 26.04 (Armbian 26.11 Kubuntu "resolute") source packages rebuilt with patches, as drop-in
replacements: the library sonames and ABI stay the same, so every program that uses them keeps
working.

| Package | Base | Our version | Patches |
|---|---|---|---|
| [`ffmpeg/`](ffmpeg/) | 7:8.0.1-3ubuntu2 | +v4l2req4 | V4L2 Request API hwaccel: Jonas Karlman's (Kwiboo) series, the same content as his [`v4l2-request-n8.0.1`](https://github.com/Kwiboo/FFmpeg/tree/v4l2-request-n8.0.1) branch (0001–0013, authors Jonas Karlman, Jernej Škrabec and Boris Brezillon), Detlev Casanova's HEVC `sps_st_rps` control (0014, from LibreELEC), our wait on dma-buf readers (0015, also on [DRracer/Kwiboo-FFmpeg](https://github.com/DRracer/Kwiboo-FFmpeg/tree/v4l2request-fence-wait)); John Cox's V4L2 M2M scale/deinterlace filters from the Raspberry Pi fork, changed to find the RGA (0016); ours: the V4L2 M2M encoders and decoders honour the driver's `bytesperline` for raw frames (0017) |
| [`rockchip-mpp/`](rockchip-mpp/) | nyanmisaka/mpp `jellyfin-mpp` e5f505a2 | 1.3.9+git20250704.e5f505a2-1 | not an Ubuntu package: Rockchip's MPP library, only for the MPP encoder route of [`../kernel/rkvenc-mpp/`](../kernel/rkvenc-mpp/), together with FFmpeg +v4l2req3 (see below) |
| [`mpv/`](mpv/) | 0.41.0-2ubuntu4 | +v4l2req1 | Kwiboo's v4l2request hwdec ([mpv-player/mpv#14511](https://github.com/mpv-player/mpv/pull/14511), closed RFC) adapted to 0.41 |
| [`kwin/`](kwin/) | 4:6.6.7-0ubuntu0.1 | +overlays1 | ours: YUV video on overlay planes on hardware without plane colour pipelines |
| [`gst-plugins-good/`](gst-plugins-good/) | 1.28.2-2ubuntu0.7 | +padding1 | ours: V4L2 encoders with `output-io-mode=dmabuf-import` match the layout of the imported buffers (a decoder's padded height, from its video meta) and crop the padding, or fail instead of encoding at wrong plane offsets |

GStreamer's decoders need no change; the encoders' zero-copy input does (`gst-plugins-good`). FFmpeg's `--enable-v4l2-request` also needs `libudev`.

Differences from Ubuntu's FFmpeg that other programs can notice:

- A new enum value, appended after Ubuntu's (`AV_HWDEVICE_TYPE_V4L2REQUEST`): programs built
  against Ubuntu's headers keep working. The library version numbers are not raised, so a program
  built against our `-dev` packages that uses it also installs next to Ubuntu's libraries, where it
  does not exist.
- Patch 0017 changes what the V4L2 M2M wrappers (`h264_v4l2m2m` and friends) send for raw frames:
  the driver chooses the line stride, and frames are copied row by row when their linesize differs.
  Before, a stride left over from another `/dev/video*` node probed earlier could reach the encoder
  while the frame was copied packed, which shears pictures whose width is not a multiple of 4,
  depending on the order of the device nodes.

Until 2026-12-22 the package was +v4l2req3 and also carried nyanmisaka's Rockchip MPP hwcontext,
decoders and `h264_rkmpp`/`hevc_rkmpp` encoders from
[ffmpeg-rockchip](https://github.com/nyanmisaka/ffmpeg-rockchip) branch 8.0, with
`--enable-version3 --enable-rkmpp` on arm64 (libraries GPL-3.0-or-later, libavutil linked
`librockchip_mpp`, `AV_PIX_FMT_NV20` meaning the packed format). That version is in commit
[`2daf376`](https://github.com/DRracer/odroid/tree/2daf376/packages) of this repository, for the MPP
encoder route.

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
for f in *_8.0.1-3ubuntu2+v4l2req4_*.deb; do dpkg -s "${f%%_*}" >/dev/null 2>&1 && echo "./$f"; done |
    xargs sudo apt-get install -y
```

The next Ubuntu update of a package has a higher version and replaces ours: video then falls back
to GPU composition, or to software decoding, until the package is rebuilt on the new base.

## Results (ODROID-M1 8 GB, 2026-12-15)

The FFmpeg +v4l2req3 and +v4l2req4 packages were built with the scripts. The older entries (Armbian 6.18.67 with
the patched rockchipdrm) were built by hand with the same patches and `debian/` edits, and the
script was tested with `NOBUILD=1`.

- gstreamer1.0-plugins-good 1.28.2-2ubuntu0.7+padding1, built with `build-ubuntu-package.sh`
  (Armbian 7.3.8-edge, 2026-12-22), with our V4L2 driver for the RKVENC (crop selection on its
  OUTPUT queue, [`../kernel/rkvenc-v4l2/`](../kernel/rkvenc-v4l2/)): `v4l2slh264dec ! v4l2h264enc output-io-mode=dmabuf-import`
  and `v4l2h265enc`, 1080p (decoder frames 1920x1088) and 720p: output bit-identical to
  `output-io-mode=mmap` and `auto`, which copy every frame; 1080p chroma 48.8 dB against software
  decoding, 34.5 dB with Ubuntu's package (chroma read 8 rows too early). With a driver that cannot
  crop, the pipeline stops with an error instead.
- ffmpeg 7:8.0.1-3ubuntu2+v4l2req4 (Armbian 7.3.8-edge, 2026-12-22), installed in place of +v4l2req3
  and the MPP packages removed: hardware decoding bit-identical to software (H.264); `scale_v4l2m2m`
  to 720p into `h264_v4l2m2m` as a normal user; `h264_v4l2m2m`/`hevc_v4l2m2m` at 722x482, 850x482
  and 1922x1082 50-52 / 50-51 / 41-42 dB against the source (8.6 dB with +v4l2req3 when the RGA
  node was probed before the encoder); 1080p encode output bit-identical. The encoder is the V4L2
  RKVENC driver ([`../kernel/rkvenc-v4l2/`](../kernel/rkvenc-v4l2/), patches up to 0008).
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
