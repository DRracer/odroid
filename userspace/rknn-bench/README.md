# rknn-bench

Two small librknnrt programs that show where the time of an inference goes.

| Program | What it prints |
|---|---|
| `rknn_phases model.rknn [loops] [want_float]` | mean time of `rknn_inputs_set`, `rknn_run` and `rknn_outputs_get` for a 640x640 RGB uint8 input (YOLOv5s style), as a video detector calls them |
| `rknn_memspeed model.rknn` | memcpy speed out of an NPU buffer (`rknn_create_mem2(..., RKNN_FLAG_MEMORY_CACHEABLE)`) next to malloc to malloc |

A slow `outputs_get` together with a low `npu-mem->malloc` figure means the CPU sees the NPU
buffers uncached (see [`../../kernel/rknpu-dkms/README.md`](../../kernel/rknpu-dkms/README.md)).

Build on the board, with `rknn_api.h` from
[airockchip/rknn-toolkit2](https://github.com/airockchip/rknn-toolkit2) (`rknpu2/runtime/Linux/librknn_api/include/`):

```sh
gcc -O2 -I<include dir> rknn_phases.c -lrknnrt -o rknn_phases
gcc -O2 -I<include dir> rknn_memspeed.c -lrknnrt -o rknn_memspeed
```
