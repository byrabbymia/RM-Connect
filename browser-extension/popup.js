const urlInput = document.getElementById("url-input");
const btnClearUrl = document.getElementById("btn-clear-url");
const tabTitleEl = document.getElementById("tab-title");
const platformPill = document.getElementById("platform-pill");
const statusDot = document.getElementById("status-dot");
const statusText = document.getElementById("status-text");

const segTabs = Array.from(document.querySelectorAll(".seg-tab"));
const panels = {
  grab: document.getElementById("panel-grab"),
  queue: document.getElementById("panel-queue"),
  site: document.getElementById("panel-site")
};
const tabQueueCountEl = document.getElementById("tab-queue-count");

const siteHeading = document.getElementById("site-heading");
const siteModeBadge = document.getElementById("site-mode-badge");
const siteDesc = document.getElementById("site-desc");
const siteModesWrap = document.getElementById("site-modes");
const streamsCard = document.getElementById("streams-card");
const streamsHeading = document.getElementById("streams-heading");
const streamsList = document.getElementById("streams-list");

const progressCard = document.getElementById("active-progress-card");
const activeTitleEl = document.getElementById("active-title");
const stageLabelEl = document.getElementById("active-stage-label");
const percentEl = document.getElementById("active-percent");
const progressFill = document.getElementById("active-progress-fill");
const btnCancelActive = document.getElementById("btn-cancel-active");

const queueCard = document.getElementById("queue-card");
const queueHeading = document.getElementById("queue-heading");
const queueEmptyEl = document.getElementById("queue-empty");
const queueList = document.getElementById("queue-list");
const btnStartNext = document.getElementById("btn-start-next");
const btnClearQueue = document.getElementById("btn-clear-queue");
const batchInput = document.getElementById("batch-input");
const btnBatchQueue = document.getElementById("btn-batch-queue");

const presetButtons = Array.from(document.querySelectorAll(".preset-btn"));
const toggleAutostart = document.getElementById("toggle-autostart");
const toggleFloating = document.getElementById("toggle-floating");
const toggleCookies = document.getElementById("toggle-cookies");
const btnDownload = document.getElementById("btn-download");
const btnDownloadLabel = document.getElementById("btn-download-label");
const btnThumbnail = document.getElementById("btn-thumbnail");
const btnPreview = document.getElementById("btn-preview");
const feedbackEl = document.getElementById("feedback");

const SITE_PROFILES = {
  youtube: {
    label: "YouTube",
    hasNative: true,
    supportsPlayerBar: true,
    desc: "Watch: landscape Apple Glass pill in Like/Share bar. Shorts: vertical capsule on right rail."
  },
  facebook: {
    label: "Facebook",
    hasNative: true,
    supportsPlayerBar: false,
    desc: "Reels: vertical Apple Glass pill on right rail. Feed / Watch: horizontal action bar."
  },
  instagram: {
    label: "Instagram",
    hasNative: true,
    supportsPlayerBar: false,
    desc: "Reels: vertical Apple Glass pill on right rail. Feed / Posts: inline next to Save."
  },
  linkedin: {
    label: "LinkedIn",
    hasNative: true,
    supportsPlayerBar: false,
    desc: "Auto-captures direct dms.licdn.com 1080p/720p streams + post URN & auth cookies."
  },
  x: {
    label: "X",
    hasNative: true,
    supportsPlayerBar: false,
    desc: "Inline Apple Glass pill inside each video tweet's action bar."
  },
  tiktok: {
    label: "TikTok",
    hasNative: true,
    supportsPlayerBar: false,
    desc: "Slim vertical Apple Glass pill above Like on TikTok's right-hand rail."
  },
  threads: {
    label: "Threads",
    hasNative: true,
    supportsPlayerBar: false,
    desc: "Clean translucent Apple Glass pill inside Threads post action bar."
  },
  reddit: {
    label: "Reddit",
    hasNative: true,
    supportsPlayerBar: false,
    desc: "Inline Apple Glass pill in video post action row beside Comments & Share."
  },
  vimeo: {
    label: "Vimeo",
    hasNative: true,
    supportsPlayerBar: false,
    desc: "Landscape Apple Glass pill in Vimeo's below-player action bar."
  },
  twitch: {
    label: "Twitch",
    hasNative: true,
    supportsPlayerBar: false,
    desc: "Clean Apple Glass pill beside Channel Share / Clip bar below video."
  },
  generic: {
    label: "Website",
    hasNative: false,
    supportsPlayerBar: false,
    desc: "Docks cleanly outside video top-right edge with zero player overlap."
  }
};

let selectedPreset = "bestMP4";
let currentTab = null;
let sniffedStreams = [];
let siteOverrides = {};
let isAppActiveDownloading = false;

function switchTab(targetTab) {
  for (const tabBtn of segTabs) {
    tabBtn.classList.toggle("active", tabBtn.dataset.tab === targetTab);
  }
  for (const [key, panel] of Object.entries(panels)) {
    if (panel) panel.hidden = key !== targetTab;
  }
}

for (const tabBtn of segTabs) {
  tabBtn.addEventListener("click", () => switchTab(tabBtn.dataset.tab));
}

function siteKeyForURL(url) {
  const lower = (url || "").toLowerCase();
  if (lower.includes("youtube.com") || lower.includes("youtu.be")) return "youtube";
  if (lower.includes("facebook.com") || lower.includes("fb.watch")) return "facebook";
  if (lower.includes("instagram.com")) return "instagram";
  if (lower.includes("linkedin.com") || lower.includes("lnkd.in") || lower.includes("licdn.com")) return "linkedin";
  if (lower.includes("://x.com") || lower.includes(".x.com") || lower.includes("twitter.com")) return "x";
  if (lower.includes("tiktok.com")) return "tiktok";
  if (lower.includes("threads.net") || lower.includes("threads.com")) return "threads";
  if (lower.includes("reddit.com")) return "reddit";
  if (lower.includes("vimeo.com")) return "vimeo";
  if (lower.includes("twitch.tv")) return "twitch";
  return "generic";
}

function detectPlatform(url) {
  const lower = (url || "").toLowerCase();
  if (lower.includes("licdn.com")) return "LinkedIn CDN";
  if (lower.includes(".m3u8")) return "HLS Stream";
  if (lower.includes(".mpd")) return "DASH Stream";
  if (/\.(mp4|webm|mov|m4v)(\?|$)/.test(lower)) return "Direct Video";
  const key = siteKeyForURL(url);
  if (key !== "generic") return SITE_PROFILES[key].label;
  try {
    return new URL(url).hostname.replace(/^www\./, "");
  } catch {
    return "Website";
  }
}

function formatSize(bytes) {
  if (!bytes || bytes <= 0) return "";
  const mb = bytes / (1024 * 1024);
  if (mb >= 1) return ` • ${mb.toFixed(1)} MB`;
  return ` • ${Math.round(bytes / 1024)} KB`;
}

function updateSelectedPresetUI(preset) {
  selectedPreset = preset;
  for (const btn of presetButtons) {
    btn.classList.toggle("selected", btn.dataset.preset === preset);
  }
}

function showFeedback(text, isError = false) {
  feedbackEl.textContent = text;
  feedbackEl.classList.toggle("error", isError);
  feedbackEl.hidden = false;
}

function renderSiteCustomization() {
  const activeUrl = urlInput.value.trim() || currentTab?.url || "";
  const siteKey = siteKeyForURL(activeUrl);
  const profile = SITE_PROFILES[siteKey] || SITE_PROFILES.generic;
  const override = siteOverrides[siteKey] || {};
  const defaultMode = profile.hasNative ? "native" : "edge";
  const currentMode = override.mode || defaultMode;

  siteHeading.textContent = `SITE: ${profile.label.toUpperCase()}`;
  siteDesc.textContent = profile.desc;

  const badgeMap = {
    native: "NATIVE BAR",
    playerBar: "PLAYER BAR",
    edge: "EDGE DOCK",
    hidden: "HIDDEN"
  };
  siteModeBadge.textContent = badgeMap[currentMode] || "NATIVE BAR";

  while (siteModesWrap.firstChild) siteModesWrap.removeChild(siteModesWrap.firstChild);

  const options = profile.hasNative
    ? [
        { id: "native", label: "Native UI" },
        ...(profile.supportsPlayerBar ? [{ id: "playerBar", label: "Player Bar" }] : []),
        { id: "edge", label: "Edge Dock" },
        { id: "hidden", label: "Off", danger: true }
      ]
    : [
        { id: "edge", label: "Edge Dock" },
        { id: "hidden", label: "Off on Web", danger: true }
      ];

  for (const opt of options) {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className =
      "site-mode-btn" +
      (currentMode === opt.id ? " selected" : "") +
      (opt.danger ? " danger" : "");
    btn.textContent = opt.label;
    btn.addEventListener("click", async () => {
      siteOverrides = {
        ...siteOverrides,
        [siteKey]: { ...(siteOverrides[siteKey] || {}), mode: opt.id }
      };
      await saveSettingPatch({ siteOverrides });
      renderSiteCustomization();
    });
    siteModesWrap.appendChild(btn);
  }
}

function renderStreamsList() {
  if (!sniffedStreams.length) {
    streamsCard.hidden = true;
    while (streamsList.firstChild) streamsList.removeChild(streamsList.firstChild);
    return;
  }

  streamsCard.hidden = false;
  streamsHeading.textContent = `DETECTED MEDIA STREAMS (${sniffedStreams.length})`;
  while (streamsList.firstChild) streamsList.removeChild(streamsList.firstChild);

  const currentVal = urlInput.value.trim();

  if (currentTab?.url) {
    const autoBtn = document.createElement("button");
    autoBtn.type = "button";
    autoBtn.className = "stream-chip" + (currentVal === currentTab.url ? " selected" : "");
    const nSpan = document.createElement("span");
    nSpan.className = "stream-chip-name";
    nSpan.textContent = "Auto: Page URL + Stream Fallback";
    const kSpan = document.createElement("span");
    kSpan.className = "stream-chip-kind";
    kSpan.textContent = "AUTO";
    autoBtn.appendChild(nSpan);
    autoBtn.appendChild(kSpan);
    autoBtn.addEventListener("click", () => {
      urlInput.value = currentTab.url;
      platformPill.textContent = detectPlatform(currentTab.url);
      renderSiteCustomization();
      renderStreamsList();
    });
    streamsList.appendChild(autoBtn);
  }

  for (const s of sniffedStreams.slice(0, 8)) {
    const chip = document.createElement("button");
    chip.type = "button";
    chip.className = "stream-chip" + (currentVal === s.url ? " selected" : "");
    chip.title = s.url;

    const nameSpan = document.createElement("span");
    nameSpan.className = "stream-chip-name";
    nameSpan.textContent = `${s.filenameHint || s.url}${formatSize(s.sizeBytes)}`;

    const kindSpan = document.createElement("span");
    kindSpan.className = "stream-chip-kind";
    kindSpan.textContent = s.kind || "MEDIA";

    chip.appendChild(nameSpan);
    chip.appendChild(kindSpan);
    chip.addEventListener("click", () => {
      urlInput.value = s.url;
      platformPill.textContent = detectPlatform(s.url);
      renderStreamsList();
      switchTab("grab");
    });
    streamsList.appendChild(chip);
  }
}

async function sendQueueAction(action, id = null) {
  const health = await chrome.runtime.sendMessage({ type: "QUEUE_ACTION", action, id });
  applyHealthState(health);
}

function renderQueueList(items, appActive) {
  const count = Array.isArray(items) ? items.length : 0;
  if (tabQueueCountEl) {
    tabQueueCountEl.textContent = String(count);
    tabQueueCountEl.hidden = count === 0;
  }

  if (queueHeading) queueHeading.textContent = `UP NEXT QUEUE (${count})`;
  if (btnClearQueue) btnClearQueue.hidden = count === 0;
  if (btnStartNext) btnStartNext.hidden = appActive || count === 0;

  if (!queueList || !queueEmptyEl) return;
  while (queueList.firstChild) queueList.removeChild(queueList.firstChild);

  if (count === 0) {
    queueEmptyEl.hidden = false;
    return;
  }
  queueEmptyEl.hidden = true;

  items.forEach((item, idx) => {
    const row = document.createElement("div");
    row.className = "queue-row";
    if (item.thumbnailURL && /^https?:\/\//i.test(item.thumbnailURL)) {
      const img = document.createElement("img");
      img.className = "queue-thumb";
      img.src = item.thumbnailURL;
      img.alt = "";
      row.appendChild(img);
    }
    const meta = document.createElement("div");
    meta.className = "queue-meta";
    const t = document.createElement("div");
    t.className = "queue-title";
    t.textContent = `${idx + 1}. ${item.title || "Queued Video"}`;
    const sub = document.createElement("div");
    sub.className = "queue-sub";
    sub.textContent = `${item.platform || "Web"} • ${item.preset || "Best MP4"}`;
    meta.appendChild(t);
    meta.appendChild(sub);
    row.appendChild(meta);

    if (item.id) {
      const btns = document.createElement("div");
      btns.className = "queue-row-btns";
      if (idx > 0) {
        const upBtn = document.createElement("button");
        upBtn.type = "button";
        upBtn.className = "q-mini-btn";
        upBtn.title = "Move up";
        upBtn.textContent = "↑";
        upBtn.addEventListener("click", () => sendQueueAction("moveUp", item.id));
        btns.appendChild(upBtn);
      }
      const rmBtn = document.createElement("button");
      rmBtn.type = "button";
      rmBtn.className = "q-mini-btn";
      rmBtn.title = "Remove";
      rmBtn.textContent = "✕";
      rmBtn.addEventListener("click", () => sendQueueAction("remove", item.id));
      btns.appendChild(rmBtn);
      row.appendChild(btns);
    }

    queueList.appendChild(row);
  });
}

function applyHealthState(health) {
  if (health?.online) {
    statusDot.classList.add("online");
    statusText.textContent = health.queueCount > 0 ? `Connected • Q:${health.queueCount}` : "Menu Bar Live";
    isAppActiveDownloading = health.stage === "downloading";

    if (btnDownloadLabel) {
      btnDownloadLabel.textContent = isAppActiveDownloading ? "+ Add to Queue" : "Connect Video";
    }

    if (isAppActiveDownloading) {
      progressCard.hidden = false;
      const pct = Math.max(0, Math.min(100, Math.round(health.percent || 0)));
      const speed = health.speedText ? ` • ${health.speedText}` : "";
      stageLabelEl.textContent = `MENU BAR ACTIVE${speed}`;
      percentEl.textContent = `${pct}%`;
      progressFill.style.width = `${pct}%`;
      if (activeTitleEl) {
        if (health.activeTitle) {
          activeTitleEl.textContent = health.activeTitle;
          activeTitleEl.hidden = false;
        } else {
          activeTitleEl.hidden = true;
        }
      }
    } else {
      progressCard.hidden = true;
    }
    renderQueueList(health.queueItems, isAppActiveDownloading);
  } else {
    isAppActiveDownloading = false;
    if (btnDownloadLabel) btnDownloadLabel.textContent = "Connect Video";
    statusDot.classList.remove("online");
    statusText.textContent = "App Offline";
    progressCard.hidden = true;
    renderQueueList([], false);
  }
}

async function refreshHealth() {
  const health = await chrome.runtime.sendMessage({ type: "CHECK_HEALTH" });
  applyHealthState(health);
}

async function saveSettingPatch(patch) {
  return chrome.runtime.sendMessage({ type: "SAVE_SETTINGS", patch });
}

async function init() {
  const [settings, tabs] = await Promise.all([
    chrome.runtime.sendMessage({ type: "GET_SETTINGS" }),
    chrome.tabs.query({ active: true, currentWindow: true })
  ]);

  if (settings) {
    siteOverrides = settings.siteOverrides || {};
    updateSelectedPresetUI(settings.defaultPreset || "bestMP4");
    toggleAutostart.checked = settings.autoStart !== false;
    toggleFloating.checked = settings.showFloatingButton !== false;
    toggleCookies.checked = settings.syncCookies !== false;
  }

  currentTab = tabs?.[0] || null;
  if (currentTab?.url && /^https?:\/\//i.test(currentTab.url)) {
    urlInput.value = currentTab.url;
    platformPill.textContent = detectPlatform(currentTab.url);
    tabTitleEl.textContent = currentTab.title || currentTab.url;

    const streamResp = await chrome.runtime.sendMessage({
      type: "GET_TAB_STREAMS",
      tabId: currentTab.id
    });
    sniffedStreams = Array.isArray(streamResp?.streams) ? streamResp.streams : [];
  } else {
    platformPill.textContent = "Paste URL";
    tabTitleEl.textContent = "Open any website with video or paste a link";
  }

  renderSiteCustomization();
  renderStreamsList();
  await refreshHealth();
  setInterval(refreshHealth, 1000);
}

urlInput.addEventListener("input", () => {
  platformPill.textContent = detectPlatform(urlInput.value);
  renderSiteCustomization();
  renderStreamsList();
});

btnClearUrl?.addEventListener("click", () => {
  urlInput.value = "";
  platformPill.textContent = "Paste URL";
  renderSiteCustomization();
});

btnCancelActive?.addEventListener("click", () => sendQueueAction("cancelActive"));
btnClearQueue?.addEventListener("click", () => sendQueueAction("clear"));
btnStartNext?.addEventListener("click", () => sendQueueAction("startNext"));

btnBatchQueue?.addEventListener("click", async () => {
  const raw = batchInput?.value || "";
  const urls = raw.match(/https?:\/\/[^\s"'<>]+/gi) || [];
  if (!urls.length) {
    showFeedback("Paste one or more HTTP/HTTPS video URLs first.", true);
    return;
  }
  btnBatchQueue.disabled = true;
  try {
    const res = await chrome.runtime.sendMessage({
      type: "BATCH_GRAB",
      urls,
      preset: selectedPreset
    });
    if (res?.ok) {
      batchInput.value = "";
      showFeedback(res.message || `Added ${res.addedCount} links to queue.`, false);
      await refreshHealth();
    } else {
      showFeedback(res?.message || "Could not add batch links.", true);
    }
  } finally {
    btnBatchQueue.disabled = false;
  }
});

for (const btn of presetButtons) {
  btn.addEventListener("click", async () => {
    const preset = btn.dataset.preset;
    updateSelectedPresetUI(preset);
    await saveSettingPatch({ defaultPreset: preset });
  });
}

toggleAutostart.addEventListener("change", () => {
  saveSettingPatch({ autoStart: toggleAutostart.checked });
});

toggleFloating.addEventListener("change", () => {
  saveSettingPatch({ showFloatingButton: toggleFloating.checked });
});

toggleCookies.addEventListener("change", () => {
  saveSettingPatch({ syncCookies: toggleCookies.checked });
});

async function submitGrab(autoStart, action = "download") {
  const targetURL = urlInput.value.trim();
  if (!/^https?:\/\/.+\..+/i.test(targetURL)) {
    showFeedback("Enter a valid HTTP/HTTPS website or video URL first.", true);
    return;
  }

  btnDownload.disabled = true;
  if (btnThumbnail) btnThumbnail.disabled = true;
  btnPreview.disabled = true;

  try {
    const resolvedAction = action || (autoStart ? "download" : "preview");
    const res = await chrome.runtime.sendMessage({
      type: "GRAB_MEDIA",
      url: targetURL,
      preset: selectedPreset,
      autoStart: resolvedAction === "preview" ? false : autoStart,
      action: resolvedAction,
      source: resolvedAction === "thumbnail" ? "toolbar-popup-thumbnail" : "toolbar-popup",
      referer: currentTab?.url || targetURL,
      userAgent: navigator.userAgent,
      pageTitle: currentTab?.title || null,
      fallbackStreams: sniffedStreams.map((s) => s.url),
      tabId: currentTab?.id
    });

    if (res?.ok) {
      const cookieNote = res.cookiesSynced > 0 ? ` • ${res.cookiesSynced} cookies synced` : "";
      showFeedback(`${res.message}${cookieNote}`, false);
      await refreshHealth();
    } else {
      showFeedback(res?.message || "Could not reach RM Connect.", true);
    }
  } catch (err) {
    showFeedback(err?.message || "Extension error occurred.", true);
  } finally {
    btnDownload.disabled = false;
    if (btnThumbnail) btnThumbnail.disabled = false;
    btnPreview.disabled = false;
  }
}

btnDownload.addEventListener("click", () => submitGrab(toggleAutostart.checked, "download"));
if (btnThumbnail) {
  btnThumbnail.addEventListener("click", () => submitGrab(true, "thumbnail"));
}
btnPreview.addEventListener("click", () => submitGrab(false, "preview"));

init();
