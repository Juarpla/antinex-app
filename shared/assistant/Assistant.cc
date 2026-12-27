#include "Assistant.h"
#include "Guidance.h"
#include <llama.h>
#include <atomic>
#include <chrono>
#include <memory>
#include <mutex>
#include <cstring>

namespace {
using namespace std;
using Clock = chrono::steady_clock;
atomic<uint64_t> epoch{1};
mutex exclusive;
thread_local string answer;
bool stopped(void* request) { return epoch.load() != *static_cast<uint64_t*>(request); }
bool progress(float, void* request) { return !stopped(request); }
void quiet(ggml_log_level, const char*, void*) {}
double elapsed(Clock::time_point start) {
  return chrono::duration<double, milli>(Clock::now() - start).count();
}
constexpr int context = 512, maxInput = 256, maxOutput = 96;
const char* run(const char* path, const guidance::Plan& p, bool es, uint64_t ticket,
                AssistantStats* stats) {
  auto start = Clock::now();
  static once_flag init;
  call_once(init, [] {
    llama_log_set(quiet, nullptr);
    llama_backend_init();
  });
  auto mp = llama_model_default_params();
  mp.n_gpu_layers = 0;
  mp.use_mmap = true;
  mp.progress_callback = progress;
  mp.progress_callback_user_data = &ticket;
  unique_ptr<llama_model, decltype(&llama_model_free)> model(llama_model_load_from_file(path, mp),
                                                             llama_model_free);
  if (!model || stopped(&ticket)) return nullptr;
  auto cp = llama_context_default_params();
  cp.n_ctx = context;
  cp.n_batch = maxInput;
  cp.n_ubatch = maxInput;
  cp.n_threads = cp.n_threads_batch = 2;
  cp.abort_callback = stopped;
  cp.abort_callback_data = &ticket;
  unique_ptr<llama_context, decltype(&llama_free)> ctx(llama_init_from_model(model.get(), cp),
                                                       llama_free);
  if (!ctx || stopped(&ticket)) return nullptr;
  auto vocab = llama_model_get_vocab(model.get());
  string prompt =
      "<|im_start|>system\nYou are Antinex. Explain only the limitation of the supplied "
      "observation and one safe action. Never determine identity or issue a verdict. Answer in ";
  prompt += es ? "Latin American Spanish." : "US English.";
  prompt += "<|im_end|>\n<|im_start|>user\n" + p.observation +
            " What should I do?<|im_end|>\n<|im_start|>assistant\n";
  llama_token tokens[maxInput];
  int n = llama_tokenize(vocab, prompt.data(), prompt.size(), tokens, maxInput, true, true);
  if (n <= 0 || n > maxInput || stopped(&ticket)) return nullptr;
  if (llama_decode(ctx.get(), llama_batch_get_one(tokens, n)) != 0) return nullptr;

  // Constrained sentence generation. Only approved clauses for this observation
  // can be combined. The sampler must reach an exact, complete response.
  auto chain = llama_sampler_chain_init(llama_sampler_chain_default_params());
  unique_ptr<llama_sampler, decltype(&llama_sampler_free)> sampler(chain, llama_sampler_free);
  string grammar = "root ::= ";
  for (auto& a : p.limits)
    for (auto& b : p.steps) {
      if (grammar.back() == '"') grammar += " | ";
      grammar += '"' + a + " " + b + '"';
    }
  auto rules = llama_sampler_init_grammar(vocab, grammar.c_str(), "root");
  if (!rules) return nullptr;
  llama_sampler_chain_add(chain, rules);
  llama_sampler_chain_add(chain, llama_sampler_init_greedy());
  string text;
  for (int i = 0; i < maxOutput; i++) {
    if (stopped(&ticket)) return nullptr;
    auto token = llama_sampler_sample(chain, ctx.get(), -1);
    if (i == 0 && stats) stats->first_ms = elapsed(start);
    if (llama_vocab_is_eog(vocab, token)) break;
    char piece[256];
    int count = llama_token_to_piece(vocab, token, piece, sizeof(piece), 0, false);
    if (count <= 0 || count > int(sizeof(piece))) return nullptr;
    text.append(piece, count);
    if (stats) stats->tokens = i + 1;
    for (auto& a : p.limits)
      for (auto& b : p.steps)
        if (text == a + " " + b) {
          if (stopped(&ticket)) return nullptr;
          answer = text;
          return answer.c_str();
        }
    if (llama_decode(ctx.get(), llama_batch_get_one(&token, 1)) != 0) return nullptr;
  }
  return nullptr;
}
}  // namespace
extern "C" uint64_t antinex_ticket() { return epoch.load(); }
extern "C" void antinex_stop() { ++epoch; }
extern "C" const char* antinex_explain(const char* path, const char* reason, int es,
                                       uint64_t ticket, AssistantStats* stats) {
  try {
    auto start = Clock::now();
    lock_guard<mutex> lock(exclusive);
    answer.clear();
    if (!path || !reason || stopped(&ticket)) return nullptr;
    auto plan = guidance::plan(reason, es);
    if (plan.observation.empty()) return nullptr;
    auto result = run(path, plan, es, ticket, stats);
    if (stats) stats->total_ms = elapsed(start);
    return stopped(&ticket) ? nullptr : result;
  } catch (...) {
    return nullptr;
  }
}
