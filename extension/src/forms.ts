export type LoginFields = {
  username: HTMLInputElement | null;
  password: HTMLInputElement | null;
};

function visible(input: HTMLInputElement): boolean {
  if (input.disabled || input.readOnly || input.type === "hidden") {
    return false;
  }
  const style = input.ownerDocument.defaultView?.getComputedStyle(input);
  if (style && (style.display === "none" || style.visibility === "hidden")) {
    return false;
  }
  return true;
}

export function looksLikeUsername(meta: {
  type?: string;
  name?: string;
  id?: string;
  autocomplete?: string;
  placeholder?: string;
}): boolean {
  const type = (meta.type || "text").toLowerCase();
  if (type === "email") {
    return true;
  }
  if (type !== "text" && type !== "tel" && type !== "url") {
    return false;
  }
  const hay = `${meta.name ?? ""} ${meta.id ?? ""} ${meta.autocomplete ?? ""} ${meta.placeholder ?? ""}`.toLowerCase();
  return (
    hay.includes("user") ||
    hay.includes("email") ||
    hay.includes("login") ||
    meta.autocomplete === "username"
  );
}

function inputLooksLikeUsername(input: HTMLInputElement): boolean {
  return looksLikeUsername({
    type: input.type,
    name: input.name,
    id: input.id,
    autocomplete: input.autocomplete,
    placeholder: input.placeholder,
  });
}

export function detectLoginForm(root: ParentNode = document): LoginFields {
  const passwords = Array.from(root.querySelectorAll("input")).filter(
    (node): node is HTMLInputElement =>
      node instanceof HTMLInputElement && node.type === "password" && visible(node),
  );
  const password = passwords[0] ?? null;
  if (!password) {
    return { username: null, password: null };
  }
  const scope = password.form ?? root;
  const candidates = Array.from(scope.querySelectorAll("input")).filter(
    (node): node is HTMLInputElement =>
      node instanceof HTMLInputElement && visible(node) && inputLooksLikeUsername(node),
  );
  return { username: candidates[0] ?? null, password };
}

export function fillLogin(
  fields: LoginFields,
  username: string,
  password: string,
): boolean {
  if (!fields.password) {
    return false;
  }
  if (fields.username && username) {
    setNativeValue(fields.username, username);
  }
  setNativeValue(fields.password, password);
  return true;
}

export function setNativeValue(input: HTMLInputElement, value: string): void {
  const proto = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value");
  proto?.set?.call(input, value);
  input.dispatchEvent(new Event("input", { bubbles: true }));
  input.dispatchEvent(new Event("change", { bubbles: true }));
}
