/*
 * FocusFeed – Filter-Engine (plattformunabhängig)
 * ==============================================
 *
 * Diese Datei enthält NUR Logik. Was gefiltert wird, steht in den Selektor-Dateien
 * (instagram.selectors.js, youtube.selectors.js), die vor dieser Datei geladen werden und
 * `window.__ffSelectors` setzen. Die Einstellungen setzt Swift als `window.__ffConfig`.
 *
 * Ablauf:
 *   documentStart  → Config + Selektoren + diese Datei werden injiziert:
 *                    - <style> mit allen CSS-Regeln (kein Aufblitzen gefilterter Inhalte)
 *                    - Hooks auf history.pushState/replaceState, popstate und Navigation API
 *                      (SPA-Navigationen laufen nicht durch WKNavigationDelegate)
 *   documentEnd    → window.__focusfeed.start():
 *                    - JS-Regeln (Text/aria-Label/closest) anwenden
 *                    - MutationObserver (gedrosselt) für nachgeladene Inhalte
 *                    - Feed-Limit
 *
 * Kommunikation nach Swift über window.webkit.messageHandlers.focusfeed:
 *   { type: 'blocked', ruleId, label, url, redirect, stay }
 *   { type: 'stats',   rules: [{ id, label, enabled, count }], url }
 *   { type: 'log',     message }
 *
 * Swift ruft auf:
 *   window.__focusfeed.updateConfig(config)   – Einstellungen live übernehmen (ohne Reload)
 *   window.__focusfeed.pauseAllMedia()        – z. B. bei Erreichen des Tageslimits
 */
(function () {
  'use strict';

  if (window.__focusfeed) { return; }

  var SEL = window.__ffSelectors || { platform: 'unknown', rules: [] };
  var config = window.__ffConfig || { enabled: {}, urlRules: [], highlight: false, feedLimit: 0 };

  var ATTR = 'data-ff-hide';           // Markierung gefilterter Elemente: data-ff-hide="ads reels"
  var FEED_TOKEN = '__feedlimit';
  var STYLE_ID = 'focusfeed-style';
  var OVERLAY_ID = 'focusfeed-feed-end';
  var THROTTLE_MS = 300;

  // ---------------------------------------------------------------------------
  // Hilfsfunktionen
  // ---------------------------------------------------------------------------

  function post(message) {
    try {
      window.webkit.messageHandlers.focusfeed.postMessage(message);
    } catch (e) { /* außerhalb von FocusFeed (z. B. beim Testen im Browser) */ }
  }

  function log(message) { post({ type: 'log', message: String(message) }); }

  function toRegExp(value) {
    if (!value) { return null; }
    if (value instanceof RegExp) { return value; }
    try { return new RegExp(value); } catch (e) { log('Ungültiger RegExp: ' + value); return null; }
  }

  function ruleEnabled(rule) {
    return rule.always === true || !!(config.enabled && config.enabled[rule.id]);
  }

  function pathMatches(spec) {
    var re = toRegExp(spec.paths);
    return !re || re.test(location.pathname);
  }

  function pauseAllMedia() {
    var media = document.querySelectorAll('video, audio');
    for (var i = 0; i < media.length; i++) {
      try { media[i].pause(); } catch (e) { /* ignorieren */ }
    }
  }

  // ---------------------------------------------------------------------------
  // URL-Regeln (Quelle: Swift, siehe *Module.swift → urlRules)
  // ---------------------------------------------------------------------------

  var urlRules = [];

  function compileURLRules() {
    urlRules = [];
    (config.urlRules || []).forEach(function (rule) {
      var re = toRegExp(rule.pattern);
      if (re) { urlRules.push({ rule: rule, re: re }); }
    });
  }

  /** Pfad + Query, genau wie URLBlocker.target(of:) in Swift. null = anderer Host. */
  function targetOf(urlString) {
    var u;
    try { u = new URL(String(urlString), location.href); } catch (e) { return null; }
    if (u.host !== location.host) { return null; }
    return u.pathname + (u.search.length > 1 ? u.search : '');
  }

  function checkURL(urlString) {
    var target = targetOf(urlString);
    if (target === null) { return null; }
    for (var i = 0; i < urlRules.length; i++) {
      if (urlRules[i].re.test(target)) { return urlRules[i].rule; }
    }
    return null;
  }

  var lastBlock = { url: null, at: 0 };

  function reportBlocked(rule, urlString) {
    var url;
    try { url = new URL(String(urlString), location.href).href; } catch (e) { url = String(urlString); }
    var now = Date.now();
    if (lastBlock.url === url && now - lastBlock.at < 1500) { return; }
    lastBlock = { url: url, at: now };
    if (rule.stay) { pauseAllMedia(); }
    post({
      type: 'blocked',
      ruleId: rule.id,
      label: rule.label || rule.id,
      url: url,
      redirect: rule.redirect || null,
      stay: !!rule.stay
    });
  }

  // ---------------------------------------------------------------------------
  // Autoplay-Wächter: Navigation zu einem neuen Video kurz nach Videoende ohne
  // Benutzereingabe = Autoplay → blockieren (konfiguriert über SEL.autoplayGuard).
  // ---------------------------------------------------------------------------

  var lastMediaEnded = 0;
  var lastUserGesture = 0;

  document.addEventListener('ended', function (event) {
    var t = event.target;
    if (t && (t.tagName === 'VIDEO' || t.tagName === 'AUDIO')) { lastMediaEnded = Date.now(); }
  }, true);

  // Nur echte Eingaben zählen (isTrusted), nicht die Klicks der Engine selbst (action: 'click').
  ['touchend', 'click', 'keydown'].forEach(function (type) {
    document.addEventListener(type, function (event) {
      if (event.isTrusted) { lastUserGesture = Date.now(); }
    }, true);
  });

  function autoplayGuardHit(urlString) {
    var guard = SEL.autoplayGuard;
    if (!guard || !(config.enabled && config.enabled[guard.ruleId])) { return null; }
    var now = Date.now();
    if (now - lastMediaEnded > 10000 || now - lastUserGesture < 1500) { return null; }
    var target = targetOf(urlString);
    var re = toRegExp(guard.paths);
    if (target === null || (re && !re.test(target))) { return null; }
    return { id: guard.ruleId, label: guard.label || 'Autoplay', stay: true };
  }

  // ---------------------------------------------------------------------------
  // Navigations-Hooks (SPA)
  // ---------------------------------------------------------------------------

  function shouldBlockNavigation(url, isReplace) {
    if (url === undefined || url === null || url === '') { return false; }
    var hit = checkURL(url) || autoplayGuardHit(url);
    if (!hit) { return false; }
    // replaceState auf ein Umleitungs-Ziel (z. B. Seite entfernt ?variant=following aus der URL):
    // still verhindern statt neu zu laden, sonst droht eine Endlosschleife.
    if (isReplace && hit.redirect) { return true; }
    reportBlocked(hit, url);
    return true;
  }

  ['pushState', 'replaceState'].forEach(function (name) {
    var original = history[name];
    if (typeof original !== 'function') { return; }
    var isReplace = name === 'replaceState';
    history[name] = function (state, title, url) {
      if (shouldBlockNavigation(url, isReplace)) { return undefined; }
      var result = original.apply(this, arguments);
      onLocationMaybeChanged();
      return result;
    };
  });

  window.addEventListener('popstate', function () {
    var hit = checkURL(location.href);
    if (hit) { reportBlocked(hit, location.href); }
    onLocationMaybeChanged();
  }, true);

  // Navigation API (neuere WebKit-Versionen): Navigationen schon vor dem Start abbrechen.
  if (window.navigation && typeof window.navigation.addEventListener === 'function') {
    window.navigation.addEventListener('navigate', function (event) {
      try {
        if (!event.destination || event.hashChange || event.downloadRequest) { return; }
        var url = event.destination.url;
        var hit = checkURL(url) || autoplayGuardHit(url);
        if (hit && event.cancelable) {
          event.preventDefault();
          reportBlocked(hit, url);
        }
      } catch (e) { /* ignorieren */ }
    });
  }

  var lastHref = null;

  function setPathAttribute() {
    if (document.documentElement) {
      document.documentElement.setAttribute('data-ff-path', location.pathname);
    }
  }

  /** Wird bei jeder (möglichen) URL-Änderung aufgerufen – auch als Sicherheitsnetz im Pass. */
  function onLocationMaybeChanged() {
    if (location.href === lastHref) { return; }
    lastHref = location.href;
    setPathAttribute();
    resetFeed();
    var hit = checkURL(location.href);
    if (hit) { reportBlocked(hit, location.href); }
    schedule();
  }

  // ---------------------------------------------------------------------------
  // CSS
  // ---------------------------------------------------------------------------

  function hideDeclaration() {
    return config.highlight
      ? 'outline: 3px solid #ff2d55 !important; outline-offset: -3px !important; background-color: rgba(255, 45, 85, 0.12) !important;'
      : 'display: none !important;';
  }

  function buildCSS() {
    var decl = hideDeclaration();
    var lines = [];
    SEL.rules.forEach(function (rule) {
      if (!ruleEnabled(rule)) { return; }
      var selectors = (rule.css || []).concat(['[' + ATTR + '~="' + rule.id + '"]']);
      // Ein Block pro Selektor: Ein ungültiger Selektor macht so nicht die ganze Regel kaputt.
      selectors.forEach(function (selector) { lines.push(selector + ' { ' + decl + ' }'); });
    });
    // Beiträge hinter dem Feed-Limit: unsichtbar, aber mit Höhe (damit kein Nachlade-Loop entsteht).
    lines.push('[' + ATTR + '~="' + FEED_TOKEN + '"] { '
      + (config.highlight ? decl : 'visibility: hidden !important; pointer-events: none !important;') + ' }');
    return lines.join('\n');
  }

  function ensureStyle() {
    var root = document.documentElement;
    if (!root) { return; }
    var style = document.getElementById(STYLE_ID);
    if (!style) {
      style = document.createElement('style');
      style.id = STYLE_ID;
      (document.head || root).appendChild(style);
    }
    var css = buildCSS();
    if (style.textContent !== css) { style.textContent = css; }
  }

  // ---------------------------------------------------------------------------
  // JS-Regeln (Text, aria-label, closest …)
  // ---------------------------------------------------------------------------

  function mark(element, token) {
    var current = element.getAttribute(ATTR);
    var tokens = current ? current.split(' ') : [];
    if (tokens.indexOf(token) === -1) {
      tokens.push(token);
      element.setAttribute(ATTR, tokens.join(' '));
    }
  }

  function unmark(element, token) {
    var current = element.getAttribute(ATTR);
    if (!current) { return; }
    var tokens = current.split(' ').filter(function (t) { return t && t !== token; });
    if (tokens.length) { element.setAttribute(ATTR, tokens.join(' ')); } else { element.removeAttribute(ATTR); }
  }

  function clearMarks() {
    var marked = document.querySelectorAll('[' + ATTR + ']');
    for (var i = 0; i < marked.length; i++) { marked[i].removeAttribute(ATTR); }
  }

  /**
   * Sicherheitsnetz: Nie die ganze Seite oder mehrere Beiträge auf einmal ausblenden,
   * falls ein Selektor nach einem DOM-Update plötzlich zu viel trifft.
   */
  function isTooLarge(element, spec) {
    if (element === document.body || element === document.documentElement) { return true; }
    if (spec.allowLarge) { return false; }
    if (element.matches('main, [role="main"]') || element.querySelector('main, [role="main"]')) { return true; }
    var guard = SEL.containerGuard;   // z. B. 'article' – max. ein Beitrag pro Treffer
    if (guard) {
      try { if (element.querySelectorAll(guard).length > 1) { return true; } } catch (e) { /* ignorieren */ }
    }
    return false;
  }

  var clickedAt = typeof WeakMap === 'function' ? new WeakMap() : null;

  function applyJSRule(rule, spec) {
    if (!pathMatches(spec)) { return; }
    var nodes;
    try { nodes = document.querySelectorAll(spec.match); } catch (e) { log('Ungültiger Selektor in ' + rule.id + ': ' + spec.match); return; }
    var textRe = toRegExp(spec.text);
    var ariaRe = toRegExp(spec.aria);

    for (var i = 0; i < nodes.length; i++) {
      var el = nodes[i];
      if (spec.notInside && el.closest(spec.notInside)) { continue; }
      if (textRe && !textRe.test((el.textContent || '').trim())) { continue; }
      if (ariaRe && !ariaRe.test(el.getAttribute('aria-label') || '')) { continue; }

      if (spec.action === 'click') {
        var last = clickedAt ? clickedAt.get(el) : 0;
        if (!last || Date.now() - last > 3000) {
          if (clickedAt) { clickedAt.set(el, Date.now()); }
          try { el.click(); } catch (e) { /* ignorieren */ }
        }
        continue;
      }

      var target = el;
      if (spec.closest) {
        var found = null;
        try { found = el.closest(spec.closest); } catch (e) { /* ungültiger Selektor */ }
        if (found) { target = found; } else if (!spec.fallbackSelf) { continue; }
      }
      for (var up = 0; up < (spec.up || 0) && target.parentElement; up++) { target = target.parentElement; }

      if (isTooLarge(target, spec)) {
        log('Regel ' + rule.id + ' übersprungen (Treffer zu groß): ' + spec.match);
        continue;
      }
      mark(target, rule.id);
    }
  }

  // ---------------------------------------------------------------------------
  // Feed-Limit: nach N Beiträgen ist Schluss („Du bist durch“)
  // ---------------------------------------------------------------------------

  var feed;
  var clampY = null;          // maximale Scrollposition, wenn das Limit erreicht ist
  var firstBlocked = null;    // erster Beitrag hinter dem Limit

  function resetFeed() {
    feed = { order: [], index: {} };
    clampY = null;
    firstBlocked = null;
    hideOverlay();
  }
  resetFeed();

  function feedKey(element) {
    var spec = SEL.feed;
    if (spec && typeof spec.key === 'function') {
      try { return spec.key(element); } catch (e) { return null; }
    }
    return null;
  }

  function isFilteredByRule(element) {
    // Per CSS ausgeblendet (display: none) → keine Layout-Boxen
    if (!config.highlight && element.getClientRects().length === 0) { return true; }
    var marked = element.closest('[' + ATTR + ']');
    if (!marked) { return false; }
    return marked.getAttribute(ATTR).split(' ').some(function (t) { return t && t !== FEED_TOKEN; });
  }

  function applyFeedLimit() {
    var spec = SEL.feed;
    var limit = config.feedLimit | 0;
    if (!spec || limit <= 0 || !pathMatches(spec)) {
      clampY = null; firstBlocked = null; hideOverlay();
      return;
    }

    var items;
    try { items = document.querySelectorAll(spec.item); } catch (e) { return; }

    for (var i = 0; i < items.length; i++) {
      var el = items[i];
      if (isFilteredByRule(el)) { unmark(el, FEED_TOKEN); continue; }
      var key = feedKey(el);
      if (!key) {
        // Noch nicht fertig geladen: nur verstecken, wenn das Limit schon erreicht ist.
        if (feed.order.length >= limit) { mark(el, FEED_TOKEN); }
        continue;
      }
      if (!Object.prototype.hasOwnProperty.call(feed.index, key)) {
        feed.index[key] = feed.order.length;
        feed.order.push(key);
      }
      if (feed.index[key] < limit) { unmark(el, FEED_TOKEN); } else { mark(el, FEED_TOKEN); }
    }

    firstBlocked = feed.order.length >= limit
      ? document.querySelector('[' + ATTR + '~="' + FEED_TOKEN + '"]')
      : null;

    if (firstBlocked && !config.highlight) {
      var rect = firstBlocked.getBoundingClientRect();
      clampY = Math.max(0, rect.top + window.scrollY - window.innerHeight + 200);
    } else {
      clampY = null;
    }
    enforceClamp();
  }

  function enforceClamp() {
    if (clampY !== null && window.scrollY > clampY) {
      window.scrollTo(0, clampY);
    }
    var visible = false;
    if (firstBlocked && firstBlocked.isConnected) {
      visible = firstBlocked.getBoundingClientRect().top < window.innerHeight;
    }
    if (visible) { showOverlay(); } else { hideOverlay(); }
  }

  document.addEventListener('scroll', enforceClamp, { passive: true, capture: true });

  function showOverlay() {
    var root = document.documentElement;
    if (!root) { return; }
    var overlay = document.getElementById(OVERLAY_ID);
    if (!overlay) {
      overlay = document.createElement('div');
      overlay.id = OVERLAY_ID;
      overlay.setAttribute('style', [
        'position: fixed', 'left: 16px', 'right: 16px',
        'bottom: calc(env(safe-area-inset-bottom, 0px) + 72px)',
        'z-index: 2147483647', 'padding: 20px 18px', 'border-radius: 18px',
        'background: rgba(28, 28, 30, 0.95)', 'color: #fff', 'text-align: center',
        'font: 15px/1.4 -apple-system, system-ui, sans-serif',
        'box-shadow: 0 10px 30px rgba(0, 0, 0, 0.35)'
      ].join(';'));

      var title = document.createElement('div');
      title.setAttribute('style', 'font-weight: 700; font-size: 19px; margin-bottom: 6px;');
      title.textContent = (SEL.feed && SEL.feed.doneTitle) || 'Du bist durch ✓';

      var text = document.createElement('div');
      text.className = 'ff-text';

      var button = document.createElement('button');
      button.textContent = 'Nach oben';
      button.setAttribute('style', 'margin-top: 14px; padding: 9px 18px; border: 0; border-radius: 999px; background: #fff; color: #000; font: 600 15px -apple-system, system-ui, sans-serif;');
      button.addEventListener('click', function () { window.scrollTo({ top: 0, behavior: 'smooth' }); });

      overlay.appendChild(title);
      overlay.appendChild(text);
      overlay.appendChild(button);
      root.appendChild(overlay);
    }
    var template = (SEL.feed && SEL.feed.doneText) || 'Das waren {n} Beiträge.';
    var message = template.replace('{n}', String(config.feedLimit | 0));
    var textEl = overlay.querySelector('.ff-text');
    if (textEl && textEl.textContent !== message) { textEl.textContent = message; }
    overlay.style.display = 'block';
  }

  function hideOverlay() {
    var overlay = document.getElementById(OVERLAY_ID);
    if (overlay) { overlay.style.display = 'none'; }
  }

  // ---------------------------------------------------------------------------
  // Debug-Statistik: Anzahl gefilterter Elemente pro Regel
  // ---------------------------------------------------------------------------

  var lastStatsJSON = '';
  var lastStatsAt = 0;
  var statsTimer = null;

  function countFor(rule) {
    var n = 0;
    (rule.css || []).forEach(function (selector) {
      try { n += document.querySelectorAll(selector).length; } catch (e) { /* ungültig */ }
    });
    n += document.querySelectorAll('[' + ATTR + '~="' + rule.id + '"]').length;
    return n;
  }

  function reportStats() {
    var now = Date.now();
    if (now - lastStatsAt < 1500) {
      if (!statsTimer) {
        statsTimer = setTimeout(function () { statsTimer = null; reportStats(); }, 1500);
      }
      return;
    }
    lastStatsAt = now;
    var rules = SEL.rules.map(function (rule) {
      var enabled = ruleEnabled(rule);
      return { id: rule.id, label: rule.label || rule.id, enabled: enabled, count: enabled ? countFor(rule) : 0 };
    });
    if (SEL.feed) {
      rules.push({
        id: FEED_TOKEN,
        label: 'Feed-Limit',
        enabled: (config.feedLimit | 0) > 0,
        count: document.querySelectorAll('[' + ATTR + '~="' + FEED_TOKEN + '"]').length
      });
    }
    var json = JSON.stringify(rules);
    if (json === lastStatsJSON) { return; }
    lastStatsJSON = json;
    post({ type: 'stats', rules: rules, url: location.href });
  }

  // ---------------------------------------------------------------------------
  // Durchlauf + MutationObserver (gedrosselt)
  // ---------------------------------------------------------------------------

  function pass() {
    ensureStyle();
    onLocationMaybeChanged();
    SEL.rules.forEach(function (rule) {
      if (!ruleEnabled(rule)) { return; }
      (rule.js || []).forEach(function (spec) { applyJSRule(rule, spec); });
    });
    applyFeedLimit();
    reportStats();
  }

  var scheduled = false;
  var lastRun = 0;

  function run() {
    scheduled = false;
    lastRun = Date.now();
    try { pass(); } catch (e) { log('Filter-Durchlauf fehlgeschlagen: ' + (e && e.stack || e)); }
  }

  function schedule() {
    if (scheduled) { return; }
    scheduled = true;
    setTimeout(run, Math.max(0, THROTTLE_MS - (Date.now() - lastRun)));
  }

  var started = false;

  function start() {
    if (started || !document.documentElement) { return; }
    started = true;
    new MutationObserver(schedule).observe(document.documentElement, { childList: true, subtree: true });
    // Sicherheitsnetz für Änderungen, die keine DOM-Knoten hinzufügen (z. B. Attribute).
    setInterval(schedule, 2000);
    run();
  }

  function updateConfig(newConfig) {
    if (newConfig) { config = newConfig; }
    compileURLRules();
    clearMarks();
    resetFeed();
    lastStatsJSON = '';
    ensureStyle();
    var hit = checkURL(location.href);
    if (hit) { reportBlocked(hit, location.href); }
    run();
  }

  // ---------------------------------------------------------------------------
  // Initialisierung (documentStart)
  // ---------------------------------------------------------------------------

  compileURLRules();
  setPathAttribute();
  ensureStyle();
  lastHref = location.href;
  (function () {
    var hit = checkURL(location.href);
    if (hit) { reportBlocked(hit, location.href); }
  })();
  if (!document.documentElement) {
    document.addEventListener('readystatechange', ensureStyle, { once: true });
  }
  document.addEventListener('DOMContentLoaded', start, { once: true });

  window.__focusfeed = {
    version: 1,
    start: start,
    updateConfig: updateConfig,
    pauseAllMedia: pauseAllMedia,
    refresh: run,
    getConfig: function () { return config; }
  };
})();
