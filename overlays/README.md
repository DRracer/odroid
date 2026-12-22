# Device-tree overlays

Install on Armbian with `armbian-add-overlay <file>.dts` (compiles into `/boot/overlay-user/`
and adds the name to `user_overlays` in `/boot/armbianEnv.txt`), then reboot.

| Overlay | Board | What | Tested |
|---|---|---|---|
| [`rk3568-odroid-m1-npu.dts`](rk3568-odroid-m1-npu.dts) | ODROID-M1 | NPU, its MMU (32-bit, v1 ops) and power domain; NPU at 800 MHz, 0.95 V. Needs per-device rockchip-iommu ops (Armbian nightly 6.18.67+, see the [M1 guide](../boards/odroid-m1/README.md#npu)) | M1 8 GB, Armbian 26.11.0-trunk.165, `kernel/rknpu-dkms` (PR #4) |
| [`rk3568-odroid-m1-npu-noiommu.dts`](rk3568-odroid-m1-npu-noiommu.dts) | ODROID-M1 | NPU without its MMU (contiguous CMA buffers, slow CPU access); 600 MHz, 0.9 V. For kernels without per-device ops | M1 8 GB, Armbian 26.11.3 (6.18.65), rknpu from the port's main branch 66c96ec |
| [`rk3568-odroid-m1-rkvenc-v4l2.dts`](rk3568-odroid-m1-rkvenc-v4l2.dts) | ODROID-M1 | H.264/HEVC encoder (RKVENC) and its MMU for the V4L2 driver (`rockchip,rk3568-rkvenc`) | M1 8 GB, Armbian 7.3.8-edge, [`../kernel/rkvenc-v4l2/`](../kernel/rkvenc-v4l2/) DKMS 0.1.1 |
| [`rk3568-odroid-m1-rkvenc.dts`](rk3568-odroid-m1-rkvenc.dts) | ODROID-M1 | H.264/HEVC encoder (RKVENC) and its MMU for Rockchip's MPP driver; the decoders stay with mainline. Uses `#include` (Armbian 26.11 `armbian-add-overlay` runs `cpp`) | M1 8 GB, Armbian 7.3.8-edge, [`../kernel/rkvenc-mpp/`](../kernel/rkvenc-mpp/) |

Use one of the two NPU overlays, not both. Both NPU overlays need the out-of-tree driver from
[`../kernel/rknpu-dkms/`](../kernel/rknpu-dkms/); both were tested with `extraargs=cma=512M`.
Use one of the two RKVENC overlays, not both: they describe the same block for different drivers.
