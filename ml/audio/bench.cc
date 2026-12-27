#include "AudioEngine.h"
#include <fstream>
#include <iostream>
#include <iomanip>
#include <sys/resource.h>
#include <vector>
std::vector<char> readFile(const char* file) {
  std::ifstream stream(file, std::ios::binary);
  if (!stream) throw std::runtime_error(file);
  return {std::istreambuf_iterator<char>(stream), {}};
}
int main(int argc, char** argv) {
  if (argc < 3) return 2;
  auto model = readFile(argv[1]);
  for (int i = 2; i < argc; ++i) {
    auto input = readFile(argv[i]);
    AudioMetrics m{};
    std::vector<float> window(64600);
    m.window = window.data();
    auto reason = antinex_audio(input.data(), input.size(), model.data(), model.size(), &m);
    if (m.inference_ms && getenv("ANTINEX_PARITY"))
      std::ofstream(std::string(argv[i]) + ".f32", std::ios::binary)
          .write(reinterpret_cast<char*>(window.data()), window.size() * sizeof(float));
    rusage usage{};
    getrusage(RUSAGE_SELF, &usage);
    std::cout << argv[i] << " " << reason << " " << std::setprecision(9) << m.logits[0] << " "
              << m.logits[1] << " " << m.decode_ms << " " << m.inference_ms << " "
              << usage.ru_maxrss << "\n";
  }
}
