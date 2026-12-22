# Hardware H.264/HEVC encoder (RKVENC) with a V4L2 driver

The RK3568 has an H.264/HEVC encoder (RKVENC). Mainline Linux has no driver for it. Daniel Golle
wrote a stateful V4L2 memory-to-memory driver for the RV1126 and RK3568 encoder (RFC v2, carried in
OpenWrt as `target/linux/rockchip/patches-6.18/183-03`, main 5dfb7451eb). OpenWrt ships it for the
RV1126 only; on the RK3568 ("vepu540") H.264 decoded as garbage and HEVC was fine only up to 1920
pixels wide. Our patches make it work on the RK3568. With it, stock tools encode through V4L2:
FFmpeg `h264_v4l2m2m` / `hevc_v4l2m2m`, GStreamer `v4l2h264enc` / `v4l2h265enc`. No vendor
library and no `/dev/mpp_service` are needed. It replaces the MPP route of
[`../rkvenc-mpp/`](../rkvenc-mpp/) on our board.

| File | What |
|---|---|
| `patches/third-party/183-03-…` | Daniel Golle's driver, OpenWrt's patch unchanged; `install.sh` takes only its `rkvenc` directory |
| `patches/0001` | H.264: set `SLI_CRS_EN` (bit 31 of 0x05c), as Rockchip's MPP does; without it every H.264 picture is garbage on the RK3568 |
| `patches/0002` | vepu540: CIME line buffer (motion search RAM) for H.264, and H.264 wider than 1920 as one slice per macroblock row |
| `patches/0003` | vepu540: HEVC L2 extension (intra pre-selection, Sobel cost tables) and CIME line buffer: HEVC 1080p quality on par with MPP |
| `patches/0004` | HEVC wider than 1920 on vepu540: one tile column per 1920 pixels, each coded as its own hardware job, as MPP does |
| `patches/0005` | `V4L2_EVENT_EOS` at the end of a drain (FFmpeg waits for it) |
| `patches/0006` | only contiguous NV12 on the OUTPUT queue: with NV12M offered, GStreamer picks it and then cannot import the single dmabuf of a decoder |
| `patches/0007` | the source stride as given: FFmpeg copies frames with its own packed linesize, so widths such as 854 or 1366 were garbage |
| `patches/0008` | review fixes: EOS on `V4L2_ENC_CMD_STOP`, tile timing, stride limit |
| `patches/0009` | crop selection on the OUTPUT queue: the format is the buffer layout (a decoder's 1920x1088 frame), the crop the picture to encode; `ENUM_FRAMESIZES` |
| `install.sh` | builds and installs DKMS `rkvenc-v4l2/0.1.1` from the patches (removes other versions) |
| `dkms.conf.in` | DKMS configuration |
| [`../../overlays/rk3568-odroid-m1-rkvenc-v4l2.dts`](../../overlays/rk3568-odroid-m1-rkvenc-v4l2.dts) | overlay: the encoder node (`rockchip,rk3568-rkvenc`) and its IOMMU |

The driver codes IDR and P pictures (no B frames) with frame-level CBR rate control, H.264
Baseline/Main/High and HEVC Main, up to 4096x2304.

## Install

Needs the kernel headers, `dkms`, `git`, and `cpp` + `dtc` for the overlay. Run in this directory.

```sh
sudo sh install.sh
sudo armbian-add-overlay ../../overlays/rk3568-odroid-m1-rkvenc-v4l2.dts
```

If the MPP overlay `rk3568-odroid-m1-rkvenc` is in `user_overlays` in `/boot/armbianEnv.txt`,
remove it (both describe the same block and share one IOMMU), and `sudo dkms remove rkmpp/1.0.0
--all`. Reboot; `/sys/class/video4linux/video*/name` then lists `rkvenc`, open to the `video`
group.

Rollback: remove `rk3568-odroid-m1-rkvenc-v4l2` from `user_overlays` and its `.dtbo` from
`/boot/overlay-user/`, `sudo dkms remove rkvenc-v4l2/0.1.1 --all`,
`sudo rm -r /usr/src/rkvenc-v4l2-0.1.1`. The MPP route instead: [`../rkvenc-mpp/`](../rkvenc-mpp/).

## Use

The FFmpeg example needs our FFmpeg package ([`../../packages/ffmpeg/`](../../packages/ffmpeg/):
`v4l2request`, `scale_v4l2m2m`) and the RGA fixes ([`../rga-descriptors/`](../rga-descriptors/)); the
encoders alone work with Ubuntu's FFmpeg.

```sh
# FFmpeg: hardware decode, RGA scaling, hardware encode
ffmpeg -hwaccel v4l2request -hwaccel_output_format drm_prime -i in.webm \
       -vf scale_v4l2m2m=w=1280:h=720:format=nv12,hwdownload,format=nv12 \
       -c:v h264_v4l2m2m -b:v 3M out.mp4
# GStreamer, zero-copy from the decoder (needs ../../packages/gst-plugins-good)
gst-launch-1.0 filesrc location=in.h264 ! h264parse ! v4l2slh264dec \
       ! v4l2h264enc output-io-mode=dmabuf-import ! video/x-h264,profile=high \
       ! h264parse ! filesink location=out.h264
```

- GStreamer picks Constrained Baseline unless the caps ask for a profile. At 4 Mbit/s 1080p, High
  gives about 2 dB more (38.1 against 36.1 dB on our test clip).
- FFmpeg (8.0.1, Ubuntu's and ours) does not fill the stream's extradata from a V4L2 encoder: `.mp4` and raw
  `.h264`/`.hevc` work, Matroska fails ("Could not write header") and then hangs.
- With Ubuntu's FFmpeg, widths that are not a multiple of 4 can come out sheared, depending on the
  order of the device nodes (a stride left over from another node). Our FFmpeg package
  ([`../../packages/ffmpeg/`](../../packages/ffmpeg/)) fixes that.
- `output-io-mode=dmabuf-import` without our gst-plugins-good package reads the chroma of 1080p
  decoder frames 8 rows too early: use the package, or leave the io-mode at its default (which
  copies every frame).

## Tested

On an ODROID-M1 8 GB with Armbian 7.3.8-edge-rockchip64, 2026-12-21/22, with the module built from
the series as far as named (by hand for 0001-0007 and 0001-0008; the last block with DKMS
`rkvenc-v4l2/0.1.1`, which `install.sh` here builds into the same module file).

- Patches 0001-0007: H.264 and HEVC at sizes from 64x64 to 4096x2304 decode without errors
  (FFmpeg); two encoder contexts at once; 3000-frame runs of both codecs without decode errors.
- With 0008, after a reboot: GStreamer transcodes from the hardware decoder and FFmpeg encodes
  of odd sizes (722x482 to 4094x2302), no kernel errors.
- Quality against Rockchip's MPP on the same 1080p footage at the same bitrate: HEVC 43.15 dB
  (MPP 42.9 dB); 2560x1440 HEVC with tiles 44.7 dB, H.264 43.7 dB average.
- All nine patches (0.1.1): the same 60 frames laid out with 1080, 1088 and 1152 rows and a 1920x1080 crop encode to
  bit-identical H.264 and HEVC streams; `v4l2slh264dec ! v4l2h264enc` / `v4l2h265enc` with
  `output-io-mode=dmabuf-import` (gst-plugins-good +padding1), 1080p and 720p, bit-identical to
  the copying io-modes; FFmpeg output unchanged from 0001-0008 (1080p bit-identical; testsrc2 at
  4 Mbit/s: 722x482 51.1 dB, 1922x1082 40.8 dB, 4094x2302 39.2 dB against the source, the same
  values as with 0001-0008).
- `v4l2-compliance`: 44 of 49 tests pass, cropping included. Not yet: the
  `MIN_BUFFERS_FOR_OUTPUT` control, `G/S_PARM`, the `sizeimage` of some `TRY_FMT` corner cases,
  `CREATE_BUFS` checks, one event test.
- Not tested: the RV1126 after our changes (we have no board); 10-bit formats (the RK3568 encoder
  has none).
