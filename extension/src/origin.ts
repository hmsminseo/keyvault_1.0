const MULTI_SUFFIXES = new Set([
  "co.uk",
  "org.uk",
  "ac.uk",
  "gov.uk",
  "co.jp",
  "com.au",
  "net.au",
  "co.kr",
  "or.kr",
  "com.br",
  "com.cn",
]);

export function hostFromOrigin(origin: string): string {
  const trimmed = origin.trim();
  if (!trimmed) {
    return "";
  }
  try {
    const url = trimmed.includes("://") ? new URL(trimmed) : new URL(`https://${trimmed}`);
    return url.hostname.replace(/\.$/, "").toLowerCase();
  } catch {
    return trimmed.split("/")[0]?.split(":")[0]?.toLowerCase() ?? "";
  }
}

export function registrableDomain(host: string): string | null {
  const labels = host.split(".").filter(Boolean);
  if (labels.length === 0) {
    return null;
  }
  if (labels.every((label) => /^\d+$/.test(label)) && labels.length === 4) {
    return host;
  }
  if (labels.length === 1) {
    return labels[0] ?? null;
  }
  const lastTwo = labels.slice(-2).join(".");
  if (MULTI_SUFFIXES.has(lastTwo) && labels.length >= 3) {
    return labels.slice(-3).join(".");
  }
  return lastTwo;
}

/** Strict eTLD+1 match. Look-alike hosts such as example.com.evil.test fail. */
export function originsMatch(pageOrigin: string, savedUrl: string): boolean {
  const page = registrableDomain(hostFromOrigin(pageOrigin));
  const saved = registrableDomain(hostFromOrigin(savedUrl));
  return page !== null && saved !== null && page === saved;
}
