// SPDX-License-Identifier: MIT
// Read bandwidth of an NPU buffer (rknn_create_mem = rknpu GEM object, CPU mmap) vs plain malloc.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "rknn_api.h"
static double now_ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }
static double bw(const void *src, void *dst, size_t n) {
	memcpy(dst, src, n);
	double a = now_ms(); for (int i = 0; i < 20; i++) memcpy(dst, src, n); double b = now_ms();
	return 20.0 * n / ((b - a) / 1e3) / 1e6;
}
int main(int argc, char **argv) {
	FILE *f = fopen(argv[1], "rb"); fseek(f, 0, SEEK_END); long sz = ftell(f); rewind(f);
	void *model = malloc(sz); if (fread(model, 1, sz, f) != (size_t)sz) return 1; fclose(f);
	rknn_context ctx; if (rknn_init(&ctx, model, sz, 0, NULL)) return 1;
	size_t n = 2 << 20; char *dst = malloc(n), *src = malloc(n); memset(src, 1, n);
	rknn_tensor_mem *m = rknn_create_mem2(ctx, n, RKNN_FLAG_MEMORY_CACHEABLE);
	memset(m->virt_addr, 1, n);
	printf("malloc->malloc %.0f MB/s\n", bw(src, dst, n));
	printf("npu-mem->malloc %.0f MB/s (flags 0x%x)\n", bw(m->virt_addr, dst, n), m->flags);
	rknn_destroy_mem(ctx, m); rknn_destroy(ctx); return 0;
}
