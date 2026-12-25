import { detectLocale, t } from "./i18n.js";
import type { NativeResponse } from "./native.js";

const locale = detectLocale();
document.documentElement.lang = locale;
document.documentElement.dataset.theme = matchMedia("(prefers-color-scheme: light)").matches
  ? "light"
  : "dark";

const lockedEl = document.getElementById("locked")!;
const appEl = document.getElementById("app")!;
const listEl = document.getElementById("list")!;
const searchEl = document.getElementById("search") as HTMLInputElement;
const emptyEl = document.getElementById("empty")!;

lockedEl.textContent = t(locale, "locked");
searchEl.placeholder = t(locale, "search");
emptyEl.textContent = t(locale, "empty");

function send(message: unknown): Promise<NativeResponse> {
  return chrome.runtime.sendMessage(message) as Promise<NativeResponse>;
}

async function activeOrigin(): Promise<string> {
  const tabs = await chrome.tabs.query({ active: true, currentWindow: true });
  const url = tabs[0]?.url ?? "";
  try {
    return new URL(url).origin;
  } catch {
    return "";
  }
}

function ring(seconds: number, period: number): string {
  const pct = Math.max(0, Math.min(1, seconds / Math.max(period, 1)));
  return `${Math.round(pct * 360)}`;
}

async function render(logins: NonNullable<NativeResponse["logins"]>, origin: string): Promise<void> {
  listEl.replaceChildren();
  emptyEl.hidden = logins.length > 0;
  for (const login of logins) {
    const card = document.createElement("article");
    card.className = "card";
    const title = document.createElement("h2");
    title.textContent = login.title || login.username;
    const user = document.createElement("p");
    user.textContent = login.username;
    const actions = document.createElement("div");
    actions.className = "actions";
    const fill = document.createElement("button");
    fill.textContent = t(locale, "fill");
    fill.addEventListener("click", () => {
      void chrome.tabs.query({ active: true, currentWindow: true }).then((tabs) => {
        const tabId = tabs[0]?.id;
        if (tabId !== undefined) {
          void chrome.tabs.sendMessage(tabId, { action: "fill_active", id: login.id });
        }
      });
    });
    const copyUser = document.createElement("button");
    copyUser.textContent = t(locale, "copyUser");
    copyUser.addEventListener("click", () => {
      void navigator.clipboard.writeText(login.username);
    });
    const copyPass = document.createElement("button");
    copyPass.textContent = t(locale, "copyPass");
    copyPass.addEventListener("click", () => {
      void send({ action: "fill", id: login.id, origin }).then((filled) => {
        if (filled.password) {
          void navigator.clipboard.writeText(filled.password);
        }
      });
    });
    actions.append(fill, copyUser, copyPass);
    if (login.has_totp) {
      const totpBtn = document.createElement("button");
      totpBtn.className = "totp";
      const refresh = async () => {
        const totp = await send({ action: "get_totp", id: login.id, origin });
        if (totp.status === "ok" && totp.code) {
          totpBtn.textContent = `${t(locale, "copyTotp")} ${totp.code} · ${totp.seconds_remaining ?? 0}s`;
          totpBtn.style.setProperty("--ring", ring(totp.seconds_remaining ?? 0, totp.period ?? 30));
        }
      };
      totpBtn.addEventListener("click", () => {
        void send({ action: "get_totp", id: login.id, origin }).then((totp) => {
          if (totp.code) {
            void navigator.clipboard.writeText(totp.code);
          }
        });
      });
      void refresh();
      actions.append(totpBtn);
    }
    card.append(title, user, actions);
    listEl.append(card);
  }
}

async function boot(): Promise<void> {
  const status = await send({ action: "status" });
  if (status.status !== "unlocked") {
    lockedEl.hidden = false;
    appEl.hidden = true;
    return;
  }
  lockedEl.hidden = true;
  appEl.hidden = false;
  const vaultName = document.getElementById("vault-name");
  if (vaultName) {
    vaultName.textContent = status.vault_name ?? "";
  }
  const origin = await activeOrigin();
  const matched = await send({ action: "match_origin", origin });
  await render(matched.logins ?? [], origin);
  searchEl.addEventListener("input", () => {
    const query = searchEl.value.trim();
    if (!query) {
      void send({ action: "match_origin", origin }).then((next) => render(next.logins ?? [], origin));
      return;
    }
    void send({ action: "search", query }).then((next) => render(next.logins ?? [], origin));
  });
}

void boot();
