---
name: Antinex
description: Verificación local de enlaces en una interfaz de grafito, titanio y luz azul.
colors:
  bg: "#101720"
  surface: "#1a2734"
  bar: "#1b2835"
  ink: "#ecf4fc"
  muted: "#b1c3d6"
  line: "#34495e"
  blue: "#9cc5ff"
  action: "#2864bb"
  green: "#9bdbbf"
  amber: "#ffd0a4"
  steel: "#172838"
  silver: "#c8d8e6"
  white: "#ffffff"
typography:
  title: {fontFamily: "system-ui", fontSize: "27px", fontWeight: 700, letterSpacing: "-0.7px"}
  brand: {fontFamily: "system-ui", fontSize: "20px", fontWeight: 800, letterSpacing: "-0.6px"}
  actionText: {fontFamily: "system-ui", fontSize: "17px", fontWeight: 700}
  input: {fontFamily: "system-ui", fontSize: "17px"}
  heading: {fontFamily: "system-ui", fontSize: "16px", fontWeight: 700}
  face: {fontFamily: "system-ui", fontSize: "16px", fontWeight: 800, lineHeight: "20px", letterSpacing: "-0.5px"}
  link: {fontFamily: "system-ui", fontSize: "16px", fontWeight: 600}
  label: {fontFamily: "system-ui", fontSize: "15px"}
  note: {fontFamily: "system-ui", fontSize: "15px", lineHeight: "21px"}
  explanation: {fontFamily: "system-ui", fontSize: "14px", lineHeight: "19px"}
  small: {fontFamily: "system-ui", fontSize: "13px"}
  tabText: {fontFamily: "system-ui", fontSize: "12px"}
rounded:
  lock: "8px"
  view: "9px"
  group: "12px"
spacing:
  condensed: "4px"
  field: "8px"
  row: "10px"
  group: "14px"
  body: "16px"
components:
  action:
    backgroundColor: "{colors.action}"
    textColor: "{colors.white}"
    typography: "{typography.actionText}"
    rounded: "{rounded.group}"
    padding: "12px 16px"
  retry:
    textColor: "{colors.blue}"
    typography: "{typography.link}"
  input:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    typography: "{typography.input}"
    rounded: "{rounded.group}"
    padding: "{spacing.group}"
  group:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.group}"
    padding: "{spacing.group}"
  group-condensed:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.group}"
    padding: "9px 12px"
  vault-shortcut:
    backgroundColor: "{colors.silver}"
    textColor: "{colors.steel}"
    typography: "{typography.heading}"
    rounded: "{rounded.group}"
    padding: "9px"
  tab:
    backgroundColor: "{colors.bar}"
    textColor: "{colors.muted}"
    typography: "{typography.tabText}"
    padding: "7px 0"
  tab-selected:
    textColor: "{colors.blue}"
  close:
    textColor: "{colors.ink}"
    width: "48px"
---

# Design System: Antinex

## Overview

**Creative North Star: "El escudo de titanio"**

El escudo iluminado enmarca el estado actual de la verificación. La leyenda explica qué se puede hacer sin internet. El metal reaparece en el acceso a la bóveda, donde una línea de texto aclara su disponibilidad.

El resto de la interfaz usa grafito, texto claro y divisores finos. Al abrir un resultado, la persona ve la misma señal que en el historial y puede leer el motivo y el siguiente paso por separado.

**Key Characteristics**

- Escudo con estado legible incluso al ampliar el texto.
- Franja plateada para la bóveda y botón azul para verificar.
- Señales de riesgo acompañadas de icono, texto y una acción concreta.

## Colors

El azul distingue las acciones sobre el grafito. El verde y el ámbar destacan estados concretos.

### Primary

- **Azul de acción** (`action`) con **blanco** (`white`) para el botón principal y su icono.
- **Azul claro** (`blue`) para la selección, los enlaces, el foco del campo y el resultado no concluyente.

### Secondary

- **Verde menta** (`green`) para la disponibilidad de las reglas y los resultados sin señales detectadas.
- **Ámbar** (`amber`) para la pausa, los errores y los riesgos detectados.

### Neutral

- **Grafito** (`bg`), **pizarra** (`surface`) y **grafito de barra** (`bar`) separan el fondo, los grupos y la navegación.
- **Hielo** (`ink`) para la lectura principal, **gris azulado** (`muted`) para las notas y **azul grisáceo** (`line`) para las divisiones.
- **Acero** (`steel`) para el título de la bóveda sobre **plata** (`silver`), el fondo base de su degradado.

### Named Rules

**The Consistent Verdict Rule.** Al abrir un caso, conserva el icono, el color y el texto del resultado que aparecieron en el historial.

## Typography

La familia del sistema operativo se aplica a toda la interfaz. Los valores en px de la cabecera representan unidades lógicas de React Native a escala de texto normal. Los tamaños siguen la función de cada texto, sin una proporción fija entre niveles.

### Hierarchy

- **Título** (`title`) para pantallas, hojas y resultados. Usa `brand` solo para el nombre de Antinex.
- **Acción y entrada** (`actionText`, `input`) comparten tamaño. El peso distingue la acción.
- **Sección** (`heading`), **estado del escudo** (`face`) y **enlace** (`link`) comparten tamaño con tres pesos distintos.
- **Lectura** (`label`, `note`, `explanation`) para filas, explicaciones y leyendas. La leyenda centrada del escudo admite hasta 310 unidades de ancho.
- **Datos auxiliares** (`small`, `tabText`) para fechas, identificadores y destinos. La pestaña seleccionada usa peso 600.

## Layout

La columna desplazable, la acción de inicio y la barra inferior se centran con un ancho máximo de 580. El contenido lleva 16 de margen interior y 14 entre grupos. Inicio reduce la separación a 10. La cabecera ocupa todo el ancho y mide al menos 52 de alto. Las barras quedan dentro del área segura y fuera del desplazamiento.

Las filas usan una separación de 10. Los grupos normales dejan 8 entre elementos y los compactos, 4. Las filas interactivas miden al menos 48 de alto. Las filas informativas de las capas admiten un mínimo de 27 y reservan hasta el 44 % del ancho para el estado alineado a la derecha.

## Elevation & Depth

El fondo se oscurece hacia abajo. Los grupos se distinguen por el cambio de tono y el contorno. La franja de la bóveda cruza un reflejo claro al 56 % de su degradado de 110°. El brillo circular y el metal cepillado forman parte de la imagen del escudo.

**Shadow Vocabulary** La interfaz prescinde de sombras añadidas. La hoja de verificación usa la transición nativa de deslizamiento y aparece sin animación cuando el sistema reduce el movimiento.

## Shapes

Los botones principales, los grupos, el campo y la franja comparten un radio de 12. Dentro de la franja, la placa del icono usa 8 y la indicación «Ver» usa 9. Un borde de una unidad delimita grupos y campos. Las divisiones internas usan `StyleSheet.hairlineWidth`.

## Components

### Escudo

El estado se lee sobre la imagen original de [titanio](mobile/src/ui/shield.png). El lado del emblema sigue el 26 % de la altura de la ventana, entre 210 y 252, con el límite adicional del ancho menos 24. Con escala de fuente superior a 1,12 o lado inferior a 212, el texto pasa debajo y el icono crece de 25 a 36.

En Android, la falta de permiso para notificaciones muestra la pausa y mantiene visible la opción manual sin conexión. El permiso es opcional y esta versión aún limita el análisis a enlaces ingresados por la persona. En iOS la persona inicia la verificación. El aviso de recepción de contenido compartido solo confirma su llegada.

### Acciones y campo

El botón azul ocupa el ancho disponible y mide al menos 50 de alto. La opacidad baja al 68 % durante la pulsación o mientras está deshabilitado. El campo de enlace mide al menos 54 de alto y lleva la etiqueta encima. El borde azul señala el foco. Ante un error, el ámbar sustituye al azul y acompaña una explicación debajo.

Con el campo vacío se deshabilita el análisis. Durante la verificación cambia la etiqueta de la acción y se bloquean la edición, el cierre y el reenvío. El botón de cierre tiene un icono de 24 y un área táctil mínima de 48 por 48.

### Bóveda y grupos

La franja plateada completa abre la bóveda. La leyenda «Próximamente» comunica que el almacenamiento sigue pendiente. Por debajo de 340 de ancho o con escala de fuente de 1,35 en adelante, una flecha sustituye a «Ver».

Las capas y la actividad reciente usan grupos compactos. El historial muestra la fecha local y seis caracteres del identificador. Si no hay casos, una nota explica dónde aparecerán. Si falla la lectura, aparece una alerta con la acción «Reintentar».

### Resultado

La hoja centra un icono de 44, el resultado y la fecha. Dos grupos separan el motivo de la recomendación. El triángulo indica riesgo, la marca de verificación indica ausencia de señales y el signo de interrogación indica un resultado no concluyente. Al guardar, el lector de pantalla anuncia el resultado.

### Navegación

Inicio, Bóveda, Historial y Ajustes comparten el espacio en cuatro partes iguales. Cada destino tiene un icono de 23, una etiqueta visible y una altura mínima de 60. La acción de verificar queda encima de las pestañas en Inicio. En Ajustes, una marca identifica el idioma seleccionado entre inglés de EE. UU. y español de Latinoamérica.

## Do's and Don'ts

### Do

- La explicación junto al escudo indica en ambos idiomas que la verificación funciona sin internet.
- Un resultado no concluyente incluye el motivo y un siguiente paso.
- La fecha y el identificador del caso coinciden en el historial y en el detalle.

### Don't

- «Sin señales detectadas» no garantiza que el enlace sea seguro.
- El permiso de notificaciones no confirma que la revisión automática esté activa.
- El enlace original queda fuera del historial.

### Cuenta opcional en Ajustes

La fila de Cuenta muestra «Invitado» o el proveedor en el extremo derecho. El grupo utiliza los mismos divisores, texto y superficies que Idioma. El acceso se despliega bajo demanda y ofrece ambas opciones con el mismo peso visual. Se explica el uso del correo antes de continuar. Sin conexión, el usuario puede consultar los datos locales y cerrar sesión. Eliminar la cuenta exige confirmación y una nueva autorización. La navegación inferior permanece disponible.
