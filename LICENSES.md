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
- **Scripts, tools and configuration snippets** (`boards/*/boot/`, `kernel/*/install.sh`,
  `kernel/*/*.conf`, `userspace/`, `tools/`): MIT (Expat), Copyright (c) 2026 D.R.racer.
- **Documentation** (`*.md`): CC-BY-4.0, Copyright (c) 2026 D.R.racer.
