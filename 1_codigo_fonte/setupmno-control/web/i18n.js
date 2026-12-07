(function initializeSetupMNOI18n(global) {
  "use strict";

  const STORAGE_KEY = "setupmno_language";
  const STORAGE_TS_KEY = "setupmno_language_ts";
  const SUPPORTED = Object.freeze(["pt-BR", "en", "es"]);
  const VERSION_QUERY = "?v=4.44.8";
  const catalogs = Object.create(null);
  const setupOverlays = Object.create(null);
  const inflight = Object.create(null);
  const setupInflight = Object.create(null);
  let activeLanguage = "pt-BR";

  function normalize(raw) {
    const clean = String(raw || "").trim().replace(/_/g, "-").toLowerCase();
    if (!clean) return "";
    const first = clean.split(/[,;]/)[0].trim();
    if (first === "pt" || first === "pt-br" || first.startsWith("pt-")) return "pt-BR";
    if (first === "en" || first.startsWith("en-")) return "en";
    if (first === "es" || first.startsWith("es-")) return "es";
    return "";
  }

  function stored() {
    try {
      const value = global.localStorage?.getItem(STORAGE_KEY);
      return normalize(value);
    } catch {
      return "";
    }
  }

  function storedTimestamp() {
    try {
      const raw = Number(global.localStorage?.getItem(STORAGE_TS_KEY) || "0");
      return Number.isFinite(raw) && raw > 0 ? raw : 0;
    } catch {
      return 0;
    }
  }

  function persistLocal(lang) {
    const normalized = normalize(lang) || "pt-BR";
    try {
      global.localStorage?.setItem(STORAGE_KEY, normalized);
      global.localStorage?.setItem(STORAGE_TS_KEY, String(Date.now()));
    } catch {
      // Ignore storage quota or private browsing errors cleanly.
    }
    return normalized;
  }

  function current() {
    return activeLanguage;
  }

  function interpolate(template, vars) {
    if (!vars || typeof template !== "string") return template;
    return template.replace(/\{\{(\w+)\}\}/g, (_, name) =>
      Object.prototype.hasOwnProperty.call(vars, name) ? String(vars[name]) : ""
    );
  }

  function t(key, ptFallback = "", vars = null) {
    const activeMap = catalogs[activeLanguage];
    let text = activeMap && Object.prototype.hasOwnProperty.call(activeMap, key)
      ? activeMap[key]
      : undefined;
    if (text === undefined) {
      const baseMap = catalogs["pt-BR"];
      if (baseMap && Object.prototype.hasOwnProperty.call(baseMap, key)) {
        text = baseMap[key];
      } else {
        text = ptFallback || key;
      }
    }
    return interpolate(String(text), vars);
  }

  async function loadCatalog(lang) {
    const target = normalize(lang) || "pt-BR";
    if (catalogs[target]) return catalogs[target];
    if (inflight[target]) return inflight[target];
    if (typeof global.fetch !== "function") return null;
    inflight[target] = global.fetch(`/i18n/${encodeURIComponent(target)}.json${VERSION_QUERY}`, {
      credentials: "same-origin",
      cache: "no-store"
    })
      .then(res => (res.ok ? res.json() : null))
      .then(data => {
        if (data && typeof data === "object" && !Array.isArray(data)) {
          catalogs[target] = data;
          return data;
        }
        return null;
      })
      .catch(() => null)
      .finally(() => {
        delete inflight[target];
      });
    return inflight[target];
  }

  function syncSelectors(lang) {
    if (typeof document === "undefined") return;
    ["language-select", "login-language-select"].forEach(id => {
      const el = document.getElementById(id);
      if (el && el.value !== lang) el.value = lang;
    });
    if (document.documentElement) {
      document.documentElement.lang = lang;
    }
  }

  function applyDOM(root = typeof document !== "undefined" ? document : null) {
    syncSelectors(activeLanguage);
    if (!root || typeof root.querySelectorAll !== "function") return;
    root.querySelectorAll("[data-i18n]").forEach(el => {
      const key = el.getAttribute("data-i18n");
      if (!key) return;
      if (el.__mnoI18nPt === undefined) el.__mnoI18nPt = el.textContent;
      el.textContent = t(key, el.__mnoI18nPt);
    });
    root.querySelectorAll("[data-i18n-html]").forEach(el => {
      const key = el.getAttribute("data-i18n-html");
      if (!key) return;
      if (el.__mnoI18nHtmlPt === undefined) el.__mnoI18nHtmlPt = el.innerHTML;
      el.innerHTML = t(key, el.__mnoI18nHtmlPt);
    });
    root.querySelectorAll("[data-i18n-placeholder]").forEach(el => {
      const key = el.getAttribute("data-i18n-placeholder");
      if (!key) return;
      if (el.__mnoI18nPlaceholderPt === undefined) {
        el.__mnoI18nPlaceholderPt = el.getAttribute("placeholder") || "";
      }
      el.setAttribute("placeholder", t(key, el.__mnoI18nPlaceholderPt));
    });
    root.querySelectorAll("[data-i18n-aria]").forEach(el => {
      const key = el.getAttribute("data-i18n-aria");
      if (!key) return;
      if (el.__mnoI18nAriaPt === undefined) {
        el.__mnoI18nAriaPt = el.getAttribute("aria-label") || "";
      }
      el.setAttribute("aria-label", t(key, el.__mnoI18nAriaPt));
    });
    root.querySelectorAll("[data-i18n-title]").forEach(el => {
      const key = el.getAttribute("data-i18n-title");
      if (!key) return;
      if (el.__mnoI18nTitlePt === undefined) {
        el.__mnoI18nTitlePt = el.getAttribute("title") || "";
      }
      el.setAttribute("title", t(key, el.__mnoI18nTitlePt));
    });
  }

  async function loadSetupCatalog(lang) {
    const target = normalize(lang) || "pt-BR";
    if (target === "pt-BR") return null;
    if (setupOverlays[target]) return setupOverlays[target];
    if (setupInflight[target]) return setupInflight[target];
    if (typeof global.fetch !== "function") return null;
    setupInflight[target] = global.fetch(`/i18n/catalog.${encodeURIComponent(target)}.json${VERSION_QUERY}`, {
      credentials: "same-origin",
      cache: "no-store"
    })
      .then(res => (res.ok ? res.json() : null))
      .then(data => {
        if (data && typeof data === "object" && !Array.isArray(data)) {
          setupOverlays[target] = data;
          return data;
        }
        return null;
      })
      .catch(() => null)
      .finally(() => {
        delete setupInflight[target];
      });
    return setupInflight[target];
  }

  function catalogEntry(item) {
    if (!item || typeof item !== "object") return item;
    const overlay = activeLanguage !== "pt-BR" ? setupOverlays[activeLanguage] : null;
    if (!overlay) return item;
    const translated = overlay.items && overlay.items[item.name];
    const typeLabel = overlay.types && overlay.types[item.type];
    if (!translated && !typeLabel) return item;
    return {
      ...item,
      cats: translated?.cats || item.cats,
      desc: translated?.desc || item.desc,
      type: typeLabel || item.type
    };
  }

  async function setLanguage(lang, { persist = true } = {}) {
    const target = normalize(lang) || "pt-BR";
    activeLanguage = target;
    if (persist) persistLocal(target);
    await Promise.all([loadCatalog("pt-BR"), loadCatalog(target), loadSetupCatalog(target)]);
    applyDOM();
    return target;
  }

  global.SetupMNOI18n = Object.freeze({
    STORAGE_KEY,
    SUPPORTED,
    normalize,
    stored,
    storedTimestamp,
    persistLocal,
    current,
    t,
    loadCatalog,
    loadSetupCatalog,
    catalogEntry,
    applyDOM,
    setLanguage
  });
})(globalThis);
