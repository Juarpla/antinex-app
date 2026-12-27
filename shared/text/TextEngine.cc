#include "TextEngine.h"
#include "../../third_party/fasttext/src/fasttext.h"
#include <algorithm>
#include <cmath>
#include <sstream>

namespace {
class Model final : public fasttext::FastText {
 public:
  bool read(std::istream& bytes) {
    if (!checkModel(bytes)) return false;
    loadModel(bytes);
    return bytes.good() && getArgs().model == fasttext::model_name::sup;
  }
};
}

// Same byte-level preprocessing during training, evaluation and mobile inference.
// Reduce Spanish accented vowels, ignore combining marks and delimit other scripts.
std::string normalizeText(const std::string& input) {
  std::string lower, out;
  for (size_t i = 0; i < input.size(); ++i) {
    unsigned char c = input[i];
    if (c == 0xc3 && i + 1 < input.size()) {
      switch (static_cast<unsigned char>(input[++i]) | 32) {
        case 0xa1: c = 'a'; break;
        case 0xa9: c = 'e'; break;
        case 0xad: c = 'i'; break;
        case 0xb3: c = 'o'; break;
        case 0xba: case 0xbc: c = 'u'; break;
        case 0xb1: c = 'n'; break;
        default: c = ' ';
      }
    } else if (c == 0xcc && i + 1 < input.size()) {
      ++i;
      continue;
    }
    lower += c >= 'A' && c <= 'Z' ? c + 32 : c;
  }
  bool space = false;
  for (size_t i = 0; i < lower.size();) {
    auto c = lower[i];
    if (lower.compare(i, 7, "http://") == 0 || lower.compare(i, 8, "https://") == 0) {
      while (i < lower.size() && static_cast<unsigned char>(lower[i]) > 32) ++i;
      space = true;
    } else if (c >= 'a' && c <= 'z') {
      if (space && !out.empty()) out += ' ';
      space = false;
      out += c;
      ++i;
    } else {
      space = true;
      ++i;
    }
  }
  return out;
}

const char* evaluateText(const std::string& input, const std::string& model,
                         bool quantized, float& score) {
  score = -1;
  if (input.size() > 8192) return "textLimited";
  const auto text = normalizeText(input);
  if (std::count(text.begin(), text.end(), ' ') < 2) return "textLimited";
  std::istringstream bytes(model, std::ios::binary);
  Model ft;
  if (!ft.read(bytes) || ft.isQuant() != quantized) return "textUnavailable";
  std::istringstream words(text);
  std::string word;
  int seen = 0, total = 0;
  while (words >> word) {
    ++total;
    if (ft.getWordId(word) >= 0) ++seen;
  }
  if (seen < 3 || seen * 2 < total) return "textLimited";
  std::istringstream line(text + "\n");
  std::vector<std::pair<fasttext::real, std::string>> predictions;
  ft.predictLine(line, predictions, 2, 0);
  for (const auto& result : predictions) {
    if (result.second != "__label__risk" || !std::isfinite(result.first)) continue;
    score = std::min(1.f, result.first);
    if (score >= 0.85f) return "textHigh";
    if (score <= 0.15f) return "textLow";
    return "textUnsure";
  }
  return "textUnavailable";
}

extern "C" const char* antinex_text(const void* text, size_t length, const void* model, size_t size) {
  if (!text || length == 0 || length > 8192) return "textLimited";
  if (!model || size < 128 || size > 2 * 1024 * 1024) return "textUnavailable";
  try {
    float score;
    return evaluateText(std::string(static_cast<const char*>(text), length),
                        std::string(static_cast<const char*>(model), size), true, score);
  } catch (...) {
    return "textUnavailable";
  }
}
