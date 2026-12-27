# Antinex · Plan de implementación del MVP

El primer corte será **verificar un enlace en modo avión, guardar el resultado y verlo al reabrir Antinex**. Antes de integrar los modelos, ese corte debe funcionar en Android e iPhone. El lanzamiento inicial será en **Estados Unidos**, con interfaz, alertas y explicaciones en **inglés de EE. UU. y español latinoamericano**.

## Estructura propuesta

Dos repositorios independientes. La app React Native y sus módulos nativos viven en `antinex-app`. La API de Cloudflare Workers vive en `antinex-api` y puede clonarse en la carpeta local `backend/` de la app. Los directorios aparecen aquí como mapa de implementación. Cada hito crea los que necesita.

```text
antinex/
├── AGENTS.md
├── PRODUCT.md
├── docs/
│   └── plan-mvp.md
├── mobile/
│   ├── src/
│   │   ├── app/                         # Navegación inferior y ciclo de UI
│   │   ├── features/
│   │   │   ├── dashboard/
│   │   │   ├── verify/
│   │   │   ├── vault/
│   │   │   ├── history/
│   │   │   ├── resilience/              # Checklist y bitácora
│   │   │   └── settings/                # Permisos, idioma y revisión de seguridad
│   │   ├── native/                      # Especificación TypeScript y cliente de Codegen
│   │   ├── i18n/                        # en-US y es-419
│   │   └── ui/                          # Componentes, tokens y recursos aprobados
│   ├── android/
│   │   └── app/src/main/
│   │       ├── AndroidManifest.xml
│   │       ├── java/com/antinex/         # Código Kotlin en el origen del proyecto
│   │       │   ├── ingress/             # Listener e importación nativa
│   │       │   ├── engine/              # Normalización, reglas y cascada
│   │       │   ├── inference/           # fastText, ONNX Runtime y llama.cpp
│   │       │   ├── storage/             # Casos, bitácora y bóveda
│   │       │   └── bridge/              # Adaptador de React Native
│   │       └── res/                     # Incluye textos nativos en ambos idiomas
│   ├── ios/
│   │   ├── Antinex/                     # Target principal y arranque de React Native
│   │   │   ├── Engine/
│   │   │   ├── Inference/
│   │   │   ├── Storage/
│   │   │   └── Bridge/
│   │   ├── ShareExtension/              # Recepción y entrega por App Group
│   │   └── SharedImport/                # Contrato y acceso a la bandeja temporal
│   └── e2e/                             # Pruebas de flujos instalados
├── shared/
│   ├── contracts/                       # Casos, capacidades y solicitud a Agnes
│   ├── rules/                           # Reglas y listas declarativas versionadas
│   └── fixtures/                        # Entradas de prueba y resultados esperados
├── ml/
│   ├── text/                            # Entrenamiento y cuantización de fastText
│   ├── audio/                           # Exportación de AASIST-L y prueba de paridad
│   ├── evaluation/                      # Corpus, umbrales, métricas y protocolos
│   └── manifest/                        # Versiones, licencias e integridad de pesos
└── backend/                             # Clon independiente de antinex-api
    ├── contracts/                       # Copia verificada del contrato v1
    ├── src/worker.ts                    # Cloudflare Workers y cuota diaria
    ├── src/case-review/                 # Validación, límites y adaptador de Agnes
    └── test/                            # Contrato, privacidad y fallos del proveedor
```

### Límites entre componentes

- **React Native** presenta pantallas, inicia acciones de usuario y lee estado y resultados mediante un módulo nativo tipado. El módulo devuelve motivos e identificadores de caso y registra versiones de reglas y modelos. La recepción automática, el acceso a claves, el almacenamiento y la inferencia local pertenecen a Kotlin o Swift. Las bibliotecas de inferencia se invocan mediante sus interfaces nativas. [Módulos nativos de React Native](https://reactnative.dev/docs/turbo-native-modules-introduction)
- **Android** conserva dos estados independientes, el acceso a notificaciones entrantes y el permiso de Antinex para publicar avisos. El listener toma el contenido disponible y entrega el trabajo a una cola acotada fuera del hilo principal. Los resultados relevantes se pueden consultar después desde la interfaz. [NotificationListenerService](https://developer.android.com/reference/android/service/notification/NotificationListenerService) · [Permiso de notificaciones](https://developer.android.com/develop/ui/views/notifications/notification-permission)
- **iOS** entrega el archivo compartido a una bandeja temporal mediante el App Group. El análisis se inicia al abrir la app. La importación desde Antinex usa el mismo flujo de análisis Swift. La extensión tiene acceso a la bandeja, con las claves de la bóveda bajo control de la app principal. [Extensiones y App Groups](https://developer.apple.com/documentation/technologyoverviews/app-extensions)
- **Datos**. Guardar evidencia mínima de los casos y excluir el original del historial por defecto. La bandeja temporal se limpia al completar o vencer el procesamiento. La bóveda tiene su propio desbloqueo local y la palabra de seguridad familiar se usa entre personas.
- **Distribución de modelos propuesta**. Incluir las reglas y los modelos aprobados de Capa 1 en la instalación. Ofrecer la Capa 2 como paquete descargable por anticipado, con versión e integridad verificadas. La pantalla indica si ya está lista para funcionar sin internet. Los pesos grandes se publican como artefactos versionados.
- **API en Cloudflare Workers**. Un servicio TypeScript con un endpoint y un adaptador a Agnes. Custodia la clave, aplica límites y opera sin conservar el contenido de los casos por defecto. El móvil genera el resumen permitido. La consulta se inicia por caso y añade una segunda evaluación al resultado local.

## Roadmap y criterios de aceptación

| Hito | Implementar | Se verifica cuando |
|---|---|---|
| **0 · Base y pruebas de viabilidad** | Crear el proyecto React Native, integrar la base Kotlin y Swift, fijar dependencias, versiones mínimas de SO y dispositivos de referencia. Probar un evento Android con arranque nativo y un archivo compartido en iOS. Reunir muestras autorizadas de texto y audio y revisar licencias de pesos y runtimes desde el inicio. | Un build de prueba se instala en un Android y un iPhone físicos. La traza de Android recibe una notificación con la UI cerrada y el runtime de React Native sin inicializar. El iPhone entrega un audio compartido y un enlace a Antinex. Quedan registrados formato, versión de SO y dispositivo. |
| **1 · Primer flujo completo y UI bilingüe** | Implementar la dirección aprobada de escudo metálico con navegación inferior. Conectar Inicio, Bóveda, Alertas o Historial y Ajustes. Construir la ruta de verificación manual para un enlace, con reglas de ejemplo, estado local y persistencia. Pasar la revisión visual con Impeccable. | En ambos sistemas, un enlace de prueba importado en modo avión devuelve un motivo, queda en el historial y reaparece al reiniciar. Todas las pantallas principales tienen texto en en-US y es-419. El estado del escudo corresponde a la plataforma y al permiso. Se revisan lector de pantalla, aumento de tamaño de texto y pantallas estrechas. |
| **2 · Bóveda y resiliencia offline** | Guardar contactos, documentos y palabra de seguridad en la bóveda cifrada. Usar Android Keystore y Keychain con autenticación del dispositivo para custodiar acceso a las claves. Integrar checklist, bitácora y revisión de permisos. | Con internet apagado se puede desbloquear, consultar y volver a bloquear la bóveda, completar la lista y guardar un incidente. La bóveda se vuelve a bloquear al salir o vencer el tiempo de sesión. Se prueban autenticación cancelada, almacenamiento lleno, actualización del esquema y diferencias de claves entre bóveda y bandeja temporal. [Android Keystore](https://developer.android.com/privacy-and-security/keystore) · [Protección por presencia del usuario en Apple](https://developer.apple.com/documentation/security/secaccesscontrolcreateflags/userpresence) · [Guía de resiliencia ITSAP.10.009](https://www.cyber.gc.ca/en/guidance/preparing-digital-disruption-itsap10009) |
| **3 · Entradas nativas y Capa 0** | Completar el listener y la actividad de compartir Android, y la extensión Swift con bandeja de importación. Consumir las mismas reglas versionadas en ambas plataformas. Añadir deduplicación, manejo de entradas parciales, alertas locales y limpieza de temporales. | El mismo conjunto de pruebas produce los mismos motivos en Kotlin y Swift. Revocar el acceso detiene la recepción automática. Denegar el permiso de publicar avisos deja consultables los hallazgos ya guardados. Las notificaciones parciales o sensibles se tratan según el contenido realmente entregado. Importaciones repetidas o interrumpidas dejan un solo caso coherente y ningún archivo huérfano. [Redacción de contenido sensible en Android](https://developer.android.com/about/versions/15/behavior-changes-all#otp-redaction) |
| **4 · Capa 1 de texto** | Entrenar fastText con ejemplos autorizados en ambos idiomas, cuantizar a `.ftz` y ejecutar mediante la misma biblioteca nativa en los dos sistemas. Fijar normalización, razones y umbrales, incluida la zona de incertidumbre. | Un conjunto de evaluación separado por campañas y con mensajes legítimos difíciles mide falsos positivos, detección y abstención por idioma. El artefacto cuantizado pasa la comparación con el modelo original. La versión incluida en los builds funciona en modo avión y un lote de eventos Android deja Hermes sin inicializar. [fastText supervisado](https://fasttext.cc/docs/en/supervised-tutorial.html) |
| **5 · Capa 1 de audio** | Validar primero archivos reales recibidos al compartir desde WhatsApp en cada SO. Decodificar formatos soportados, llevarlos a la entrada esperada por AASIST-L y exportar FP32 para ONNX Runtime Mobile. Definir límites de carga y una salida no concluyente para clips inadecuados. | La exportación reproduce las decisiones del checkpoint de referencia en el conjunto de paridad. En dispositivos reales se evalúan muestras humanas y sintéticas, ambos idiomas, notas breves y versiones antes y después de compartir. Se registran errores por idioma y canal. Un audio corrupto, incompatible o con voz insuficiente muestra un estado accionable. [AASIST-L](https://github.com/clovaai/aasist) · [ONNX Runtime Mobile](https://onnxruntime.ai/docs/tutorials/mobile/) |
| **6 · Capa 2 en primer plano** | Integrar LFM2.5-350M QAD Q4_0 con `llama.cpp`. Cargar el paquete solo al solicitar ayuda o revisar un caso ambiguo. Limitar contexto y salida y liberar recursos al salir. Mostrar un estado claro si el paquete falta o no puede cargarse. | Una vez instalado el paquete, se obtiene asistencia en modo avión en ambos sistemas. Salir de la app durante la generación cancela el trabajo. Una descarga interrumpida o un archivo inválido deja usable el resultado local. Las explicaciones mantienen la incertidumbre y se sustentan en las señales entregadas. [Artefacto LFM2.5-350M QAD](https://huggingface.co/LiquidAI/LFM2.5-350M-GGUF/tree/main) · [Integración Android](https://github.com/ggml-org/llama.cpp/blob/master/docs/android.md) · [Integración iOS](https://github.com/ggml-org/llama.cpp/blob/master/docs/xcframework.md) |
| **7 · Capa 3 con Agnes** | Añadir la consulta manual al caso. Construir en el móvil un resumen textual de campos permitidos, como categoría, señales y calidad de la muestra. Verificar el contrato en el backend, limitar tamaño, frecuencia y tiempo, invocar `agnes-3.0-flash` y validar su respuesta. | Con conexión y acción explícita hay una sola consulta por intento, incluso al tocar dos veces. En modo avión no sale ninguna solicitud. Con datos deliberadamente marcados para la prueba se comprueba que nombres, teléfonos, URLs completas, audio, texto original y datos de bóveda quedan fuera de la solicitud y de los logs. Ante timeout, error del proveedor o respuesta inválida, se conserva el resultado local. [API de Agnes 3.0 Flash](https://www.agnes-ai.com/en/docs/agnes-30-flash) · [Política de privacidad de Agnes](https://www.agnes-ai.com/en/docs/privacy-policy) |
| **8 · Validación integral y beta** | Ejecutar escenarios de permisos, desconexión, reinicio, cierre de proceso, espacio bajo y actualización. Medir recursos con builds de lanzamiento y corpus fijo. Revisar separación de claves, almacenamiento, respaldos, temporales, tráfico y dependencias. Preparar pruebas cerradas en Play y TestFlight. | Se cumplen los criterios de lanzamiento de abajo. Hay un informe reproducible con versiones, evidencias y resultados por dispositivo, idioma y tipo de análisis. Se resuelven los defectos que impiden usar la app o comprometen la protección de los datos. |
| **9 · Lanzamiento en EE. UU.** | Cerrar privacidad, explicación previa a permisos, fichas de datos de las tiendas, notas de revisión y la declaración de cifrado que corresponda. Publicar primero en EE. UU. cuando ambas plataformas estén listas. | El artefacto revisado es el mismo que se publica. Se prueba una instalación de tienda en ambos sistemas, incluidos el primer arranque y la configuración en los dos idiomas. Perú, Colombia, Chile, México y Argentina quedan como opciones de expansión, con comprobaciones por país antes de habilitarlas. [Privacidad en App Store Connect](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/) · [Cifrado y cumplimiento en Apple](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance) · [Datos del usuario en Google Play](https://support.google.com/googleplay/android-developer/answer/10144311) · [Data safety en Google Play](https://support.google.com/googleplay/android-developer/answer/10787469) |

## Criterios transversales para abrir la beta

Los siguientes números son **objetivos iniciales de ingeniería**, sujetos a confirmar con la línea base del Hito 0. La decisión de lanzamiento queda registrada junto a la evidencia. Las mediciones de latencia incluyen el trabajo de entrada que corresponda a cada caso y distinguen arranque en frío de ejecución en caliente.

| Control | Evidencia mínima |
|---|---|
| **Autonomía offline** | Tras instalar, verificar entradas de Capa 0 y de Capa 1, acceder a bóveda, checklist, historial y bitácora sin conexión. Probar Capa 2 también offline después de preparar su paquete. Verificar que el historial persiste tras reiniciar. |
| **Precisión y abstención** | Objetivo inicial para texto de **≤1 % de falsas alertas y ≥80 % de detección observadas por idioma** en el conjunto retenido. Para notas de voz del canal objetivo, **≤2 % de falsos avisos y ≥70 % de detección observadas** como punto inicial. Publicar tamaño de muestra, intervalos y proporción de «No concluyente» por idioma y canal. Contar las abstenciones de muestras fraudulentas o sintéticas como no detectadas para impedir que inflen el resultado. Habilitar avisos concluyentes solo donde se valida el criterio. |
| **Latencia y memoria** | Iniciar con p95 de **≤10 ms** para reglas sobre texto acotado de hasta 4 KiB, **≤300 ms** de verificación local de texto en frío y **≤2 s** para analizar un tramo de audio de 4 s a partir de una muestra representativa. Reportar decodificación, procesamiento por tramo y tiempo del clip completo. Para Capa 2, medir primer token, tiempo total y pico incremental de RAM, usando **650 MB** como presupuesto inicial. |
| **Batería y ejecución nativa** | Correr el mismo lote de notificaciones con escudo activado y desactivado, bajo las mismas condiciones, y registrar el diferencial por dispositivo. Medir además texto, audio y Capa 2 por lote. La traza confirma que la recepción automática no arranca Hermes ni ejecuta Capa 2. [Power Profiler de Android](https://developer.android.com/studio/profile/power-profiler) · [Power Profiler de Apple](https://developer.apple.com/documentation/xcode/measuring-your-app-s-power-use-with-power-profiler) |
| **Privacidad y seguridad** | Comprobar que los archivos de la bóveda, la bandeja y los casos se sujetan a su política de acceso, retención y respaldo. Hacer pruebas de tráfico en instalación limpia, verificación local y consulta explícita. Confirmar los términos aplicables a la cuenta de Agnes antes de habilitar producción. Hacer coincidir declaraciones de tienda y comportamiento observado. |
| **Trato de la incertidumbre** | En la UI, avisos, historial y voz de producto, distinguir «Riesgo detectado», «Sin señales detectadas» y «No concluyente». Mostrar que el resultado de voz estima señales de síntesis. La confirmación de identidad depende de una verificación por un canal conocido. |

## Orden de integración

**Secuencia base** · H0 → H1 → H3 → H4/H5. H2 puede avanzar después del contrato local del H1. Los conjuntos de evaluación, la compatibilidad de archivos compartidos y la revisión de licencias empiezan en H0. H6 y H7 se incorporan cuando el caso local ya funciona. H8 requiere la verificación de H2 a H7 y H9 parte de una beta aprobada.

La entrega de un hito incluye **un build o artefacto identificable, pasos de reproducción y resultados esperados y observados**. Las aprobaciones de las fases de diseño quedan registradas en el plan. La implementación empieza por H0.
