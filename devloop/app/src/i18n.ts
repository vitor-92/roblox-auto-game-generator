// Interface text. English is the base language; every other language must
// carry exactly the same keys (checked by i18n.test.ts).

export const LANGUAGES = ["en", "es", "pt", "zh"] as const;
export type Language = (typeof LANGUAGES)[number];

const en = {
  "app.tagline": "Build, publish and grow your Roblox games.",
  "app.coreVersion": "Core {version}",
  "app.coreUnavailable": "Core not reachable (running outside the app?)",
  "app.language": "Language",
} as const;

export type MessageKey = keyof typeof en;
type Dictionary = Record<MessageKey, string>;

export const MESSAGES: Record<Language, Dictionary> = {
  en,
  es: {
    "app.tagline": "Crea, publica y haz crecer tus juegos de Roblox.",
    "app.coreVersion": "Núcleo {version}",
    "app.coreUnavailable": "Núcleo no disponible (¿fuera de la app?)",
    "app.language": "Idioma",
  },
  pt: {
    "app.tagline": "Crie, publique e faça crescer seus jogos de Roblox.",
    "app.coreVersion": "Núcleo {version}",
    "app.coreUnavailable": "Núcleo indisponível (fora do app?)",
    "app.language": "Idioma",
  },
  zh: {
    "app.tagline": "构建、发布并发展你的 Roblox 游戏。",
    "app.coreVersion": "核心 {version}",
    "app.coreUnavailable": "无法连接核心（是否在应用外运行？）",
    "app.language": "语言",
  },
};

/** Text for `key` in `language`, with `{name}` placeholders filled from `vars`. */
export function translate(
  language: Language,
  key: MessageKey,
  vars: Record<string, string> = {},
): string {
  const template = MESSAGES[language][key] ?? MESSAGES.en[key];
  return template.replace(/\{(\w+)\}/g, (match, name: string) => vars[name] ?? match);
}

/** Best supported language for a browser locale such as "pt-BR" or "zh-Hans-CN". */
export function pickLanguage(locale: string | undefined): Language {
  const base = (locale ?? "").toLowerCase().split("-")[0];
  return (LANGUAGES as readonly string[]).includes(base) ? (base as Language) : "en";
}
