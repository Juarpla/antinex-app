#ifndef ANTINEX_TEXT_ENGINE_H
#define ANTINEX_TEXT_ENGINE_H
#include <stddef.h>

#ifdef __cplusplus
#include <string>
std::string normalizeText(const std::string& input);
// Float models are allowed only in the evaluation tool.
const char* evaluateText(const std::string& input, const std::string& model,
                         bool quantized, float& score);
extern "C" {
#endif

// model must be the verified, packaged artifact. Neither buffer is retained.
const char* antinex_text(const void* text, size_t length, const void* model, size_t size);

#ifdef __cplusplus
}
#endif
#endif
