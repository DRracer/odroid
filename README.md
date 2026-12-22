# odroid: Hardkernel ODROID boards on current Armbian

Device-tree overlays, out-of-tree driver builds, kernel patches, boot fixes and notes for running
Hardkernel ODROID single-board computers as desktops on current Armbian with mainline kernels.

> Status: hobby work, no warranty. Each part says which board, kernel and build it was tested on.

## Boards

| Board | SoC | State | Guide |
|---|---|---|---|
| ODROID-M1 | Rockchip RK3568 | KDE desktop on Armbian 26.11 (Kubuntu 26.04, Linux 7.3 `edge`); NPU working (vendor driver as DKMS); zero-copy video playback on KWin; hardware transcoding (decode, RGA scaling, H.264/HEVC encoding) | [`boards/odroid-m1/`](boards/odroid-m1/README.md) |
| ODROID-XU4 | Samsung Exynos 5422 | planned | - |

Each board guide has a table of what works on stock Armbian and with this repository.

## Layout

| Path | What |
|---|---|
| [`boards/<board>/`](boards/) | per-board guide (boot, hardware state, desktop notes) and board-specific scripts |
| [`overlays/`](overlays/) | device-tree overlays, named `<soc>-<board>-<what>.dts` |
| [`kernel/`](kernel/) | out-of-tree drivers ([`rknpu-dkms/`](kernel/rknpu-dkms/): RK3568 NPU) and kernel patches ([`vop2-color-props/`](kernel/vop2-color-props/): YUV colour properties for VOP2 planes; [`rga-descriptors/`](kernel/rga-descriptors/): RGA fixes for scaling decoded frames; [`rkvdec-rk356x/`](kernel/rkvdec-rk356x/): H.264 sessions decoded blank on the RK3568); the RK3568 H.264/HEVC encoder: [`rkvenc-v4l2/`](kernel/rkvenc-v4l2/) (V4L2 driver, DKMS) or [`rkvenc-mpp/`](kernel/rkvenc-mpp/) (Rockchip's MPP driver) |
| [`packages/`](packages/) | Ubuntu packages rebuilt with patches: FFmpeg (V4L2 request decoding, RGA scaling) and mpv, KWin with YUV overlay planes, GStreamer good plugins (zero-copy encoder input); the Rockchip MPP library (for the MPP route, with the FFmpeg package of commit `2daf376`) |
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
- VOP2 `COLOR_ENCODING`/`COLOR_RANGE`: Igor Paunovic's patch on lkml (2026-07), not merged; our
  6.18 port is here, on 7.3 it applies as posted.
- FFmpeg v4l2-request: Kwiboo's series is not in FFmpeg; our dma-buf wait (0015) is on the
  `v4l2request-fence-wait` branch of [DRracer/Kwiboo-FFmpeg](https://github.com/DRracer/Kwiboo-FFmpeg)
  (Kwiboo's repository takes no pull requests).
- The KWin patch is not proposed to KDE yet.
- RGA descriptor fixes (`kernel/rga-descriptors/`): written for upstream (linux-media), not sent yet.
- FFmpeg RGA filter: John Cox's V4L2 M2M filters live in the Raspberry Pi FFmpeg fork; our changes
  to find other converters are not proposed there yet.
- RK3568 decoder fix (`kernel/rkvdec-rk356x/`): carries Rockchip's workaround; for Armbian, not
  for mainline (no RK3568 decoder support there yet).
- RKVENC V4L2 driver (`kernel/rkvenc-v4l2/`): Daniel Golle's RFC is not in mainline; our
  RK3568 patches are not sent yet.

## Credits

Written by D.R.racer `<drracer@seznam.cz>` with the help of an AI assistant (Claude); every change
was reviewed and tested on the hardware, and our patches say so with an `Assisted-by:` trailer.
The rknpu driver is Rockchip's, ported to mainline by vitalijborissow and fixed by kgrozdanovski;
the overlay values follow Hardkernel's 5.10 device tree.

Licences: [`LICENSES.md`](LICENSES.md) (overlays GPL-2.0-or-later OR MIT, kernel patches and build
files GPL-2.0, scripts and tools MIT, documentation CC-BY-4.0).
