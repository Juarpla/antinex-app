export const textEn = {
  mode: 'Message',
  field: 'Message text',
  placeholder: 'Paste the message here',
  hint: 'Check English or Spanish text offline. This experimental model can miss scams and flag genuine messages.',
  invalid: 'Enter a message of up to 8 KB.',
  analyze: 'Check message',
  layer: 'Text · fastText',
  preview: 'Experimental',
  result: 'Text check',
  next: 'Verify the sender using a number you already know before sending money, codes or personal details.',
  retry:
    'Ask for the full message and check it in English or Spanish. Confirm the sender independently.',
  reasons: {
    textHigh:
      'The wording resembles scam examples. This preliminary signal cannot confirm fraud.',
    textLow:
      'The wording has little resemblance to the scam examples. A convincing scam can still go undetected.',
    textUnsure:
      'The wording overlaps with both genuine and fraudulent examples. There is no clear signal.',
    textLimited:
      'There is too little recognizable English or Spanish text to assess this message.',
    textUnavailable:
      'The local text model could not be verified or loaded. Try again after updating Antinex.',
  },
};
export const textEs: typeof textEn = {
  mode: 'Mensaje',
  field: 'Texto del mensaje',
  placeholder: 'Pega aquí el mensaje',
  hint: 'Revisa texto en inglés o español sin internet. Este modelo experimental puede pasar por alto estafas o marcar mensajes legítimos.',
  invalid: 'Ingresa un mensaje de hasta 8 KB.',
  analyze: 'Analizar mensaje',
  layer: 'Texto · fastText',
  preview: 'Experimental',
  result: 'Análisis de texto',
  next: 'Confirma quién te escribe con un número que ya conozcas antes de enviar dinero, códigos o datos personales.',
  retry:
    'Pide el mensaje completo y revísalo en inglés o español. Verifica al remitente por otro medio.',
  reasons: {
    textHigh:
      'La redacción se parece a ejemplos de estafa. Esta señal preliminar no confirma un fraude.',
    textLow:
      'La redacción se parece poco a los ejemplos de estafa. Un fraude convincente podría pasar inadvertido.',
    textUnsure:
      'El texto comparte rasgos con mensajes legítimos y fraudulentos. La señal es ambigua.',
    textLimited:
      'Hay muy poco texto reconocible en inglés o español para evaluar el mensaje.',
    textUnavailable:
      'No se pudo verificar o cargar el modelo local de texto. Actualiza Antinex y vuelve a intentarlo.',
  },
};
