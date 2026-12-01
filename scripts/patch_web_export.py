#!/usr/bin/env python3
"""Inject a mobile landscape/fullscreen control into Godot's exported HTML."""

from pathlib import Path
import sys


BUTTON_AND_STYLES = r"""
<style>
  #dominomin-landscape-button {
    position: fixed;
    top: max(12px, env(safe-area-inset-top));
    right: max(12px, env(safe-area-inset-right));
    z-index: 2147483647;
    padding: 10px 14px;
    border: 1px solid rgba(255,255,255,.35);
    border-radius: 999px;
    background: rgba(24,27,32,.92);
    color: #fff;
    font: 600 14px/1.2 system-ui, sans-serif;
    box-shadow: 0 2px 10px rgba(0,0,0,.35);
    cursor: pointer;
    touch-action: manipulation;
  }
  #dominomin-landscape-message {
    position: fixed;
    left: 50%;
    bottom: max(18px, env(safe-area-inset-bottom));
    z-index: 2147483647;
    display: none;
    width: min( calc(100vw - 32px), 420px );
    box-sizing: border-box;
    transform: translateX(-50%);
    padding: 12px 16px;
    border-radius: 10px;
    background: rgba(24,27,32,.96);
    color: #fff;
    text-align: center;
    font: 14px/1.45 system-ui, sans-serif;
    box-shadow: 0 2px 12px rgba(0,0,0,.4);
  }
</style>
<button id="dominomin-landscape-button" type="button"
        aria-label="Enter fullscreen and request landscape orientation">
  ⛶ Landscape
</button>
<div id="dominomin-landscape-message" role="status" aria-live="polite"></div>
<script>
(() => {
  const button = document.getElementById("dominomin-landscape-button");
  const message = document.getElementById("dominomin-landscape-message");
  let messageTimer;

  function showMessage(text) {
    message.textContent = text;
    message.style.display = "block";
    window.clearTimeout(messageTimer);
    messageTimer = window.setTimeout(() => {
      message.style.display = "none";
    }, 5000);
  }

  function updateButton() {
    const isLandscape = window.matchMedia("(orientation: landscape)").matches;
    button.textContent = isLandscape ? "⛶ Fullscreen" : "⛶ Landscape";
  }

  button.addEventListener("click", async () => {
    let fullscreen = !!document.fullscreenElement;

    // Both operations must be initiated by this user gesture. Most browsers
    // require fullscreen before they will accept an orientation lock.
    if (!fullscreen && document.documentElement.requestFullscreen) {
      try {
        await document.documentElement.requestFullscreen();
        fullscreen = true;
      } catch (error) {
        // Continue to try the orientation lock; otherwise show the fallback.
      }
    }

    let locked = false;
    if (screen.orientation && screen.orientation.lock) {
      try {
        await screen.orientation.lock("landscape");
        locked = true;
      } catch (error) {
        // iOS Safari and some browser/device combinations reject this.
      }
    }

    if (locked) {
      showMessage("Landscape mode enabled. Rotate your phone if it hasn't turned automatically.");
    } else {
      showMessage("This browser can't rotate the page automatically. Turn on your phone's rotation lock, then rotate your phone sideways.");
    }
    updateButton();
  });

  document.addEventListener("fullscreenchange", updateButton);
  window.addEventListener("orientationchange", updateButton);
  window.addEventListener("resize", updateButton);
  updateButton();
})();
