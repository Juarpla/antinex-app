export const audioEn = {
  mode: 'Audio',
  file: 'Imported audio',
  layer: 'Voice · AASIST-L',
  pick: 'Choose and check audio',
  hint: 'Choose a file on this device or share it with Antinex. The experimental check looks for signs of synthetic speech in the first 4 seconds. It cannot verify who is speaking.',
  formats: 'Opus (Ogg) or WAV (16 or 48 kHz) · 4–30 seconds · Up to 8 MB',
  error: 'Couldn’t read the file. Choose a local copy up to 8 MB.',
  retry: 'Try a complete recording with clear speech from the start.',
  reasons: {
    audioHigh:
      'The first 4 seconds resemble synthetic speech. Compression can cause the same signal in a real voice.',
    audioLow:
      'The first 4 seconds show few signs of synthesis. A cloned voice can still go undetected.',
    audioUnsure:
      'The first 4 seconds do not give a clear signal about synthetic speech.',
    audioShort: 'This recording is too short to analyze.',
    audioLong: 'This recording exceeds the analysis limit.',
    audioQuiet: 'There is too little clear speech in the first 4 seconds.',
    audioUnsupported: 'This audio format is not supported.',
    audioCorrupt: 'The recording is damaged or incomplete.',
    audioUnavailable:
      'The local voice model could not be verified or loaded. Update Antinex and try again.',
  },
};
export const audioEs: typeof audioEn = {
  mode: 'Audio',
  file: 'Audio importado',
  layer: 'Voz · AASIST-L',
  pick: 'Elegir y analizar audio',
  hint: 'Elige un archivo del dispositivo o compártelo con Antinex. Este análisis experimental busca señales de voz sintética en los primeros 4 segundos. No identifica a la persona que habla.',
  formats: 'Opus (Ogg) o WAV (16 o 48 kHz) · 4 a 30 segundos · Hasta 8 MB',
  error: 'No se pudo leer el archivo. Elige una copia local de hasta 8 MB.',
  retry: 'Prueba con una grabación completa con voz clara desde el inicio.',
  reasons: {
    audioHigh:
      'Los primeros 4 segundos se parecen a una voz sintética. La compresión puede producir la misma señal en una voz real.',
    audioLow:
      'Hay pocos indicios de síntesis en los primeros 4 segundos. Una voz clonada podría pasar inadvertida.',
    audioUnsure:
      'Los primeros 4 segundos no permiten distinguir si la voz es sintética.',
    audioShort: 'La grabación es demasiado breve para analizarla.',
    audioLong: 'La grabación supera el límite de análisis.',
    audioQuiet: 'Hay muy poca voz clara en los primeros 4 segundos.',
    audioUnsupported: 'Este formato de audio no es compatible.',
    audioCorrupt: 'La grabación está dañada o incompleta.',
    audioUnavailable:
      'No se pudo verificar o cargar el modelo local de voz. Actualiza Antinex y vuelve a intentarlo.',
  },
};
