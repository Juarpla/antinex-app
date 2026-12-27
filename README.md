# Antinex

Aplicación móvil en español e inglés para revisar enlaces, mensajes y notas de voz y preparar una bóveda local para cortes de internet. El análisis de texto y voz es experimental. El resultado local sigue disponible sin red.

- [App y pruebas por hito](mobile/README.md)
- [Plan del MVP](docs/plan-mvp.md)
- [API de segunda opinión](https://github.com/Juarpla/antinex-api)

## Desarrollo móvil

Desde la raíz con Node 24 y el entorno nativo instalado, ejecuta las pruebas de la interfaz.

```sh
cd mobile
npm ci
npm run lint
npx tsc --noEmit
npm test -- --runInBand
```

Para compilar los proyectos nativos, prepara también las dependencias de [audio](ml/audio/README.md) y [asistencia local](ml/assistant/README.md). Las bibliotecas generadas, los modelos descargables y las claves de firma se mantienen fuera de Git. La compilación Android de desarrollo usa firma de depuración y requiere firma de distribución antes de llegar a las tiendas.

## API opcional

La app funciona sin el repositorio de la API. Para probar ambos proyectos desde la misma carpeta, clona la API en el directorio ignorado `backend/`. Cada repositorio tiene su propio historial y su propio remoto.

```sh
git clone https://github.com/Juarpla/antinex-api.git backend
(cd backend && npm ci && npm test)
./scripts/check-contracts.sh
```

El contrato v1 de la app vive en `shared/contracts/`. Al cambiarlo, actualizar también `contracts/` en la API y verificar la paridad con el script. Desplegar antes los cambios compatibles del servidor para que las versiones instaladas de la app sigan funcionando.

La app es gratuita y abre como invitado. El [registro con Google o Apple](mobile/README.md#antinex--cuenta-opcional) se ofrece en Ajustes. Para usar Agnes en un dispositivo, configurar el dominio y la [verificación por instalación](mobile/README.md#verificación-por-instalación). Nunca incluir en la app la clave de Agnes, el token de operador ni credenciales de servicio.
