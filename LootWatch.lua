-- LootWatch: zeigt, wer bei Loot-Würfen Need / Greed / Pass gewählt hat.
-- Funktioniert über die Loot-Chatmeldungen (CHAT_MSG_LOOT). Die Muster werden
-- aus den GlobalStrings des Clients gebaut, daher klappt es in jeder Sprache.

local ADDON_NAME = ...

local WIDTH = 320

local DEFAULTS = {
    autoShow    = true,   -- Fenster bei Würfen automatisch öffnen
    autoHide    = true,   -- Fenster schließen, wenn keine Würfe mehr da sind
    showWaiting = true,   -- "Ausstehend"-Zeile anzeigen
    showRolls   = true,   -- Wurfzahlen anzeigen
    locked      = false,  -- Fenster fixieren
    maxEntries  = 5,      -- so viele Items gleichzeitig im Fenster
    expire      = 300,    -- Sekunden, nach denen abgeschlossene Würfe verschwinden
    scale       = 1.0,
    bgAlpha     = 0.85,
}

local db  -- wird in ADDON_LOADED gesetzt (LootWatchDB)

local isDE = GetLocale() == "deDE"
local function T(de, en) return isDE and de or en end
local L = {
    title       = "LootWatch",
    waiting     = T("Ausstehend", "Waiting"),
    winner      = T("Gewinner", "Winner"),
    allPass     = T("Alle haben gepasst", "Everyone passed"),
    empty       = T("Keine aktiven Würfe.", "No active rolls."),
    settings    = T("LootWatch – Einstellungen", "LootWatch – Settings"),
    openOptions = T("Einstellungen öffnen", "Open settings"),
    autoShow    = T("Bei Würfen automatisch öffnen", "Open automatically on rolls"),
    autoHide    = T("Schließen, wenn keine Würfe mehr", "Close when no rolls are left"),
    showWaiting = T("Spieler ohne Auswahl anzeigen", "Show players who haven't chosen"),
    showRolls   = T("Wurfzahlen anzeigen", "Show roll numbers"),
    locked      = T("Fenster fixieren", "Lock window"),
    maxEntries  = T("Max. Items im Fenster", "Max items in window"),
    expire      = T("Abgeschlossene Würfe ausblenden nach", "Hide finished rolls after"),
    scale       = T("Größe", "Scale"),
    bgAlpha     = T("Hintergrund-Deckkraft", "Background opacity"),
    test        = T("Test", "Test"),
    clear       = T("Liste leeren", "Clear list"),
    resetPos    = T("Position zurücksetzen", "Reset position"),
    gearTip     = T("Einstellungen", "Settings"),
    players     = T("%d Spieler", "%d players"),
}

local myName = UnitName("player")

---------------------------------------------------------------------------
-- Auswahl-Typen
---------------------------------------------------------------------------
local CHOICES = {
    need       = { color = "ff40ff40", label = NEED or "Need" },
    greed      = { color = "ffffd100", label = GREED or "Greed" },
    transmog   = { color = "ffff80ff", label = TRANSMOGRIFY or "Transmog" },
    disenchant = { color = "ffb080ff", label = ROLL_DISENCHANT or "Disenchant" },
    pass       = { color = "ff9d9d9d", label = PASS or "Pass" },
    waiting    = { color = "ff606060", label = L.waiting },
}
local CHOICE_ORDER = { "need", "greed", "transmog", "disenchant", "pass", "waiting" }

---------------------------------------------------------------------------
-- Chat-Muster aus GlobalStrings bauen
-- Reihenfolge ist wichtig: spezifische Muster vor allgemeinen.
---------------------------------------------------------------------------
local PATTERN_DEFS = {
    -- Gewonnen (Varianten mit Wurfzahl zuerst)
    { "LOOT_ROLL_YOU_WON_NO_SPAM_NEED",     "won", "need",       true },
    { "LOOT_ROLL_YOU_WON_NO_SPAM_GREED",    "won", "greed",      true },
    { "LOOT_ROLL_YOU_WON_NO_SPAM_DE",       "won", "disenchant", true },
    { "LOOT_ROLL_YOU_WON_NO_SPAM_TRANSMOG", "won", "transmog",   true },
    { "LOOT_ROLL_WON_NO_SPAM_NEED",         "won", "need" },
    { "LOOT_ROLL_WON_NO_SPAM_GREED",        "won", "greed" },
    { "LOOT_ROLL_WON_NO_SPAM_DE",           "won", "disenchant" },
    { "LOOT_ROLL_WON_NO_SPAM_TRANSMOG",     "won", "transmog" },
    { "LOOT_ROLL_YOU_WON",                  "won", nil,          true },
    { "LOOT_ROLL_WON",                      "won" },
    { "LOOT_ROLL_ALL_PASSED",               "allpassed" },

    -- Gewürfelte Zahlen
    { "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS",   "rolled", "need" },
    { "LOOT_ROLL_ROLLED_NEED",              "rolled", "need" },
    { "LOOT_ROLL_ROLLED_GREED",             "rolled", "greed" },
    { "LOOT_ROLL_ROLLED_DE",                "rolled", "disenchant" },
    { "LOOT_ROLL_ROLLED_TRANSMOG",          "rolled", "transmog" },

    -- Automatisch gepasst (vor dem normalen "gepasst")
    { "LOOT_ROLL_PASSED_SELF_AUTO",         "choice", "pass", true },
    { "LOOT_ROLL_PASSED_AUTO_FEMALE",       "choice", "pass" },
    { "LOOT_ROLL_PASSED_AUTO",              "choice", "pass" },

    -- Eigene Auswahl
    { "LOOT_ROLL_NEED_SELF",                "choice", "need",       true },
    { "LOOT_ROLL_GREED_SELF",               "choice", "greed",      true },
    { "LOOT_ROLL_DISENCHANT_SELF",          "choice", "disenchant", true },
    { "LOOT_ROLL_TRANSMOG_SELF",            "choice", "transmog",   true },
    { "LOOT_ROLL_PASSED_SELF",              "choice", "pass",       true },

    -- Auswahl anderer Spieler
    { "LOOT_ROLL_NEED",                     "choice", "need" },
    { "LOOT_ROLL_GREED",                    "choice", "greed" },
    { "LOOT_ROLL_DISENCHANT",               "choice", "disenchant" },
    { "LOOT_ROLL_TRANSMOG",                 "choice", "transmog" },
    { "LOOT_ROLL_PASSED",                   "choice", "pass" },
}

-- "%s hat Bedarf gewählt für: %s" -> "^(.-) hat Bedarf gewählt für: (.-)$"
-- Neuere Clients (auch Forever) stellen den Meldungen einen Link voran:
-- "|HlootHistory:%d|h[Beute]|h: ..." – diese ID ist keine Wurfzahl und wird
-- nur abgeglichen, nicht erfasst.
local function FormatToPattern(fmt)
    local p = fmt:gsub("|H(%a+):%%%d*%$?d|h", "|H%1:\003|h")
    p = p:gsub("%%%d*%$?s", "\001"):gsub("%%%d*%$?d", "\002")
    p = p:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    p = p:gsub("\001", "(.-)"):gsub("\002", "(%%d+)"):gsub("\003", "%%d+")
    return "^" .. p .. "$"
end

local PATTERNS = {}
for _, def in ipairs(PATTERN_DEFS) do
    local fmt = _G[def[1]]
    if type(fmt) == "string" and fmt ~= "" then
        PATTERNS[#PATTERNS + 1] = {
            pattern = FormatToPattern(fmt),
            kind = def[2], choice = def[3], isSelf = def[4],
        }
    end
end

---------------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------------
local entries = {}   -- neueste zuerst

local function ShortName(name)
    if not name then return nil end
    name = name:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    name = strtrim(name)
    if name == YOU or name == (YOU and YOU:lower()) then return myName end
    return name:match("^([^%-]+)") or name
end

local function ItemID(link)
    return link and tonumber(link:match("item:(%d+)"))
end

local function FindOpenEntry(itemID)
    for _, e in ipairs(entries) do
        if e.itemID == itemID and not e.done then return e end
    end
end

local function NewEntry(link)
    local e = { link = link, itemID = ItemID(link), started = GetTime(), players = {} }
    table.insert(entries, 1, e)
    while #entries > 20 do table.remove(entries) end
    return e
end

local function GetEntry(link)
    return FindOpenEntry(ItemID(link)) or NewEntry(link)
end

-- Forever-Namen haben Vor- und Nachnamen ("Byto Shift"). UnitName() und die
-- "Du hast ..."-Meldungen liefern teils nur den Vornamen, der Chat den vollen
-- Namen. Wir lernen die Zuordnung und führen beide Einträge zusammen.
local aliases = {}   -- Kurzname -> voller Name

local function ResolveName(e, name)
    if aliases[name] then name = aliases[name] end
    if e.players[name] then return name end
    for k in pairs(e.players) do
        if name:sub(1, #k + 1) == k .. " " then
            -- vorhandener Eintrag ist der Kurzname -> auf vollen Namen umziehen
            aliases[k] = name
            e.players[name] = e.players[k]
            e.players[k] = nil
            if e.winner == k then e.winner = name end
            return name
        elseif k:sub(1, #name + 1) == name .. " " then
            -- neuer Name ist der Kurzname eines vorhandenen Eintrags
            aliases[name] = k
            return k
        end
    end
    return name
end

local function GetPlayer(e, name)
    name = ResolveName(e, name)
    local p = e.players[name]
    if not p then
        p = { choice = "waiting" }
        e.players[name] = p
    end
    return p
end

local function ForEachGroupMember(fn)
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local n = GetRaidRosterInfo(i)
            if n then fn(ShortName(n)) end
        end
    else
        fn(myName)
        for i = 1, GetNumSubgroupMembers() do
            local n = UnitName("party" .. i)
            if n then fn(ShortName(n)) end
        end
    end
end

---------------------------------------------------------------------------
-- Hauptfenster (flaches, modernes Design)
---------------------------------------------------------------------------
local FLAT   = "Interface\\Buttons\\WHITE8x8"
local PAD    = 8
local HEAD_H = 24
local CARD_W = WIDTH - 2 * PAD
local PILL_W = 72
local BG_R, BG_G, BG_B = 0.05, 0.05, 0.07

local function HexToRGB(hex)   -- "ffRRGGBB"
    return tonumber(hex:sub(3, 4), 16) / 255,
           tonumber(hex:sub(5, 6), 16) / 255,
           tonumber(hex:sub(7, 8), 16) / 255
end

local function SetFlatBackdrop(f, r, g, b, a, br, bg, bb, ba)
    f:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
    f:SetBackdropColor(r, g, b, a)
    f:SetBackdropBorderColor(br, bg, bb, ba)
end

local frame = CreateFrame("Frame", "LootWatchFrame", UIParent, "BackdropTemplate")
frame:SetSize(WIDTH, 60)
frame:SetPoint("CENTER", UIParent, "CENTER", 300, 100)
SetFlatBackdrop(frame, BG_R, BG_G, BG_B, DEFAULTS.bgAlpha, 0, 0, 0, 1)
frame:SetClampedToScreen(true)
frame:SetFrameStrata("HIGH")
frame:SetToplevel(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", function(self)
    if not db.locked then self:StartMoving() end
end)
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    db.pos = { point, relPoint, x, y }
end)
frame:Hide()

-- Kopfzeile mit goldener Akzentlinie
local header = frame:CreateTexture(nil, "BORDER")
header:SetTexture(FLAT)
header:SetPoint("TOPLEFT", 1, -1)
header:SetPoint("TOPRIGHT", -1, -1)
header:SetHeight(HEAD_H)
header:SetVertexColor(1, 1, 1, 0.05)

local accent = frame:CreateTexture(nil, "ARTWORK")
accent:SetTexture(FLAT)
accent:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
accent:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT")
accent:SetHeight(1)
accent:SetVertexColor(1, 0.82, 0, 0.5)

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("LEFT", header, "LEFT", PAD, 0)
title:SetText(L.title:upper())
title:SetTextColor(1, 0.82, 0)

local function HeaderButton(tip)
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(18, 18)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetTexture(FLAT)
    b.bg:SetAllPoints()
    b.bg:SetVertexColor(1, 1, 1, 0)
    b:SetScript("OnEnter", function(self)
        self.bg:SetVertexColor(1, 1, 1, 0.12)
        if tip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tip)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        self.bg:SetVertexColor(1, 1, 1, 0)
        GameTooltip:Hide()
    end)
    return b
end

local close = HeaderButton()
close:SetPoint("RIGHT", header, "RIGHT", -3, 0)
local closeText = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
closeText:SetPoint("CENTER", 0, 1)
closeText:SetText("x")
closeText:SetTextColor(0.7, 0.7, 0.7)
close:SetScript("OnClick", function() frame:Hide() end)

local gear = HeaderButton(L.gearTip)
gear:SetPoint("RIGHT", close, "LEFT", -2, 0)
local gearTex = gear:CreateTexture(nil, "ARTWORK")
gearTex:SetPoint("CENTER")
gearTex:SetSize(13, 13)
gearTex:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
gearTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
gearTex:SetDesaturated(true)
-- OnClick wird unten gesetzt, sobald das Einstellungsfenster existiert.

local emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
emptyText:SetPoint("TOPLEFT", PAD + 2, -(HEAD_H + 1 + PAD + 2))
emptyText:SetText(L.empty)

local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local GetItemInfoFn = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local function QualityColor(link)
    local q = GetItemInfoFn and select(3, GetItemInfoFn(link))
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    local hex = link:match("|c(%x%x%x%x%x%x%x%x)")
    if hex then return HexToRGB(hex) end
    return 0.6, 0.6, 0.6
end

-- Eine Karte pro Item
local cards = {}
local function GetCard(i)
    if cards[i] then return cards[i] end
    local c = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    c:SetWidth(CARD_W)
    SetFlatBackdrop(c, 1, 1, 1, 0.04, 1, 1, 1, 0.07)

    c.stripe = c:CreateTexture(nil, "ARTWORK")
    c.stripe:SetTexture(FLAT)
    c.stripe:SetPoint("TOPLEFT", 1, -1)
    c.stripe:SetPoint("BOTTOMLEFT", 1, 1)
    c.stripe:SetWidth(2)

    c.iconBorder = c:CreateTexture(nil, "ARTWORK")
    c.iconBorder:SetTexture(FLAT)
    c.iconBorder:SetSize(26, 26)
    c.iconBorder:SetPoint("TOPLEFT", 9, -6)

    c.icon = c:CreateTexture(nil, "OVERLAY")
    c.icon:SetSize(24, 24)
    c.icon:SetPoint("CENTER", c.iconBorder)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    c.counter = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    c.counter:SetPoint("RIGHT", c, "TOPRIGHT", -8, -19)
    c.counter:SetJustifyH("RIGHT")

    c.name = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    c.name:SetPoint("LEFT", c.iconBorder, "RIGHT", 7, 0)
    c.name:SetPoint("RIGHT", c.counter, "LEFT", -6, 0)
    c.name:SetJustifyH("LEFT")
    c.name:SetWordWrap(false)

    c.lines = {}

    -- Tooltip / Shift-Klick zum Verlinken über die Kopfzeile der Karte
    c.hit = CreateFrame("Button", nil, c)
    c.hit:SetPoint("TOPLEFT")
    c.hit:SetPoint("TOPRIGHT")
    c.hit:SetHeight(38)
    c.hit:SetScript("OnEnter", function(self)
        if c.link then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(c.link)
            GameTooltip:Show()
        end
    end)
    c.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c.hit:SetScript("OnClick", function()
        if c.link then HandleModifiedItemClick(c.link) end   -- Shift = in Chat verlinken
    end)
    c.hit:RegisterForDrag("LeftButton")
    c.hit:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
    c.hit:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)

    cards[i] = c
    return c
end

-- Eine Zeile = farbiges Label ("Bedarf") + Namensliste
local function GetLine(c, j)
    if c.lines[j] then return c.lines[j] end
    local l = {}
    l.pill = c:CreateTexture(nil, "ARTWORK")
    l.pill:SetTexture(FLAT)
    l.pill:SetSize(PILL_W, 14)
    l.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l.label:SetPoint("CENTER", l.pill, "CENTER", 0, 0)
    l.names = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l.names:SetPoint("TOPLEFT", l.pill, "TOPRIGHT", 7, -1)
    l.names:SetWidth(CARD_W - 9 - PILL_W - 7 - 8)
    l.names:SetJustifyH("LEFT")
    l.names:SetJustifyV("TOP")
    l.names:SetWordWrap(true)

    -- Tooltip mit allen Namen, wenn die Zeile eingeklappt ist
    l.hover = CreateFrame("Button", nil, c)
    l.hover:SetPoint("TOPLEFT", l.names, "TOPLEFT", 0, 1)
    l.hover:SetPoint("BOTTOMRIGHT", l.names, "BOTTOMRIGHT", 0, -1)
    l.hover:SetScript("OnEnter", function(self)
        if not l.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(l.tipTitle, l.tipR, l.tipG, l.tipB)
        for _, n in ipairs(l.tip) do GameTooltip:AddLine(n, 1, 1, 1) end
        GameTooltip:Show()
    end)
    l.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    l.hover:RegisterForDrag("LeftButton")
    l.hover:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
    l.hover:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
    l.hover:Hide()

    c.lines[j] = l
    return l
end

-- Geschütztes Leerzeichen: Namen wie "Exloray Lightborne" werden nicht
-- mitten im Namen umgebrochen, nur zwischen zwei Namen.
local NBSP = "\194\160"
local function KeepTogether(s) return (s:gsub(" ", NBSP)) end

-- Ab so vielen Spielern ohne Wurf wird eine Zeile eingeklappt
local COLLAPSE_MIN = 4

local GOLD = "ffffd100"

local function BuildLines(e)
    local groups = {}
    for name, p in pairs(e.players) do
        groups[p.choice] = groups[p.choice] or {}
        table.insert(groups[p.choice], { name = name, roll = p.roll })
    end

    local lines = {}
    for _, key in ipairs(CHOICE_ORDER) do
        local list = groups[key]
        local hidden = key == "waiting" and (e.done or not db.showWaiting)
        if list and not hidden then
            table.sort(list, function(a, b)
                if (a.roll or -1) ~= (b.roll or -1) then return (a.roll or -1) > (b.roll or -1) end
                return a.name < b.name
            end)
            local ch = CHOICES[key]
            local anyRoll = false
            for _, v in ipairs(list) do if v.roll then anyRoll = true end end

            -- Einklappen: niemand in der Gruppe hat gewürfelt, und es wird auch
            -- keiner mehr würfeln (Wurf beendet oder jemand hat Bedarf).
            local collapse = key ~= "need" and key ~= "waiting" and not anyRoll
                and #list >= COLLAPSE_MIN and (e.done or groups.need ~= nil)

            if collapse then
                local tip = {}
                for _, v in ipairs(list) do tip[#tip + 1] = v.name end
                lines[#lines + 1] = {
                    color = ch.color, label = ch.label,
                    text = "|cff8a8a8a" .. L.players:format(#list) .. "|r",
                    tip = tip,
                }
            else
                local names = {}
                for _, v in ipairs(list) do
                    local s = KeepTogether(v.name)
                    if v.name == e.winner then s = "|c" .. GOLD .. s .. "|r" end
                    if v.roll and db.showRolls then s = s .. NBSP .. "|cff8a8a8a" .. v.roll .. "|r" end
                    names[#names + 1] = s
                end
                lines[#lines + 1] = { color = ch.color, label = ch.label, text = table.concat(names, "|cff606060,|r ") }
            end
        end
    end

    if e.winner then
        lines[#lines + 1] = { color = GOLD, label = L.winner, text = "|c" .. GOLD .. e.winner .. "|r" }
    elseif e.allPassed then
        lines[#lines + 1] = { color = "ff9d9d9d", label = PASS or "Pass", text = "|cff9d9d9d" .. L.allPass .. "|r" }
    end
    return lines
end

local function Progress(e)
    local total, chosen = 0, 0
    for _, p in pairs(e.players) do
        total = total + 1
        if p.choice ~= "waiting" then chosen = chosen + 1 end
    end
    return chosen, total
end

local function Refresh()
    local y = -(HEAD_H + 1 + PAD)
    local shown = 0
    for i = 1, math.min(#entries, db.maxEntries) do
        local e = entries[i]
        local c = GetCard(i)
        c.link = e.link
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, y)

        local r, g, b = QualityColor(e.link)
        c.stripe:SetVertexColor(r, g, b, 0.9)
        c.iconBorder:SetVertexColor(r, g, b, 0.9)
        c.icon:SetTexture((e.itemID and GetIcon(e.itemID)) or 134400)
        c.name:SetText(e.link:match("%[(.-)%]") or e.link)
        c.name:SetTextColor(r, g, b)

        if e.done then
            c.counter:SetText("")
            c:SetAlpha(0.8)
        else
            local chosen, total = Progress(e)
            c.counter:SetText(total > 0 and (chosen .. "/" .. total) or "")
            c:SetAlpha(1)
        end

        local ly = -40
        local data = BuildLines(e)
        for j, d in ipairs(data) do
            local l = GetLine(c, j)
            local lr, lg, lb = HexToRGB(d.color)
            l.pill:ClearAllPoints()
            l.pill:SetPoint("TOPLEFT", c, "TOPLEFT", 9, ly)
            l.pill:SetVertexColor(lr, lg, lb, 0.16)
            l.label:SetText(d.label)
            l.label:SetTextColor(lr, lg, lb)
            l.names:SetText(d.text)
            l.tip, l.tipTitle, l.tipR, l.tipG, l.tipB = d.tip, d.label, lr, lg, lb
            l.hover:SetShown(d.tip ~= nil)
            l.pill:Show(); l.label:Show(); l.names:Show()
            ly = ly - math.max(14, l.names:GetStringHeight() + 2) - 4
        end
        for j = #data + 1, #c.lines do
            local l = c.lines[j]
            l.pill:Hide(); l.label:Hide(); l.names:Hide(); l.hover:Hide()
        end

        local h = -ly + 4
        c:SetHeight(h)
        c:Show()
        y = y - h - 6
        shown = i
    end
    for i = shown + 1, #cards do cards[i]:Hide() end

    if shown == 0 then
        emptyText:Show()
        frame:SetHeight(HEAD_H + 34)
    else
        emptyText:Hide()
        frame:SetHeight(-y + PAD - 6)
    end
end

local function ApplyAppearance()
    frame:SetScale(db.scale)
    frame:SetBackdropColor(BG_R, BG_G, BG_B, db.bgAlpha)
    frame:SetBackdropBorderColor(0, 0, 0, math.max(db.bgAlpha, 0.4))
    if frame:IsShown() then Refresh() end
end

local function ResetPosition()
    db.pos = nil
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 300, 100)
end

local function ShowWindow()
    if db.autoShow and not frame:IsShown() then frame:Show() end
    Refresh()
end

---------------------------------------------------------------------------
-- Chat-Auswertung
---------------------------------------------------------------------------
local function HandleLootMessage(msg)
    if type(msg) ~= "string" then return end
    if issecretvalue and issecretvalue(msg) then return end   -- Schutz für gesperrte Werte

    for _, def in ipairs(PATTERNS) do
        local caps = { msg:match(def.pattern) }
        if #caps > 0 then
            -- Captures nach Inhalt zuordnen (Reihenfolge variiert je nach Sprache)
            local link, roll, player
            for _, c in ipairs(caps) do
                if c:find("|Hitem:") then link = c
                elseif c:match("^%d+$") then roll = tonumber(c)
                else player = c end
            end
            if not link then return end
            player = def.isSelf and myName or ShortName(player)

            local e = GetEntry(link)
            if def.kind == "choice" and player then
                GetPlayer(e, player).choice = def.choice
            elseif def.kind == "rolled" and player then
                local p = GetPlayer(e, player)
                p.choice = def.choice
                p.roll = roll
            elseif def.kind == "won" then
                if player then player = ResolveName(e, player) end
                e.winner = player
                e.done, e.doneAt = true, GetTime()
                if player then
                    local p = GetPlayer(e, player)
                    if def.choice then p.choice = def.choice end
                    if roll then p.roll = roll end
                end
            elseif def.kind == "allpassed" then
                e.allPassed = true
                e.done, e.doneAt = true, GetTime()
            end
            ShowWindow()
            return
        end
    end
end

local function OnStartLootRoll(rollID)
    local link = GetLootRollItemLink(rollID)
    if not link then return end
    local e = FindOpenEntry(ItemID(link))
    if not e or e.rollID then e = NewEntry(link) end
    e.rollID = rollID
    ForEachGroupMember(function(name) GetPlayer(e, name) end)
    ShowWindow()
end

local function Prune()
    local now, changed = GetTime(), false
    for i = #entries, 1, -1 do
        local e = entries[i]
        if (e.done and now - e.doneAt > db.expire) or (now - e.started > db.expire * 2 + 300) then
            table.remove(entries, i)
            changed = true
        end
    end
    if changed then
        Refresh()
        if #entries == 0 and db.autoHide then frame:Hide() end
    end
end

local function Print(msg) print("|cff33ff99LootWatch|r: " .. msg) end

local function RunTest()
    -- Läuft absichtlich durch den echten Parser, testet also die Muster mit.
    local link = "|cff0070dd|Hitem:6948::::::::1:::::::|h[Testitem]|h|r"

    -- Alte Test-Einträge entfernen, damit sie sich nicht stapeln
    for i = #entries, 1, -1 do
        if entries[i].isTest then table.remove(entries, i) end
    end
    local e = NewEntry(link)
    e.isTest = true
    for _, n in ipairs({ myName, "Alice", "Bob", "Carol", "Dave" }) do GetPlayer(e, n) end

    -- Meldung so zusammenbauen, wie der Client sie schickt. Enthält das Format
    -- einen Loot-History-Link, ist dessen ID der erste Format-Parameter.
    local function fire(gs, ...)
        local fmt = _G[gs]
        if not fmt then return end
        local args = { ... }
        if fmt:find("|H%a+:%%%d*%$?d|h") then table.insert(args, 1, 0) end
        local n = 0
        local msg = fmt:gsub("%%(%d*)%$?[sd]", function(pos)
            local i
            if pos ~= "" then i = tonumber(pos) else n = n + 1; i = n end
            return tostring(args[i] or "")
        end)
        HandleLootMessage(msg)
    end
    fire("LOOT_ROLL_NEED_SELF", link)
    fire("LOOT_ROLL_NEED", "Alice", link)
    fire("LOOT_ROLL_GREED", "Bob", link)
    fire("LOOT_ROLL_PASSED", "Carol", link)
    fire("LOOT_ROLL_ROLLED_NEED", 87, link, "Alice")
    frame:Show()
    frame:Raise()   -- vor das Einstellungsfenster holen
    Refresh()
    Print(T("Test-Eintrag erstellt.", "Test entry created."))
end

---------------------------------------------------------------------------
-- Einstellungsfenster
---------------------------------------------------------------------------
local options
local controls = {}

local function CreateCheck(parent, label, key, onChange)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(26, 26)
    local t = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("LEFT", c, "RIGHT", 2, 1)
    t:SetText(label)
    c:SetScript("OnClick", function(self)
        db[key] = self:GetChecked() and true or false
        if onChange then onChange() end
    end)
    c.Refresh = function() c:SetChecked(db[key]) end
    controls[#controls + 1] = c
    return c
end

local function CreateSlider(parent, label, key, minV, maxV, step, fmt, onChange)
    local s = CreateFrame("Slider", nil, parent, "BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetSize(200, 17)
    s:EnableMouse(true)
    s:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end

    s.label = s:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    s.label:SetPoint("BOTTOMLEFT", s, "TOPLEFT", 0, 3)
    s.label:SetText(label)

    s.value = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.value:SetPoint("LEFT", s, "RIGHT", 10, 0)

    s:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / step + 0.5) * step
        if self.refreshing then return end
        db[key] = v
        self.value:SetText(fmt(v))
        if onChange then onChange() end
    end)
    s.Refresh = function()
        s.refreshing = true
        s:SetValue(db[key])
        s.refreshing = false
        s.value:SetText(fmt(db[key]))
    end
    controls[#controls + 1] = s
    return s
end

local function CreateButton(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", function()
        -- Fehler sichtbar im Chat ausgeben, auch wenn Lua-Fehler ausgeblendet sind
        local ok, err = pcall(onClick)
        if not ok then Print("|cffff4040" .. tostring(err) .. "|r") end
    end)
    return b
end

local function BuildOptions()
    options = CreateFrame("Frame", "LootWatchOptionsFrame", UIParent, "BackdropTemplate")
    options:SetSize(360, 450)
    options:SetPoint("CENTER")
    options:SetFrameStrata("HIGH")
    options:SetToplevel(true)
    SetFlatBackdrop(options, BG_R, BG_G, BG_B, 0.96, 0, 0, 0, 1)
    options:SetClampedToScreen(true)
    options:SetMovable(true)
    options:EnableMouse(true)
    options:RegisterForDrag("LeftButton")
    options:SetScript("OnDragStart", options.StartMoving)
    options:SetScript("OnDragStop", options.StopMovingOrSizing)
    options:Hide()
    tinsert(UISpecialFrames, "LootWatchOptionsFrame")   -- ESC schließt

    local bar = options:CreateTexture(nil, "BORDER")
    bar:SetTexture(FLAT)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(30)
    bar:SetVertexColor(1, 1, 1, 0.05)

    local line = options:CreateTexture(nil, "ARTWORK")
    line:SetTexture(FLAT)
    line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
    line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetVertexColor(1, 0.82, 0, 0.5)

    local head = options:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("LEFT", bar, "LEFT", 12, 0)
    head:SetText(L.settings)

    local x = CreateFrame("Button", nil, options)
    x:SetSize(22, 22)
    x:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    local xbg = x:CreateTexture(nil, "BACKGROUND")
    xbg:SetTexture(FLAT)
    xbg:SetAllPoints()
    xbg:SetVertexColor(1, 1, 1, 0)
    local xt = x:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    xt:SetPoint("CENTER", 0, 1)
    xt:SetText("x")
    xt:SetTextColor(0.7, 0.7, 0.7)
    x:SetScript("OnEnter", function() xbg:SetVertexColor(1, 1, 1, 0.12) end)
    x:SetScript("OnLeave", function() xbg:SetVertexColor(1, 1, 1, 0) end)
    x:SetScript("OnClick", function() options:Hide() end)

    -- Checkboxen
    local y = -50
    local function placeCheck(label, key, onChange)
        local c = CreateCheck(options, label, key, onChange)
        c:SetPoint("TOPLEFT", 22, y)
        y = y - 28
    end
    placeCheck(L.autoShow, "autoShow")
    placeCheck(L.autoHide, "autoHide")
    placeCheck(L.showWaiting, "showWaiting", ApplyAppearance)
    placeCheck(L.showRolls, "showRolls", ApplyAppearance)
    placeCheck(L.locked, "locked")

    -- Slider
    y = y - 22
    local function placeSlider(...)
        local s = CreateSlider(options, ...)
        s:SetPoint("TOPLEFT", 28, y)
        y = y - 46
    end
    placeSlider(L.maxEntries, "maxEntries", 1, 10, 1,
        function(v) return tostring(v) end, ApplyAppearance)
    placeSlider(L.expire, "expire", 30, 900, 30,
        function(v) return ("%d s"):format(v) end)
    local function pct(v) return ("%d %%"):format(math.floor(v * 100 + 0.5)) end
    placeSlider(L.scale, "scale", 0.6, 1.6, 0.05, pct, ApplyAppearance)
    placeSlider(L.bgAlpha, "bgAlpha", 0, 1, 0.05, pct, ApplyAppearance)

    -- Buttons
    local b1 = CreateButton(options, L.test, 90, RunTest)
    b1:SetPoint("BOTTOMLEFT", 22, 22)
    local b2 = CreateButton(options, L.clear, 100, function() wipe(entries); Refresh() end)
    b2:SetPoint("LEFT", b1, "RIGHT", 6, 0)
    local b3 = CreateButton(options, L.resetPos, 120, ResetPosition)
    b3:SetPoint("LEFT", b2, "RIGHT", 6, 0)

    options:SetScript("OnShow", function()
        for _, c in ipairs(controls) do c.Refresh() end
    end)
end

local function ToggleOptions()
    if not options then BuildOptions() end
    if options:IsShown() then options:Hide() else options:Show() end
end

local function OpenOptions()
    if not options then BuildOptions() end
    options:Show()
end

gear:SetScript("OnClick", ToggleOptions)

-- Eintrag im Spielmenü (Optionen > AddOns), öffnet unser Fenster.
local function RegisterBlizzardOptions()
    local panel = CreateFrame("Frame")
    panel.name = "LootWatch"
    local t = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    t:SetPoint("TOPLEFT", 16, -16)
    t:SetText("LootWatch")
    local b = CreateButton(panel, L.openOptions, 200, OpenOptions)
    b:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -12)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "LootWatch")
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("START_LOOT_ROLL")
events:RegisterEvent("CHAT_MSG_LOOT")
events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON_NAME then return end
        LootWatchDB = LootWatchDB or {}
        db = LootWatchDB
        for k, v in pairs(DEFAULTS) do
            if db[k] == nil then db[k] = v end
        end
        if db.pos then
            frame:ClearAllPoints()
            frame:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
        end
        ApplyAppearance()
        myName = UnitName("player")
        pcall(RegisterBlizzardOptions)
        C_Timer.NewTicker(5, Prune)
        events:UnregisterEvent("ADDON_LOADED")
    elseif event == "START_LOOT_ROLL" then
        OnStartLootRoll(...)
    elseif event == "CHAT_MSG_LOOT" then
        HandleLootMessage(...)
    end
end)

---------------------------------------------------------------------------
-- Slash-Befehle (bleiben als Abkürzung erhalten)
---------------------------------------------------------------------------
SLASH_LOOTWATCH1 = "/lootwatch"
SLASH_LOOTWATCH2 = "/lw"
SlashCmdList.LOOTWATCH = function(input)
    local cmd = strtrim((input or ""):lower())
    if cmd == "" then
        if frame:IsShown() then frame:Hide() else frame:Show(); Refresh() end
    elseif cmd == "config" or cmd == "options" or cmd == "settings" then
        OpenOptions()
    elseif cmd == "test" then
        RunTest()
    elseif cmd == "clear" then
        wipe(entries); Refresh()
    elseif cmd == "reset" then
        ResetPosition()
    else
        Print("/lw – " .. T("Fenster an/aus", "toggle window") .. ", /lw config, /lw test, /lw clear, /lw reset")
    end
end
