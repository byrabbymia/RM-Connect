(() => {
  const C = window.__RMConnectCommon;
  if (!C) return;

  const MARKER_ATTR = "data-rmconnect-li";

  function cleanupLinkedIn(keepSet = new Set()) {
    for (const el of document.querySelectorAll(`[${MARKER_ATTR}]`)) {
      if (!keepSet.has(el)) el.remove();
    }
  }

  function extractActivityUrnFromElement(el) {
    if (!el) return null;
    for (const attr of ["data-urn", "data-id", "data-activity-urn"]) {
      const val = el.getAttribute(attr);
      if (val && /urn:li:(activity|ugcPost|share):\d+/i.test(val)) {
        const match = val.match(/urn:li:(activity|ugcPost|share):\d+/i);
        if (match) return match[0];
      }
    }
    const nested = el.querySelector("[data-urn*='urn:li:'], [data-id*='urn:li:']");
    if (nested) {
      const val = nested.getAttribute("data-urn") || nested.getAttribute("data-id") || "";
      const match = val.match(/urn:li:(activity|ugcPost|share):\d+/i);
      if (match) return match[0];
    }
    return null;
  }

  function findLinkedInPostContainer(video) {
    return (
      video.closest(".feed-shared-update-v2") ||
      video.closest("[data-urn*='urn:li:']") ||
      video.closest("[data-id*='urn:li:']") ||
      video.closest("div[data-finite-scroll-hotkey-item]") ||
      video.closest(".artdeco-modal") ||
      video.closest("[role='article']") ||
      video.parentElement?.parentElement?.parentElement
    );
  }

  function resolveLinkedInPostURL(post) {
    const path = window.location.pathname;
    if (/^\/posts\/[^/]+/.test(path) || /^\/feed\/update\/urn:li:/.test(path) || /^\/learning\//.test(path)) {
      return window.location.href;
    }

    const permalink = post?.querySelector(
      "a[href*='/feed/update/urn:li:'], a[href*='/posts/']"
    );
    if (permalink?.getAttribute("href")) {
      return C.toAbsoluteURL(permalink.getAttribute("href").split("?")[0]);
    }

    const urn = extractActivityUrnFromElement(post);
    if (urn) {
      return `https://www.linkedin.com/feed/update/${urn}/`;
    }
    return window.location.href;
  }

  function collectLinkedInStreams(video, post) {
    const found = [];
    const seen = new Set();

    const add = (raw, explicitBitrate = 0) => {
      if (!raw || typeof raw !== "string") return;
      const cleaned = raw
        .replace(/&amp;/g, "&")
        .replace(/\\u0026/g, "&")
        .replace(/\\\//g, "/")
        .trim();
      if (!cleaned.startsWith("http") || cleaned.startsWith("blob:")) return;
      const lower = cleaned.toLowerCase();
      if (lower.includes("/dms/image/") || lower.includes("ambisonics") || /\.(jpg|jpeg|png|webp|vtt)(\?|$)/i.test(lower)) {
        return;
      }
      if (seen.has(cleaned)) return;
      seen.add(cleaned);

      let score = explicitBitrate || 0;
      if (lower.includes("1080p")) score += 50000;
      else if (lower.includes("720p")) score += 40000;
      else if (lower.includes("hls") || lower.includes(".m3u8")) score += 35000;
      else if (lower.includes("540p") || lower.includes("480p")) score += 25000;
      else if (lower.includes("360p")) score += 10000;
      found.push({ url: cleaned, score });
    };

    // 1) Parse structured `data-sources` JSON on video element or nearby player nodes
    const nodes = [
      video,
      ...(post ? Array.from(post.querySelectorAll("[data-sources], [data-video-url], video, source")) : [])
    ].filter(Boolean);

    for (const node of nodes) {
      const ds = node.getAttribute?.("data-sources");
      if (ds) {
        try {
          const parsed = JSON.parse(ds);
          if (Array.isArray(parsed)) {
            for (const entry of parsed) {
              add(entry?.src, Number(entry?.["data-bitrate"] || entry?.bitrate || 0));
            }
          }
        } catch {
          // Ignore malformed JSON
        }
      }
      add(node.getAttribute?.("data-video-url"));
      add(node.currentSrc);
      add(node.src);
    }

    // 2) Scan inline hydrated LinkedIn `bpr-guid` code JSON payloads if card URNs match
    const urn = extractActivityUrnFromElement(post);
    const idToken = urn?.split(":").pop();
    if (idToken || /^\/(posts|feed\/update)\//.test(window.location.pathname)) {
      const codeBlocks = document.querySelectorAll("code[id^='bpr-guid-'], script[type='application/ld+json']");
      for (const block of codeBlocks) {
        const text = block.textContent || "";
        if (!text.includes("licdn.com")) continue;
        if (idToken && !text.includes(idToken)) continue;
        const matches = text.match(/https?:\/\/[A-Za-z0-9.-]*licdn\.com\/(?:dms\/(?:playback\/)?vid|playlist\/vid)[^\s"'<>\\]+/g);
        if (matches) {
          for (const m of matches) add(m);
        }
      }
    }

    // 3) Fallback to recent ResourceTiming entries from dms.licdn.com
    try {
      const entries = performance.getEntriesByType("resource") || [];
      for (let i = entries.length - 1; i >= Math.max(0, entries.length - 120); i -= 1) {
        const name = entries[i]?.name;
        if (name && (name.includes("dms.licdn.com/playlist/vid") || name.includes("licdn.com/dms/playback"))) {
          add(name);
        }
      }
    } catch {
      // Ignore performance API restrictions
    }

    found.sort((a, b) => b.score - a.score);
    return found.map((x) => x.url);
  }

  function findLinkedInActionBar(post, video) {
    const direct = post?.querySelector(
      ".feed-shared-social-action-bar, .social-details-social-actions, [class*='social-action-bar']"
    );
    if (direct && C.isElementVisible(direct, 100, 22)) {
      return direct;
    }

    if (!post) return null;
    const vRect = video.getBoundingClientRect();
    const btns = [];
    for (const el of post.querySelectorAll("button, [role='button']")) {
      if (el.closest(`[${MARKER_ATTR}]`)) continue;
      const lbl = ((el.getAttribute("aria-label") || "") + " " + (el.textContent || "")).toLowerCase();
      if (!/(like|react|comment|repost|share|send)/.test(lbl)) continue;
      const r = el.getBoundingClientRect();
      if (r.top >= vRect.bottom - 20 && r.top <= vRect.bottom + 260) {
        btns.push(el);
      }
    }
    if (btns.length < 2) return null;

    let parent = btns[0].parentElement;
    for (let d = 0; d < 6 && parent && post.contains(parent); d += 1) {
      if (parent.contains(btns[1]) && parent.getBoundingClientRect().height <= 74) {
        return parent;
      }
      parent = parent.parentElement;
    }
    return null;
  }

  function update(cfg) {
    if (cfg.mode === "hidden" || cfg.mode === "edge") {
      cleanupLinkedIn(new Set());
      return false;
    }

    const keep = new Set();
    const videos = Array.from(document.querySelectorAll("video")).filter((v) =>
      C.isElementVisible(v, 160, 100)
    );

    for (const video of videos) {
      const post = findLinkedInPostContainer(video);
      if (!post) continue;

      const bar = findLinkedInActionBar(post, video);
      if (!bar) continue;

      const existing = bar.querySelector(`[${MARKER_ATTR}="linkedin"]`);
      if (existing) {
        existing.__rmLinkedInCtx = { video, post };
        keep.add(existing);
        continue;
      }

      const dark = C.isDarkSurface(bar);
      const { shell, mainBtn, chevBtn, controller } = C.createConnectPill({
        orientation: "landscape",
        compact: true,
        dark,
        siteKey: "linkedin",
        videoElResolver: () => shell.__rmLinkedInCtx?.video || video,
        urlResolver: () => {
          const ctx = shell.__rmLinkedInCtx || { video, post };
          return resolveLinkedInPostURL(ctx.post);
        }
      });

      shell.__rmLinkedInCtx = { video, post };

      // Intercept click cleanly to inject freshly ranked LinkedIn licdn.com streams
      const sendLinkedInGrab = (action = "download", presetOverride = null, autoStartOverride = null) => {
        const ctx = shell.__rmLinkedInCtx || { video, post };
        const postURL = resolveLinkedInPostURL(ctx.post);
        const liStreams = collectLinkedInStreams(ctx.video, ctx.post);
        const isHomepageFeed = /^https?:\/\/[^/]+\/feed\/?(\?.*)?$/i.test(postURL);
        const primaryTarget = isHomepageFeed && liStreams.length > 0 ? liStreams[0] : postURL;

        C.grabFromAdapter({
          url: primaryTarget,
          explicitStreamURL: liStreams[0] && isHomepageFeed ? liStreams[0] : null,
          preset: presetOverride,
          autoStart: autoStartOverride,
          action,
          source: "native-linkedin",
          videoEl: ctx.video,
          controller,
          extraFallbackStreams: liStreams
        });
      };

      mainBtn.addEventListener(
        "click",
        (e) => {
          if (e.altKey || e.shiftKey) return;
          e.preventDefault();
          e.stopImmediatePropagation();
          C.closePopover();
          sendLinkedInGrab("download");
        },
        true
      );

      chevBtn?.addEventListener(
        "click",
        () => {
          const ctx = shell.__rmLinkedInCtx || { video, post };
          C.state.extraDomStreams = collectLinkedInStreams(ctx.video, ctx.post);
        },
        true
      );

      shell.setAttribute(MARKER_ATTR, "linkedin");
      bar.appendChild(shell);
      keep.add(shell);
    }

    cleanupLinkedIn(keep);
    return keep.size > 0;
  }

  window.__RMConnectAdapters = window.__RMConnectAdapters || {};
  window.__RMConnectAdapters.linkedin = {
    update,
    cleanup: () => cleanupLinkedIn(new Set())
  };
})();
