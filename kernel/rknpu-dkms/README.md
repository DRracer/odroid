# rknpu DKMS for RK3568 on Armbian 6.18

The RK3568 NPU has no mainline driver (mainline's `rocket` targets the RK3588), and Rockchip's
userspace (`librknnrt`, RKNN Toolkit 2) talks to the vendor driver only. This directory builds
the vendor driver 0.9.8 as an out-of-tree module, from vitalijborissow's port
([vitalijborissow/rk3568-npu-ODROID-M1](https://github.com/vitalijborissow/rk3568-npu-ODROID-M1),
main 66c96ec) with kgrozdanovski's fixes from its open
[PR #4](https://github.com/vitalijborissow/rk3568-npu-ODROID-M1/pull/4).

| File | What |
|---|---|
| `install.sh` | fetches the port at 66c96ec, applies `patches/`, builds and installs DKMS `rknpu/0.9.8-odroid1` with our `Makefile`, removes other rknpu DKMS versions, installs `rknpu.conf` |
| `patches/pr4/0001-0004` | PR #4 at 59b4838 as `git format-patch` output (kgrozdanovski): 6.15+ IOMMU cookie layout, no GEM leak when a process dies, ranged cache sync, cacheable pages path as the default |
| `patches/local/0005` | warning in `dmesg` if a buffer page lies above 4 GiB (a 32-bit NPU MMU could not map it) |
| `Makefile` | based on the port's DKMS Makefile: DRM GEM interface only, no misc device (`/dev/rknpu`), no SRAM, devfreq stubbed |
| `dkms.conf.in` | DKMS configuration (`install.sh` fills in the version) |
| `rknpu.conf` | modprobe soft dependency: the NPU loads after display and GPU, so it is always `renderD129` and the GPU `renderD128` |

## Install

```sh
apt install git dkms linux-headers-current-rockchip64   # headers of the running kernel
sh install.sh                                           # as root
```

Then add an NPU overlay (see [`../../overlays/`](../../overlays/)) and reboot. Userspace:
`librknnrt.so` 2.3.2 from
[airockchip/rknn-toolkit2](https://github.com/airockchip/rknn-toolkit2) `rknpu2/runtime/Linux/librknn_api/aarch64/`
into `/usr/lib`. `dmesg` should show `[drm] Initialized rknpu 0.9.8 for fde40000.npu`.

## Why PR #4

The port's default `dkms_force_contig_alloc=Y` serves every buffer with `dma_alloc_attrs()` and
maps it to userspace with `dma_mmap_attrs()`. On a non-coherent arm64 SoC that mapping is
uncached, even when librknnrt asks for a cacheable buffer, so the CPU reads NPU results at
about 160 MB/s. The other path (pages behind the NPU MMU) hard-hung our M1 on 6.18. PR #4's
author traced a hang of the same kind (on RK3566) to the driver's copy of `struct
iommu_dma_cookie`, which no longer matches the kernel's since 6.15; with PR #4 the hang is gone
here too (the commits were not tested one by one).

Measured on an ODROID-M1 8 GB, Armbian 26.11.0-trunk.165 (6.18.67), overlay
`rk3568-odroid-m1-npu.dts` (NPU at 800 MHz), librknnrt 2.3.2, YOLOv5s 640x640 int8, both builds
with the `Makefile` here:

| | main 66c96ec | with PR #4 |
|---|---:|---:|
| memcpy out of an NPU buffer | ~160 MB/s | 3027 MB/s |
| `rknn_outputs_get` (int8) | 25.1 ms | 2.19 ms |
| inference (`inputs_set` + `run` + `outputs_get`) | 61.5 ms | 38.5 ms |
| person detector (software H.264 decode + YOLOv5s), the same ten 640x480 clips | 15.9 fps | 24.5 fps |

Measured with [`../../userspace/rknn-bench/`](../../userspace/rknn-bench/). The PR #4 column comes
from a build that also logged the physical range of every buffer (53 buffers, all below 4 GiB).
A soak run over 150 clips gave 25.1 fps on average, no kernel messages.
The build from `install.sh` (with 0005) reproduced it on that board: 39.1 ms per inference,
2.8 GB/s, 24.7-24.9 fps, the detector's results identical.

## Without the NPU MMU

With `rk3568-odroid-m1-npu-noiommu.dts` (kernels without per-device rockchip-iommu ops) the
driver allocates every buffer contiguously, so the uncached mapping above applies whatever the
module parameters say: expect the "main" column. That combination was run with the port's main
branch, not with PR #4.

## Not tested

The misc device interface, SRAM, devfreq, RK3566, 4 GB boards, other RK3568 boards.
