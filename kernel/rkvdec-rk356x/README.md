# RK3566/RK3568 decoder: H.264 sessions decoded blank

On Armbian's `edge` kernel the RK3568 video decoder runs on the mainline `rkvdec` driver: Armbian's
device tree (`rk356x-add-rkvdec2-support.patch`) describes it as an RK3588 decoder
(`rockchip,rk3588-vdec`, VDPU381 backend). Mainline has no RK3568 support of its own yet.

About 4 % of H.264 decode sessions come out nearly blank (green or grey pictures), with FFmpeg's
`v4l2request` hwaccel and GStreamer's `v4l2slh264dec` alike:

- The first job after the decoder powers up (runtime suspend after 100 ms idle) sometimes never
  finishes: status `0x223`, hardware timeout and soft reset. The driver returns that buffer with
  `V4L2_BUF_FLAG_ERROR` and no kernel message; neither FFmpeg nor GStreamer checks the flag.
- That frame is the IDR, so every P frame of the GOP predicts from an empty picture.
- Only CABAC streams (H.264 Main/High) fail; CAVLC (Baseline), HEVC and VP9 sessions never did, and
  neither did any session with the decoder kept powered.
- A reset after resume, setting up the decoder caches and a 10 ms delay before the first job did not
  help.

Rockchip's own kernel has the workaround (`mpp_rkvdec2_hack_rk3568.c`, commit 584adb982234 "Fix
3568 cabac/cavlc switch issue"): before every H.264 job it decodes a tiny built-in stream, one
16x16 CABAC IDR macroblock, into a scratch buffer. That brings the CABAC engine into a defined
state.

| File | What |
|---|---|
| `patches/0001` | the workaround for RK3566/RK3568 (detected by the machine compatible), before every H.264 job; module parameter `rk356x_fixup` (default on) |
| `patches/0002` | a kernel message (rate limited) for every failed decode job, so that a lost frame leaves a trace |
| `install.sh` | assembles the sources (vanilla `v7.3.8` rkvdec + Armbian's four rkvdec patches at armbian/build `2bf2bfa841` + `patches/`), checks them against the tested ones, builds `rockchip-vdec.ko` into `/lib/modules/<kernel>/updates/` |

The patches apply on top of Armbian's rkvdec patches for `rockchip64-7.3` (`media-0002`,
`media-0010`, `media-0011`, `rk3562-0030`), not on mainline alone.

## Install

For Armbian `edge` 7.3.8 (tested: 26.11.6) with the decoder in its device tree as
`rockchip,rk3588-vdec` (`ls /sys/bus/platform/drivers/rkvdec` lists `fdf80100.video-codec`). Needs
`git`, `curl`, `make`, a C compiler and the headers of the running kernel. The module replaces the
whole `rockchip-vdec` of that kernel, built from Armbian's patches as of armbian/build `2bf2bfa841`.

```sh
sudo sh install.sh
# another kernel version (untested): sudo env KVER=7.3.x ARMBIAN=<armbian/build commit> FORCE=1 sh install.sh
```

Then reboot, or `sudo rmmod rockchip_vdec && sudo modprobe rockchip_vdec` when no video is
decoding. `rockchip-vdec` is not in the initramfs.

The module is not DKMS: a kernel update brings back the stock module, and the script refuses another
kernel version (`KVER`, `ARMBIAN` and `FORCE=1` build for one anyway; untested). Rollback: remove
`/lib/modules/$(uname -r)/updates/rockchip-vdec.ko`, `sudo depmod`, reboot.

## Tested

On one ODROID-M1 8 GB (RK3568; the RK3566 is untested) with Armbian 7.3.8-edge-rockchip64
(26.11.6), 2026-12-22: one 1080p H.264 clip (High, CABAC), 30 frames per session, 0.5 s between
sessions (the decoder suspends), md5 of the decoded frames against software decoding. The first two
results are from the tested sources; the published ones differ in one comment line:

- the fix-up switched off and on in alternate sessions through its parameter: 7 of 150 sessions
  blank without, 0 of 150 with it; the dummy decode never timed out;
- GStreamer `v4l2slh264dec ! v4l2h264enc` transcodes after a reboot with the module installed: 10
  of 10 good (2 of 10 blank before);
- with the module from `install.sh`, the fix-up on: a CAVLC (Baseline) clip 0 of 100 sessions bad;
  three decodes at once (two CABAC, one CAVLC) in 60 rounds: 0 of 180 bad, no kernel warnings;
- the module that `install.sh` builds from this directory: 0 of 90 sessions blank (two builds). The
  published sources differ from the tested ones in one comment line (the author credit), the
  module only in the build path compiled into it.
