# Morbus

TikTok fürs iPhone, ohne den Teil, der Zeit frisst. Die App zeigt TikToks Webseite und lässt nur das hier durch:

| Tab | Inhalt |
| --- | --- |
| Nachrichten | Chats, geteilte Videos und Storys |
| Aktivität | Neue Follower, Follower-Anfragen, Likes, Kommentare, Erwähnungen |
| Suche | Personen suchen, Profile und Videos ansehen, folgen |
| Profil | Dein eigenes Profil |

Für dich, Entdecken, Gefolgt, Freunde, LIVE, Shop, Hashtag- und Sound-Seiten sind gesperrt.

## Installieren

1. Unter **Actions → IPA** den letzten grünen Lauf öffnen und **Morbus-ipa** herunterladen.
2. Die ZIP-Datei entpacken, darin liegt `Morbus.ipa`.
3. Die IPA ist nicht signiert. Zum Installieren brauchst du ein Werkzeug wie AltStore, SideStore oder
   Sideloadly. Mit einer kostenlosen Apple-ID muss die App alle 7 Tage erneuert werden.

## Bedienung

- Zurück: vom linken Rand wischen oder den Pfeil oben links antippen
- Neu laden: Seite nach unten ziehen oder den aktiven Tab nochmal antippen
- Chat stummschalten, anheften oder löschen: lange auf den Chat drücken
- Antworten oder reagieren: Nachricht antippen

## Grenzen

- Keine Push-Mitteilungen. Neue Nachrichten siehst du erst, wenn du die App öffnest.
- Es geht nur, was TikTok auf der Webseite anbietet.
- Ändert TikTok die Webseite stark, muss `Morbus/Resources/inject.js` angepasst werden.

## Aufbau

- `Morbus/RouteGuard.swift`: Positivliste der erlaubten Seiten und Sperre der Feed-Schnittstellen
- `Morbus/Browser.swift`: Webview, das diese Regeln durchsetzt
- `Morbus/Resources/inject.js`: passt TikToks Desktop-Seite an den iPhone-Bildschirm an
- `Morbus/Resources/theme.css`, `chat.css`, `pages.css`: eigenes Design (Grundlagen, Chats, übrige Tabs)
- `project.yml`: daraus erzeugt [XcodeGen](https://github.com/yonaskolb/XcodeGen) das Xcode-Projekt
