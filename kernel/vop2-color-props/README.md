# VOP2 COLOR_ENCODING / COLOR_RANGE plane properties

KWin puts a YUV buffer on a hardware plane only if the plane has the `COLOR_ENCODING` and
`COLOR_RANGE` properties. Mainline VOP2 does not have them (checked up to v7.4-rc1): it always
converts YUV with BT.709 limited range. Igor Paunovic posted a patch that adds them
([lkml, 2026-07](https://lkml.iu.edu/2607.2/00851.html)); it is not merged.

| File | What |
|---|---|
| `patches/third-party/0001-…-lkml.patch` | the patch as posted (against a newer kernel) |
| `patches/6.18/0001-…patch` | our port to Linux 6.18: the `atomic_check` hunks by hand, `CSC_BT2020L` is `CSC_BT2020` there |

## Build rockchipdrm with the patch (Armbian 6.18 `current`)

Tested on an ODROID-M1 8 GB with Armbian 6.18.67. After every kernel update, repeat all steps,
including the initramfs.

1. Install `linux-headers-current-rockchip64` and the compiler the kernel was built with
   (`cat /proc/version`; gcc 14 for Armbian 6.18.67).
2. Get `drivers/gpu/drm/rockchip/` of the kernel's version (for example a sparse checkout of tag
   `v6.18.67`) and apply Armbian's patches for that directory from
   `patch/kernel/archive/rockchip64-6.18/` of armbian/build at the commit of your kernel
   (6.18.67: armbian/build `a5bc9b6e2`; `general-drm-rockchip-Set-dma-mask-to-64-bit`, `general-hdmi-clock-fixes`,
   `rk3308-internal-rgb-lcdc`, `rk3308-vop-output`; the rk3588 dw_hdmi_qp revert is already in
   6.18.67). Then apply `patches/6.18/0001-…patch`.
3. Build and install:

   ```sh
   make -j4 CC=gcc-14 -C /lib/modules/$(uname -r)/build M=$PWD/drivers/gpu/drm/rockchip modules
   strip --strip-debug drivers/gpu/drm/rockchip/rockchipdrm.ko
   sudo install -D -m 644 drivers/gpu/drm/rockchip/rockchipdrm.ko \
       /lib/modules/$(uname -r)/updates/rockchipdrm.ko
   sudo depmod -a
   sudo update-initramfs -u     # the initramfs contains rockchipdrm
   ```

   Back up `/boot/initrd.img-*` and `/boot/uInitrd-*` first. Without `--strip-debug` the initramfs
   grows by several MB.
4. Reboot. `drm_info` (or `/sys/kernel/debug/dri/0/state`) then shows `COLOR_ENCODING` and
   `COLOR_RANGE` on all planes.

Rollback: remove `updates/rockchipdrm.ko`, `depmod -a`, restore the initramfs backups, reboot.

Armbian's `edge` (7.3) has the mainline HEVC decoder interface; this patch is still needed there.
