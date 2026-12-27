# fastText de Antinex · H4

Modelo supervisado binario para **señales experimentales de estafa** en mensajes breves en inglés y español. Es una prueba de integración. No identifica autoría por IA, no verifica remitentes ni determina si una persona es confiable.

## Datos y decisión de lanzamiento

Los [126 ejemplos de entrenamiento](train.tsv) y los [80 de evaluación](../evaluation/heldout.tsv) son fragmentos sintéticos creados para este proyecto, sin mensajes privados ni corpus de terceros. Cada fila contiene un par bilingüe, una familia de escenarios y una etiqueta. Las filas del mismo escenario están juntas. Hay 12 familias de entrenamiento y 10 de evaluación. El programa rechaza familias o mensajes normalizados comunes entre las dos particiones. Las muestras legítimas de evaluación incluyen advertencias sobre fraude, urgencias, premios y pagos. No se entrenó con el conjunto retenido.

**Los avisos concluyentes del clasificador están desactivados en ambos idiomas.** El objetivo del [roadmap](../../docs/plan-mvp.md) es detectar al menos el 80 % de fraudes con un máximo del 1 % de falsos positivos por idioma. La evaluación es de texto plano sintético. No mide el rendimiento en conversaciones reales, SMS, WhatsApp ni notificaciones de una población representativa. Las traducciones emparejadas y las familias de texto introducen correlación. Los intervalos de Wilson del 95 % son descriptivos, sin corrección por agrupación.

| Idioma | Detección | Falsos positivos | Abstención |
| --- | --- | --- | --- |
| Inglés | 13/20 · 65 % [43,29–81,88] | 0/20 · 0 % [0–16,11] | 11/40 · 27,5 % [16,11–42,84] |
| Español | 16/20 · 80 % [58,40–91,93] | 1/20 · 5 % [0,89–23,61] | 10/40 · 25 % [14,19–40,19] |

Se cuenta como detección únicamente una señal alta en un ejemplo marcado como fraude. Las abstenciones ante fraude cuentan como omisiones. Los falsos positivos son señales altas en mensajes legítimos, aunque el sistema no publique avisos. Las métricas corresponden al clasificador aislado. Una señal determinista de enlace puede tener prioridad en la aplicación.

Para validar una versión de producción hacen falta mensajes reales autorizados y desidentificados de cada canal e idioma. Separa campañas, traducciones y variantes antes del entrenamiento. Ajusta los umbrales con una partición de desarrollo y reserva una evaluación final independiente. Mantén bloqueados los avisos de cada idioma hasta validar sus criterios y revisar los errores.

## Contrato local

1. El campo de mensaje admite hasta 8192 bytes UTF-8. La Capa 0 conserva prioridad ante señales de URL, formatos parciales o un enlace válido aislado. El modo de enlace sigue usando la validación estricta de H1.
2. [TextEngine.cc](../../shared/text/TextEngine.cc) aplica el mismo preprocesamiento en entrenamiento, evaluación y ejecución. Convierte a minúsculas, simplifica vocales acentuadas y ñ, elimina URLs HTTP(S), convierte caracteres ajenos a a–z en separadores y compacta espacios. Los números y la puntuación no participan. Se pierde información en otros alfabetos y en algunos nombres propios.
3. Debe haber al menos tres palabras del vocabulario y una cobertura mínima del 50 %. En otro caso devuelve `textLimited`. El modelo es bilingüe y no infiere el idioma a partir de los ajustes del teléfono.
4. La puntuación de la etiqueta `risk` es interna y no está calibrada como probabilidad. Una puntuación ≥0,85 produce `textHigh`, ≤0,15 produce `textLow` y el intervalo intermedio produce `textUnsure`. Ante un artefacto ausente o con SHA-256 incorrecto se devuelve `textUnavailable`. Los dos sistemas verifican el [manifiesto](../../shared/models/text.json) antes de pasar los bytes al lector de fastText. Solo se aceptan recursos empaquetados en la aplicación.
5. El modelo se carga para la operación y el objeto de inferencia se destruye al terminar. Android usa JNI en una biblioteca separada de React Native. Swift usa la interfaz C directamente. La versión se registra junto a la de las reglas. El texto, el vector y la puntuación no se escriben en el historial.

## Compilación y evaluación reproducibles

Desde la raíz del proyecto, con Python 3, Bash y un compilador C++17. Los comandos no descargan datos. Se incluye [fastText 0.9.2](../../third_party/fasttext/ORIGIN.md) bajo su [licencia MIT](../../third_party/fasttext/LICENSE), también incluida en los paquetes móviles. El flujo sigue el [entrenamiento supervisado y la cuantización de fastText](https://fasttext.cc/docs/en/supervised-tutorial.html).

```bash
work="$(mktemp -d)"
ml/text/compile.sh "$work"
python3 ml/text/train.py "$work" > "$work/results.json"
cmp "$work/antinex.ftz" shared/models/antinex.ftz
```

[Resultados](../evaluation/results.json) contiene hiperparámetros, hashes de los datos y modelos, intervalos y comparación. El modelo original ocupa 833 816 bytes y el cuantizado 144 740 bytes. En este equipo, dos entrenamientos independientes produjeron los mismos archivos. La biblioteca estándar y el compilador pueden afectar la reproducción binaria en otros entornos.

Se exige al menos un 95 % de coincidencia de decisiones, ningún falso positivo adicional y una caída máxima de cinco puntos porcentuales en detección por idioma tras cuantizar. Coincidieron 80/80 decisiones. La diferencia absoluta media de puntuación fue 0,001486 incluyendo las abstenciones por cobertura con el mismo valor centinela en ambos modelos.

El comando `python3 ml/text/train.py "$work" --publish` reemplaza el modelo local, su manifiesto y el informe solo si pasa la comparación. No publica en internet ni cambia la política de alertas. El archivo original sin cuantizar se conserva solo en el directorio de trabajo.
