declare const chrome: {
  runtime: {
    onMessage: {
      addListener: (
        callback: (
          message: never,
          sender: unknown,
          sendResponse: (response?: unknown) => void,
        ) => boolean | void,
      ) => void;
    };
    sendMessage: (message: unknown) => Promise<unknown>;
    connectNative?: (name: string) => {
      postMessage: (message: unknown) => void;
      onMessage: { addListener: (fn: (message: never) => void) => void };
      onDisconnect: { addListener: (fn: () => void) => void };
    };
  };
  tabs: {
    query: (query: { active: boolean; currentWindow: boolean }) => Promise<Array<{ id?: number; url?: string }>>;
    sendMessage: (tabId: number, message: unknown) => Promise<unknown>;
  };
};
