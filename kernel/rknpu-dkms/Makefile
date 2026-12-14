# SPDX-License-Identifier: GPL-2.0-only
# Rockchip RKNPU 0.9.8 as an out-of-tree module for Armbian's rockchip64 6.18 kernels.
# Based on and replacing drivers/rknpu/Makefile of github.com/vitalijborissow/rk3568-npu-ODROID-M1:
# DRM GEM interface only (librknnrt finds the NPU as a DRM device named "RKNPU"), no misc device,
# no SRAM (Armbian's DT gives the whole 44 KiB system SRAM to rkvdec), devfreq stubbed (the NPU
# runs at the clock the DT assigns).
obj-m += rknpu.o
ccflags-y += -I$(src)/include -I$(src)
ccflags-y += -DRKNPU_DKMS
ccflags-y += -DCONFIG_ROCKCHIP_RKNPU_FENCE
ccflags-y += -DCONFIG_ROCKCHIP_RKNPU_DRM_GEM
ccflags-y += -DCONFIG_ROCKCHIP_RKNPU_PROC_FS
ccflags-y += -DCONFIG_ROCKCHIP_RKNPU_DEBUG_FS
rknpu-y := rknpu_drv.o rknpu_reset.o rknpu_job.o rknpu_debugger.o rknpu_iommu.o rknpu_fence.o \
	   rknpu_gem.o rknpu_mem.o rknpu_devfreq_stub.o rknpu_debugfs_ctrl.o rknpu_mm.o
