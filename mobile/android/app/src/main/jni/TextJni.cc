#include <jni.h>
#include "TextEngine.h"

extern "C" JNIEXPORT jstring JNICALL
Java_com_antinex_inference_TextClassifier_runModel(JNIEnv* env, jobject, jbyteArray input, jbyteArray model) {
  auto text = env->GetByteArrayElements(input, nullptr);
  if (!text) return nullptr;
  auto data = env->GetByteArrayElements(model, nullptr);
  if (!data) {
    env->ReleaseByteArrayElements(input, text, JNI_ABORT);
    return nullptr;
  }
  auto result = antinex_text(text, env->GetArrayLength(input), data, env->GetArrayLength(model));
  env->ReleaseByteArrayElements(input, text, JNI_ABORT);
  env->ReleaseByteArrayElements(model, data, JNI_ABORT);
  return env->NewStringUTF(result);
}
