# Licences

The full licence texts are in [`LICENSES/`](LICENSES/): GPL-2.0, MIT (template; the copyright
line is below) and CC-BY-4.0. Source files name their licence in an `SPDX-License-Identifier`.

- **Device-tree overlays** (`overlays/`): GPL-2.0-or-later OR MIT, like the mainline Rockchip
  device trees. Register, clock and voltage values follow Hardkernel's 5.10 device tree for the
  ODROID-M1.
- **Kernel patches and build files** (`kernel/*/patches/`, `kernel/*/Makefile`,
  `kernel/*/dkms.conf.in`): GPL-2.0, the licence of the driver they change or build. The patches
  in `kernel/rknpu-dkms/patches/pr4/` are kgrozdanovski's, unchanged; the Makefile is based on the
  one of vitalijborissow/rk3568-npu-ODROID-M1. The rknpu driver itself (GPL-2.0, Rockchip) is not
  in this repository; `kernel/rknpu-dkms/install.sh` fetches it.
- **VOP2 kernel patch** (`kernel/vop2-color-props/patches/`): GPL-2.0, Igor Paunovic's patch as
  posted on lkml (`third-party/`) and our port of it to 6.18 (`6.18/`).
- **RK3568 decoder fix** (`kernel/rkvdec-rk356x/patches/`): GPL-2.0, ours, except the new file
  `rkvdec-rk356x-hack.c`, GPL-2.0-or-later OR MIT like its source: its tables and built-in H.264
  stream are Rockchip's (their kernel's MPP driver), credited in the file.
- **RKVENC V4L2 driver** (`kernel/rkvenc-v4l2/patches/`): GPL-2.0-only, Daniel Golle's driver as
  carried by OpenWrt (`third-party/`, unchanged) and our patches to it.
- **RGA kernel patches** (`kernel/rga-descriptors/patches/`): GPL-2.0, ours. The MPP kernel driver
  used by `kernel/rkvenc-mpp/` (rkmpp-dkms, GPL-2.0-or-later OR MIT, Rockchip) is not in this
  repository.
- **Package patches** (`packages/*/patches/`): the licence of the files they change or add, as
  stated in those files: FFmpeg's v4l2-request code, the V4L2 M2M filters and mpv's
  `video/v4l2request.c` are LGPL-2.1-or-later, KWin is GPL-2.0-or-later, the GStreamer v4l2
  plugin LGPL-2.0-or-later. The binaries take the licence of the
  build: Ubuntu's standard FFmpeg flavour is `--enable-gpl` (GPL-2.0-or-later), its `-extra` flavour
  adds `--enable-version3` (GPL-3.0-or-later). The patches in `third-party/` are their authors'
  (Jonas Karlman, Jernej Škrabec, Boris Brezillon, Detlev Casanova), unchanged except the mpv
  adaptation to 0.41 (the FFmpeg ones re-exported with `git format-patch`); 0016 (John Cox) carries
  our changes. Up to and including commit `2daf376` the FFmpeg package also carried nyanmisaka's Rockchip MPP
  series and enabled MPP on arm64 (binaries GPL-3.0-or-later there). The build scripts (including
  `rockchip-mpp/build.sh`) and `package.conf` files are MIT like the other scripts; the MPP library
  (Apache-2.0 and MIT, Rockchip) is not in this repository.
- **Scripts, tools and configuration snippets** (`boards/*/boot/`, `kernel/*/install.sh`,
  `kernel/*/*.conf`, `kernel/*/*.rules`, `userspace/`, `tools/`): MIT (Expat), Copyright (c) 2026 D.R.racer.
- **Documentation** (`*.md`): CC-BY-4.0, Copyright (c) 2026 D.R.racer.
