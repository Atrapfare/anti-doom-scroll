/*
 * FocusFeed – natives App-Gefühl (plattformunabhängig, documentStart)
 * ===================================================================
 *
 * Nimmt der Website alles, was sie als Website verrät:
 *   - kein Pinch-/Doppeltipp-Zoom, kein Reinzoomen in Eingabefelder
 *   - kein grauer Tipp-Blitz auf Links/Buttons
 *   - kein Text-Markieren und kein Long-Press-Menü (außer in Eingabefeldern)
 *   - keine automatische Schriftvergrößerung, keine Fokus-Ringe bei Touch
 */
(function () {
  'use strict';

  if (window.__ffNative) { return; }
  window.__ffNative = true;

  var STYLE_ID = 'focusfeed-native-style';
  var CSS = [
    'html { -webkit-text-size-adjust: 100% !important; text-size-adjust: 100% !important; }',
    'html, body { touch-action: pan-x pan-y !important; overscroll-behavior-x: none; }',
    '*, *::before, *::after { -webkit-tap-highlight-color: transparent !important; }',
    'body, body * { -webkit-user-select: none; user-select: none; -webkit-touch-callout: none; }',
    'input, textarea, select, [contenteditable]:not([contenteditable="false"]),',
    '[contenteditable]:not([contenteditable="false"]) * {',
    '  -webkit-user-select: text !important; user-select: text !important; -webkit-touch-callout: default !important;',
    '}',
    'a, button, [role="button"], [role="link"], [role="tab"], img, video, svg { touch-action: manipulation; }',
    ':focus:not(:focus-visible) { outline: none !important; }',
    'img, a img { -webkit-user-drag: none; }'
  ].join('\n');

  function injectStyle() {
    if (document.getElementById(STYLE_ID)) { return true; }
    var parent = document.head || document.documentElement;
    if (!parent) { return false; }
    var style = document.createElement('style');
    style.id = STYLE_ID;
    style.textContent = CSS;
    parent.appendChild(style);
    return true;
  }

  // Viewport: Zoom sperren, alle übrigen Angaben der Seite (z. B. viewport-fit) behalten.
  var LOCKED = { 'initial-scale': '1', 'minimum-scale': '1', 'maximum-scale': '1', 'user-scalable': 'no' };

  function lockedContent(content) {
    var parts = {};
    var order = [];
    String(content || 'width=device-width').split(',').forEach(function (item) {
      var kv = item.split('=');
      var key = (kv[0] || '').trim().toLowerCase();
      if (!key) { return; }
      if (!(key in parts)) { order.push(key); }
      parts[key] = (kv[1] || '').trim();
    });
    if (!('width' in parts)) { order.unshift('width'); parts.width = 'device-width'; }
    Object.keys(LOCKED).forEach(function (key) {
      if (!(key in parts)) { order.push(key); }
      parts[key] = LOCKED[key];
    });
    return order.map(function (key) { return parts[key] ? key + '=' + parts[key] : key; }).join(', ');
  }

  function lockViewport() {
    var head = document.head;
    if (!head) { return false; }
    var metas = head.querySelectorAll('meta[name="viewport"]');
    if (metas.length === 0) {
      var meta = document.createElement('meta');
      meta.name = 'viewport';
      meta.content = lockedContent('');
      head.appendChild(meta);
      return true;
    }
    for (var i = 0; i < metas.length; i++) {
      var wanted = lockedContent(metas[i].getAttribute('content'));
      if (metas[i].getAttribute('content') !== wanted) { metas[i].setAttribute('content', wanted); }
    }
    return true;
  }

  function apply() {
    injectStyle();
    lockViewport();
  }

  apply();

  // Seiten setzen Viewport und <head> oft erst später bzw. ändern sie bei SPA-Navigation.
  var pending = false;
  var observer = new MutationObserver(function () {
    if (pending) { return; }
    pending = true;
    setTimeout(function () { pending = false; apply(); }, 50);
  });
  function observe() {
    if (document.head) {
      observer.observe(document.head, { childList: true, subtree: true, attributes: true, attributeFilter: ['content'] });
    } else {
      setTimeout(observe, 30);
    }
  }
  observe();
  document.addEventListener('DOMContentLoaded', apply);

  // Erst melden, wenn wirklich Inhalt sichtbar ist: so lange zeigt die App ihren Ladebildschirm
  // statt einer weißen Fläche.
  var readyTries = 0;
  function checkReady() {
    var body = document.body;
    var text = body ? (body.innerText || '').trim() : '';
    if (text.length > 20 || readyTries++ > 60) {
      try { window.webkit.messageHandlers.focusfeed.postMessage({ type: 'ready' }); } catch (e) { /* außerhalb der App */ }
      return;
    }
    setTimeout(checkReady, 150);
  }
  document.addEventListener('DOMContentLoaded', checkReady);

  // Safari-Gesten-Zoom (gesturestart) zusätzlich unterbinden.
  document.addEventListener('gesturestart', function (e) { e.preventDefault(); }, { passive: false });
})();
