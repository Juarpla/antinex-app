# Asistencia local · H6

Antinex usa [LiquidAI LFM2.5-350M QAD Q4_0](https://huggingface.co/LiquidAI/LFM2.5-350M-GGUF/blob/657e078c94084481950a2d555a941481f715536b/LFM2.5-350M-QAD-Q4_0.gguf) con [llama.cpp b8980](https://github.com/ggml-org/llama.cpp/tree/b8980). El [manifiesto](../../shared/models/assistant.json) fija la revisión, la URL HTTPS, los 219 312 832 bytes y SHA-256. Los pesos son opcionales y quedan fuera del APK y la app iOS. Incluimos las licencias de [llama.cpp](../../shared/models/llama-LICENSE.txt) y [Liquid](../../shared/models/LFM-LICENSE.txt). Antes del lanzamiento comercial, revisar la [sección 5 de la licencia de Liquid](https://huggingface.co/LiquidAI/LFM2.5-350M-GGUF/blob/657e078c94084481950a2d555a941481f715536b/LICENSE), que establece condiciones según los ingresos anuales de la entidad y define un umbral de 10 millones de USD.

## Qué hace la asistencia

- El [panel bilingüe](../../mobile/src/features/assistant/Assistance.tsx) solicita el modelo solo al pulsar el botón de explicación o la pregunta de preparación en Ajustes. El panel de inicio consulta el estado del archivo. El listener y la extensión de compartir no inician sesiones.
- [Kotlin](../../mobile/android/app/src/main/java/com/antinex/inference/Assistant.kt) y [Swift](../../mobile/ios/Antinex/Engine/LocalAssistant.swift) descargan el archivo solo por solicitud expresa. Se verifica la copia temporal antes de activarla en almacenamiento privado excluido de respaldos. Una interrupción permite reintentar desde el inicio. Se comprueban tamaño y SHA-256 antes de cada inferencia, incluso si el archivo parecía válido por su tamaño. La descarga usa solo la URL fija, sin adjuntar el caso. Eliminar el paquete mantiene el historial.
- El [motor](../../shared/assistant/Assistant.cc) recibe un código de hallazgo y el idioma. Solo 23 códigos y la consulta de preparación para cortes tienen una [descripción interna](../../shared/assistant/Guidance.h). Nunca se insertan textos originales, audios, enlaces, identificadores ni contenido de la bóveda en el prompt. Las respuestas se mantienen en la vista y se descartan al cerrarla.
- El modelo genera una explicación y una acción mediante una gramática limitada a frases revisadas para cada familia de señales. Se comprueba la combinación completa antes de mostrarla. El alcance es orientación guiada para casos y cortes de internet. No hay chat libre, reclasificación ni creación de alertas. El resultado de voz H5 sigue siendo experimental.
- CPU, dos hilos, una sesión simultánea, 512 tokens de contexto, máximo 256 de entrada y 96 de salida. La cancelación invalida la solicitud antes de que llegue a la cola, durante la carga y durante la decodificación. Los objetos de inferencia se destruyen antes de entregar la respuesta. Se vuelve a cargar el modelo en cada petición.

## Evaluación

El [registro de 48 pruebas](../evaluation/assistant.json) incluye los 24 motivos en inglés y español. Se ejecutó el mismo núcleo C++ bajo macOS ARM64 con red denegada. Todas las respuestas pertenecieron al conjunto permitido en el idioma solicitado. También se rechazaron una entrada desconocida, una solicitud cancelada antes de empezar y una interrumpida durante la ejecución. Esta prueba evalúa el contrato de generación, no la precisión de detección de estafas.

| Medida | Resultado |
| --- | --- |
| Primer token p95 | 371 ms |
| Tiempo total p95 | 909 ms |
| Máximo de tokens generados | 93 |
| Aumento máximo de RSS del banco C++ | 499,5 MB |
| Aumento de RSS observado en Android emulado | 278,8 MB |

El tiempo del motor incluye carga y liberación. Excluye el hash del paquete, el puente y la interfaz. No se muestra texto hasta validarlo completo. El pico del banco es el máximo de RSS desde el arranque menos la línea base inicial. En Android ARM64 API 36, Release, se muestreó el RSS con dumpsys meminfo 64 veces en 7 segundos para una solicitud en español. Pasó de 170 524 a 442 752 KiB y terminó en 198 972 KiB. Las dos mediciones cumplen el presupuesto inicial de 650 MB en los entornos ensayados. Falta confirmar picos, latencia y batería en teléfonos físicos.

## Construcción reproducible

Desde la raíz, con CMake, C++17 y las herramientas del proyecto. La primera preparación obtiene el código fuente verificado del runtime. Se puede colocar llama.tar.gz previamente en third_party/assistant. Los binarios generados en ese directorio se reutilizan sin red. Después de cambiar el motor hay que recompilar las bibliotecas nativas correspondientes antes de Gradle y Xcode.

```bash
ml/assistant/build.sh android
ml/assistant/build.sh apple
ml/assistant/build.sh host
```

Android usa el NDK 28.2.13676358 desde ANDROID_HOME. Se generan arm64-v8a y x86_64. En procesos de 32 bits se informa que el asistente no está disponible. Apple genera un XCFramework para dispositivo ARM64 y simulador ARM64 y x86_64. El banco usa macOS, Python 3.11 o posterior y sandbox-exec.

Para repetir la verificación con una copia local del paquete, desde la raíz del proyecto, usa la ruta absoluta del GGUF como primer argumento. El segundo comando resume la ejecución sin modificar los resultados publicados.

```bash
work="$(mktemp -d)"
ml/assistant/verify.sh "$GGUF" > "$work/results.log"
python3 ml/assistant/report.py "$work/results.log" > "$work/summary.json"
```

La [guía de la aplicación](../../mobile/README.md) cubre instalación, capturas y pruebas de interfaz.
