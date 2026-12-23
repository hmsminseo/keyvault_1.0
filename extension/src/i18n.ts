export type Locale = "en" | "ko";

const STRINGS = {
  en: {
    title: "Keyvault",
    locked: "Locked — unlock Keyvault Desktop",
    search: "Search logins",
    fill: "Fill",
    copyUser: "Copy username",
    copyPass: "Copy password",
    copyTotp: "Copy code",
    empty: "No matching logins for this site.",
    save: "Save login",
    update: "Update login",
    dismiss: "Dismiss",
  },
  ko: {
    title: "Keyvault",
    locked: "잠김 — Keyvault 데스크톱을 잠금 해제하세요",
    search: "로그인 검색",
    fill: "채우기",
    copyUser: "사용자 이름 복사",
    copyPass: "비밀번호 복사",
    copyTotp: "코드 복사",
    empty: "이 사이트에 맞는 로그인이 없습니다.",
    save: "로그인 저장",
    update: "로그인 업데이트",
    dismiss: "닫기",
  },
} as const;

export function detectLocale(): Locale {
  const lang = (globalThis.navigator?.language ?? "en").toLowerCase();
  return lang.startsWith("ko") ? "ko" : "en";
}

export function t(locale: Locale, key: keyof (typeof STRINGS)["en"]): string {
  return STRINGS[locale][key];
}
