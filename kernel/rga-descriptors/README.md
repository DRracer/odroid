# RGA: scaling decoded frames (rockchip-rga descriptor fixes)

The RGA (2D engine, mainline driver `rockchip-rga`, a V4L2 mem2mem device) cannot take frames
straight from the video decoders: their buffers are larger than the picture (motion vectors
follow it), and the driver refuses them with `Failed to map video buffer to RGA`. Looking into it
turned up two more bugs in the same code (still in Linux master, December 2026):

| Patch | What |
|---|---|
| `0001-…fix-the-size-of-the-DMA-descripto.patch` | the descriptor table is one entry short for some multi-planar sizes (NV12M 1080p: 761 needed, 760 allocated); an off-by-one wrote past the table instead |
| `0002-…accept-imported-buffers-larger-th.patch` | map only the pages a plane needs, so decoder buffers can be scaled |
| `0003-…refuse-DMA-addresses-above-4-GiB.patch` | the RGA takes 32-bit addresses: fail instead of truncating |

The patches are against `drivers/media/platform/rockchip/rga/` of v7.3.8 (the file is the same in
master). They are not sent upstream yet.

Tested on an ODROID-M1 8 GB with Armbian 7.3.8-edge-rockchip64 (2026-12-15):

- NM12 1920x1080 copied through the RGA (`v4l2-ctl` mmap streaming): bit-exact;
- FFmpeg 8.0.1 built by hand with the V4L2 request series and the `scale_v4l2m2m` filter
  (an earlier revision of `packages/ffmpeg` patch 0016), `v4l2request` decoding into
  `scale_v4l2m2m`, 1080p to 720p, 300 frames: 45.4 dB (rkvdec VP9) and 44.8 dB (Hantro VP8)
  average against swscale;
- with FFmpeg package `8.0.1-3ubuntu2+v4l2req3` (`packages/ffmpeg`) and `h264_rkmpp`
  (see `../rkvenc-mpp`): the same 45.4 dB for VP9, and 1080p VP9 to 720p H.264 at 115 fps.

Decoder buffers on this board: rkvdec has no IOMMU in the mainline device tree, so its buffers
come from CMA below 4 GiB; Hantro sits behind an IOMMU, so its buffers could lie above 4 GiB,
which the RGA cannot address. A VP8 test passed shortly after boot (swiotlb high-water 0) and
failed hours later: the kernel cannot bounce the 872 KB contiguous segment (`swiotlb buffer is
full`) and refuses the buffer, so FFmpeg gets EINVAL instead of a wrong picture. Hantro sources
into the RGA are therefore not usable on 8 GB boards yet (a fix would take the Hantro decoder off
its IOMMU so that it allocates from CMA, as rkvdec does).

## Build and install the module

Run in this directory, with the kernel headers installed. The sources are vanilla v7.3.8; Armbian
adds RK3562 support to the same files (`rk3562-0032-media-rga-add-RK3562-RGA2e-support`), which this
build leaves out (no effect on the RK3568).

```sh
K=$(uname -r)     # 7.3.8-edge-rockchip64
mkdir rga && cd rga
# rga.c rga.h rga-buf.c rga-hw.c rga-hw.h rga3-hw.c rga3-hw.h of the kernel's version, e.g. v7.3.8
for f in rga.c rga.h rga-buf.c rga-hw.c rga-hw.h rga3-hw.c rga3-hw.h; do
	wget https://raw.githubusercontent.com/gregkh/linux/v7.3.8/drivers/media/platform/rockchip/rga/$f
done
for p in ../patches/*.patch; do patch -p6 < "$p"; done     # strips drivers/media/platform/rockchip/rga/
printf 'obj-m += rockchip-rga.o\nrockchip-rga-objs := rga.o rga-hw.o rga3-hw.o rga-buf.o\n' > Makefile
make -C /lib/modules/$K/build M=$PWD modules
sudo install -D -m 644 rockchip-rga.ko /lib/modules/$K/updates/rockchip-rga.ko
sudo depmod $K
```

The module is not DKMS: every kernel update brings back the stock one (decoder frames then fail with
`Failed to map video buffer to RGA`). `rockchip-rga` is not in the initramfs; `sudo rmmod rockchip_rga && sudo modprobe rockchip_rga`
loads the new one without a reboot. Repeat after every kernel update. Rollback: remove
`updates/rockchip-rga.ko`, `depmod`.
