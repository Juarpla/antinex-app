# Antinex · Cuenta opcional

La app abre directamente en Inicio. No hay registro de invitado en el servidor. La interfaz consulta el estado local al abrir Ajustes y al volver a primer plano. La cuenta sirve para reconocer el perfil cuando se vuelve a iniciar sesión. Los análisis, la bóveda y el historial permanecen en el dispositivo. El plan gratuito y la cuota de Agnes por instalación se mantienen al cambiar de cuenta.

| Invitado | Proveedores | Sin conexión |
| --- | --- | --- |
| ![Ajustes en Android](../docs/accounts/guest-es-android.png) | ![Settings en iOS](../docs/accounts/providers-en-ios.png) | ![Modo avión](../docs/accounts/offline-es-android.png) |

## Probar la cuenta

1. En **Ajustes → Cuenta** o **Settings → Account**, abre las opciones y elige Apple o Google. El navegador del sistema solicita consentimiento. La primera autorización crea el perfil. Cancelar devuelve al usuario a la app.
2. Al volver, la app muestra el proveedor y el correo verificado si lo recibió. **Comprobar sesión** consulta el perfil actual. El estado visible sin conexión refleja la última sesión guardada en el teléfono.
3. Reinicia en modo avión. Comprueba que puedes abrir la bóveda con el desbloqueo del dispositivo, analizar un enlace y recuperar el resultado. **Cerrar sesión** elimina la sesión local incluso sin red. La revocación en el servidor se intenta si hay conexión. Una sesión sin revocar caduca a los 30 días de su emisión.
4. **Eliminar cuenta** requiere conexión, confirmación y una nueva autorización de la misma identidad. Elimina el perfil y sus sesiones. Conserva la bóveda y el historial locales. Las cuentas de Apple y Google se mantienen independientes aunque compartan correo.
5. Para probar la versión de tienda, repetir el flujo en dispositivos físicos con ambos proveedores, incluida la opción de Apple de ocultar el correo, la cancelación, la caducidad y la revocación. En Google, mientras el proyecto esté en pruebas, utilizar una cuenta de prueba autorizada. Antes de publicar, revisar la pantalla de consentimiento, la política de privacidad, las declaraciones de datos de las tiendas y la vía web de eliminación de cuenta.

La API de cuentas utiliza el dominio público del Worker. La autorización abre el navegador de Android o ASWebAuthenticationSession en iOS. El código de autorización se canjea en el Worker. La sesión de Antinex permanece en el llavero de iOS o cifrada mediante Android Keystore en un archivo excluido de las copias. Los secretos de los proveedores se configuran únicamente en la [API](https://github.com/Juarpla/antinex-api). La sesión de Antinex se transmite solo a las rutas de cuenta. La app no inscribe al usuario en campañas de correo.

Las pruebas automatizadas de perfiles usan identidades sintéticas. Las capturas muestran la app instalada en emulador Android y simulador iOS. La prueba de Android usa modo avión. El simulador de iOS comparte la conexión del Mac.

# Antinex · H7

La **segunda opinión de Agnes** es opcional y se pide desde un caso. El análisis local y el historial funcionan aunque falte la configuración del servidor, no haya internet o falle el proveedor. Se mantiene el escudo metálico, la navegación inferior y el contenido en inglés y español.

## Verificación por instalación

La app no pide cuenta, suscripción ni datos de pago. Solo al confirmar una consulta se solicitan un desafío de Antinex y una prueba de Google o Apple. La API comprueba la instalación antes de consultar a Agnes. Ni el inicio, ni el análisis local, ni la vista previa necesitan esa prueba. La falta de red, un fallo de autenticación o una cuota agotada no alteran la bóveda ni el resultado guardado.

La beta permite hasta **3 consultas al día** por instalación. La disponibilidad también depende del presupuesto de tokens y del límite global del servicio. Los contadores se renuevan a las 00:00 UTC. Instalar de nuevo puede crear otra identidad. Los límites protegen el consumo por instalación y no identifican a una persona.

### Configuración de una compilación de tienda

1. Configurar en la [API](https://github.com/Juarpla/antinex-api#verificación-móvil) únicamente las plataformas ya registradas. Las pruebas con proveedores simulados no acreditan una instalación real.
2. **Android**. Configurar en el entorno de Gradle `ANTINEX_REVIEW_HOST=antinex-api.juarpla.workers.dev` y `ANTINEX_PLAY_PROJECT_NUMBER` con el número público del proyecto vinculado. Se usa [Play Integrity Standard](https://developer.android.com/google/play/integrity/standard) bajo demanda y una semilla aleatoria en el almacenamiento privado excluido de copias. Probar con la firma de distribución y el canal interno de Play. El APK de desarrollo no sirve como prueba de tienda.
3. **iOS**. Activar [App Attest](https://developer.apple.com/documentation/devicecheck/preparing-to-use-the-app-attest-service) en el App ID de la app principal, actualizar su perfil de firma y definir `ANTINEX_REVIEW_HOST=antinex-api.juarpla.workers.dev` en Xcode. La extensión sigue usando exclusivamente su grupo de apps. Usar un iPhone compatible con atestación de producción. La clave privada la gestiona el sistema. El identificador local se excluye de copias.
4. Verificar que la primera consulta funciona sin registro, que otra consulta necesita un desafío nuevo, que la cuarta no consume tokens y que en modo avión se puede seguir verificando y reabrir el caso. Comprobar el reinicio de cuota con otro día UTC. Si falta la configuración de tienda se conserva el modo local.

[Ver estado de cuota agotada en Android](../docs/h7/daily-es-android.png). Esta captura utiliza un 429 controlado de prueba.

## Probar H7

1. Abre un caso de enlace, mensaje o audio. También puedes verificar `http://example.invalid/h7`. El hallazgo y la recomendación local aparecen primero.
2. Con el servicio configurado y conexión, pulsa **Ver resumen antes de enviar** o **Preview summary**. Revisa la categoría, la señal y la calidad. Cancelar, cerrar o abrir otro caso descarta la vista previa.
3. Pulsa **Enviar resumen a Agnes** o **Send summary to Agnes** para una sola consulta. Los únicos datos del caso que salen son tres etiquetas del [catálogo](../shared/contracts/review.json). La app no envía originales ni genera un resumen libre con el asistente. Antinex ve la IP y verifica un identificador seudónimo y una prueba de la app. Agnes no recibe esos datos de instalación. La respuesta orienta sobre el próximo paso y no puede confirmar fraude o identidad.
4. Cierra y vuelve al caso. Solo se conserva el resultado local. Repite sin conexión y vuelve a conectar el dispositivo. No queda ninguna solicitud en cola. El estado de red se consulta al abrir, al regresar a la app, al solicitar la vista previa y antes de enviar. Si la red cambia con la pantalla abierta, usa **Comprobar conexión** cuando esté disponible.
5. Sin dominio configurado verás **Sin configurar** o [**Not configured**](../docs/h7/disabled-ios.png). La app no intenta conectarse a Agnes. Consulta la [guía del servicio y las claves](https://github.com/Juarpla/antinex-api#readme) para preparar un entorno de prueba.

| Android · español | iOS · inglés | Resultado local y orientación | Sin red |
| --- | --- | --- | --- |
| ![Vista previa](../docs/h7/preview-es-android.png) | ![Preview](../docs/h7/preview-en-ios.png) | ![Resultado](../docs/h7/opinion-es-android.png) | ![Sin conexión](../docs/h7/offline-es-android.png) |

También se verificaron el [inicio](../docs/h7/home-es-android.png), la [respuesta en inglés](../docs/h7/opinion-en-ios.png) y el [fallo de la consulta](../docs/h7/timeout-es-android.png). Las capturas usan datos sintéticos y el proveedor simulado.

## Pruebas reproducibles

Desde la raíz, con el [repositorio de la API](https://github.com/Juarpla/antinex-api) clonado en `backend/` y las dependencias de cada proyecto instaladas, ejecuta las pruebas sin llamar al proveedor.

```sh
(cd backend && npm run typecheck && npm test)
(cd mobile && npx --no-install tsc --noEmit && npm run lint && npm test -- --runInBand --watchman=false)
```

Para pruebas de interfaz locales, en una terminal desde la raíz usa un directorio temporal vacío. Mantén el servicio activo y pasa la ruta de ese mismo directorio como `QA` a la terminal de las pruebas.

```sh
QA="$(mktemp -d)"
echo "$QA"
echo ok > "$QA/mode"
node backend/test/fixture.ts "$QA/mode" > "$QA/traffic.log"
```

Usa un emulador Android dedicado arm64 con `ANDROID_SERIAL` seleccionado, Wi-Fi activo y modo avión desactivado. El guion cambia la conectividad y añade casos sintéticos. Ejecuta las pruebas de una plataforma a la vez porque el contador de peticiones es compartido.

```sh
(cd mobile/android && ANTINEX_REVIEW_HOST=localhost ./gradlew :app:assembleRelease -PreactNativeArchitectures=arm64-v8a)
adb install -r mobile/android/app/build/outputs/apk/release/app-release.apk
adb reverse tcp:18707 tcp:18707
python3 mobile/e2e/android/check-review.py "$QA/ui" "$QA/traffic.log" "$QA/mode"
adb reverse --remove tcp:18707
```

En iOS compila el esquema Antinex para simulador con el ajuste de compilación `ANTINEX_REVIEW_HOST=localhost`. Para el proceso de pruebas define `ANTINEX_QA_REVIEW=localhost` y ejecuta `AntinexH0UITests/CaseReviewTests/testLocalReview`. En uso normal esta prueba se omite. No usar datos personales en XCTest, adb ni capturas de prueba. Los propios instrumentos de automatización pueden registrar el texto introducido.

## Alcance verificado

- En Android se verificaron la cancelación sin envío, el doble toque con una petición, el modo avión antes de enviar, la reconexión sin reenvíos, la persistencia tras reiniciar y los fallos simulados de espera, proveedor y formato.
- En el simulador de iPhone se verificaron vista previa, cancelación, envío, resultado local sin cambios y reapertura sin conservar la segunda opinión. El simulador comparte la red del Mac. Queda pendiente el modo avión en un iPhone físico.
- Las pruebas del backend ejercitan la ruta HTTP y el adaptador con transporte simulado, incluidos datos privados marcados y respuestas malformadas. Una prueba independiente con el conector de Agnes y tres etiquetas sintéticas devolvió códigos válidos. La verificación de tienda requiere credenciales de Play y un perfil de App Attest. El servidor local de interfaz omite la atestación para simular el proveedor y solo se usa con localhost.

# Antinex · H6

La **asistencia sin conexión** explica las limitaciones del hallazgo y propone un paso concreto. Funciona en inglés y español con [LFM2.5-350M QAD Q4_0 y llama.cpp](../ml/assistant/README.md). El paquete es opcional. Las capas anteriores, el historial y la bóveda siguen disponibles cuando falta o falla.

## Probar H6

1. Con internet, ve a **Ajustes → Asistencia sin conexión → Descargar · 219 MB**. Espera a que aparezca **Lista sin internet**. En inglés, usa **Settings → Offline assistance → Download · 219 MB**. El escudo también muestra el estado. Puedes cancelar y volver a descargar, o eliminar el paquete desde Ajustes.
2. Activa el modo avión y apaga el Wi-Fi. Abre la pregunta de preparación para cortes en Ajustes. Sal de la app mientras se genera la respuesta. Cuando regreses, comprueba que se detuvo y que puedes volver a pedirla.
3. Verifica un enlace de prueba como `http://example.invalid/antinex-h6` o abre un caso no concluyente. Pulsa **Explicar este resultado**. El asistente usa el motivo registrado y el idioma, sin leer el original ni modificar el veredicto. El audio de H5 conserva su carácter experimental.
4. Reinicia la app, cambia a inglés y abre el mismo identificador en **History**. Pulsa **Explain this result** para obtener la explicación en inglés. La respuesta anterior no se guarda.

| Estado del escudo | Preparación en iPhone | Caso en español | Mismo caso en inglés |
| --- | --- | --- | --- |
| ![Inicio](../docs/h6/home-es-android.png) | ![Ajustes](../docs/h6/ready-es-ios.png) | ![Explicación en español](../docs/h6/case-es-android.png) | ![Explicación en inglés](../docs/h6/case-en-android.png) |

Otras pantallas verificadas incluyen [paquete opcional](../docs/h6/missing-es-android.png), [progreso](../docs/h6/download-es-android.png), [texto al 130 %](../docs/h6/large-es-android.png), [sin red](../docs/h6/unavailable-es-android.png), [iPad](../docs/h6/outage-es-ipad.png), [cancelación](../docs/h6/interrupted-en-ios.png), [archivo inválido](../docs/h6/invalid-es-ios.png) y [caso de voz](../docs/h6/case-en-ios.png).

## Verificación de H6

- Android ARM64 API 36 emulado. Se descargó el paquete completo desde la interfaz. Con modo avión y sin red predeterminada se comprobó la cancelación al salir, una consulta sobre cortes y el mismo caso **#3A1FC0** en ambos idiomas tras reiniciar. La eliminación y el intento de descarga sin red conservaron el caso.
- iPhone 17 y iPad simulados, iOS 26.5. Se preparó una copia local del paquete verificado. Pasaron las consultas bilingües y la cancelación en segundo plano. En iPhone se alteró una copia de prueba sin cambiar su tamaño y se canceló una descarga de reemplazo. El [caso original](../docs/h6/retained-es-ios.png) permaneció accesible. El simulador comparte la red del Mac. El núcleo se probó por separado con la red bloqueada. Se compiló Release para iPhone sin firma. Queda pendiente la validación en modo avión, consumo energético y memoria en dispositivos físicos.
- Pasaron TypeScript, ESLint, 26 pruebas Jest, Gradle offline, las pruebas XCUITest indicadas y dos ejecuciones de 48 consultas del [banco del modelo](../ml/assistant/README.md). Se revisaron los estados con Impeccable sobre capturas nativas. La app no consulta a Agnes en este hito.

### Repetir las pruebas

Prepara primero las bibliotecas de [audio](../ml/audio/README.md) y [asistencia](../ml/assistant/README.md) desde la raíz del proyecto. Al actualizar los módulos nativos de React Native regenera el código de iOS con `npx react-native spm update` desde mobile. Para Android, desde mobile, utiliza un emulador dedicado, instala Release, prepara el paquete en Ajustes y desconecta la red antes de la prueba de interfaz.

```bash
export ANDROID_SERIAL=emulator-5562
(cd android && ./gradlew --offline :app:testDebugUnitTest :app:assembleRelease -PreactNativeArchitectures=arm64-v8a)
adb install -r android/app/build/outputs/apk/release/app-release.apk
# Tras instalar el paquete y desconectar el emulador
python3 e2e/android/check-assistant.py "$(mktemp -d)"
```

En iOS instala el paquete en el simulador dedicado antes de ejecutar la prueba. Se omite la prueba de asistencia si falta el paquete. Para verificar también una explicación de caso, deja previamente un resultado en Historial. La prueba de archivo alterado requiere una copia desechable del GGUF con el mismo tamaño y contenido alterado, un caso guardado y la variable ANTINEX_CORRUPT_FIXTURE=1 en el entorno del proceso de pruebas.

```bash
xcodebuild -project ios/Antinex.xcodeproj -scheme Antinex -configuration Release \
  -destination "id=$SIMULATOR_UUID" -parallel-testing-enabled NO \
  -only-testing:AntinexH0UITests/ManualTextTests/testOfflineGuidance test
```

## Antinex · H5

El análisis de voz con [AASIST-L](../ml/audio/README.md) se ejecuta en el teléfono al compartir o importar un audio. **La detección es experimental.** Todas las señales se muestran como **No concluyente**. El modelo confunde voces humanas con síntesis en las pruebas y todavía no cumple los criterios de lanzamiento. No activa alertas, no escucha el micrófono y no se conecta a Agnes.

## Probar H5 sin conexión

1. En Release, activa modo avión y apaga el Wi-Fi. En la pantalla del escudo, pulsa **Verificar enlace, mensaje o audio → Audio → Elegir y analizar audio**. En inglés, usa **Check link, message or audio → Audio → Choose and check audio**.
2. Elige un archivo local con voz desde el inicio. Admite Opus en Ogg y WAV PCM16 o float32 a 16 o 48 kHz, uno o dos canales, entre 4 y 30 segundos y hasta 8 MiB. Solo se clasifica el primer tramo de unos 4 segundos. No se evalúan los cambios de voz posteriores.
3. Prueba también **Compartir → Antinex**. Android procesa la URI en Kotlin y C++ sin abrir React Native. En iOS, abre Antinex para procesar el sobre cifrado y eliminarlo tras guardar el resultado. El selector del sistema puede mostrar proveedores externos. Usa una copia ya disponible en el dispositivo.
4. Reabre la app y cambia de idioma. El historial muestra el mismo identificador, origen, motivo y versión traduciendo el texto sin volver a acceder al audio. La grabación no se incorpora al historial. Un archivo demasiado corto, dañado, sin voz suficiente o incompatible debe explicar qué cambiar.
5. Ante una petición urgente de dinero, llama al número que ya conoces y verifica la palabra familiar. La señal experimental no confirma la identidad.

| Escudo Android | Importación iOS | Resultado Android | Historial en inglés |
| --- | --- | --- | --- |
| ![Escudo y capas](../docs/h5/home-es-android.png) | ![Elegir audio](../docs/h5/voice-picker-es-ios.png) | ![Audio importado](../docs/h5/manual-es-android.png) | ![Mismo caso](../docs/h5/restored-en-android.png) |

Otras capturas verificadas incluyen el [selector Android](../docs/h5/picker-es-android.png), el [archivo local de iOS](../docs/h5/voice-file-es-ios.png), el [Opus compartido](../docs/h5/first-4-seconds-ios.png) y el [WAV breve](../docs/h5/too-short-ios.png).

## Compilar y verificar H5

El [modelo](../shared/models/aasist-l.onnx) ya está exportado. En una copia nueva del repositorio prepara las dependencias nativas una vez desde la raíz con Python 3.13 y CMake. En iOS se necesita Xcode y se debe repetir el segundo comando tras cambiar el motor C++.

```bash
python3.13 ml/audio/prepare.py
ml/audio/apple.sh
```

La [evaluación reproducible](../ml/audio/README.md) prepara la carpeta de muestras de prueba en macOS ARM64. Con el mismo directorio de trabajo y un emulador Android ARM64 API 36 dedicado, desconectado, ejecuta desde mobile lo siguiente.

```bash
export ANDROID_SERIAL=emulator-5562
(cd android && ./gradlew --offline :app:testDebugUnitTest :app:assembleDebug :app:assembleRelease -PreactNativeArchitectures=arm64-v8a)
adb install -r android/app/build/outputs/apk/debug/app-debug.apk
python3 e2e/android/check-audio.py "$work/corpus"
adb install -r android/app/build/outputs/apk/release/app-release.apk
```

Para iOS sigue los comandos de pruebas de H4, que también ejecutan el caso de voz. Las pruebas usan FFmpeg y las voces locales de macOS. Para comprobar la selección de un WAV, copia una muestra de voz sintética llamada AntinexH5Demo.wav en la raíz de **On My iPhone** del simulador de prueba en inglés. Si falta el archivo, se omite ese caso.

### Resultados de H5

- Android en modo avión y sin red predeterminada. Se completaron 16 verificaciones compartidas sin cargar React Native ni Hermes y sin alertas de voz. En Release se comprobó la importación desde Descargas y la recuperación del caso **#F1701A** tras reiniciar y cambiar de español a inglés.
- iPhone 17 simulado con iOS 26.5. Pasaron la hoja de compartir con Opus y WAV breve, la selección local de WAV y la cancelación. La compilación Release para dispositivo físico también terminó, sin firma. El simulador comparte la conectividad del Mac. Se denegó la red por separado a las pruebas nativas Swift y C++ en macOS, incluidas bandeja cifrada, recuperación, duplicados y fallo de integridad.
- Pasaron TypeScript, ESLint, 22 pruebas Jest, las pruebas Android y la comparación con el checkpoint oficial. El [informe](../ml/evaluation/audio.json) recoge 56 entradas, 40 inferencias y 16 rechazos de calidad. La [ficha](../ml/audio/README.md) incluye intervalos de confianza, memoria, latencia y las limitaciones de los datos. Faltan teléfonos físicos, batería, clonaciones reales autorizadas y el canal WhatsApp.

## Antinex · H4

La Capa 1 de texto usa el mismo [motor C++](../shared/text/TextEngine.cc) y el mismo [modelo cuantizado de fastText](../shared/models/antinex.ftz) en Android e iOS. Vienen incluidos en la instalación. No se necesita Metro, una descarga de pesos ni una cuenta para verificar mensajes en Release. Se conservan el escudo metálico, las cuatro pestañas y los idiomas en-US y es-419.

**Función experimental.** Los resultados del clasificador se basan en 126 ejemplos sintéticos de entrenamiento y 80 de evaluación. Ningún idioma cumple simultáneamente los objetivos de detección y falsos positivos. La [ficha de evaluación](../ml/text/README.md) contiene los intervalos, las abstenciones y las instrucciones para reproducir el modelo. Las alertas concluyentes de texto permanecen desactivadas.

## Probar H4 sin conexión

1. Instala Release, activa el modo avión y apaga el Wi-Fi. Abre **Verificar enlace, mensaje o audio → Mensaje**. El modo **Enlace** conserva las reglas estrictas de H1.
2. Introduce `Se requiere pago urgente hoy`. La versión incluida debe indicar **Posible estafa** y explicar que la señal es preliminar.
3. Cierra la aplicación. Cambia el idioma a inglés, abre **History** y comprueba que el mismo identificador figura como **Possible scam**. Se guarda el motivo y la versión, sin volver a ejecutar el clasificador.
4. Comprueba también `We will meet tomorrow at noon` y `Please call me`. Los resultados previstos son **Weak signal** e **Inconclusive**. El primer resultado tampoco garantiza la legitimidad del mensaje.
5. Comparte un texto desde otra aplicación. Android devuelve un resultado nativo. En iOS abre Antinex para consumir la bandeja cifrada. Las reglas deterministas prevalecen ante señales de enlace.

| Mensaje en iPhone | Resultado en Android | Historial en inglés |
| --- | --- | --- |
| ![Entrada de texto](../docs/h4/message-es-ios.png) | ![Señal preliminar](../docs/h4/high-es-android.png) | ![Mismo tipo de señal](../docs/h4/history-en-ios.png) |

Con el acceso opcional a notificaciones de Android, el [servicio](android/app/src/main/java/com/antinex/ingress/ShieldNotificationListener.kt) procesa el texto visible, incluso sin enlace. Solo registra señales altas del modelo y los hallazgos de las reglas de H3. Nunca envía una notificación del sistema basada únicamente en fastText. Los permisos de lectura y publicación se mantienen independientes. iOS sigue limitado a la verificación manual y al contenido compartido.

### Verificación reproducible de H4

Usa los comandos desde `mobile/` después de preparar el [entorno](#entorno). La primera instalación de las herramientas de desarrollo y sus dependencias puede requerir internet. Para el lote Android se necesita un emulador dedicado API 36, ARM64, en modo avión y sin Wi-Fi. Debug permite inspeccionar el proceso y el archivo de prueba sin abrir la interfaz. El script modifica temporalmente los permisos del emulador y utiliza mensajes sintéticos.

```bash
export ANDROID_SERIAL=emulator-5562
(cd android && ./gradlew --offline :app:testDebugUnitTest :app:assembleDebug :app:assembleRelease -PreactNativeArchitectures=arm64-v8a)
adb install -r android/app/build/outputs/apk/debug/app-debug.apk
python3 e2e/android/check-text.py
adb install -r android/app/build/outputs/apk/release/app-release.apk
python3 e2e/android/check-text-ui.py "$(mktemp -d)"
```

Para iOS usa un simulador en inglés con teclado de software. La prueba de Swift en macOS ejecuta los binarios de evaluación con acceso a red denegado. El simulador comparte la conectividad del Mac.

```bash
e2e/ios/check-offline.sh
e2e/ios/install-fixture.sh "$SIMULATOR_UUID"
xcodebuild -project ios/Antinex.xcodeproj -scheme Antinex -configuration Release \
  -destination "id=$SIMULATOR_UUID" -parallel-testing-enabled NO \
  -only-testing:AntinexH0UITests/ManualTextTests \
  -only-testing:AntinexH0UITests/ShareExtensionTests test
```

### Resultados observados

- El modelo de 144 740 bytes coincidió con el original en las 80 decisiones. La suma SHA-256 coincide entre el artefacto evaluado, el APK ARM64 y el paquete del simulador iOS. Se repitió el entrenamiento y se obtuvieron archivos idénticos.
- Se comprobaron los mismos [13 ejemplos](../shared/fixtures/text.json) con la actividad Android y Swift, incluidos acentos, entradas insuficientes, mensajes con URL e incertidumbre. En Swift, alterar una copia del modelo dio un resultado no concluyente y mantuvo disponibles las reglas de enlace.
- Android 16 emulado, sin red predeterminada. Pasaron 12 notificaciones bilingües en un proceso iniciado en frío sin arrancar React Native ni Hermes. Con autorización de publicación, las señales experimentales quedaron solo en el historial. El p95 de carga, comprobación e inferencia fue 22,1 ms en Debug. En macOS, 30 operaciones de Swift con recarga y guardado dieron un p95 de 4,4 ms. Son mediciones con alcances distintos y no predicen el tiempo en teléfonos físicos.
- En Android Release en modo avión se guardó un caso en español, se recuperó con el mismo identificador en inglés tras reiniciar y se comprobó una señal débil. En iPhone 17 simulado pasaron introducción manual, cambio de idioma, persistencia y la hoja de compartir real. TypeScript, ESLint y 19 pruebas de Jest pasaron. Quedan pendientes dispositivos físicos, el modo avión de extremo a extremo en iPhone y la evaluación con mensajes reales autorizados por idioma y canal.

## Antecedentes de H3

React Native **0.89.1** con Hermes, Kotlin y Swift. El [hito 3](../docs/plan-mvp.md) conecta las entradas nativas a la Capa 0 en inglés de EE. UU. y español latinoamericano. El escudo, la navegación inferior y los datos de H1 y H2 se conservan. Ejecuta los comandos desde `mobile/`.

## Probar H3 sin conexión

Usa una compilación Release con las reglas y el JavaScript incluidos. Una vez instalada, activa modo avión y apaga el Wi-Fi. Utiliza contenido ficticio.

1. Comparte `Mira http://example.invalid/h3` con Antinex desde otra app. En Android toca **Ver resultado**. En iOS pulsa **Listo** y vuelve a Antinex. Comprueba que figura **Riesgo detectado** por HTTP. Ninguna regla abre el enlace ni resuelve el dominio.
2. Repite la misma importación y comprueba en **Historial** que se conserva el identificador. Cambia de idioma y vuelve a consultar el caso. El origen, el motivo y la recomendación se traducen sin repetir el análisis.
3. Prueba un mensaje con `https://example.inv…`, otro sin enlaces y un audio de prueba. H4 clasifica el mensaje sin enlace cuando tiene suficiente contenido. Los datos insuficientes y el audio siguen dando un resultado no concluyente.
4. En Android, ve a **Ajustes → Gestionar acceso a notificaciones**. El escudo indica actividad cuando coinciden el permiso y la conexión al servicio. Envía una notificación local de prueba con un enlace HTTP. Desactiva el acceso y comprueba que otro enlace diferente ya no genera casos. Las comprobaciones manuales siguen disponibles.
5. **Activar alertas de riesgo** solicita un permiso independiente. Si se deniega, los casos guardados siguen disponibles. Una alerta de Android abre su caso. En iOS, al volver a la app se muestra el último resultado importado y, con autorización, los riesgos nuevos quedan en el centro de notificaciones.

| Escudo Android | Resultado iOS | Entrada parcial Android | Audio iOS |
| --- | --- | --- | --- |
| ![Acceso activo](../docs/h3/home-es-android.png) | ![Shared link](../docs/h3/http-ios.png) | ![Entrada parcial](../docs/h3/partial.png) | ![Shared audio](../docs/h3/voice-analysis-ios.png) |

### Qué se analiza y qué se conserva

- [Reglas comunes](../shared/rules/links.json) `links-2`. Hasta 8 enlaces HTTP(S) visibles por mensaje de 8 KiB, con un máximo de 4096 bytes por enlace. Se guarda el motivo de mayor prioridad. Se distinguen los enlaces incompletos o no compatibles de la ausencia de señales. Un resultado sin señales no establece la legitimidad del remitente ni del sitio.
- [Android](android/app/src/main/java/com/antinex/ingress/ShieldNotificationListener.kt). El servicio procesa título y texto disponible en una cola de 32 tareas. Si se satura, descarta la pendiente más antigua. Ignora avisos propios y resúmenes de grupo. Desde H4 puede revisar mensajes sin enlace. El trabajo pendiente se descarta al desconectar el servicio. El sistema puede [ocultar información sensible](https://developer.android.com/about/versions/15/behavior-changes-all#otp-redaction). La app no intenta reconstruirla. La [autorización para publicar](https://developer.android.com/develop/ui/views/notifications/notification-permission) se comprueba por separado.
- Compartir en Android usa una actividad nativa con texto o una URI de contenido de audio con acceso de lectura. El procesamiento se realiza en memoria sin copiar archivos al almacenamiento. Si el proceso se interrumpe antes de guardar, vuelve a compartir el elemento. La interfaz React Native se abre al elegir **Ver resultado**.
- [iOS](ios/SharedImport/ShareInbox.swift). La extensión coloca hasta 12 elementos en el App Group con AES-GCM y una clave distinta de la bóveda. La app consume los pendientes al abrirse o volver al primer plano. Elimina cada sobre al confirmar la escritura del caso. Si falla la escritura, permite reintentar. Elimina sobres dañados y depura los de más de una hora al siguiente acceso. El [permiso de alertas](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications) es opcional. iOS no recibe notificaciones de otras apps.
- Ambos sistemas aceptan audio de hasta 8 MiB. El original permanece en la app de origen. Los últimos 50 casos contienen identificador, fecha, motivo, versión, origen y, para entradas nativas, una etiqueta HMAC local que permite detectar repeticiones. No se guarda texto, URL, nombre de remitente ni audio en el historial. Se reutiliza el caso de una entrada idéntica del mismo origen y versión durante una hora mientras siga en el historial. Cada comprobación manual explícita crea un caso.

### Verificación reproducible

Prepara las dependencias según [Entorno](#entorno). En Android usa únicamente un emulador de pruebas API 36 ARM64, en modo avión sin Wi-Fi. La prueba usa Debug para leer el archivo privado de prueba y comprobar el arranque en frío sin Metro. Modifica temporalmente los dos permisos del emulador. Para revisar la interfaz instala Release.

```bash
export ANDROID_SERIAL=emulator-5562
(cd android && ./gradlew --offline :app:testDebugUnitTest :app:assembleDebug :app:assembleRelease -PreactNativeArchitectures=arm64-v8a)
adb install -r android/app/build/outputs/apk/debug/app-debug.apk
python3 e2e/android/check-intake.py
adb install -r android/app/build/outputs/apk/release/app-release.apk
python3 e2e/android/check-link.py "$(mktemp -d)"
```

En macOS la prueba de Swift ejecuta los binarios dentro de un entorno que deniega la red. Para la interfaz usa un simulador de iPhone en inglés con el teclado en pantalla y define `SIMULATOR_UUID`.

```bash
e2e/ios/check-offline.sh
e2e/ios/install-fixture.sh "$SIMULATOR_UUID"
xcodebuild -project ios/Antinex.xcodeproj -scheme Antinex -configuration Release \
  -destination "id=$SIMULATOR_UUID" -parallel-testing-enabled NO \
  -only-testing:AntinexH0UITests/ShareExtensionTests \
  -only-testing:AntinexH0UITests/ManualLinkTests test
```

### Evidencia y límites de H3

- Kotlin y Swift pasaron los mismos [17 enlaces](../shared/fixtures/links.json), [19 mensajes](../shared/fixtures/messages.json) y tres comprobaciones de tamaño. Pasaron TypeScript, ESLint y 13 pruebas de Jest.
- Android 16 emulado sin red predeterminada. La traza de arranque en frío mostró un hallazgo sin inicialización de React Native. Pasaron la deduplicación tras reiniciar, los permisos concedidos y revocados, la apertura de una alerta y la persistencia al denegar avisos. Se verificó un WAV sintético con acceso temporal de lectura y el error cuando faltaba acceso.
- Swift sin red. Se simuló una interrupción tras confirmar el caso, se reanudó en otro proceso y se procesó una segunda copia. Se obtuvo un solo caso. La prueba de caducidad y archivo dañado terminó con cero temporales en la bandeja.
- iPhone 17 simulado. La hoja de compartir del sistema procesó URL, texto parcial y WAV de silencio. El mismo enlace devolvió el mismo caso tras el arranque en frío y al volver al primer plano. También pasaron las regresiones de enlace manual y de autenticación, recuperación y bloqueo de la bóveda. Se comprobó que la bandeja quedó vacía. El simulador comparte la red del Mac.
- Revisión con Impeccable sobre capturas nativas en ambos idiomas, pantalla estrecha, texto ampliado, tablet Android e iPad. Quedan pendientes las pruebas en teléfonos físicos en modo avión, con lectores de pantalla, notificaciones reales redactadas por el sistema, avisos de iOS autorizados y audios de WhatsApp.

## Probar H2 sin conexión

Usa una compilación Release de pruebas con el bloqueo de pantalla configurado y datos ficticios. Activa el modo avión y desactiva el Wi-Fi.

1. Abre **Bóveda** desde la franja plateada de Inicio o la barra inferior. Cancela la autenticación y confirma que los registros siguen ocultos. Toca **Desbloquear bóveda** y autentícate en el sistema.
2. Agrega un contacto, un documento de texto, una palabra familiar y un incidente. Marca las cinco tareas del **Plan sin conexión**. La palabra solo se muestra al pedirlo. Sirve para verificar una llamada en familia y es independiente del código del dispositivo.
3. Pulsa **Bloquear**. Desde la pantalla bloqueada puedes importar un archivo de texto local. Selecciona un TXT en UTF-8 de hasta 64 KiB, autentícate, revisa la copia y guárdala. El original permanece fuera de la bóveda. H2 admite texto, sin adjuntos PDF ni imágenes.
4. Termina el proceso, vuelve a abrir la app y cambia el idioma en **Ajustes**. Comprueba que debes autenticarte y que se conservan los datos y el progreso. Prueba también editar y eliminar un registro ficticio.
5. Comprueba que la sesión termina al cambiar de pestaña, enviar la app al fondo o cumplirse cinco minutos desde el desbloqueo. **Guarda antes de salir** porque el bloqueo descarta los borradores.
6. En **Ajustes → Revisión de seguridad** revisa el bloqueo del teléfono y el permiso de notificaciones. Android también indica el estado del acceso a notificaciones. El acceso automático en Android se configura de forma independiente de los avisos.

| Android · acceso | iOS · bóveda | iOS · incidentes | iOS · ajustes |
| --- | --- | --- | --- |
| ![Bóveda bloqueada](../docs/h2/vault-android.png) | ![Plan y registros](../docs/h2/open-es-ios.png) | ![Incidents](../docs/h2/incident-en-ios.png) | ![Security review](../docs/h2/settings-en-ios.png) |

### Almacenamiento y límites

**La bóveda solo existe en este dispositivo.** Quitar el bloqueo del sistema, perder el teléfono o borrar los datos de Antinex puede impedir la recuperación. Conserva otra copia protegida de la información indispensable. La app no sincroniza la bóveda ni proporciona recuperación remota.

- [NativeVault](src/native/NativeVault.ts) delega autenticación y cifrado AES-256-GCM al código nativo. React Native recibe el contenido descifrado durante la sesión y un identificador temporal para guardar. Las claves permanecen en el módulo nativo. El bloqueo retira los datos de la interfaz, sin garantizar el borrado inmediato de todas las copias en memoria.
- [Android](android/app/src/main/java/com/antinex/storage/VaultFile.kt) protege la clave de datos con otra clave de Android Keystore. En API 30 o superior solicita autenticación por operación con credencial o biometría fuerte. En API 24 a 29 usa la credencial del sistema con una ventana de 15 segundos para acceder a la clave. Guarda el archivo en el directorio privado sin respaldo y activa `FLAG_SECURE` al desbloquear.
- [iOS](ios/Antinex/Storage/VaultStore.swift) usa una clave privada de la app en Keychain con presencia del usuario y `WhenPasscodeSetThisDeviceOnly`. El [archivo](ios/Antinex/Storage/VaultDisk.swift) usa protección completa en Application Support y se excluye del respaldo. La extensión solo accede a su bandeja compartida. La app cubre la vista al perder el foco. El usuario puede tomar capturas en primer plano.
- Cada guardado reemplaza el archivo cifrado de forma atómica. El límite es de 1 MiB de JSON en UTF-8 antes del cifrado. El [esquema](src/features/vault/schema.ts) incorpora el progreso al leer la versión 1 y escribe la versión 2 al confirmar un cambio. El lector rechaza estructuras dañadas o versiones desconocidas sin sobrescribirlas.

### Verificación de H2

Tras preparar el [entorno](#entorno), ejecuta las pruebas con datos ficticios. Las capturas de XCUITest incluyen contenido desbloqueado.

```bash
npx tsc --noEmit
npm run lint
npm test -- --runInBand --watchman=false
e2e/ios/check-offline.sh
xcodebuild -project ios/Antinex.xcodeproj -scheme Antinex -configuration Release \
  -destination "id=$SIMULATOR_UUID" -parallel-testing-enabled NO \
  -only-testing:AntinexH0UITests/VaultGateTests \
  -only-testing:AntinexH0UITests/VaultLayoutTests test
```

Usa un iPhone simulado con teclado en pantalla y autenticación por código simulada. En Android instala el APK Release como se indica en H1. Usa un Pixel 8 emulado API 36 dedicado, desbloqueado, con bóveda vacía, tamaño y fuente predeterminados, modo avión activo y sin red. Define `ANDROID_SERIAL` y `ANTINEX_TEST_PIN` solo para la prueba. El script introduce el PIN mediante ADB, así que usa exclusivamente un PIN desechable del emulador.

```bash
python3 e2e/android/check-vault.py
unset ANTINEX_TEST_PIN
```

| Prueba realizada | Resultado |
| --- | --- |
| Android 16 emulado en modo avión | Se probaron la falta de bloqueo del sistema, cancelación y autenticación. Al reiniciar el proceso se recuperaron cuatro tipos de registros y 5/5 tareas. Se verificaron la importación TXT, el bloqueo al salir y la regresión de enlaces de H1. |
| iPhone 17 simulado con iOS 26.5 | Autenticación del sistema, incidente guardado en inglés y recuperado en español tras reiniciar, bloqueo manual y al volver del fondo. El simulador comparte la red del Mac. |
| Archivos y fallos | Ambos archivos contenían la cabecera AXV1 y carecían de los textos de prueba en claro. Se probó el almacenamiento Swift con la red bloqueada en macOS, otra clave, un archivo truncado y una escritura sobre el límite que conservó la versión anterior. |
| Interfaz y esquema | Pasaron 11 pruebas de Jest, TypeScript y ESLint. Se simularon el vencimiento, el error de escritura y el reintento. Se probaron la migración y el rechazo de formatos inválidos. |
| Impeccable | Revisión visual de 16 capturas en teléfonos y tabletas, con ambos idiomas y texto ampliado. En Android se verificó el contenido desbloqueado por interacción automatizada porque la captura está restringida. |

Quedan pendientes las pruebas en teléfonos físicos con biometría y modo avión, Android anterior a API 30 y el agotamiento real del almacenamiento. Las pruebas de límite y error simulado cubren parte de ese último escenario.

## Probar H1 sin conexión

Usa un build Release con el JavaScript y las reglas incluidos. En Debug se necesita Metro para el arranque. Los comandos de esta guía se ejecutan desde `mobile/`.

1. Instala la app. En **Settings → Español (Latinoamérica)** cambia el idioma. La selección se conserva al cerrar la app.
2. Activa el modo avión y comprueba que el Wi-Fi esté apagado. En **Inicio → Verificar enlace o mensaje → Enlace** ingresa `http://example.invalid/h1-private`. Pulsa **Analizar enlace**.
3. El resultado esperado es **Riesgo detectado**. El motivo indica que el enlace usa HTTP y que la conexión podría no estar cifrada. Anota el identificador corto.
4. Termina el proceso y vuelve a abrir Antinex. El primer caso de **Historial** debe mostrar el mismo identificador, fecha y motivo. Cambia a inglés para consultar ese mismo caso en el otro idioma.

| Android en español | iPhone en inglés | Resultado en iPhone |
| --- | --- | --- |
| ![Inicio en modo avión](../docs/h1/phone-android.png) | ![Home](../docs/h1/phone-ios.png) | ![Resultado](../docs/h1/result-es-ios.png) |

### Alcance de las reglas

El botón disponible es **Verificar enlace**. La revisión manual de H1 sigue disponible en ambas plataformas aunque los permisos estén desactivados. H3 añade las entradas nativas descritas arriba.

El módulo [NativeLinkChecks](src/native/NativeLinkChecks.ts) recibe la entrada y devuelve una sola señal prioritaria. Los dos motores usan [links.json](../shared/rules/links.json) y aceptan direcciones HTTP(S) ASCII de hasta 4096 bytes con dominio o IPv4. Se rechazan entradas fuera de ese subconjunto, como IPv6 literal, texto libre y dominios Unicode sin codificar. Ninguna regla abre el destino ni resuelve DNS.

| Ejemplo | Señal | Resultado |
| --- | --- | --- |
| `http://example.invalid` | HTTP | Riesgo detectado |
| `https://192.0.2.1` | Dirección IP | Riesgo detectado |
| `https://bit.ly/xyz` | Acortador conocido | No concluyente |
| `https://example.invalid` | Ninguna de estas señales | Sin señales detectadas |
| `bad` | Entrada inválida | Se solicita corregir el enlace. No se crea un caso. |

El resultado describe la estructura de la dirección. El destino, su contenido y su legitimidad siguen sin verificarse. Las reglas son ejemplos de H1 y aún no se han calibrado con un corpus de estafas.

La app conserva hasta 50 resultados, del más reciente al más antiguo. Cada entrada contiene UUID, fecha en milisegundos, código del motivo y versión de reglas. El texto original y el dominio quedan fuera del archivo. La interfaz traduce los motivos al leerlos. Android escribe con AtomicFile en el directorio privado sin respaldo. iOS usa escritura atómica, protección completa del archivo y exclusión de respaldos en Application Support/Checks. Este historial es independiente de la bandeja cifrada de H0 y de la bóveda de H2.

### Verificación reproducible de H1

Después de instalar las dependencias del apartado Entorno, en un emulador Android 16 dedicado con los datos y el Wi-Fi inicialmente activos, ajusta el serial y la ABI si corresponde. La firma de Release es la de desarrollo de la plantilla, solo para pruebas locales.

```bash
(cd android && ./gradlew :app:testDebugUnitTest :app:assembleRelease -PreactNativeArchitectures=arm64-v8a)
export ANDROID_SERIAL=emulator-5562
adb install -r android/app/build/outputs/apk/release/app-release.apk
(
  set -e
  trap 'adb shell cmd connectivity airplane-mode disable; adb shell svc wifi enable; adb shell svc data enable' EXIT
  adb shell cmd connectivity airplane-mode enable
  adb shell svc wifi disable
  adb shell svc data disable
  sleep 2
  python3 e2e/android/check-link.py "$(mktemp -d)"
)
```

Para iOS, indica en `SIMULATOR_UUID` un iPhone de pruebas con el teclado de software visible. La prueba de interfaz usa el bundle local de Release. El simulador comparte la red del Mac. El script ejecuta las reglas y el almacenamiento Swift en macOS con la red bloqueada y un directorio temporal aislado. Un proceso escribe 51 casos y otro verifica el límite de 50 y la identidad del último registro.

```bash
npx --no-install react-native spm update
xcodebuild -project ios/Antinex.xcodeproj -scheme Antinex -configuration Release \
  -destination "id=$SIMULATOR_UUID" -parallel-testing-enabled NO \
  -only-testing:AntinexH0UITests/ManualLinkTests test
e2e/ios/check-offline.sh
```

### Resultados observados

- Pixel 8 emulado, API 36, ARM64. Release en modo avión y sin red predeterminada. El proceso cambió de 4907 a 5228 y el caso `#866975` mantuvo el motivo HTTP. Una entrada inválida dejó intacto el caso más reciente. La repetición con verificación de la entrada exacta recuperó el caso `#47A84B` en otro proceso.
- iPhone 17 simulado, iOS 26.5. El caso [#62FE77](../docs/h1/history-es-ios.png) se recuperó después de terminar la aplicación. La prueba comprobó el mismo motivo en español y en inglés. El archivo tenía únicamente los cuatro campos previstos. Durante una ejecución, el teclado simulado omitió dos letras. El verificador rechazó la entrada. La prueba ahora espera al teclado y comprueba el texto exacto. Pasaron tanto el recorrido completo como la regresión de la extensión de compartir.
- Kotlin y Swift pasaron los [17 ejemplos compartidos](../shared/fixtures/links.json) y los límites de 4096 y 4097 bytes. Pasaron las cinco pruebas de Jest, TypeScript y ESLint.
- Impeccable aprobó la revisión visual de 20 capturas de ambos sistemas, iPad simulado y ventana ampliada de Android. El fondo grafito de Android se aprecia más uniforme que el degradado de iOS. Se probaron una pantalla de 320 dp con fuente a 1,3×, Dynamic Type ampliado, temas de sistema claro y oscuro y etiquetas del árbol de accesibilidad. Falta la escucha manual con VoiceOver y TalkBack y la prueba en teléfonos físicos en modo avión.

## Entorno

- Node 24.21.0, con dependencias reproducibles en `package-lock.json`.
- Android con JDK 17, SDK de compilación 37, Build Tools 37.0.0 y NDK 28.2.13676358. El mínimo de la plantilla es API 24.
- iOS con Xcode y Swift Package Manager. El mínimo de la plantilla es iOS 15.1.
- El identificador local de la app es `com.antinex` y el App Group es `group.com.antinex`. Para correr en un iPhone físico se necesita firmar la app y la extensión con el mismo equipo y habilitar ese App Group en ambas.

```bash
npm ci
npm start
```

Mantén Metro activo durante las pruebas Debug. En otra terminal, desde `mobile/`:

```bash
npm run android
npm run ios
```

Para sincronizar Swift Package Manager en una instalación limpia:

```bash
npx react-native spm update
```

## Regresión de H0 en Android

Usa un emulador dedicado con Antinex sin instalar, para que el proceso nazca en frío. El script concede temporalmente el acceso al listener en ese emulador, publica una notificación sintética y lee exclusivamente las marcas de ciclo de vida del proceso de Antinex. Retira el acceso al terminar.

```bash
(cd android && ./gradlew :app:assembleDebug -PreactNativeArchitectures=arm64-v8a)
e2e/android/check-listener.sh emulator-5562 android/app/build/outputs/apk/debug/app-debug.apk
```

Primero deben aparecer `listener_connected` y `notification_received` sin `rn_bootstrap` ni `rn_host_created`. Después de abrir la actividad deben aparecer las marcas de React Native. Cambia la ABI si usas un emulador distinto de ARM64. El listener registra marcas de ciclo de vida en Debug, sin contenido de las notificaciones.

## Regresión de H0 en iOS

La prueba instala aparte una app de fixtures que abre la hoja de compartir real con un enlace reservado y un WAV de silencio. La extensión recibe el elemento y lo escribe cifrado en el App Group. Desde H3 la app muestra el resultado al abrirse y elimina el temporal. La extensión acepta enlaces HTTP(S) y archivos de audio de hasta 8 MiB en este hito. Los elementos de la bandeja caducan tras una hora y se limpian al siguiente acceso.

```bash
e2e/ios/install-fixture.sh "$SIMULATOR_UUID"
xcodebuild -project ios/Antinex.xcodeproj -scheme Antinex \
  -destination "id=$SIMULATOR_UUID" -parallel-testing-enabled NO \
  -only-testing:AntinexH0UITests/ShareExtensionTests test
```

Usa un simulador en inglés para los selectores de texto de la prueba. Usa también inglés en Ajustes de Antinex para verificar el texto de los resultados compartidos. Los fixtures quedan fuera de los targets distribuidos de Antinex.

## Comprobaciones rápidas

```bash
npx tsc --noEmit
npm run lint
npm test -- --runInBand
```

## Resultado verificado de H0

| Entorno | Evidencia |
|---|---|
| Android 16, API 36, Pixel 8 emulado | `assembleDebug` pasó. En una instalación fría, el mismo proceso registró `listener_connected` y `notification_received` con la interfaz cerrada. `rn_bootstrap` y `rn_host_created` aparecieron después de abrir la actividad. La interfaz de React Native también se mostró correctamente. |
| iPhone 17 simulado, iOS 26.5 | La app y la extensión compilaron en Xcode 27.2. `ShareExtensionTests.testShareLinkAndAudio` pasó usando la hoja de compartir del sistema. La app leyó el enlace y el WAV al volver a abrirse. El App Group contenía los dos sobres cifrados. |
| Código | TypeScript, ESLint y Jest pasaron. La extensión compila y se enlaza sin React Native ni Hermes. |

La prueba en teléfonos físicos sigue pendiente. La aceptación del canal de WhatsApp se comprueba con archivos reales en el hito de audio.
