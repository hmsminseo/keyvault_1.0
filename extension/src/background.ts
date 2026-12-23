import { sendNative, type NativeRequest, type NativeResponse } from "./native.js";

chrome.runtime.onMessage.addListener(
  (message: NativeRequest, _sender, sendResponse: (response: NativeResponse) => void) => {
    void sendNative(message).then(sendResponse);
    return true;
  },
);
