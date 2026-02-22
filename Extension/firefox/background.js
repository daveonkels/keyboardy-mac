// Keyboardy Firefox Background Script (MV2 persistent background page)
// Connects native messaging port and forwards click messages.

"use strict";

const NATIVE_HOST = "com.keyboardy.nativehost";

let port = null;

function ensurePort() {
  if (!port) {
    try {
      port = browser.runtime.connectNative(NATIVE_HOST);
      port.onDisconnect.addListener((p) => {
        if (p.error) {
          console.warn("Keyboardy native host disconnected:", p.error.message);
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

browser.runtime.onMessage.addListener((msg, sender) => {
  if (msg.type === "click") {
    const p = ensurePort();
    if (p) {
      p.postMessage(msg);
    }
  }
});
