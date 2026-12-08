/*
 * FocusFeed – Instagram-Selektoren
 * ================================
 *
 * Hier steht, WAS auf instagram.com (mobile Web-Version) ausgeblendet wird. Die Logik dazu steht
 * in focusfeed-core.js. Wenn ein Filter nicht mehr greift, weil Instagram sein DOM geändert hat,
 * musst du nur diese Datei anpassen (Anleitung: README, Abschnitt „Selektoren aktualisieren“).
 *
 * Grundsätze:
 *   - Bevorzugt href-Muster, aria-label, role und sichtbare Texte, KEINE obfuskierten Klassen
 *     wie "x1lliihq" (die ändern sich bei jedem Deploy).
 *   - Texte jeweils auf Englisch (FocusFeed erzwingt hl=en) UND Deutsch, falls Instagram die
 *     Sprache deines Accounts verwendet.
 *   - Pfad-abhängige CSS-Regeln: Die Engine setzt <html data-ff-path="/aktueller/pfad/">.
 *     Beispiel: html[data-ff-path="/"] article { … } wirkt nur im Home-Feed.
 *
 * Aufbau einer Regel:
 *   {
 *     id:    'reels',       // muss zur Regel-ID in InstagramModule.swift passen (Ein/Aus-Schalter)
 *     label: 'Reels',       // Anzeige im Debug-Bereich
 *     always: true,         // optional: immer aktiv, kein Schalter
 *     css:   [ … ],         // CSS-Selektoren, sofort ausgeblendet (documentStart, kein Flackern)
 *     js:    [ … ]          // komplexere Treffer, siehe unten (documentEnd + MutationObserver)
 *   }
 *
 * Aufbau eines js-Eintrags:
 *   {
 *     match:   'article span',   // CSS-Selektor der Kandidaten
 *     text:    /^Sponsored$/i,   // optional: textContent (getrimmt) muss passen
 *     aria:    /story/i,         // optional: aria-label muss passen
 *     closest: 'article',        // optional: stattdessen den nächsten Vorfahren ausblenden
 *     fallbackSelf: true,        // optional: Element selbst ausblenden, wenn closest nichts findet
 *     up:      2,                // optional: noch N Ebenen nach oben gehen
 *     notInside: 'article',      // optional: Kandidaten innerhalb dieses Selektors ignorieren
 *     paths:   /^\/$/,           // optional: nur auf passenden Pfaden (location.pathname)
 *     action:  'click',          // optional: statt ausblenden anklicken (z. B. Schalter ausmachen)
 *     allowLarge: true           // optional: Sicherheitsnetz (max. 1 Beitrag pro Treffer) abschalten
 *   }
 */
window.__ffSelectors = {
  platform: 'instagram',

  // Sicherheitsnetz: Ein Treffer darf höchstens EINEN Beitrag (article) enthalten.
  // Verhindert, dass ein kaputter Selektor den ganzen Feed ausblendet.
  containerGuard: 'article',

  rules: [
    // -------------------------------------------------------------------------
    // Reels: Tab, /reels/-Links, Reels (Videos) im Home-Feed, „Suggested reels“
    // -------------------------------------------------------------------------
    {
      id: 'reels',
      label: 'Reels',
      css: [
        'a[href="/reels/"]',                              // Reels-Tab in der unteren Leiste
        'a[href^="/reels/"]',                             // Links in den Reels-Feed
        'a[href$="/reels/"]',                             // Reels-Tab im Profil (/<name>/reels/)
        'html[data-ff-path="/"] article:has(a[href*="/reel/"])'  // Reels im Home-Feed
      ],
      js: [
        {
          // Abschnitt „Suggested reels“ im Feed
          match: 'span, h2, h3, h4, div[role="heading"]',
          text: /^(Suggested reels|Reels for you|Vorgeschlagene Reels|Reels für dich)$/i,
          closest: 'article, section',
          paths: /^\/$/
        }
      ]
    },

    // -------------------------------------------------------------------------
    // Explore: Grid auf /explore/ (die Suchleiste für Accounts bleibt!)
    // /explore/tags/ und /explore/locations/ werden zusätzlich per URL-Regel blockiert.
    // -------------------------------------------------------------------------
    {
      id: 'explore',
      label: 'Explore-Grid',
      css: [
        'html[data-ff-path^="/explore"] main a[href*="/p/"]',
        'html[data-ff-path^="/explore"] main a[href*="/reel/"]',
        'html[data-ff-path^="/explore"] main a[href^="/reels/"]',
        'html[data-ff-path^="/explore"] main video'
      ]
    },

    // -------------------------------------------------------------------------
    // Vorschläge: „Suggested for you“-Accounts und vorgeschlagene Beiträge
    // -------------------------------------------------------------------------
    {
      id: 'suggested',
      label: 'Vorschläge',
      css: [
        'a[href^="/explore/people"]'                      // „See all“ bei Account-Vorschlägen
      ],
      js: [
        {
          // Beiträge mit „Suggested for you“-Kennzeichnung
          match: 'article span, article div',
          text: /^(Suggested for you|Suggested posts?|Vorschläge für dich|Vorgeschlagen für dich|Vorgeschlagene Beiträge)$/i,
          closest: 'article'
        },
        {
          // Karussell „Suggested for you“ außerhalb von Beiträgen: kleinster Container mit
          // Profilbildern und (Follow-)Buttons um die Überschrift herum.
          match: 'span, h2, h3, h4, div[role="heading"]',
          text: /^(Suggested for you|Suggested posts?|Vorschläge für dich|Vorgeschlagene Beiträge)$/i,
          notInside: 'article',
          closest: 'div:has(img):has(button)'
        },
        {
          // Link „See all“ → /explore/people/: den ganzen Vorschlags-Block ausblenden
          match: 'a[href^="/explore/people"]',
          closest: 'div:has(img):has(button)',
          notInside: 'article'
        },
        {
          // Beiträge im Home-Feed mit „Follow“-Button = Account, dem du nicht folgst
          match: 'article header button, article header div[role="button"]',
          text: /^(Follow|Folgen)$/i,
          closest: 'article',
          paths: /^\/$/
        }
      ]
    },

    // -------------------------------------------------------------------------
    // Werbung / Sponsored
    // -------------------------------------------------------------------------
    {
      id: 'ads',
      label: 'Werbung',
      css: [
        // Werbung verlinkt über l.instagram.com auf externe Seiten (normale Posts nicht)
        'html[data-ff-path="/"] article:has(a[href*="l.instagram.com"])',
        'article:has(a[href*="/ads/about"])'
      ],
      js: [
        {
          match: 'article span, article a, article div',
          text: /^(Sponsored|Gesponsert|Ad|Anzeige|Werbung)$/i,
          closest: 'article'
        },
        {
          // Call-to-Action-Buttons, die es nur bei Anzeigen gibt
          match: 'article a, article div[role="button"], article button',
          text: /^(Learn more|Shop now|Install now|Sign up|Book now|Get offer|Order now|Mehr dazu|Jetzt einkaufen|Jetzt installieren|Registrieren|Jetzt buchen|Angebot sichern)$/i,
          closest: 'article',
          paths: /^\/$/
        }
      ]
    },

    // -------------------------------------------------------------------------
    // Stories (Default: aus = sichtbar). /stories/-URLs blockiert die URL-Regel in Swift.
    // -------------------------------------------------------------------------
    {
      id: 'stories',
      label: 'Stories',
      css: [
        'a[href^="/stories/"]',
        'html[data-ff-path="/"] [role="menu"]:has(a[href^="/stories/"])',
        'html[data-ff-path="/"] ul:has(a[href^="/stories/"])'
      ],
      js: [
        {
          // Story-Ringe in der Leiste oben im Feed („Story by …“, „Storys von …“)
          match: 'button[aria-label], div[role="button"][aria-label], a[aria-label], canvas[aria-label]',
          aria: /\bstor(y|ies|ys)\b/i,
          closest: 'ul, [role="menu"], [role="list"], [role="listbox"]',
          fallbackSelf: true,
          paths: /^\/$/
        }
      ]
    },

    // -------------------------------------------------------------------------
    // Modus „Nur Gefolgte“: Feed läuft über /?variant=following (URL-Regel in Swift).
    // Hier nur Reste der „For you“-Umschaltung ausblenden.
    // -------------------------------------------------------------------------
    {
      id: 'modeFollowing',
      label: 'Modus: Nur Gefolgte',
      css: [],
      js: [
        {
          match: 'a, span, div[role="button"], div[role="tab"]',
          text: /^(For you|Für dich)$/i,
          closest: 'a, div[role="button"], div[role="tab"]',
          fallbackSelf: true,
          paths: /^\/$/
        }
      ]
    },

    // -------------------------------------------------------------------------
    // Modus „Nur Nachrichten“: Home-Feed, Reels und Explore komplett weg
    // -------------------------------------------------------------------------
    {
      id: 'modeMessages',
      label: 'Modus: Nur Nachrichten',
      css: [
        'a[href="/"]',                                    // Home-Tab + Logo
        'a[href^="/?variant"]',
        'a[href^="/reels"]',
        'html[data-ff-path="/"] main',
        'html[data-ff-path^="/explore"] main a[href*="/p/"]',
        'html[data-ff-path^="/explore"] main a[href*="/reel/"]'
      ]
    },

    // -------------------------------------------------------------------------
    // Immer aktiv: „Open app“-Banner und App-Store-Links
    // -------------------------------------------------------------------------
    {
      id: 'appPromo',
      label: '„Open app“-Banner',
      always: true,
      css: [
        'a[href*="apps.apple.com"]',
        'a[href*="itunes.apple.com"]',
        'a[href^="instagram://"]',
        'a[href*="app.adjust.com"]'
      ],
      js: [
        {
          match: 'a, button, div[role="button"], span',
          text: /^(Open app|Open Instagram|Open the app|Use the app|Use app|Get the app|Get app|Open in app|App öffnen|Instagram öffnen|App verwenden|App holen|In der App öffnen)$/i,
          closest: 'a, button, div[role="button"]',
          fallbackSelf: true
        }
      ]
    }
  ],

  // ---------------------------------------------------------------------------
  // Feed-Limit: Beiträge im Home-Feed (Pfad "/", auch /?variant=following)
  // ---------------------------------------------------------------------------
  feed: {
    paths: /^\/$/,
    item: 'article',
    // Eindeutiger Schlüssel eines Beitrags (Shortcode aus dem Permalink), damit Beiträge
    // nicht doppelt gezählt werden, wenn Instagram den Feed neu rendert.
    key: function (article) {
      var links = article.querySelectorAll('a[href*="/p/"], a[href*="/reel/"]');
      for (var i = 0; i < links.length; i++) {
        var m = /\/(p|reel)\/([^/?#]+)/.exec(links[i].getAttribute('href') || '');
        if (m) { return m[2]; }
      }
      return null;
    },
    doneTitle: 'Du bist durch ✓',
    doneText: 'Das waren {n} Beiträge. Zeit für etwas anderes.'
  }
};
