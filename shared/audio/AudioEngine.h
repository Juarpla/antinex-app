#pragma once
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
// Optional host benchmark output. No audio or logits cross the app bridge.
typedef struct {
  double decode_ms, inference_ms;
  float logits[2];
  float* window;  // optional caller-provided 64,600-float parity buffer
} AudioMetrics;
const char* antinex_audio(const void* input, size_t bytes, const void* model, size_t size,
                          AudioMetrics* metrics);
#ifdef __cplusplus
}
#endif
