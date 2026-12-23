import { detectLoginForm, fillLogin } from "./forms.js";
import { detectLocale, t } from "./i18n.js";
import type { NativeResponse } from "./native.js";

const locale = detectLocale();

function send(message: unknown): Promise<NativeResponse> {
  return chrome.runtime.sendMessage(message) as Promise<NativeResponse>;
}

async function fillFromVault(id: string): Promise<void> {
  const origin = location.origin;
  const filled = await send({ action: "fill", id, origin });
  if (filled.status !== "ok" || !filled.password) {
    return;
  }
  fillLogin(detectLoginForm(), filled.username ?? "", filled.password);
  if (filled.auto_copy_totp && filled.has_totp) {
    const totp = await send({ action: "get_totp", id, origin });
    if (totp.status === "ok" && totp.code) {
      await navigator.clipboard.writeText(totp.code);
    }
  }
}

function banner(kind: "save" | "update", username: string, password: string): void {
  if (document.getElementById("keyvault-save-banner")) {
    return;
  }
  const bar = document.createElement("div");
  bar.id = "keyvault-save-banner";
  bar.setAttribute(
    "style",
    "position:fixed;bottom:16px;right:16px;z-index:2147483647;background:#101012;color:#fff;padding:12px 14px;border-radius:14px;font:14px sans-serif;box-shadow:0 8px 24px rgba(0,0,0,.35);display:flex;gap:8px;align-items:center",
  );
  const label = document.createElement("span");
  label.textContent = kind === "update" ? t(locale, "update") : t(locale, "save");
  const save = document.createElement("button");
  save.textContent = kind === "update" ? t(locale, "update") : t(locale, "save");
  const dismiss = document.createElement("button");
  dismiss.textContent = t(locale, "dismiss");
  save.addEventListener("click", () => {
    void send({
      action: "save_or_update_login",
      origin: location.origin,
      title: location.hostname,
      username,
      password,
    });
    bar.remove();
  });
  dismiss.addEventListener("click", () => bar.remove());
  bar.append(label, save, dismiss);
  document.documentElement.append(bar);
}

document.addEventListener(
  "submit",
  (event) => {
    const form = event.target;
    if (!(form instanceof HTMLFormElement)) {
      return;
    }
    const fields = detectLoginForm(form);
    if (!fields.password?.value) {
      return;
    }
    banner("save", fields.username?.value ?? "", fields.password.value);
  },
  true,
);

chrome.runtime.onMessage.addListener((message: { action?: string; id?: string }) => {
  if (message.action === "fill_active" && message.id) {
    void fillFromVault(message.id);
  }
});
