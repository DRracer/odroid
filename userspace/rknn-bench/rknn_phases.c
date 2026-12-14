// SPDX-License-Identifier: MIT
// Time the phases of one YOLOv5s inference like video-person-detector does it:
// rknn_inputs_set (uint8 RGB NHWC 640x640, pass_through=0), rknn_run, rknn_outputs_get (want_float=0).
// Build: gcc -O2 -I<rknn include> rknn_phases.c -lrknnrt -o rknn_phases
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "rknn_api.h"

static double now_ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }

int main(int argc, char **argv) {
	if (argc < 2) { fprintf(stderr, "usage: %s model.rknn [loops] [want_float]\n", argv[0]); return 1; }
	int loops = argc > 2 ? atoi(argv[2]) : 50, want_float = argc > 3 ? atoi(argv[3]) : 0;
	FILE *f = fopen(argv[1], "rb"); fseek(f, 0, SEEK_END); long sz = ftell(f); rewind(f);
	void *model = malloc(sz); if (fread(model, 1, sz, f) != (size_t)sz) return 1; fclose(f);
	rknn_context ctx;
	if (rknn_init(&ctx, model, sz, 0, NULL)) { fprintf(stderr, "rknn_init failed\n"); return 1; }
	rknn_input_output_num io; rknn_query(ctx, RKNN_QUERY_IN_OUT_NUM, &io, sizeof(io));
	size_t isz = 640 * 640 * 3; unsigned char *img = malloc(isz);
	for (size_t i = 0; i < isz; i++) img[i] = (unsigned char)(i * 7);
	rknn_input in = { .index = 0, .type = RKNN_TENSOR_UINT8, .size = isz, .fmt = RKNN_TENSOR_NHWC, .pass_through = 0, .buf = img };
	double t_set = 0, t_run = 0, t_get = 0;
	for (int l = 0; l < loops + 3; l++) {
		rknn_output out[3]; memset(out, 0, sizeof(out));
		for (int i = 0; i < 3; i++) out[i].want_float = want_float;
		double a = now_ms(); rknn_inputs_set(ctx, 1, &in);
		double b = now_ms(); rknn_run(ctx, NULL);
		double c = now_ms(); rknn_outputs_get(ctx, io.n_output, out, NULL);
		double d = now_ms(); rknn_outputs_release(ctx, io.n_output, out);
		if (l >= 3) { t_set += b - a; t_run += c - b; t_get += d - c; }
	}
	printf("inputs_set %.2f ms  run %.2f ms  outputs_get(want_float=%d) %.2f ms  total %.2f ms\n",
	       t_set / loops, t_run / loops, want_float, t_get / loops, (t_set + t_run + t_get) / loops);
	rknn_destroy(ctx);
	return 0;
}
