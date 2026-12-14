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
| Display | VOP2 + HDMI, 1080p. The hardware cursor is invisible under KWin: `KWIN_FORCE_SW_CURSOR=1` in `/etc/environment` |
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

## Desktop notes

- Armbian's first-run wizard appends `LC_ALL`/`LANG`/`LANGUAGE` exports to `~/.bashrc`; they
  override the locale chosen in KDE's settings in every terminal. Comment them out.
- KDE's screen energy saving blanks HDMI after about 10 minutes; a key press wakes it.

## Not done yet

The hardware cursor plane, zero-copy video playback in mpv, hardware H.264 encoding (the vendor
MPP stack would need the vendor `rkvenc` driver), the RTC.
