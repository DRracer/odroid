# odroid: Hardkernel ODROID boards on current Armbian

Device-tree overlays, out-of-tree driver builds, kernel patches, boot fixes and notes for running
Hardkernel ODROID single-board computers as desktops on current Armbian with mainline kernels.

> Status: hobby work, no warranty. Each part says which board, kernel and build it was tested on.

## Boards

| Board | SoC | State | Guide |
|---|---|---|---|
| ODROID-M1 | Rockchip RK3568 | KDE desktop on Armbian 26.11 (Kubuntu 26.04, Linux 6.18); NPU working (vendor driver as DKMS) | [`boards/odroid-m1/`](boards/odroid-m1/README.md) |
| ODROID-XU4 | Samsung Exynos 5422 | planned | - |

Each board guide has a table of what works on stock Armbian and with this repository.

## Layout

| Path | What |
|---|---|
| [`boards/<board>/`](boards/) | per-board guide (boot, hardware state, desktop notes) and board-specific scripts |
| [`overlays/`](overlays/) | device-tree overlays, named `<soc>-<board>-<what>.dts` |
| [`kernel/`](kernel/) | out-of-tree drivers ([`rknpu-dkms/`](kernel/rknpu-dkms/): RK3568 NPU) and kernel patches |
| [`userspace/`](userspace/) | test and benchmark tools ([`rknn-bench/`](userspace/rknn-bench/)) |
| [`tools/check-public.sh`](tools/check-public.sh) | consistency check before a push |
| [`LICENSES.md`](LICENSES.md) | licences per directory |

## Upstream status

**ODROID-M1**
- Per-device rockchip-iommu ops (needed for the NPU MMU in 32-bit mode next to the v2 MMUs): not
  ours; upstream 414cb6f3ac62, Armbian `main` 8eb72bf67 (2026-11-22), in the nightly `current`
  kernel, not in 26.11.x releases so far.
- rknpu fixes: kgrozdanovski's open
  [PR #4](https://github.com/vitalijborissow/rk3568-npu-ODROID-M1/pull/4) to vitalijborissow's
  driver port, vendored here as patches and tested on an M1 8 GB. Our 4 GiB check (0005) is not
  proposed anywhere yet.
- The NPU overlay is not proposed to Armbian yet.

## Credits

Written by D.R.racer `<drracer@seznam.cz>` with the help of an AI assistant (Claude); every change
was reviewed and tested on the hardware, and our patches say so with an `Assisted-by:` trailer.
The rknpu driver is Rockchip's, ported to mainline by vitalijborissow and fixed by kgrozdanovski;
the overlay values follow Hardkernel's 5.10 device tree.

Licences: [`LICENSES.md`](LICENSES.md) (overlays GPL-2.0-or-later OR MIT, kernel patches and build
files GPL-2.0, scripts and tools MIT, documentation CC-BY-4.0).
