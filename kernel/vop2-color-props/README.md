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

## Armbian 7.3 `edge`

Mainline 7.3 still lacks the properties, and Igor's patch as posted applies unchanged to v7.3.8
(`patches/third-party/0001-…-lkml.patch`). Tested on an ODROID-M1 8 GB with Armbian
7.3.8-edge-rockchip64 (2026-12-15): the properties on all six planes, KWin puts video on Esmart1.

The steps are those above with:

- `drivers/gpu/drm/rockchip/` of tag `v7.3.8`;
- Armbian's patches for that directory from `patch/kernel/archive/rockchip64-7.3/` of armbian/build
  `v26.11` (`9785444`): `general-drm-rockchip-Set-dma-mask-to-64-bit`, `general-hdmi-clock-fixes`,
  `rk3308-internal-rgb-lcdc`, `rk3308-vop-output`, `rk3562-0010-…VOP2-support`,
  `rk3562-0011-…MIPI-DSI-support`, `rk3576-0010-…gamma-lut-write-mask`, `rk3576-0011-…vp2-primary-plane`,
  `rk3588-1231-…inverted-hpd`, and of `rk3588-1301-drm-dw-hdmi-qp-HDMI-2.0-scrambling` only the
  `drivers/gpu/drm/rockchip/` part, with `patch --forward` (three of its blocks are in 7.3.8 already).
  Without 1301, `dw_hdmi_qp-rockchip.c` does not build against the packaged headers. With these
  patches the module has the same function sizes as Armbian's `rockchipdrm.ko`;
- then `patches/third-party/0001-…-lkml.patch`;
- `CC=gcc-14` as for 6.18 (Armbian 7.3.8 is built with gcc 14.2).
