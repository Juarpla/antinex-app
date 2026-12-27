#include "../../shared/text/TextEngine.h"
#include <fstream>
#include <iostream>
#include <iterator>

int main(int argc, char** argv) {
  std::string text, data;
  if (argc == 2) {
    std::ifstream in(argv[1], std::ios::binary);
    if (!in) return 2;
    data.assign(std::istreambuf_iterator<char>(in), {});
  }
  while (std::getline(std::cin, text)) {
    if (argc == 1) {
      std::cout << normalizeText(text) << '\n';
    } else {
      float score;
      auto result = evaluateText(text, data, std::string(argv[1]).find(".ftz") != std::string::npos, score);
      std::cout << result << ' ' << score << '\n';
    }
  }
}
