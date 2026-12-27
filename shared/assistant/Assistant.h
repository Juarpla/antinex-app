#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
// Capture a ticket BEFORE dispatching work. A cancelled ticket stays invalid even
// when a subsequent request begins. The result is owned by the calling thread.
uint64_t antinex_ticket(void);
void antinex_stop(void);
typedef struct {
  double first_ms, total_ms;
  int tokens;
} AssistantStats;
const char* antinex_explain(const char* path, const char* reason, int spanish, uint64_t ticket,
                            AssistantStats* stats);
#ifdef __cplusplus
}
#endif
