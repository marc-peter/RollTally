# LootWatch

WoW-Addon für **WoW Forever** (Interface 16001, `LootWatch_Forever.toc`): zeigt bei Loot-Würfen, wer Bedarf / Gier / Passen gewählt hat.

- Nach jeder Änderung an `.lua`/`.toc`: `powershell -File deploy.ps1` ausführen. Es kopiert die Dateien nach `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\LootWatch`. Im Spiel reicht dann `/reload`, bei `.toc`-Änderungen Neustart.
- Erkennung läuft über `CHAT_MSG_LOOT` mit Mustern aus den GlobalStrings. Forever stellt den Meldungen `|HlootHistory:%d|h[Loot]|h: ` voran; diese ID ist keine Wurfzahl.
- Forever-Namen haben Vor- und Nachnamen ("Byto Shift"); `UnitName("player")` liefert nur den Vornamen. `ResolveName` führt beide zusammen.
- Kein Lua lokal verfügbar: Änderungen werden im Spiel getestet (`/lw test`).
