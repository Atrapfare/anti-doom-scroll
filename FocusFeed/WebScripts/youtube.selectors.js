/*
 * FocusFeed – YouTube-Selektoren
 * ==============================
 *
 * Hier steht, WAS auf m.youtube.com (mobile Web-Version) ausgeblendet wird. Die Logik steht in
 * focusfeed-core.js. Aufbau der Regeln: siehe Kommentar oben in instagram.selectors.js.
 *
 * YouTube benutzt eigene HTML-Elemente mit sprechenden Namen (ytm-…-renderer). Die sind deutlich
 * stabiler als Klassennamen und daher die erste Wahl. Wenn ein Filter nicht mehr greift:
 * Safari Web Inspector öffnen (README), das Element untersuchen und den Tag-Namen hier eintragen.
 *
 * Pfad-abhängige CSS-Regeln: <html data-ff-path="/watch"> usw. wird von der Engine gesetzt.
 */
window.__ffSelectors = {
  platform: 'youtube',

  rules: [
    // -------------------------------------------------------------------------
    // Shorts: Regale, Shorts-Tab, einzelne Shorts in Listen
    // (/shorts/-URLs blockiert die URL-Regel in YouTubeModule.swift)
    // -------------------------------------------------------------------------
    {
      id: 'shorts',
      label: 'Shorts',
      css: [
        'ytm-reel-shelf-renderer',
        'ytm-shorts-lockup-view-model',
        'ytm-shorts-lockup-view-model-v2',
        'ytm-rich-section-renderer:has(ytm-reel-shelf-renderer)',
        'ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model)',
        'ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model-v2)',
        'ytm-item-section-renderer:has(> ytm-reel-shelf-renderer)',
        'ytm-video-with-context-renderer:has(a[href^="/shorts/"])',
        'ytm-rich-item-renderer:has(a[href^="/shorts/"])',
        'ytm-compact-video-renderer:has(a[href^="/shorts/"])',
        'ytm-pivot-bar-item-renderer:has(.pivot-shorts)',     // Shorts-Tab unten
        'ytm-pivot-bar-item-renderer:has(a[href^="/shorts"])',
        'a[href^="/shorts/"]'
      ],
      js: [
        {
          // „Shorts“-Chips (Suche) und Shorts-Tab auf Kanalseiten
          match: 'ytm-chip-cloud-chip-renderer, [role="tab"], a[role="tab"]',
          text: /^Shorts$/i
        },
        {
          // Shorts-Tab unten (Fallback über das Label)
          match: 'ytm-pivot-bar-item-renderer',
          text: /^Shorts$/i
        }
      ]
    },

    // -------------------------------------------------------------------------
    // Startseiten-Empfehlungen. Die Startseite "/" leitet per URL-Regel auf die Abos um;
    // falls sie doch angezeigt wird, ist der Inhalt hier zusätzlich ausgeblendet.
    // -------------------------------------------------------------------------
    {
      id: 'homeFeed',
      label: 'Startseiten-Empfehlungen',
      css: [
        'html[data-ff-path="/"] ytm-rich-grid-renderer',
        'html[data-ff-path="/"] ytm-section-list-renderer',
        'ytm-pivot-bar-item-renderer:has(.pivot-w2w)',        // „Home“-Tab unten
        'ytm-pivot-bar-item-renderer:has(a[href="/"])'
      ],
      js: [
        {
          match: 'ytm-pivot-bar-item-renderer',
          text: /^(Home|Startseite)$/i
        }
      ]
    },

    // -------------------------------------------------------------------------
    // „Als Nächstes“ / Related-Videos unter dem Video + Endscreen-Vorschläge im Player
    // -------------------------------------------------------------------------
    {
      id: 'related',
      label: 'Related & Endscreen',
      css: [
        'ytm-item-section-renderer[section-identifier="related-items"]',
        'ytm-watch-next-secondary-results-renderer',
        'html[data-ff-path^="/watch"] ytm-video-with-context-renderer',
        'html[data-ff-path^="/watch"] ytm-compact-video-renderer',
        'html[data-ff-path^="/watch"] ytm-compact-autoplay-renderer',
        'html[data-ff-path^="/watch"] ytm-rich-item-renderer',
        'html[data-ff-path^="/watch"] ytm-lockup-view-model',
        'html[data-ff-path^="/watch"] ytm-shelf-renderer',
        'html[data-ff-path^="/watch"] ytm-horizontal-card-list-renderer',
        'html[data-ff-path^="/watch"] ytm-reel-shelf-renderer',
        'html[data-ff-path^="/watch"] ytm-continuation-item-renderer',
        // Endscreen / Vorschläge im Player
        '.ytp-endscreen-content',
        '.ytp-ce-element',
        '.ytp-videowall-still',
        '.ytp-suggestion-set',
        '.ytp-pause-overlay',
        '.html5-endscreen',
        '.videowall-endscreen',
        '.ytm-autonav-endscreen',
        '.ytp-autonav-endscreen',
        'ytm-endscreen-renderer'
      ]
    },

    // -------------------------------------------------------------------------
    // Autoplay des nächsten Videos:
    //   1. Autoplay-Schalter im Player automatisch ausschalten,
    //   2. Countdown-Overlay ausblenden,
    //   3. Wächter in der Engine: Navigation zu /watch kurz nach Videoende ohne Tippen = blockiert.
    // -------------------------------------------------------------------------
    {
      id: 'autoplay',
      label: 'Autoplay',
      css: [
        '.ytp-autonav-endscreen-countdown-overlay',
        '.ytm-autonav-endscreen-countdown-overlay',
        '.ytp-upnext',
        '.autonav-endscreen'
      ],
      js: [
        {
          match: '.ytm-autonav-toggle-button-container[aria-pressed="true"], .ytp-autonav-toggle-button[aria-checked="true"]',
          action: 'click'
        },
        {
          match: 'button[aria-label], div[role="button"][aria-label]',
          aria: /^(autoplay is on|automatische wiedergabe ist aktiviert)/i,
          action: 'click'
        }
      ]
    },

    // -------------------------------------------------------------------------
    // Kommentare (Default: aus = sichtbar)
    // -------------------------------------------------------------------------
    {
      id: 'comments',
      label: 'Kommentare',
      css: [
        'ytm-comments-entry-point-header-renderer',
        'ytm-comment-section-renderer',
        'ytm-item-section-renderer[section-identifier="comment-item-section"]',
        'ytm-engagement-panel-section-list-renderer[panel-target-id="engagement-panel-comments-section"]',
        'ytm-comment-thread-renderer',
        'ytm-comments-simplebox-renderer',
        '#comment-section'
      ]
    },

    // -------------------------------------------------------------------------
    // Immer aktiv: „Open app“-Banner und App-Weiterleitungen
    // -------------------------------------------------------------------------
    {
      id: 'appPromo',
      label: '„Open app“-Banner',
      always: true,
      css: [
        'ytm-mealbar-promo-renderer',
        '.mealbar-promo-renderer',
        'ytm-upsell-dialog-renderer',
        'ytm-statement-banner-renderer',
        'a[href^="vnd.youtube"]',
        'a[href^="youtube://"]',
        'a[href*="apps.apple.com"]',
        'a[href*="itunes.apple.com"]'
      ],
      js: [
        {
          match: 'button, a, ytm-button-renderer',
          text: /^(Open App|Open in app|Open in the YouTube app|Get the app|App öffnen|In der App öffnen)$/i,
          closest: 'ytm-button-renderer, button, a',
          fallbackSelf: true
        }
      ]
    }
  ],

  // Autoplay-Wächter (siehe Regel 'autoplay'): Navigation zu /watch innerhalb von 10 s nach
  // Videoende, ohne dass du getippt hast, wird blockiert.
  autoplayGuard: {
    ruleId: 'autoplay',
    label: 'Autoplay',
    paths: /^\/watch/
  }
};
