export type NativeRequest = {
  action: string;
  origin?: string;
  query?: string;
  id?: string;
  title?: string;
  username?: string;
  password?: string;
};

export type NativeResponse = {
  status: string;
  error?: string;
  vault_name?: string;
  logins?: Array<{
    id: string;
    title: string;
    username: string;
    has_totp?: boolean;
  }>;
  username?: string;
  password?: string;
  code?: string;
  period?: number;
  seconds_remaining?: number;
  auto_copy_totp?: boolean;
  has_totp?: boolean;
  id?: string;
  updated?: boolean;
};

export const HOST_NAME = "app.keyvault.nmh";

export function encodeNativeMessage(payload: unknown): Uint8Array {
  const json = new TextEncoder().encode(JSON.stringify(payload));
  const frame = new Uint8Array(4 + json.length);
  const view = new DataView(frame.buffer);
  view.setUint32(0, json.length, true);
  frame.set(json, 4);
  return frame;
}

export function decodeNativeMessage(frame: Uint8Array): unknown {
  if (frame.length < 4) {
    throw new Error("short frame");
  }
  const view = new DataView(frame.buffer, frame.byteOffset, frame.byteLength);
  const length = view.getUint32(0, true);
  if (length <= 0 || 4 + length > frame.length) {
    throw new Error("bad frame");
  }
  const json = new TextDecoder().decode(frame.subarray(4, 4 + length));
  return JSON.parse(json) as unknown;
}

type NativePort = {
  postMessage: (message: unknown) => void;
  onMessage: { addListener: (fn: (message: NativeResponse) => void) => void };
  onDisconnect: { addListener: (fn: () => void) => void };
};

function runtimeConnect(): NativePort | null {
  const chromeApi = (globalThis as { chrome?: { runtime?: { connectNative?: (name: string) => NativePort } } }).chrome;
  const browserApi = (globalThis as { browser?: { runtime?: { connectNative?: (name: string) => NativePort } } }).browser;
  const connect = chromeApi?.runtime?.connectNative ?? browserApi?.runtime?.connectNative;
  if (!connect) {
    return null;
  }
  return connect(HOST_NAME);
}

export function sendNative(request: NativeRequest): Promise<NativeResponse> {
  const port = runtimeConnect();
  if (!port) {
    return Promise.resolve({ status: "locked" });
  }
  return new Promise((resolve) => {
    const timer = setTimeout(() => resolve({ status: "locked" }), 4000);
    port.onMessage.addListener((message) => {
      clearTimeout(timer);
      resolve(message ?? { status: "locked" });
    });
    port.onDisconnect.addListener(() => {
      clearTimeout(timer);
      resolve({ status: "locked" });
    });
    port.postMessage(request);
  });
}
