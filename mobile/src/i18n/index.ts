import { accountEn, accountEs } from './account';
import { reviewEn, reviewEs } from './review';
import { assistantEn, assistantEs } from './assistant';
import { audioEn, audioEs } from './audio';
import { textEn, textEs } from './text';
import { intakeEn, intakeEs } from './intake';
import { vaultEn, vaultEs } from './vault';
import { createContext, useContext } from 'react';

export type Locale = 'en-US' | 'es-419';

const en = {
  home: 'Home',
  vault: 'Vault',
  history: 'History',
  settings: 'Settings',
  device: 'On device',
  manual: 'Manual\nchecks',
  paused: 'Shield\npaused',
  manualNote: 'Check links, messages and audio offline.',
  pausedNote: 'Manual checks work offline.',
  vaultTitle: 'Offline Vault',
  upcoming: 'Coming soon',
  view: 'View',
  safe: vaultEn,
  text: textEn,
  assistant: assistantEn,
  review: reviewEn,
  account: accountEn,
  audio: audioEn,
  ...intakeEn,
  layers: 'Defense layers',
  rules: 'Local rules',
  models: 'Voice analysis',
  help: 'Offline assistance',
  cloud: 'Agnes review',
  ready: 'Available',
  inactive: 'Off',
  recent: 'Recent activity',
  empty: 'Your first check will appear here.',
  language: 'Language',
  coverage: 'Coverage',
  access: 'Notification access',
  granted: 'Allowed',
  denied: 'Off',
  unknown: 'Unknown',
  privacy: 'Local history',
  retained:
    'This device keeps your last 50 results, with their date, source and reason. Original content stays out of history.',
  formTitle: 'Offline check',
  verify: 'Check link, message or audio',
  analyze: 'Analyze link',
  checking: 'Checking…',
  link: 'Link',
  close: 'Close',
  hint: 'Paste a complete link. Antinex checks its structure without opening it or connecting to the internet.',
  invalid:
    'Enter a complete http:// or https:// link with a standard domain or IPv4 address. Use up to 4,096 ASCII characters.',
  error: 'Couldn’t save the check. Check available storage and try again.',
  loadError: 'Couldn’t read local history.',
  retry: 'Try again',
  languageError: 'Couldn’t save language. Try again.',
  title: 'Link check',
  next: 'What to do next',
  saved: 'Saved on this device',
  possible: 'Possible scam',
  weak: 'Weak signal',
  risk: 'Risk detected',
  uncertain: 'Inconclusive',
  clear: 'No signals detected',
  caution:
    'Use the organization’s official app or contact them through a channel you trust.',
  confirm:
    'Confirm the destination with the sender through a channel you trust.',
  limited:
    'These rules can miss scams. Verify the sender before sharing personal information.',
  reasons: {
    ...textEn.reasons,
    ...audioEn.reasons,
    audio:
      'This earlier check did not analyze the voice. Share the audio again.',
    partial:
      'A link was incomplete, unsupported or beyond the local check limit.',
    unreadable:
      'No visible HTTP or HTTPS link was found. This check cannot evaluate the message itself.',
    userinfo: 'Text before the @ sign can disguise the actual destination.',
    ip: 'The link uses a numeric IP address instead of a domain name.',
    http: 'This link uses HTTP. The connection may be unencrypted.',
    encoded:
      'The domain uses encoded characters. Its appearance may be misleading.',
    short: 'A shortened link hides the final destination.',
    none: 'The local rules found no warning signs in the link’s structure.',
    other: 'This rule is unavailable in this version.',
  },
};
export type Copy = typeof en;
const es: Copy = {
  home: 'Inicio',
  vault: 'Bóveda',
  history: 'Historial',
  settings: 'Ajustes',
  device: 'En el dispositivo',
  manual: 'Verificación\nmanual',
  paused: 'Escudo\nen pausa',
  manualNote: 'Revisa enlaces, mensajes y audios sin internet.',
  pausedNote: 'La verificación manual funciona sin internet.',
  vaultTitle: 'Bóveda offline',
  upcoming: 'Próximamente',
  view: 'Ver',
  safe: vaultEs,
  text: textEs,
  assistant: assistantEs,
  review: reviewEs,
  account: accountEs,
  audio: audioEs,
  ...intakeEs,
  layers: 'Capas de defensa',
  rules: 'Reglas locales',
  models: 'Análisis de voz',
  help: 'Asistencia sin conexión',
  cloud: 'Consulta a Agnes',
  ready: 'Disponible',
  inactive: 'Inactiva',
  recent: 'Actividad reciente',
  empty: 'Aquí aparecerá tu primera verificación.',
  language: 'Idioma',
  coverage: 'Cobertura',
  access: 'Acceso a notificaciones',
  granted: 'Permitido',
  denied: 'Desactivado',
  unknown: 'Sin confirmar',
  privacy: 'Historial local',
  retained:
    'Este dispositivo conserva los últimos 50 resultados con fecha, origen y motivo. El contenido original queda fuera del historial.',
  formTitle: 'Verificación local',
  verify: 'Verificar enlace, mensaje o audio',
  analyze: 'Analizar enlace',
  checking: 'Analizando…',
  link: 'Enlace',
  close: 'Cerrar',
  hint: 'Pega el enlace completo. Antinex revisa su estructura sin abrirlo ni conectarse a internet.',
  invalid:
    'Ingresa un enlace http:// o https:// completo con un dominio estándar o una dirección IPv4. Usa hasta 4096 caracteres ASCII.',
  error:
    'No se pudo guardar el resultado. Revisa el espacio disponible y vuelve a intentarlo.',
  loadError: 'No se pudo leer el historial local.',
  retry: 'Reintentar',
  languageError: 'No se pudo guardar el idioma. Inténtalo de nuevo.',
  title: 'Análisis del enlace',
  next: 'Qué hacer ahora',
  saved: 'Guardado en este dispositivo',
  possible: 'Posible estafa',
  weak: 'Señal débil',
  risk: 'Riesgo detectado',
  uncertain: 'No concluyente',
  clear: 'Sin señales detectadas',
  caution:
    'Usa la app oficial de la organización o contáctala por un canal de confianza.',
  confirm:
    'Confirma el destino con quien te envió el enlace por un canal de confianza.',
  limited:
    'Estas reglas pueden pasar por alto una estafa. Confirma el remitente antes de compartir datos personales.',
  reasons: {
    ...textEs.reasons,
    ...audioEs.reasons,
    audio:
      'Esta verificación anterior no analizó la voz. Comparte el audio de nuevo.',
    partial:
      'Hay un enlace incompleto, con un formato no compatible o fuera del límite de revisión.',
    unreadable:
      'No se encontró un enlace HTTP o HTTPS visible. Esta revisión no evalúa el mensaje en sí.',
    userinfo: 'El texto antes de la arroba puede ocultar el destino real.',
    ip: 'El enlace usa una dirección IP numérica en lugar de un nombre de dominio.',
    http: 'El enlace usa HTTP. La conexión podría no estar cifrada.',
    encoded:
      'El dominio usa caracteres codificados. Su apariencia puede ser engañosa.',
    short: 'El enlace acortado oculta el destino final.',
    none: 'Las reglas locales no encontraron señales de alerta en la estructura del enlace.',
    other: 'Esta regla no está disponible en esta versión.',
  },
};

export const strings = { 'en-US': en, 'es-419': es };
export const Language = createContext<Locale>('en-US');
export const useCopy = () => strings[useContext(Language)];
export function defaultLocale(): Locale {
  return Intl.DateTimeFormat().resolvedOptions().locale.startsWith('es')
    ? 'es-419'
    : 'en-US';
}
