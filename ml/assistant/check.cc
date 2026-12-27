#include "Assistant.h"
#include "Guidance.h"
#include <iostream>
#include <thread>
#include <chrono>
#include <sys/resource.h>

long rss() {
  rusage u{};
  getrusage(RUSAGE_SELF, &u);
  return u.ru_maxrss;
}
int main(int argc, char** argv) {
  if (argc != 2) return 2;
  auto baseline = rss();
  auto ticket = antinex_ticket();
  antinex_stop();
  if (antinex_explain(argv[1], "textLow", 0, ticket, nullptr) ||
      antinex_explain(argv[1], "private contents", 0, antinex_ticket(), nullptr))
    return 3;
  for (int es : {0, 1})
    for (auto reason : {"ip","http","userinfo","encoded","short","partial","none","unreadable",
        "textHigh","textLow","textUnsure","textLimited","textUnavailable","audioHigh",
        "audioLow","audioUnsure","audio","audioShort","audioLong","audioQuiet",
        "audioUnsupported","audioCorrupt","audioUnavailable","outage"}) {
      AssistantStats stats{};
      auto result = antinex_explain(argv[1], reason, es, antinex_ticket(), &stats);
      auto plan = guidance::plan(reason, es);
      bool valid = false;
      for (auto& a : plan.limits)
        for (auto& b : plan.steps)
          if (result && a + " " + b == result) valid = true;
      if (!valid || stats.tokens < 1 || stats.tokens > 96) {
        std::cerr << "FAIL " << reason << std::endl;
        return 1;
      }
      std::cout << es << " " << reason << " " << stats.first_ms << " " << stats.total_ms << " "
                << stats.tokens << " " << rss() - baseline << " " << result << std::endl;
    }
  auto current = antinex_ticket();
  std::thread interrupt([] {
    std::this_thread::sleep_for(std::chrono::milliseconds(120));
    antinex_stop();
  });
  auto result = antinex_explain(argv[1], "outage", 0, current, nullptr);
  interrupt.join();
  if (result) return 4;
  std::cout << "PASS cancellation, input limits, bilingual guidance" << std::endl;
}
