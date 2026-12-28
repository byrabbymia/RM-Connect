(() => {
  if (window.__rmConnectCoordinatorInitialized) return;
  window.__rmConnectCoordinatorInitialized = true;

  const C = window.__RMConnectCommon;
  const Adapters = window.__RMConnectAdapters || {};
  const EdgeDock = window.__RMConnectGenericDock;

  let lastURL = window.location.href;
  let lastStreamPollAt = 0;
  let rafPending = false;
  let throttleTimer = null;
  let lastPointer = { x: null, y: null };
  let isEdgePointerListening = false;

  function setEdgePointerListener(enabled) {
    if (enabled === isEdgePointerListening) return;
    isEdgePointerListening = enabled;
    if (enabled) {
      window.addEventListener("mousemove", onPointerMove, { passive: true });
    } else {
      window.removeEventListener("mousemove", onPointerMove);
    }
  }

  function onPointerMove(e) {
    scheduleUpdate(e.clientX, e.clientY);
  }

  function maybePollTabStreams() {
    const now = Date.now();
    if (now - lastStreamPollAt < 2000) return;
    lastStreamPollAt = now;
    C.fetchTabStreams();
  }

  function cleanupOtherAdapters(activeKey) {
    for (const [key, adapter] of Object.entries(Adapters)) {
      if (key !== activeKey && typeof adapter?.cleanup === "function") {
        adapter.cleanup();
      }
    }
  }

  function runCoordinator(pointerX = null, pointerY = null) {
    if (window.location.href !== lastURL) {
      lastURL = window.location.href;
      C.state.cachedStreams = [];
      C.closePopover();
      EdgeDock?.resetDismissal?.();
    }

    const globalEnabled = C.state.settings.showFloatingButton !== false;
    const siteKey = C.siteKeyForHost();
    const cfg = C.getSiteConfig(siteKey);

    if (!globalEnabled || cfg.mode === "hidden") {
      setEdgePointerListener(false);
      cleanupOtherAdapters("__none__");
      EdgeDock?.hide?.();
      return;
    }

    maybePollTabStreams();
    cleanupOtherAdapters(siteKey);

    const adapter = Adapters[siteKey];
    let nativeHandled = false;

    if (adapter && cfg.mode !== "edge") {
      try {
        nativeHandled = Boolean(adapter.update(cfg));
      } catch {
        nativeHandled = false;
      }
    } else if (adapter) {
      adapter.cleanup?.();
    }

    // Only track cursor hover when EdgeDock is actually active (zero mousemove overhead on YT/IG/FB/LI/X)
    if (nativeHandled || (cfg.hasNative && cfg.mode !== "edge")) {
      setEdgePointerListener(false);
      EdgeDock?.hide?.();
    } else {
      setEdgePointerListener(true);
      EdgeDock?.update?.({ pointerX, pointerY, siteKey });
    }
  }

  function scheduleUpdate(x = null, y = null, immediate = false) {
    if (document.hidden) return;
    if (x !== null && y !== null) {
      lastPointer = { x, y };
    }
    if (immediate) {
      if (rafPending) return;
      rafPending = true;
      requestAnimationFrame(() => {
        rafPending = false;
        runCoordinator(lastPointer.x, lastPointer.y);
      });
      return;
    }
    if (throttleTimer) return;
    throttleTimer = setTimeout(() => {
      throttleTimer = null;
      if (rafPending || document.hidden) return;
      rafPending = true;
      requestAnimationFrame(() => {
        rafPending = false;
        runCoordinator(lastPointer.x, lastPointer.y);
      });
    }, 140);
  }

  async function syncSettings() {
    try {
      const settings = await chrome.runtime.sendMessage({ type: "GET_SETTINGS" });
      if (settings) {
        C.updateSettings(settings);
        scheduleUpdate();
      }
    } catch {
      // Ignore
    }
  }

  chrome.storage.onChanged.addListener((changes, areaName) => {
    if (areaName !== "local") return;
    const patch = {};
    if (changes.showFloatingButton) patch.showFloatingButton = changes.showFloatingButton.newValue;
    if (changes.defaultPreset) patch.defaultPreset = changes.defaultPreset.newValue;
    if (changes.autoStart) patch.autoStart = changes.autoStart.newValue;
    if (changes.syncCookies) patch.syncCookies = changes.syncCookies.newValue;
    if (changes.siteOverrides) patch.siteOverrides = changes.siteOverrides.newValue;
    C.updateSettings(patch);
    scheduleUpdate();
  });

  window.addEventListener("rmconnect-settings-updated", () => scheduleUpdate(null, null, true));
  window.addEventListener("scroll", () => scheduleUpdate(), { passive: true, capture: true });
  window.addEventListener("resize", () => scheduleUpdate(), { passive: true });
  window.addEventListener("popstate", () => scheduleUpdate(null, null, true));
  document.addEventListener("fullscreenchange", () => scheduleUpdate(null, null, true));
  document.addEventListener("yt-navigate-finish", () => {
    setTimeout(() => scheduleUpdate(), 120);
    setTimeout(() => scheduleUpdate(), 500);
  });
  document.addEventListener("yt-page-data-updated", () => {
    setTimeout(() => scheduleUpdate(), 150);
  });

  function isOwnMutation(mutations) {
    for (const m of mutations) {
      const target = m.target;
      if (target instanceof Element && (target.closest("[data-rmconnect-yt], [data-rmconnect-fb], [data-rmconnect-ig], [data-rmconnect-social], #rmconnect-edge-dock-host, #rmconnect-native-popover-host"))) {
        continue;
      }
      for (const n of m.addedNodes) {
        if (n instanceof Element && (n.hasAttribute("data-rmconnect-yt") || n.hasAttribute("data-rmconnect-fb") || n.hasAttribute("data-rmconnect-ig") || n.hasAttribute("data-rmconnect-social") || n.id === "rmconnect-edge-dock-host" || n.id === "rmconnect-native-popover-host")) {
          continue;
        }
        return false;
      }
      if (m.removedNodes.length > 0) {
        for (const n of m.removedNodes) {
          if (n instanceof Element && (n.hasAttribute("data-rmconnect-yt") || n.hasAttribute("data-rmconnect-fb") || n.hasAttribute("data-rmconnect-ig") || n.hasAttribute("data-rmconnect-social") || n.id === "rmconnect-edge-dock-host" || n.id === "rmconnect-native-popover-host")) {
            continue;
          }
          return false;
        }
      }
    }
    return true;
  }

  document.addEventListener("visibilitychange", () => {
    if (!document.hidden) scheduleUpdate();
  });

  const observer = new MutationObserver((mutations) => {
    if (!isOwnMutation(mutations)) scheduleUpdate();
  });
  if (document.body) {
    observer.observe(document.body, { childList: true, subtree: true });
  }

  setInterval(() => {
    if (!document.hidden) scheduleUpdate();
  }, 2400);
  syncSettings();
  scheduleUpdate(null, null, true);
})();