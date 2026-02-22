// Keyboardy Chrome Background Script (MV3 Service Worker)
// Lazily connects native messaging port and forwards click messages.

"use strict";

const NATIVE_HOST = "com.keyboardy.nativehost";

let port = null;

function ensurePort() {
  if (!port) {
    try {
      port = chrome.runtime.connectNative(NATIVE_HOST);
      port.onDisconnect.addListener(() => {
        if (chrome.runtime.lastError) {
          console.warn(
            "Keyboardy native host disconnected:",
            chrome.runtime.lastError.message,
          );
        }
        port = null;
      });
    } catch (e) {
      console.error("Keyboardy: failed to connect native host:", e);
      return null;
    }
  }
  return port;
}

chrome.runtime.onMessage.addListener((msg, sender, sendResponse) => {
  if (msg.type === "click") {
    const p = ensurePort();
    if (p) {
      p.postMessage(msg);
    }
  }
});
