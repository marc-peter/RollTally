# RollTally

WoW-Addon für **WoW Forever** (Interface 16001, `RollTally_Forever.toc`): zeigt bei Loot-Würfen, wer Bedarf / Gier / Passen gewählt hat.

- Nach jeder Änderung an `.lua`/`.toc`: `powershell -File deploy.ps1` ausführen. Es kopiert die Dateien nach `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\RollTally`. Im Spiel reicht dann `/reload`, bei `.toc`-Änderungen Neustart.
- Erkennung läuft über `CHAT_MSG_LOOT` mit Mustern aus den GlobalStrings. Forever stellt den Meldungen `|HlootHistory:%d|h[Loot]|h: ` voran; diese ID ist keine Wurfzahl.
- Forever-Namen haben Vor- und Nachnamen ("Byto Shift"); `UnitName("player")` liefert nur den Vornamen. `ResolveName` führt beide zusammen.
- Gruppenübersicht (`db.view = "group"`): gewonnene Würfe pro Spieler in `RollTallyDB.tally`, neu pro Instanz (`instanceID:difficultyID` aus `GetInstanceInfo` bei `PLAYER_ENTERING_WORLD`). Gezählt wird im `won`-Zweig von `HandleLootMessage` über `RecordWin`, nur ab Qualität Grün und nie für Test-Einträge. Die Items-Ansicht (`db.view = "items"`) liest `tally.history` (in `RecordWin` gefüllt; ältere Zählungen haben keine).
- Kein Lua lokal verfügbar: Änderungen werden im Spiel getestet (`/rt test`).
- Releases: Änderungen über PR auf `main`. Jeder Merge erzeugt per `.github/workflows/release.yml` einen Tag `vX.Y.Z` und startet `.github/workflows/package.yml`, das mit dem BigWigs Packager (`-g forever`) baut und veröffentlicht. Packaging nicht zurück in `release.yml` holen: Der Packager bricht bei Branch-Pushes ab, wenn HEAD schon getaggt ist ("Found future tag"). Von Hand: `gh workflow run package.yml -f tag=vX.Y.Z`. PR-Labels steuern den Sprung: `release:major`, `release:minor`, sonst Patch; `skip-release` = keine Version. Reine Doku-/Workflow-Änderungen lösen nichts aus.
- `## Version: @project-version@` in den `.toc` nicht von Hand ändern, der Packager setzt die Version ein. Was in die ZIP kommt, regelt `.pkgmeta`.
- CurseForge-Upload braucht `## X-Curse-Project-ID: <id>` in beiden `.toc` und das Repo-Secret `CF_API_TOKEN`.
- Commits und PRs ohne Claude-Attribution: kein `Co-Authored-By: Claude`-Trailer, keine Zeile "Generated with Claude Code".
