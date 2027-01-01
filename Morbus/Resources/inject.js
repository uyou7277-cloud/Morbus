// Passt TikToks Desktop-Webseite an den iPhone-Bildschirm an und blendet alle Feeds aus.
// `window.__morbusTab` wird von Browser.swift vor diesem Skript gesetzt.
//
// TikToks CSS-Klassen ändern sich bei jedem Update, die data-e2e-Namen kaum.
// Deshalb hängt hier alles an data-e2e und an der Verschachtelung.
(() => {
  if (window.__morbusLoaded) return;
  window.__morbusLoaded = true;

  const isActivityTab = window.__morbusTab === 'activity';
  const e2e = (name) => `[data-e2e="${name}"]`;
  const LIST = e2e('dm-new-conversation-list');
  const CHAT = e2e('dm-new-chatbox');
  const ITEM = e2e('dm-new-conversation-item');
  const SIDE_NAV = '#app > div > div:not([id^="main-content"]):has([data-e2e^="nav-"], [data-e2e^="side-nav-"])';
  const VIDEO_PAGE = '#main-content-video_detail';

  // Breite Desktop-Elemente lassen iOS sonst die ganze Seite herauszoomen, und dabei bleibt es dann.
  const VIEWPORT = 'width=device-width, initial-scale=1, minimum-scale=1, maximum-scale=1';

  const css = `
    html, body { overflow-x: hidden !important; }
    input, textarea, [contenteditable="true"] { font-size: 16px !important; }

    /* Seitenleiste (Für dich, Entdecken, Shop, LIVE ...), Websuche, Werbung, Vorschläge */
    html:not(.mb-panel) ${SIDE_NAV} { display: none !important; }
    ${e2e('search-box')}, ${e2e('cinema-mode-search')}, ${e2e('show-suggested-accounts')}, ${e2e('side-nav-utilities')},
    ${e2e('top-right-action-bar-get-coin')}, ${e2e('bottom-cta-container')} { display: none !important; }

    /* Einzelnes Video: alles, was danach als Empfehlung kommt */
    article[id^="one-column-item-"]:not(#one-column-item-0),
    ${VIDEO_PAGE} ${e2e('feed-navigation-next')}, ${VIDEO_PAGE} ${e2e('feed-navigation-prev')},
    ${e2e('video-detail-related-video')}, ${e2e('more-menu-popover_autoscroll')},
    ${e2e('right-click-menu-popover_auto-scroll')},
    ${e2e('cinema-playback-control-autoscroll')} { display: none !important; }

    /* Einzelnes Video: volle Breite, Knöpfe (Like, Teilen ...) liegen über dem Video */
    #column-list-container, #one-column-item-0, #one-column-item-0 > div,
    #one-column-item-0 ${e2e('feed-video')} { width: 100vw !important; max-width: 100vw !important;
      min-width: 0 !important; margin-left: 0 !important; margin-right: 0 !important;
      padding-left: 0 !important; padding-right: 0 !important; }
    ${VIDEO_PAGE}, ${VIDEO_PAGE} > div, ${VIDEO_PAGE} > div > div { padding-left: 0 !important;
      padding-right: 0 !important; margin-left: 0 !important; margin-right: 0 !important; }
    #one-column-item-0 ${e2e('feed-video')} + section { position: absolute !important; right: 8px !important;
      bottom: 110px !important; z-index: 2; margin: 0 !important; padding: 8px 4px !important;
      background: var(--ui-page-flat-1, #fff); border-radius: 24px; }
    ${e2e('anchoring-player-column')} { padding: 0 !important; }
    #column-list-container { left: 0 !important; }

    /* Aufklapp-Panel der Seitenleiste (Chatliste, Aktivität) bildschirmfüllend */
    html.mb-panel ${SIDE_NAV} { position: absolute !important; visibility: hidden !important; }
    [data-mb-panel] { visibility: visible !important; position: fixed !important; inset: 0 !important;
      width: 100% !important; max-width: none !important; height: 100% !important; margin: 0 !important;
      border: 0 !important; border-radius: 0 !important; transform: none !important;
      transition: none !important; animation: none !important; }
    [data-mb-wide] { width: 100% !important; max-width: none !important; }

    /* Nachrichten: entweder Chatliste oder Chat */
    html.mb-dm ${CHAT} { position: fixed !important; inset: 44px 0 0 0 !important; width: 100% !important;
      max-width: none !important; height: auto !important; margin: 0 !important; border-radius: 0 !important;
      box-shadow: none !important; z-index: 2 !important;
      --msg-max-width: 250px !important; --msg-row-padding-start: 12px !important; }
    html.mb-dm:not(.mb-chat) ${CHAT} { display: none !important; }
    html.mb-dm.mb-chat [data-mb-panel] { display: none !important; }
    #mb-back, #mb-comments { display: none; font: 600 17px -apple-system, sans-serif; cursor: pointer; }
    html.mb-dm.mb-chat #mb-back { display: flex; position: fixed; top: 0; left: 0; right: 0; height: 44px;
      z-index: 3; align-items: center; background: var(--ui-page-flat-1, #fff); border: 0; border-bottom: 1px solid #8884;
      padding: 0 16px; color: #fe2c55; }

    /* Aktivität: der Rest der Seite ist nur Träger für das Panel */
    html.mb-activity [id^="main-content"] { visibility: hidden !important; }

    /* Video-Ansicht (aus Chat oder Profil): Video volle Breite, Kommentare von unten */
    [data-mb-player] { flex: 0 0 100% !important; width: 100% !important; max-width: none !important;
      grid-column: 1 / -1 !important; grid-row: 1 !important; isolation: isolate; }
    [data-mb-side] { position: fixed !important; inset: 35% 0 0 0 !important; width: 100% !important;
      max-width: none !important; height: 65% !important; z-index: 3002 !important; background: var(--ui-page-flat-1, #fff);
      border-radius: 14px 14px 0 0 !important; overflow: hidden auto !important; }
    [data-mb-side] > * { max-width: 100% !important; }
    html:not(.mb-comments) [data-mb-side] { display: none !important; }
    html.mb-player #mb-comments { display: block; position: fixed; top: 20px; left: 50%;
      transform: translateX(-50%); z-index: 3001; height: 40px; padding: 0 16px; border: 0;
      border-radius: 20px; background: #0009; color: #fff; font-size: 15px; }
  `;

  const has = (name) => document.documentElement.classList.contains(name);
  const setClass = (name, on) => {
    if (has(name) !== on) document.documentElement.classList.toggle(name, on);
  };
  const mark = (el, name) => { if (!el.hasAttribute(name)) el.setAttribute(name, ''); };

  function button(id, text, onClick) {
    if (document.getElementById(id)) return;
    const el = document.createElement('button');
    el.id = id;
    el.textContent = text;
    el.addEventListener('click', onClick);
    document.body.append(el);
  }

  // Das Panel ist das nächste fixierte Element um den Inhalt herum. Fehlt es, füllt der Inhalt selbst.
  function markPanel(content) {
    if (content.closest('[data-mb-panel]')) return;
    const nav = document.querySelector(SIDE_NAV);
    const inner = [content];
    for (let p = content.parentElement; p && nav?.contains(p); p = p.parentElement) {
      if (getComputedStyle(p).position === 'fixed') {
        inner.forEach((el) => mark(el, 'data-mb-wide'));
        mark(p, 'data-mb-panel');
        return;
      }
      inner.push(p);
    }
    mark(content, 'data-mb-panel');
  }

  // In der Video-Ansicht stehen Player und Kommentarspalte nebeneinander. Beide markieren.
  function markPlayer() {
    for (const video of document.querySelectorAll('video')) {
      if (video.closest('#one-column-item-0') || video.closest('#stories-player')) continue;
      let overlay = video.parentElement;
      while (overlay && getComputedStyle(overlay).position !== 'fixed') overlay = overlay.parentElement;
      if (!overlay || overlay.hasAttribute('data-mb-panel')) continue;
      for (let el = video; el !== overlay; el = el.parentElement) {
        const side = el.nextElementSibling;
        const display = getComputedStyle(el.parentElement).display;
        if (side && /flex|grid/.test(display) && (side.hasAttribute('data-mb-side') || side.scrollWidth >= 250)) {
          mark(el, 'data-mb-player');
          mark(side, 'data-mb-side');
          return true;
        }
      }
    }
    return false;
  }

  function reportUser() {
    let name = null;
    try {
      const data = JSON.parse(document.getElementById('__UNIVERSAL_DATA_FOR_REHYDRATION__').textContent);
      name = data.__DEFAULT_SCOPE__['webapp.app-context'].user.uniqueId;
    } catch { /* nicht angemeldet oder Seite noch nicht geladen */ }
    if (!name) {
      const href = document.querySelector(e2e('nav-profile'))?.closest('a')?.getAttribute('href') ?? '';
      name = href.match(/^\/@([^/?]+)/)?.[1];
    }
    if (!name || name === window.__morbusUser) return;
    window.__morbusUser = name;
    window.webkit?.messageHandlers?.morbus?.postMessage(name);
  }

  let path = null;
  let lastActivityClick = 0;

  function update() {
    if (!document.body) return;
    if (!document.getElementById('mb-style')) {
      const style = document.createElement('style');
      style.id = 'mb-style';
      style.textContent = css;
      (document.head ?? document.documentElement).append(style);
    }
    const viewport = document.querySelector('meta[name="viewport"]');
    if (viewport && viewport.content !== VIEWPORT) viewport.content = VIEWPORT;
    button('mb-back', '‹ Chats', () => setClass('mb-chat', false));
    button('mb-comments', 'Kommentare', () => setClass('mb-comments', !has('mb-comments')));

    const onMessages = location.pathname.startsWith('/messages');
    if (path !== location.pathname) {
      const cameFromVideo = /\/(video|photo)\//.test(path ?? '');
      path = location.pathname;
      setClass('mb-comments', false);
      // Der "Nachricht"-Knopf auf einem Profil öffnet /messages?u=... und damit direkt den Chat.
      // Nach dem Schließen eines Videos bleibt der Chat offen, aus dem es kam.
      if (onMessages && !cameFromVideo) setClass('mb-chat', new URLSearchParams(location.search).has('u'));
    }

    const isPlayer = markPlayer();
    setClass('mb-player', isPlayer);
    if (!isPlayer) setClass('mb-comments', false);

    const list = document.querySelector(LIST);
    const inOverlay = isPlayer && /\/(video|photo)\//.test(path);
    const showsMessages = onMessages || (inOverlay && has('mb-dm'));
    setClass('mb-dm', showsMessages && !!list);
    if (showsMessages && list) markPanel(list);

    // Träger der Aktivität-Liste ist das eigene Profil. Angetippte Profile und Videos sind normal.
    reportUser();
    const onActivity = isActivityTab && path === `/@${window.__morbusUser}`;
    setClass('mb-activity', onActivity);
    if (onActivity) {
      // Eine zweite, unsichtbare Kopie steckt im Seitenkopf.
      const inbox = [...document.querySelectorAll(e2e('inbox-notifications'))].find((el) => !el.closest('#app-header'));
      if (inbox) {
        markPanel(inbox);
      } else if (Date.now() - lastActivityClick > 2000) {
        const nav = document.querySelector(e2e('nav-activity'));
        if (nav) {
          lastActivityClick = Date.now();
          nav.click();
        }
      }
    }
    setClass('mb-panel', has('mb-dm') || onActivity);
  }

  document.addEventListener('click', (event) => {
    const hit = (selector) => event.target.closest?.(selector);
    if (hit(ITEM) && !hit(e2e('conversation-more-action'))) setClass('mb-chat', true);
  }, true);

  let scheduled = false;
  const schedule = () => {
    if (scheduled) return;
    scheduled = true;
    setTimeout(() => { scheduled = false; update(); }, 50);
  };
  new MutationObserver(schedule).observe(document, { childList: true, subtree: true });
  setInterval(update, 1000);
  update();
})();
