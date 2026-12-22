# Hardware H.264/HEVC encoder (RKVENC) with Rockchip's MPP driver

On our board this route is replaced by a V4L2 driver ([`../rkvenc-v4l2/`](../rkvenc-v4l2/)), which
stock FFmpeg and GStreamer use without a vendor library. Never install both: they bind the same block.

The RK3568 has an H.264/HEVC encoder (RKVENC, up to 1080p60). Mainline Linux has no driver for it
(the Hantro VEPU next to it encodes JPEG only). Rockchip's own driver (`rk_vcodec`,
`/dev/mpp_service`, used through the MPP library) runs on a mainline kernel as an out-of-tree
module: [open-rk3588/rkmpp-dkms](https://github.com/open-rk3588/rkmpp-dkms) ports it with
generic stand-ins for Rockchip's private IOMMU and power-domain helpers.

The driver only binds to the devices the device tree describes. The overlay here adds just the
encoder (`rockchip,rkv-encoder-v1`, nodes from Rockchip's `rk356x.dtsi` in Hardkernel's
`odroidm1-6.1.y`, with the mainline IOMMU compatible), so the mainline decoders (rkvdec, Hantro)
and the JPEG encoder stay with their V4L2 drivers.

| File | What |
|---|---|
| [`../../overlays/rk3568-odroid-m1-rkvenc.dts`](../../overlays/rk3568-odroid-m1-rkvenc.dts) | overlay: `mpp-srv`, `rkvenc@fdf40000` and its IOMMU |
| `60-rockchip-mpp.rules` | udev: `/dev/mpp_service` for the `video` group |

FFmpeg uses it through `h264_rkmpp` / `hevc_rkmpp`: our FFmpeg package +v4l2req3 as of commit
[`2daf376`](https://github.com/DRracer/odroid/tree/2daf376/packages) (the current +v4l2req4 no longer
has them), with the MPP library from `packages/rockchip-mpp`.

Tested on an ODROID-M1 8 GB with Armbian 7.3.8-edge-rockchip64 and rkmpp-dkms `3b9c8ea`
(2026-12-15), the module loaded by hand and the overlay applied at runtime, FFmpeg package
`8.0.1-3ubuntu2+v4l2req3` as a normal user: 1080p30 VP9 decoded with `v4l2request` and encoded
with `h264_rkmpp`, scaled to 720p with the RGA (`../rga-descriptors`): 115 fps, 37.2 dB average
against software decoding and scaling; unscaled 1080p: 61 fps, 40.7 dB. The only kernel message is `iommu domain owned by another subsystem,
pagefault handling disabled`.

## Install

Needs the kernel headers, `dkms`, `git`, and `cpp` + `dtc` for the overlay. Run in this directory.

```sh
K=$(uname -r)
# the driver, as DKMS (builds again for every new kernel)
git clone https://github.com/open-rk3588/rkmpp-dkms /tmp/rkmpp-dkms && cd /tmp && git -C rkmpp-dkms checkout 3b9c8ea
sudo cp -r rkmpp-dkms /usr/src/rkmpp-1.0.0 && sudo rm -rf /usr/src/rkmpp-1.0.0/.git
sudo dkms add rkmpp/1.0.0 && sudo dkms install rkmpp/1.0.0 -k $K
cd -
# the overlay (compiled into /boot/overlay-user, added to user_overlays)
sudo armbian-add-overlay ../../overlays/rk3568-odroid-m1-rkvenc.dts
sudo install -m 644 60-rockchip-mpp.rules /etc/udev/rules.d/
```

Reboot; then `dmesg | grep mpp_rkvenc` shows `probing finish` and `/dev/mpp_service` exists. After
a reboot with the DKMS module, the overlay and the udev rule (same board, same day) the encoder
probed at boot and the same transcode as a normal user gave a bit-identical file.

To try it without a reboot: `sudo mkdir /sys/kernel/config/device-tree/overlays/rkvenc`,
`sudo tee /sys/kernel/config/device-tree/overlays/rkvenc/dtbo < /boot/overlay-user/rk3568-odroid-m1-rkvenc.dtbo >/dev/null`,
then `sudo modprobe rk_vcodec`.

Rollback: remove `rk3568-odroid-m1-rkvenc` from `user_overlays` and
`/boot/overlay-user/rk3568-odroid-m1-rkvenc.dtbo`, `sudo dkms remove rkmpp/1.0.0 --all`,
`sudo rm -r /usr/src/rkmpp-1.0.0 /etc/udev/rules.d/60-rockchip-mpp.rules`.

`/dev/mpp_service` is Rockchip's ioctl interface with its own buffer handling; the udev rule gives
it to the `video` group, as the V4L2 codec nodes are. On a shared machine consider whether that
group should have it.

The MPP library and the driver are Rockchip's vendor stack. A V4L2 encoder driver would suit
mainline better: OpenWrt [#25945](https://github.com/openwrt/openwrt/pull/25945) has a stateful
V4L2 driver for this encoder, merged in OpenWrt for 6.18 with a device tree for the RV1126 only
(not evaluated yet).
