#pragma once
#include <string>
#include <vector>

namespace guidance {
using std::string;
struct Plan {
  string observation;
  std::vector<string> limits, steps;
};

// Only saved reason codes cross this boundary, never a user's message or vault data.
// Each clause must be valid for the entire family of observations it accompanies.
inline Plan plan(const string& reason, bool es) {
  static const std::pair<const char*, const char*> facts[] = {
      {"ip", "The link uses a numeric address."},
      {"http", "The link uses unencrypted HTTP."},
      {"userinfo", "The link has text before the @ sign."},
      {"encoded", "The domain uses encoded characters."},
      {"short", "A short link hides the destination."},
      {"partial", "Only a partial link was available."},
      {"none", "No structural warning was found in the link."},
      {"unreadable", "No complete link was visible."},
      {"textHigh", "Wording resembles scam examples."},
      {"textLow", "Wording resembles few scam examples."},
      {"textUnsure", "The message resembles both genuine and fraudulent examples."},
      {"textLimited", "Not enough recognizable text."},
      {"textUnavailable", "The text check could not run."},
      {"audioHigh", "The first 4 seconds resemble synthetic speech."},
      {"audioLow", "Few signs of synthesis in the first 4 seconds."},
      {"audioUnsure", "The voice signal was ambiguous."},
      {"audio", "No voice check was performed."},
      {"audioShort", "The clip was too short."},
      {"audioLong", "The clip was too long."},
      {"audioQuiet", "Insufficient clear speech."},
      {"audioUnsupported", "Unsupported audio format."},
      {"audioCorrupt", "Incomplete or damaged audio."},
      {"audioUnavailable", "The voice check could not run."},
      {"outage", "The user wants to prepare for an internet outage."}};
  Plan p;
  for (const auto& f : facts)
    if (reason == f.first) p.observation = f.second;
  if (p.observation.empty()) return p;
  auto limit = [&](const char* en, const char* sp) { p.limits.emplace_back(es ? sp : en); };
  auto step = [&](const char* en, const char* sp) { p.steps.emplace_back(es ? sp : en); };
  if (reason == "outage") {
    limit("A network outage can cut off access to online contacts.",
          "Durante un corte podrías perder acceso a tus contactos en línea.");
    limit("You may need to reach family without internet access.",
          "Podrías necesitar comunicarte con tu familia sin internet.");
    step(
        "Save a trusted contact in the vault and check that you can find it in airplane mode.",
        "Guarda un contacto de confianza en la bóveda y comprueba que puedes verlo en modo avión.");
    step("Agree on a meeting place with your family and keep the address in the vault.",
         "Acuerda un punto de encuentro con tu familia y guarda la dirección en la bóveda.");
    return p;
  }
  if (reason.rfind("audio", 0) == 0) {
    limit("The recording alone cannot verify the speaker’s identity.",
          "La grabación por sí sola no permite confirmar quién habla.");
    limit("A familiar voice can be imitated, so the caller’s identity is still uncertain.",
          "Una voz conocida puede imitarse y la identidad de quien habla sigue sin confirmarse.");
    if (reason == "audioHigh" || reason == "audioUnsure")
      limit("Compression can distort a genuine voice, so this signal cannot prove cloning.",
            "La compresión puede distorsionar una voz real, así que esta señal no demuestra que "
            "sea un clon.");
    step("If someone asks for money, pause and call them using a saved number.",
         "Si te piden dinero, espera y llama a esa persona a un número que ya tengas guardado.");
    step("Use another channel to ask for the family safe word without revealing it first.",
         "Pide la palabra clave familiar por otro medio sin decirla tú primero.");
  } else if (reason.rfind("text", 0) == 0 || reason == "unreadable") {
    limit("The wording alone cannot verify who sent the message.",
          "La redacción por sí sola no permite verificar quién envió el mensaje.");
    limit("Even a convincing message can come from an impostor.",
          "Incluso un mensaje convincente podría venir de un impostor.");
    step("If asked for a code, keep it private and check the request in the official app.",
         "Si te piden un código, no lo compartas y revisa la solicitud en la app oficial.");
    step("Start a separate conversation using a contact you already trust before taking action.",
         "Antes de actuar, inicia otra conversación con un contacto que ya conozcas.");
  } else {
    limit("A link’s appearance cannot prove who controls the site.",
          "El aspecto del enlace no permite confirmar quién controla el sitio.");
    limit("This check did not visit the site, so its contents remain unverified.",
          "Esta revisión no abrió el sitio, por lo que su contenido sigue sin verificarse.");
    if (reason == "http")
      limit("HTTP can expose information in transit, even if the page looks familiar.",
            "HTTP puede exponer datos durante la transmisión aunque la página resulte familiar.");
    if (reason == "short" || reason == "partial")
      limit("The final destination is still unknown.", "El destino final sigue sin conocerse.");
    step("Open the official app directly to check for the same request.",
         "Abre directamente la app oficial para comprobar si aparece la misma solicitud.");
    step("Use a trusted bookmark instead of entering personal details through this link.",
         "Usa un marcador de confianza y evita ingresar datos personales desde este enlace.");
  }
  return p;
}
}  // namespace guidance
