import { cpSync, existsSync, mkdirSync, readFileSync, writeFileSync, rmSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { spawnSync } from "node:child_process";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const target = process.argv[2] ?? "all";

function compile() {
  const result = spawnSync(
    "npx",
    ["tsc", "-p", "tsconfig.build.json", "--pretty", "false"],
    { cwd: root, stdio: "inherit" },
  );
  if (result.status !== 0) {
    process.exit(result.status ?? 1);
  }
}

function pack(name, manifestName) {
  const out = join(root, "dist", name);
  rmSync(out, { recursive: true, force: true });
  mkdirSync(out, { recursive: true });
  for (const name of [
    "background.js",
    "content.js",
    "forms.js",
    "i18n.js",
    "native.js",
    "origin.js",
    "popup.js",
  ]) {
    const compiled = join(root, "dist/tmp/src", name);
    const flat = join(root, "dist/tmp", name);
    cpSync(existsSync(compiled) ? compiled : flat, join(out, name));
  }
  cpSync(join(root, "popup.html"), join(out, "popup.html"));
  cpSync(join(root, "popup.css"), join(out, "popup.css"));
  writeFileSync(join(out, "manifest.json"), readFileSync(join(root, manifestName)));
}

compile();
if (target === "chrome" || target === "all") {
  pack("chrome", "manifest.chrome.json");
}
if (target === "firefox" || target === "all") {
  pack("firefox", "manifest.firefox.json");
}
