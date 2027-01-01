// Passt TikToks Desktop-Webseite an den iPhone-Bildschirm an und blendet alle Feeds aus.
// `window.__morbusTab` und `window.__morbusCSS` (theme.css, chat.css, pages.css) setzt Browser.swift vor diesem Skript.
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
    html.mb-dm ${CHAT} { position: fixed !important; inset: 0 !important; width: 100% !important;
      max-width: none !important; height: auto !important; margin: 0 !important; border-radius: 0 !important;
      box-shadow: none !important; z-index: 2 !important; }
    html.mb-dm:not(.mb-chat) ${CHAT} { display: none !important; }
    html.mb-dm.mb-chat [data-mb-panel] { display: none !important; }
    #mb-comments { display: none; font: 600 15px -apple-system, sans-serif; cursor: pointer; }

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
      border-radius: 20px; background: #0009; color: #fff; }
  ` + (window.__morbusCSS ?? '');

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

  // Eigene Nachrichten laufen von rechts nach links. Nur daran sind sie zu erkennen.
  function markMessages() {
    const items = [...document.querySelectorAll(e2e('dm-new-chat-item'))];
    const isMine = (item) => item.hasAttribute('data-mb-me');
    for (const item of items) {
      const row = item.querySelector('[data-area="Actions"]');
      if (row) item.toggleAttribute('data-mb-me', getComputedStyle(row).flexDirection === 'row-reverse');
    }
    items.forEach((item, index) => {
      const next = items[index + 1];
      const startsBlock = next?.previousElementSibling?.matches(e2e('dm-new-time-separator'));
      item.toggleAttribute('data-mb-last', !next || startsBlock || isMine(next) !== isMine(item));
    });
  }

  function findUser() {
    let name = null;
    try {
      const data = JSON.parse(document.getElementById('__UNIVERSAL_DATA_FOR_REHYDRATION__').textContent);
      name = data.__DEFAULT_SCOPE__['webapp.app-context'].user.uniqueId;
    } catch { /* nicht angemeldet oder Seite noch nicht geladen */ }
    if (!name) {
      const href = document.querySelector(e2e('nav-profile'))?.closest('a')?.getAttribute('href') ?? '';
      name = href.match(/^\/@([^/?]+)/)?.[1];
    }
    if (name) window.__morbusUser = name;
  }

  // Die App blendet danach Tab-Leiste und Zurück-Knopf ein oder aus.
  let lastState = '';
  function reportState() {
    const state = {
      user: window.__morbusUser ?? '',
      chat: has('mb-dm') && has('mb-chat') && !has('mb-player'),
      // Hier bringt die Seite eigene Knöpfe oben links mit.
      covered: has('mb-player') || has('mb-panel') || !!document.getElementById('stories-player'),
      dark: (document.documentElement.dataset.theme ?? document.documentElement.dataset.tuxColorScheme) === 'dark',
    };
    const text = JSON.stringify(state);
    if (text === lastState) return;
    lastState = text;
    window.webkit?.messageHandlers?.morbus?.postMessage(state);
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
    button('mb-back', '', () => setClass('mb-chat', false));
    const back = document.getElementById('mb-back');
    if (!back.firstChild) {
      back.ariaLabel = 'Zurück zu den Chats';
      back.innerHTML = '<svg width="13" height="22" viewBox="0 0 13 22" fill="none" stroke="currentColor" '
        + 'stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M11 2 2 11l9 9"/></svg>';
    }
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
    findUser();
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
    if (has('mb-dm')) markMessages();
    reportState();
  }

  // Langes Drücken auf einen Chat öffnet das Menü (Stumm, Anheften, Löschen ...).
  let press = null;
  let swallowClick = false;
  const cancelPress = () => { clearTimeout(press); press = null; };
  document.addEventListener('touchstart', (event) => {
    swallowClick = false;
    const menu = event.target.closest?.(ITEM)?.querySelector(e2e('conversation-more-action'));
    if (!menu) return;
    press = setTimeout(() => {
      swallowClick = true;
      menu.click();
    }, 500);
  }, { capture: true, passive: true });
  for (const type of ['touchmove', 'touchend', 'touchcancel']) {
    document.addEventListener(type, cancelPress, { capture: true, passive: true });
  }

  // Vom linken Rand wischen schließt den Chat.
  let swipe = null;
  document.addEventListener('touchstart', ({ touches: [touch] }) => {
    swipe = has('mb-chat') && !has('mb-player') && touch.clientX < 30 ? touch : null;
  }, { passive: true });
  document.addEventListener('touchmove', ({ touches: [touch] }) => {
    if (!swipe) return;
    const dx = touch.clientX - swipe.clientX;
    if (dx > 70 && dx > 2 * Math.abs(touch.clientY - swipe.clientY)) {
      swipe = null;
      setClass('mb-chat', false);
      reportState();
    }
  }, { passive: true });

  document.addEventListener('click', (event) => {
    const hit = (selector) => event.target.closest?.(selector);
    if (!hit(ITEM) || hit(e2e('conversation-more-action'))) return;
    if (swallowClick) {
      swallowClick = false;
      event.stopPropagation();
      event.preventDefault();
      return;
    }
    setClass('mb-chat', true);
    reportState();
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
