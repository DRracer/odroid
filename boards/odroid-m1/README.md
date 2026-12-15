# ODROID-M1 (RK3568) on Armbian

Notes from moving an ODROID-M1 (8 GB, NVMe) used as a desktop from Hardkernel's Ubuntu 22.04
(5.10 BSP kernel, libmali, GNOME) to Armbian 26.11 Kubuntu 26.04 "resolute" with KDE Plasma 6.6
on Wayland, kernel 6.18 `current`. Root file system on the SD card.

## What works

| Feature | Stock Armbian 6.18 | With this repository | Files |
|---|---|---|---|
| Boot from SD with Hardkernel's U-Boot left in SPI | Armbian's boot script loads to a range the vendor firmware reserves | `boot.scr.uimg` with another load address; SPI flash untouched | [`boot/`](boot/) |
| NPU (librknnrt / RKNN Toolkit 2) | no NPU node, no driver | vendor rknpu 0.9.8 as DKMS; YOLOv5s 640 int8 in 38.5 ms; NPU behind its MMU in 32-bit mode on 8 GB | [`../../overlays/`](../../overlays/), [`../../kernel/rknpu-dkms/`](../../kernel/rknpu-dkms/) |
| NPU benchmarks | - | per-phase inference timing, NPU buffer read speed | [`../../userspace/rknn-bench/`](../../userspace/rknn-bench/) |
| Video playback (H.264, HEVC, VP9) | KWin composites decoded frames on the GPU: half the frames dropped at 1080p30 | decoder frames on a VOP2 overlay plane: 0 drops, GPU idle ([below](#zero-copy-video-playback)) | [`../../kernel/vop2-color-props/`](../../kernel/vop2-color-props/), [`../../packages/`](../../packages/) |

## Boot with Hardkernel's SPI U-Boot

The M1's boot ROM tries the SPI flash first, so with Hardkernel's U-Boot 2017.09 in SPI the
U-Boot that Armbian writes to the SD card never runs. The vendor U-Boot runs distro boot and
finds Armbian's `boot.scr` on its own, and all commands the script uses exist in it. But the
script loads `armbianEnv.txt` and the overlays to `0x9000000`, which the vendor firmware keeps
out of RAM for its TEE (0x08400000-0x093fffff); we did not try to boot it like that.
[`boot/make-boot-scr-uimg.sh`](boot/make-boot-scr-uimg.sh) writes a copy
of Armbian's `boot.cmd` with `load_addr=0x20000000` as `/boot/boot.scr.uimg`, which distro boot
tries before `boot.scr` and Armbian never overwrites, so it is not updated either: after an
upgrade, `make-boot-scr-uimg.sh --check` tells whether Armbian's `boot.cmd` changed. The SPI
flash stays as it is, so the old system still boots from its own card.

Other findings with the vendor U-Boot:
- It merges the DTB's `/chosen/bootargs` into the kernel command line; Armbian's DTB has none,
  so Armbian's own `root=` is used.
- SCMI (clocks through the vendor BL31) uses the same shared memory and SMC ID as the mainline DT.
- Without a serial console: set `verbosity=7` and `bootlogo=false` in `/boot/armbianEnv.txt` to see
  kernel messages on HDMI, and use netconsole for hangs later on.

## Hardware on Armbian 6.18

| Block | State |
|---|---|
| GPU | Panfrost, Mesa 26.0: Mali-G52 MC1, OpenGL 3.1; KDE on Wayland works, colours correct |
| Display | VOP2 + HDMI, 1080p. KWin draws the cursor on a hardware plane (Smart1); the cursor is invisible only in Armbian's first-run configuration program |
| Video decode | rkvdec (H.264, HEVC, VP9; Armbian patch), Hantro G1 (MPEG-2, VP8), as V4L2 stateless decoders. Ubuntu's FFmpeg 8.0 has no v4l2-request hwaccel; GStreamer 1.28 `v4l2codecs` has H.264, MPEG-2, VP8, VP9 (no H.265 element) |
| Video encode | Hantro VEPU: JPEG only on mainline |
| RGA | V4L2 mem2mem `rockchip-rga` |
| NPU | not in Armbian's DTB: [`../../overlays/`](../../overlays/) + [`../../kernel/rknpu-dkms/`](../../kernel/rknpu-dkms/) |
| PCIe / NVMe | PCIe 3.0 x2 |
| Audio | HDMI, RK817 analog |

## NPU

The NPU needs a DT overlay and an out-of-tree driver:

1. Kernel: for the NPU behind its own MMU (the fast path) the kernel needs per-device
   rockchip-iommu ops (upstream 414cb6f3ac62). Armbian has them in `main` since 2026-11-22,
   that is in the nightly `current` kernels (6.18.67), not in the 26.11.x releases so far.
   We installed nightly 26.11.0-trunk.165 from Armbian's beta repository and removed that
   repository again:
   ```sh
   cat > /etc/apt/sources.list.d/armbian-beta.sources <<EOT
   Types: deb
   URIs: http://beta.armbian.com
   Suites: resolute
   Components: main
   Signed-By: /usr/share/keyrings/armbian-archive-keyring.gpg
   EOT
   apt update
   V=26.11.0-trunk.165   # or newer
   apt install linux-image-current-rockchip64=$V linux-dtb-current-rockchip64=$V linux-headers-current-rockchip64=$V
   rm /etc/apt/sources.list.d/armbian-beta.sources; apt update
   apt-mark hold linux-image-current-rockchip64 linux-dtb-current-rockchip64 linux-headers-current-rockchip64
   ```
   Image, DTB and headers must stay at the same version. The hold also stops kernel security
   updates: release the hold once a 26.11.x (or later) release kernel has the patch.
2. Overlay: `armbian-add-overlay rk3568-odroid-m1-npu.dts` compiles it into `/boot/overlay-user/`
   and adds it to `user_overlays` in `/boot/armbianEnv.txt`; there also set `extraargs=cma=512M`.
   On a 26.11.x release kernel use `rk3568-odroid-m1-npu-noiommu.dts` instead (slower, see the
   driver README).
3. Driver: [`../../kernel/rknpu-dkms/install.sh`](../../kernel/rknpu-dkms/install.sh), then reboot.

Result on this board (8 GB, NPU at 800 MHz): YOLOv5s 640x640 int8 in 38.5 ms per inference, a
person detector with software H.264 decoding at 24.5 fps on 640x480 clips (15.9 fps before the
driver fixes); details in the driver README.

## Zero-copy video playback

The decoder's NV12 frames go straight to a VOP2 Esmart plane, which scales them and converts YUV
to RGB. Without the plane, KWin samples the NV12 frame on Panfrost (20–40 ms a frame) and drops
about half of the frames at 1080p30.

Tested on an M1 8 GB with Armbian 6.18.67 and the patched rockchipdrm, 2026-12-15:
- the packages below (mpv `+v4l2req1`, FFmpeg `+v4l2req2`, KWin `+overlays1`), 1080p30 H.264 in a
  window: 0 dropped frames, mpv about 10 % of one core, KWin 12 %, GPU idle;
- the same patches built by hand on FFmpeg 9.0.3: H.264, HEVC and VP9 at 1080p30 with 0 dropped
  frames, mpv about 7 %, KWin about 9 %.

Pieces:

| Piece | Why | Files |
|---|---|---|
| rockchipdrm with Igor Paunovic's VOP2 `COLOR_ENCODING`/`COLOR_RANGE` patch (lkml, not merged) | KWin puts YUV on a plane only if the plane has these properties | [`../../kernel/vop2-color-props/`](../../kernel/vop2-color-props/) |
| KWin 6.6.7 with 3 fixes in `compositor.cpp` | limited-range video, SDR colour match in "efficiency" mode, plane assignment that checks the buffer format | [`../../packages/kwin/`](../../packages/kwin/) |
| FFmpeg 8.0.1 with the v4l2-request hwaccel | hardware decode for FFmpeg users (Ubuntu's FFmpeg has none); waits for the compositor's GPU reads before reusing a buffer | [`../../packages/ffmpeg/`](../../packages/ffmpeg/) |
| mpv 0.41 with Kwiboo's v4l2request patch | `mpv --hwdec=v4l2request --vo=dmabuf-wayland` | [`../../packages/mpv/`](../../packages/mpv/) |

The three packages are Ubuntu's own source packages with our patches, built by
[`../../packages/build-ubuntu-package.sh`](../../packages/README.md).

GStreamer needs no change: `v4l2slh264dec ! waylandsink` already passes the frames as dmabufs.

### Settings that silently turn it off

Any of these sends the video back to GPU composition. Nothing warns you: playback just drops frames.

- `KWIN_USE_OVERLAYS=1` must be in the session environment (`~/.config/plasma-workspace/env/`).
- **Display settings → Colour accuracy → Prefer efficiency.** With "prefer accuracy", KWin composites
  every YUV buffer.
- **Rounded window corners off** (`~/.config/breezerc`: `[Common]` `RoundedCorners=false`). KWin cannot
  put a corner-clipped window on an overlay plane, and VOP2 has no underlay.
- **Night light off.** Night light moves the screen's white point. The plane cannot apply it, so
  KWin composites the video while night light is on (from KWin's code; not measured).
- Anything over the video window (the panel, mpv's OSD, another window) makes KWin composite the
  video while it covers it (measured with the panel). Effects that transform the window or blur
  behind it should do the same (not measured).
- An Ubuntu `kwin` package update replaces the patched libkwin; a kernel update needs the patched
  rockchipdrm module rebuilt.

### 10-bit video

The decoder handles HEVC Main 10 (and H.264 High 10, VP9 profile 2) and writes NV15 (packed 10-bit).
The VOP2 Esmart planes accept NV15. KWin only offers clients the formats that Panfrost can import,
and Panfrost imports P010 but not NV15. So mpv refuses the frames ("Format 'NV15' … is not supported
by the compositor"). HDR (PQ, BT.2020) video on an SDR monitor would also need tone mapping, which
mainline VOP2 does not do, so it would always go through the GPU.

## Desktop notes

- Armbian's first-run wizard appends `LC_ALL`/`LANG`/`LANGUAGE` exports to `~/.bashrc`; they
  override the locale chosen in KDE's settings in every terminal. Comment them out.
- KDE's screen energy saving blanks HDMI after about 10 minutes; a key press wakes it.

## Not done yet

- 10-bit video on planes (Panfrost cannot import NV15).
- Hardware H.264 encoding: no mainline driver. The vendor MPP stack needs the vendor `mpp_service`
  kernel driver, and the V4L2 stateless encoder interface is not merged yet.
- The RTC.
- Moving to Armbian's `edge` kernel (7.3): 6.18 takes bug fixes only from now on.
