#include <jni.h>
#ifdef ANTINEX_AUDIO_TIMING
#include <android/log.h>
#endif
#include "AudioEngine.h"

extern "C" JNIEXPORT jstring JNICALL Java_com_antinex_inference_AudioClassifier_runModel(
    JNIEnv* env, jobject, jbyteArray input, jbyteArray model) {
  auto samples = env->GetByteArrayElements(input, nullptr);
  if (!samples) return nullptr;
  auto data = env->GetByteArrayElements(model, nullptr);
  if (!data) {
    env->ReleaseByteArrayElements(input, samples, JNI_ABORT);
    return nullptr;
  }
  AudioMetrics stats{};
  auto result =
      antinex_audio(samples, env->GetArrayLength(input), data, env->GetArrayLength(model), &stats);
#ifdef ANTINEX_AUDIO_TIMING
  __android_log_print(ANDROID_LOG_INFO, "AntinexH5", "decode_ms=%.2f inference_ms=%.2f",
                      stats.decode_ms, stats.inference_ms);
#endif
  env->ReleaseByteArrayElements(input, samples, JNI_ABORT);
  env->ReleaseByteArrayElements(model, data, JNI_ABORT);
  return env->NewStringUTF(result);
}
