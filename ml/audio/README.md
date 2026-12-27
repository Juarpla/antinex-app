# AASIST-L en Antinex · H5

**Experimental en ambos idiomas.** El detector busca patrones de síntesis de voz. No autentica al hablante, no compara identidades y no permite saber si alguien fue suplantado. La app conserva el veredicto **No concluyente** incluso cuando el modelo da una señal alta o baja. Indica el motivo, recomienda confirmar la identidad por otro canal y nunca genera alertas de voz.

## Qué se probó

El [informe de evaluación](../evaluation/audio.json) identifica el modelo, las grabaciones y los resultados. Se usaron 10 grabaciones por idioma del conjunto de desarrollo [FLEURS de Google](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd) bajo [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), y 4 frases distintas por idioma sintetizadas localmente con las voces Samantha y Paulina de macOS. Se procesó cada WAV original y una copia mono Opus a 24 kbit/s en Ogg. Son 28 grabaciones y 56 entradas emparejadas. No se incluyen grabaciones en la aplicación.

| Idioma y formato | Señales altas en voces humanas | Señales altas en síntesis | Abstención interna |
| --- | --- | --- | --- |
| Inglés, WAV | 1/10 · 10 % [1,8–40,4] | 4/4 · 100 % [51–100] | 9/14 · 64,3 % [38,8–83,7] |
| Inglés, Opus | 1/10 · 10 % [1,8–40,4] | 4/4 · 100 % [51–100] | 9/14 · 64,3 % [38,8–83,7] |
| Español, WAV | 4/10 · 40 % [16,8–68,7] | 4/4 · 100 % [51–100] | 4/14 · 28,6 % [11,7–54,6] |
| Español, Opus | 6/10 · 60 % [31,3–83,2] | 4/4 · 100 % [51–100] | 2/14 · 14,3 % [4,0–39,9] |

Los corchetes indican intervalos de Wilson al 95 % en puntos porcentuales. El denominador incluye las abstenciones. Se cuenta como abstención interna una señal intermedia o una entrada descartada por calidad. El filtro de voz descartó 7 grabaciones humanas en inglés y una en español en cada formato. De cara al usuario el 100 % de los casos queda sin confirmación.

Se ensayó una sola voz sintética por idioma y ninguna clonación dirigida a una persona. Las tasas son descriptivas. La recompresión controlada no reproduce el canal de WhatsApp. El [roadmap](../../docs/plan-mvp.md) requiere como mínimo un 70 % de detección observada y como máximo un 2 % de falsas alertas en el canal objetivo. Las señales altas sobre voz humana ya exceden ese límite en los cuatro grupos de prueba. Antes de habilitar veredictos hacen falta muestras autorizadas de personas y sistemas de síntesis diversos, con clonaciones, originales y copias compartidas por WhatsApp en teléfonos físicos. Hay que separar hablantes y generadores entre calibración y evaluación, y volver a medir por idioma y canal, incluida la abstención.

## Contrato y paridad

- El [checkpoint oficial](https://github.com/clovaai/aasist/tree/a04c9863f63d44471dde8a6abcb3b082b07cd1d1) es AASIST-L para ASVspoof 2019 LA. Se fijan hashes de pesos, configuración y código en [export.py](export.py). Exportación FP32, opset 17, 638 387 bytes. La [licencia MIT](../../shared/models/AASIST-L-LICENSE.txt), los [avisos](../../shared/models/AASIST-L-NOTICE.txt) y las [licencias de dependencias](../../shared/models/AudioDependencies.txt) se empaquetan en ambas plataformas.
- El [motor común](../../shared/audio/AudioEngine.cc) recibe hasta 8 MiB, de 4 a 30 segundos. Admite Opus en un único flujo Ogg y WAV RIFF PCM16 o float32 a 16 o 48 kHz. Uno o dos canales. Promedia canales y usa un filtro FIR antes de reducir 48 a 16 kHz. En WAV se comprueban estructura y longitud, en Ogg se decodifica hasta el final. Se evalúa solo la primera ventana mono de 64 600 muestras (4,0375 s). Entre 4 y 4,0375 s se repite el principio como en la referencia.
- Se requieren al menos 75 tramas de voz de 20 ms con WebRTC VAD en modo 2 y potencia superior a 0,00001. Se rechazan más de 3200 muestras saturadas. Son límites iniciales de calidad. Los archivos dañados, no compatibles, silenciosos o fuera de los límites reciben instrucciones de recuperación.
- Se comprueba tamaño y SHA-256 del modelo incluido. [ONNX Runtime 1.23.2](https://onnxruntime.ai/docs/tutorials/mobile/) usa CPU, un hilo por grupo y sesiones serializadas de vida corta. La entrada es waveform y la salida logits, con síntesis en el índice 0 y voz humana en el 1. Se toma la diferencia entre ambos. Al menos 3 produce una señal alta, hasta −3 una señal baja y el intervalo abierto una señal ambigua. Estos límites provisionales no representan probabilidades calibradas.
- Coincidieron la clase ganadora y las tres bandas del motor C++ y PyTorch en **40 de 40** ventanas aceptadas. Error absoluto máximo de logits de 0,00000477. La comparación usa la misma ventana PCM en ambos motores. Se verificaron además 13 casos de bordes, incluidas ambas duraciones límite, estéreo a 48 kHz, modelo dañado, archivos truncados y silencio.

## Rendimiento observado

| Ejecución | p95 decodificación y filtro | p95 sesión e inferencia | p95 total | Pico RSS del proceso |
| --- | --- | --- | --- | --- |
| macOS ARM64, banco C++ Release sin red, 40 ventanas | 13,51 ms | 248,27 ms | 261,66 ms | 269,6 MiB |
| Android API 36 ARM64, emulador en modo avión, Debug, 16 archivos | 163,55 ms | 774,93 ms | 845 ms | 436,4 MiB |

En macOS el total abarca el motor en memoria. En Android comprende desde la lectura de la URI hasta el guardado del resultado. Los percentiles se calculan por separado. El pico corresponde al proceso completo. Falta medir RAM incremental, consumo energético, p95 y compatibilidad con proveedores de archivos en hardware real.

## Reproducir en macOS ARM64

Desde la raíz, con Python 3.13, CMake, Xcode, FFmpeg con libopus y las dos voces locales. Solo la preparación de dependencias, el checkout de referencia y la obtención del corpus requieren internet. La aplicación no ejecuta estos scripts. El directorio de trabajo es temporal y contiene los audios de prueba y las ventanas de paridad.

```bash
work="$(mktemp -d)"
python3.13 -m venv "$work/env"
source "$work/env/bin/activate"
python -m pip install -r ml/audio/requirements.txt
python ml/audio/prepare.py
ml/audio/apple.sh
git clone https://github.com/clovaai/aasist "$work/aasist"
git -C "$work/aasist" checkout a04c9863f63d44471dde8a6abcb3b082b07cd1d1
python ml/audio/export.py "$work/aasist" "$work/onnx"
cmp "$work/onnx/aasist-l.onnx" shared/models/aasist-l.onnx
python ml/audio/samples.py "$work/corpus"
cmake -S shared/audio -B "$work/build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5
cmake --build "$work/build" -j 5
sandbox-exec -p '(version 1) (allow default) (deny network*)' "$work/env/bin/python" ml/audio/evaluate.py "$work/aasist" "$work"
cat "$work/report.json"
```

[prepare.py](prepare.py) verifica cada archivo descargado y prepara ONNX Runtime, Opus, libogg, opusfile y WebRTC VAD en third_party/audio. Se puede indicar como primer argumento un directorio de caché ya poblado. Android compila el motor con CMake. Para iOS vuelve a ejecutar [apple.sh](apple.sh) tras modificar el motor. La biblioteca estática se vincula solo a la app principal.
