#include <jni.h>
#include "Assistant.h"
extern "C" JNIEXPORT jlong JNICALL Java_com_antinex_inference_Assistant_ticket(JNIEnv*, jobject) {
  return antinex_ticket();
}
extern "C" JNIEXPORT void JNICALL Java_com_antinex_inference_Assistant_stop(JNIEnv*, jobject) {
  antinex_stop();
}
extern "C" JNIEXPORT jstring JNICALL Java_com_antinex_inference_Assistant_explain(
    JNIEnv* env, jobject, jstring path, jstring reason, jboolean es, jlong ticket) {
  auto file = env->GetStringUTFChars(path, nullptr);
  if (!file) return nullptr;
  auto code = env->GetStringUTFChars(reason, nullptr);
  auto msg = code ? antinex_explain(file, code, es, ticket, nullptr) : nullptr;
  if (code) env->ReleaseStringUTFChars(reason, code);
  env->ReleaseStringUTFChars(path, file);
  return msg ? env->NewStringUTF(msg) : nullptr;
}
