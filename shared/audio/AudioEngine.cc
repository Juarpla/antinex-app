#include "AudioEngine.h"
#include <onnxruntime_cxx_api.h>
#include <opusfile.h>
#include <webrtc/common_audio/vad/include/webrtc_vad.h>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstring>
#include <memory>
#include <mutex>
#include <vector>

namespace {
using Byte = unsigned char;
using Clock = std::chrono::steady_clock;
using Samples = std::vector<float>;
constexpr int window = 64600;
constexpr size_t limit = 8 * 1024 * 1024;

double elapsed(Clock::time_point t) {
  return std::chrono::duration<double, std::milli>(Clock::now() - t).count();
}

uint32_t u16(const Byte* p) { return p[0] | (p[1] << 8); }
uint32_t u32(const Byte* p) { return u16(p) | (u16(p + 2) << 16); }

const char* duration(int64_t n, int rate) {
  if (n <= 0) return "audioCorrupt";
  if (n < 4 * rate) return "audioShort";
  if (n > 30 * rate) return "audioLong";
  return nullptr;
}

const char* wave(const Byte* p, size_t n, Samples& mono, int& rate) {
  if (n < 12 || memcmp(p + 8, "WAVE", 4) || u32(p + 4) != n - 8) return "audioCorrupt";
  const Byte *fmt = nullptr, *data = nullptr;
  size_t length = 0;
  for (size_t i = 12; i < n;) {
    if (n - i < 8) return "audioCorrupt";
    size_t count = u32(p + i + 4);
    if (count + (count & 1) > n - i - 8 || count > limit) return "audioCorrupt";
    if (!memcmp(p + i, "fmt ", 4)) {
      if (fmt || count < 16) return "audioCorrupt";
      fmt = p + i + 8;
    } else if (!memcmp(p + i, "data", 4)) {
      if (data) return "audioCorrupt";
      data = p + i + 8;
      length = count;
    }
    i += 8 + count + (count & 1);
  }
  if (!fmt || !data) return "audioCorrupt";
  const auto channels = u16(fmt + 2);
  rate = u32(fmt + 4);
  const bool pcm = u16(fmt) == 1 && u16(fmt + 14) == 16;
  const bool fp = u16(fmt) == 3 && u16(fmt + 14) == 32;
  if ((!pcm && !fp) || channels < 1 || channels > 2 ||
      (rate != 8000 && rate != 16000 && rate != 48000))
    return "audioUnsupported";
  size_t stride = channels * (pcm ? 2 : 4);
  if (u16(fmt + 12) != stride || length % stride) return "audioCorrupt";
  if (auto error = duration(length / stride, rate)) return error;
  if (rate == 8000) return "audioUnsupported";
  mono.resize(std::min(length / stride, size_t(window * (rate / 16000))));
  for (float& s : mono) {
    for (unsigned c = 0; c < channels; ++c) {
      float x;
      if (pcm)
        x = int16_t(u16(data)) / 32768.f;
      else
        std::memcpy(&x, data, 4);
      if (!std::isfinite(x) || std::abs(x) > 1.01f) return "audioCorrupt";
      s += x / channels;
      data += pcm ? 2 : 4;
    }
  }
  return nullptr;
}

// Only a single complete Ogg Opus stream. Validate pages, CRCs and packet
// decoding through EOF, but retain just the first analysis window.
const char* opusAudio(const Byte* p, size_t n, Samples& mono, int& rate) {
  rate = 48000;
  bool eos = false;
  for (size_t i = 0; i < n;) {
    if (eos || n - i < 27 || memcmp(p + i, "OggS", 4)) return "audioCorrupt";
    eos = p[i + 5] & 4;
    size_t page = 27 + p[i + 26];
    if (page > n - i) return "audioCorrupt";
    for (int j = 0; j < p[i + 26]; j++) page += p[i + 27 + j];
    if (page > n - i) return "audioCorrupt";
    i += page;
  }
  if (!eos) return "audioCorrupt";
  int err = 0;
  std::unique_ptr<OggOpusFile, decltype(&op_free)> file(op_open_memory(p, n, &err), op_free);
  if (!file) return err == OP_ENOTFORMAT ? "audioUnsupported" : "audioCorrupt";
  if (op_link_count(file.get()) != 1 || op_channel_count(file.get(), 0) > 2)
    return "audioUnsupported";
  auto total = op_pcm_total(file.get(), -1);
  if (auto error = duration(total, rate)) return error;
  mono.reserve(window * 3);
  float frames[1920];
  int read = 0;
  while (int count = op_read_float_stereo(file.get(), frames, 1920)) {
    if (count < 0 || (read += count) > total) return "audioCorrupt";
    for (int i = 0; i < count && mono.size() < window * 3; ++i)
      mono.push_back((frames[2 * i] + frames[2 * i + 1]) * .5f);
  }
  return read == total ? nullptr : "audioCorrupt";
}

Samples downsample(const Samples& in) {
  // Hann-windowed sinc low-pass before 3:1 decimation.
  float fir[63], sum = 0;
  constexpr double pi = 3.141592653589793, cutoff = 7300. / 48000;
  for (int i = -31; i <= 31; ++i) {
    double sinc = i ? std::sin(2 * pi * cutoff * i) / (pi * i) : 2 * cutoff;
    sum += fir[i + 31] = sinc * .5 * (1 + std::cos(pi * i / 31));
  }
  Samples out(in.size() / 3);
  for (int i = 0; i < int(out.size()); ++i) {
    for (int j = -31; j <= 31; ++j)
      out[i] += fir[j + 31] * in[std::clamp(3 * i + j, 0, int(in.size()) - 1)];
    out[i] /= sum;
  }
  return out;
}

const char* quality(const Samples& samples) {
  VadInst* raw = nullptr;
  if (WebRtcVad_Create(&raw)) return "audioUnavailable";
  std::unique_ptr<VadInst, decltype(&WebRtcVad_Free)> vad(raw, WebRtcVad_Free);
  if (WebRtcVad_Init(raw) || WebRtcVad_set_mode(raw, 2)) return "audioUnavailable";
  int voiced = 0, clipped = 0;
  int16_t pcm[320];
  for (size_t i = 0; i + 320 <= samples.size(); i += 320) {
    double energy = 0;
    for (int j = 0; j < 320; ++j) {
      float x = samples[i + j];
      if (!std::isfinite(x)) return "audioCorrupt";
      energy += x * x;
      clipped += std::abs(x) >= .999f;
      pcm[j] = std::clamp(x, -1.f, 1.f) * 32767;
    }
    int speech = WebRtcVad_Process(raw, 16000, pcm, 320);
    if (speech < 0) return "audioUnavailable";
    voiced += speech && energy / 320 > 0.00001;
  }
  return voiced < 75 || clipped > 3200 ? "audioQuiet" : nullptr;
}

const char* infer(Samples& x, const void* model, size_t size, AudioMetrics* stats) {
  if (!model || !size) return "audioUnavailable";
  Ort::Env env(ORT_LOGGING_LEVEL_FATAL, "Antinex");
  Ort::SessionOptions options;
  options.SetIntraOpNumThreads(1).SetInterOpNumThreads(1);
  Ort::Session session(env, model, size, options);
  auto mem = Ort::MemoryInfo::CreateCpu(OrtArenaAllocator, OrtMemTypeDefault);
  const int64_t shape[] = {1, window};
  auto input = Ort::Value::CreateTensor<float>(mem, x.data(), x.size(), shape, 2);
  const char *inputs[] = {"waveform"}, *outputs[] = {"logits"};
  auto y = session.Run(Ort::RunOptions{nullptr}, inputs, &input, 1, outputs, 1);
  if (y[0].GetTensorTypeAndShapeInfo().GetElementCount() != 2) return "audioUnavailable";
  const float* scores = y[0].GetTensorData<float>();
  if (stats) std::copy_n(scores, 2, stats->logits);
  const float delta = scores[0] - scores[1];  // upstream: spoof=0, bonafide=1
  if (!std::isfinite(delta)) return "audioUnavailable";
  return delta >= 3 ? "audioHigh" : delta <= -3 ? "audioLow" : "audioUnsure";
}
}  // namespace

extern "C" const char* antinex_audio(const void* input, size_t n, const void* model, size_t size,
                                     AudioMetrics* stats) {
  static std::mutex serial;
  try {
    std::lock_guard<std::mutex> lock(serial);
    if (n > limit) return "audioLong";
    if (!input || n < 12) return "audioCorrupt";
    auto start = Clock::now();
    auto p = static_cast<const Byte*>(input);
    Samples x;
    int rate = 0;
    const char* error = !memcmp(p, "RIFF", 4)   ? wave(p, n, x, rate)
                        : !memcmp(p, "OggS", 4) ? opusAudio(p, n, x, rate)
                                                : "audioUnsupported";
    if (error) return error;
    if (rate == 48000) x = downsample(x);
    if (auto reason = quality(x)) return reason;
    // Upstream repeat-padding for inputs between 4 and 4.0375 seconds.
    const size_t original = x.size();
    x.resize(window);
    for (size_t i = original; i < window; ++i) x[i] = x[i - original];
    if (stats) {
      stats->decode_ms = elapsed(start);
      if (stats->window) std::copy(x.begin(), x.end(), stats->window);
    }
    auto ready = Clock::now();
    auto reason = infer(x, model, size, stats);
    if (stats) stats->inference_ms = elapsed(ready);
    return reason;
  } catch (...) {
    return "audioUnavailable";
  }
}
