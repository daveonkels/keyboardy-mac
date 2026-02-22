// Keyboardy Content Script — Click Detection
// Shared between Chrome and Firefox extensions.
// Captures click context on interactive elements and sends to background script.

"use strict";

const INTERACTIVE_SELECTORS = [
  "button",
  "a",
  '[role="button"]',
  '[role="menuitem"]',
  '[role="menuitemcheckbox"]',
  '[role="menuitemradio"]',
  '[role="tab"]',
  '[role="link"]',
  '[role="option"]',
  "[data-hotkey]",
  "[data-shortcut]",
  "[accesskey]",
  '[aria-keyshortcuts]',
];

const INTERACTIVE_SELECTOR = INTERACTIVE_SELECTORS.join(",");

const MAX_LABEL_LENGTH = 60;
const MAX_ANCESTOR_WALK = 5;

/**
 * Walk up to MAX_ANCESTOR_WALK ancestors to find the nearest interactive element.
 * Returns the element or null.
 */
function findInteractiveAncestor(el) {
  let current = el;
  for (let i = 0; i < MAX_ANCESTOR_WALK && current; i++) {
    if (current.matches && current.matches(INTERACTIVE_SELECTOR)) {
      return current;
    }
    current = current.parentElement;
  }
  return null;
}

/**
 * Extract the best human-readable label from an element.
 * Priority: aria-label > innerText (single-line, short) > title > alt > value
 * Skips multi-line content (email previews, article text, etc.) since those
 * are page content, not actionable UI labels.
 */
function extractLabel(el) {
  const ariaLabel = el.getAttribute("aria-label");
  if (ariaLabel && ariaLabel.trim()) {
    const trimmed = ariaLabel.trim();
    if (trimmed.length <= MAX_LABEL_LENGTH) return trimmed;
  }

  const innerText = (el.innerText || "").trim();
  if (innerText) {
    // Multi-line text is content, not a UI label — skip it
    if (innerText.includes("\n")) return "";
    if (innerText.length <= MAX_LABEL_LENGTH) return innerText;
  }

  const title = el.getAttribute("title");
  if (title && title.trim()) {
    const trimmed = title.trim();
    if (trimmed.length <= MAX_LABEL_LENGTH && !trimmed.includes("\n"))
      return trimmed;
  }

  const alt = el.getAttribute("alt");
  if (alt && alt.trim()) return alt.trim().slice(0, MAX_LABEL_LENGTH);

  const value = el.getAttribute("value");
  if (value && value.trim()) return value.trim().slice(0, MAX_LABEL_LENGTH);

  return "";
}

/**
 * Extract the ARIA role, falling back to the tag name.
 */
function extractRole(el) {
  return el.getAttribute("role") || el.tagName.toLowerCase();
}

document.addEventListener(
  "mousedown",
  (event) => {
    // Only left clicks
    if (event.button !== 0) return;

    const target = event.target;
    const interactive = findInteractiveAncestor(target);
    if (!interactive) return;

    const label = extractLabel(interactive);
    if (!label) return;

    const message = {
      type: "click",
      label: label,
      role: extractRole(interactive),
      url: window.location.href,
      ariaKeyShortcuts: interactive.getAttribute("aria-keyshortcuts") || null,
      accessKey: interactive.getAttribute("accesskey") || null,
      title: interactive.getAttribute("title") || null,
      dataShortcut:
        interactive.getAttribute("data-hotkey") ||
        interactive.getAttribute("data-shortcut") ||
        null,
      tagName: interactive.tagName,
    };

    // chrome.runtime.sendMessage works in both Chrome and Firefox WebExtension contexts
    try {
      chrome.runtime.sendMessage(message);
    } catch (_) {
      // Extension context invalidated (e.g., extension reloaded) — ignore
    }
  },
  true,
);
