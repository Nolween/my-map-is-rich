-- Le Guide de My Map Is Rich (module MyMapIsRich_Guide) : son contenu (la
-- maquette « Que faire maintenant ? »), à la place des quêtes. Il n'a pas de
-- fenêtre à lui : le cœur le loge (GP.Attach) dans la liste des quêtes de la
-- carte, à droite (UI/QuestPanel.lua), ou carte fermée dans le suivi des
-- quêtes (UI/Tracker.lua), par le bouton du Guide de l'une ou de l'autre. Le
-- choix « Guide ou quêtes » est le même pour les deux et reste d'une session à
-- l'autre (ns.db.options.questsGuide) : quand la carte s'ouvre, le Guide passe
-- dans sa liste ; quand elle se ferme, il revient dans le suivi.
-- Quatre onglets, LT / RT à la manette :
--   Que faire ?   ta barre d'XP, ta difficulté et ton rythme ; deux ou trois
--                 propositions (Suggest.lua), la meilleure marquée
--                 « Conseillé ». A (ou un clic) lance son circuit, Y (ou un
--                 clic droit) la montre sur la carte ; son info-bulle dit
--                 pourquoi. Le bouton Rythme change le rythme.
--   Circuit       les étapes de la proposition lancée (Circuit.lua)
--   À prendre     les donneurs des quêtes que tu peux prendre, dans ta
--                 difficulté, du plus proche au plus loin : A y va, Y le montre.
--   Ta route      tes zones jusqu'au niveau 60 (Plan.lua), l'autre choix de
--                 chaque étape, les donjons de la route : A montre la zone.
-- Il s'affiche aussi par la roue des actions (View), par « Où aller » des
-- lieux, par /mmir guide. Sur la carte, la manette y entre comme dans la
-- liste des quêtes (RT, puis RB) ; LB ou B revient aux quêtes. Dans le suivi,
-- carte fermée, il se joue à la souris : la manette reste au jeu. « Voir sur la
-- carte » carte fermée : la discussion dit de l'ouvrir, et la vue y glisse à
-- l'ouverture. Rien n'est pris ni rendu à ta place.
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not ns then return end
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

local GP = {}
mod.Panel = GP

local S, Plan = mod.Suggest, mod.Plan

local CARD_H, CARD_GAP = 88, 6
local ROW_H = 26
local TABS_H = 30                -- px : la ligne des onglets, en haut
local REFRESH_DELAY = 0.6        -- s : ce qui change (une quête, la zone) refait le contenu une fois
local TABS = { "now", "circuit", "take", "route" }
local PACES = { "fast", "balanced", "all" }
local GOLD = "|cffffd100"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"   -- (la coche : la police du jeu n'a pas « ✓ »)

local root, bar, lb, rb, tabs, bodies
local host, hostTitle, hostPad   -- l'hôte du moment (GP.Attach), sa ligne de titre, ses pastilles de manette
local tab = "now"
local cards = {}                 -- les boutons des propositions
local takeList, routeList        -- les listes
local circuitList, circuitHead, circuitInfo, circuitEmpty, skipButton, stopButton
local xpBar, xpLeft, xpRight, diffLine, paceButton, nowEmpty, routeDungeons, routeNote, takeIntro
local ShowThere                  -- (voir sur la carte, en l'ouvrant s'il le faut : plus bas)

---------------------------------------------------------------------------
-- Les textes
---------------------------------------------------------------------------
local function LevelText(lo, hi)
    local ZI = ns.ZoneInfo
    if not lo then return "" end
    if ZI and ZI.LevelColor then
        local code, range = ZI.LevelColor(lo, hi)
        return code .. "(" .. range .. ")|r"
    end
    return "(" .. lo .. "-" .. (hi or lo) .. ")"
end

local function PaceName(pace) return L["GUIDE_PACE_" .. (pace or "balanced"):upper()] or pace end

local function KindName(kind) return L["GUIDE_KIND_" .. kind:upper()] end

---------------------------------------------------------------------------
-- Les propositions
---------------------------------------------------------------------------
local function CardTip(self)
    local c = self.card
    if not c then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(c.title .. " · " .. KindName(c.kind), 1, 0.82, 0)
    GameTooltip:AddLine(L.GUIDE_WHY_TITLE, 0.65, 0.6, 0.53)
    for _, w in ipairs(c.why or {}) do
        if w[1] then
            GameTooltip:AddLine("+ " .. w[2], 0.25, 1, 0.25, true)
        else
            GameTooltip:AddLine("- " .. w[2], 1, 0.44, 0.38, true)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.GUIDE_CARD_CLICKS, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function Card(parent, i)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(CARD_H)
    b:SetPoint("TOPLEFT", 0, -(i - 1) * (CARD_H + CARD_GAP))
    b:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    UI.Fade(b.bg, "VERTICAL", "panelBottom", 1, "panelTop", 1)
    b.edge = UI.Border(b, "panelEdge", 1, 0, "BORDER")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    b.kind = UI.Text(b, "GameFontDisableSmall")
    b.kind:SetPoint("TOPLEFT", 10, -8)
    b.tag = UI.Tag(b, L.GUIDE_BEST)
    b.tag:SetPoint("LEFT", b.kind, "RIGHT", 8, 0)
    b.time = UI.Text(b, "GameFontHighlightSmall")
    b.time:SetPoint("TOPRIGHT", -10, -8)
    b.title = UI.Text(b, "GameFontHighlightLarge")
    b.title:SetPoint("TOPLEFT", 10, -24)
    b.title:SetWordWrap(false)
    b.range = UI.Text(b, "GameFontHighlightSmall")
    b.range:SetPoint("LEFT", b.title, "RIGHT", 6, 0)
    b.facts = UI.Text(b, "GameFontHighlightSmall")
    b.facts:SetPoint("TOPLEFT", 10, -48)
    b.facts:SetJustifyH("LEFT")
    b.gain = UI.Text(b, "GameFontNormalSmall")
    b.gain:SetPoint("TOPRIGHT", -10, -48)
    b.short = UI.DimText(b, "", "GameFontHighlightSmall")
    b.short:SetPoint("TOPLEFT", 10, -66)
    b.short:SetPoint("RIGHT", b, "RIGHT", -10, 0)
    b.short:SetJustifyH("LEFT")
    b.short:SetWordWrap(false)
    b:SetScript("OnClick", function(self, button)
        if not self.card then return end
        -- (le Guide reste affiché : seul le bouton des quêtes, ou B, y revient)
        if button == "RightButton" then
            ShowThere(self.card)
        else
            -- (son circuit : prendre, faire, rendre, dans l'ordre le plus court ; Circuit.lua)
            local Circuit = mod.Circuit
            if Circuit.Start(Circuit.Build(self.card)) then GP.SetTab("circuit") end
        end
    end)
    b:SetScript("OnEnter", CardTip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:Hide()
    return b
end

local function FillCard(b, c)
    b.card = c
    b.kind:SetText(KindName(c.kind):upper())
    b.tag:SetShown(c.best and true or false)
    local time = S.Duration(c.secs)
    if c.kind == "zone" then time = L.GUIDE_TIME_AWAY:format(time) end
    b.time:SetText("~" .. time)
    b.title:SetText(c.title)
    b.range:SetText(LevelText(c.lo, c.hi))
    b.facts:SetText(c.facts or "")
    b.gain:SetText(c.gain and c.gain > 0.05 and L.GUIDE_GAIN:format(S.Decimal(c.gain)) or "")
    b.short:SetText(L.GUIDE_WHY_SHORT:format(c.short or ""))
    if c.best then b.edge:SetColor(1, 0.82, 0, 1) else b.edge:SetColor("panelEdge", 1) end
    b:Show()
end

---------------------------------------------------------------------------
-- Les listes (Circuit, À prendre, Ta route) : autant de lignes que la
-- hauteur que l'hôte leur donne (la liste de la carte est plus haute que le
-- suivi)
---------------------------------------------------------------------------
-- (countW : la largeur de la colonne de droite ; 200 px sans rien dire)
local function List(parent, onClick, onEnter, countW)
    local l = CreateFrame("Frame", nil, parent)
    l.rows, l.items, l.offset = {}, {}, 0
    local function Row(i)
        local row = UI.NavButton(l, ROW_H - 2)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        row:SetPoint("RIGHT", l, "RIGHT", 0, 0)
        row:SetLevel(2)
        row.count:SetWidth(countW or 200)
        row.count:SetWordWrap(false)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self, button) if self.item then onClick(self.item, button) end end)
        row:SetScript("OnEnter", function(self) if self.item and onEnter then onEnter(self, self.item) end end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row:Hide()
        return row
    end
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(self.offset - delta * 3) end)
    l:SetScript("OnSizeChanged", function(self)
        local n = math.max(1, math.floor((self:GetHeight() or 0) / ROW_H))
        for i = #self.rows + 1, n do self.rows[i] = Row(i) end
        for i = #self.rows, n + 1, -1 do
            self.rows[i].item = nil
            self.rows[i]:Hide()
            self.rows[i] = nil
        end
        self:SetOffset(self.offset)
    end)
    function l:Refresh()
        for i, row in ipairs(self.rows) do
            local item = self.items[self.offset + i]
            row.item = item
            if item then
                -- (une ligne d'avancée sous l'étape en cours : le texte seul, sans fond, que la croix
                -- saute ; toute la largeur, sur deux lignes s'il le faut : rien à sa droite)
                row.count:SetWidth(item.progress and 1 or (countW or 200))
                row:SetLevel(item.progress and 3 or 2, true)
                row.noGamepad = item.progress or nil
                row.text:SetWordWrap(item.progress and true or false)
                if row.text.SetMaxLines then row.text:SetMaxLines(item.progress and 2 or 1) end
                row.text:SetText(item.label or "")
                row.count:SetText(item.right or "")
                row:SetSelected(item.selected)
                row:Show()
            else
                row:Hide()
            end
        end
    end
    function l:SetOffset(o)
        local maxOff = math.max(0, #self.items - #self.rows)
        self.offset = math.max(0, math.min(math.floor(o), maxOff))
        self:Refresh()
    end
    function l:SetItems(items)
        self.items = items or {}
        self:SetOffset(0)
    end
    return l
end

local function GiverTip(row, item)
    local g = item.giver
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:SetText(item.name, 1, 0.82, 0)
    if g.zoneName then GameTooltip:AddLine(g.zoneName, 0.65, 0.6, 0.53) end
    local Db, QM = ns.Quests.Db, ns.Quests.Marks
    for _, id in ipairs(g.quests) do
        local q = Db.Quest(id)
        local title = (q and q.level > 0 and ("[" .. q.level .. "] ") or "") .. Db.Title(id)
        local xp = Db.XP(id)
        local r, gg, b = 1, 1, 1
        if QM and QM.Colour and q then r, gg, b = QM.Colour(q.level) end
        if xp and xp > 0 then
            GameTooltip:AddDoubleLine(title, S.XP(xp), r, gg, b, 0.55, 0.75, 1)
        else
            GameTooltip:AddLine(title, r, gg, b)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.GUIDE_TAKE_CLICKS, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function FillTake(r)
    takeIntro:SetText(L.GUIDE_TAKE_INTRO:format(r.lo, r.hi))
    local items = {}
    for _, g in ipairs(r.take) do
        local name = ns.Quests.Db.Name(g.ref) or "?"
        local label = name .. "  " .. GOLD .. ("(%d)"):format(#g.quests) .. "|r"
        if g.dungeon then label = label .. "  |cffff8020" .. L.QUESTMARK_TAG_DUNGEON .. "|r" end
        local parts = {}
        if g.zoneName then parts[#parts + 1] = g.zoneName end
        if g.dist then parts[#parts + 1] = ns.RouteHud.Yards(g.dist) end
        items[#items + 1] = { label = label, right = table.concat(parts, " · "), giver = g, name = name }
    end
    if #items == 0 then items = { { label = UI.Hex("textDim") .. L.GUIDE_TAKE_NONE .. "|r", note = true } } end
    takeList:SetItems(items)
end

local function FillRoute(route)
    if not route then
        routeList:SetItems({ { label = UI.Hex("textDim") .. L.GUIDE_COMPUTING .. "|r", note = true } })
        routeDungeons:SetText("")
        return
    end
    local items = {}
    for _, step in ipairs(route) do
        local from, to = math.floor(step.from), math.min(60, math.floor(step.to + 0.5))
        local band = from == to and tostring(from) or (from .. "-" .. to)
        local label = GOLD .. band .. "|r   " .. S.ZoneName(step.zone)
        local right = step.alt and L.GUIDE_ROUTE_OR:format(S.ZoneName(step.alt)) or ""
        if step.here then right = GOLD .. L.GUIDE_ROUTE_HERE .. "|r" .. (right ~= "" and (" · " .. right) or "") end
        items[#items + 1] = { label = label, right = right, step = step, selected = step.here }
    end
    if #items == 0 then items = { { label = UI.Hex("textDim") .. L.GUIDE_ROUTE_NONE .. "|r", note = true } } end
    routeList:SetItems(items)
    -- (les donjons de la route : de ton niveau jusqu'au bout de la route)
    local last = route[#route]
    local names = {}
    if last then
        for _, d in ipairs(Plan.Dungeons(UnitLevel("player") or 1, math.floor(last.to))) do
            names[#names + 1] = ns.Map.Coords.InstanceName(d.inst) .. " " .. d.inst[4] .. "-" .. (d.inst[5] or d.inst[4])
            if #names >= 10 then break end
        end
    end
    routeDungeons:SetText(#names > 0 and (GOLD .. L.GUIDE_ROUTE_DUNGEONS .. "|r  " .. table.concat(names, " · ")) or "")
end

---------------------------------------------------------------------------
-- L'onglet Circuit : les étapes de la proposition lancée (Circuit.lua)
---------------------------------------------------------------------------
local function StopTip(row, item)
    local s = item.stop
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:SetText(s.label or "", 1, 0.82, 0)
    local Db = ns.Quests.Db
    for _, id in ipairs(s.quests or {}) do GameTooltip:AddLine(Db.Title(id), 1, 1, 1, true) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.GUIDE_CIRCUIT_CLICKS, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function FillCircuit()
    local Circuit = mod.Circuit
    local c = Circuit.Active()
    circuitEmpty:SetShown(c == nil)
    skipButton:SetShown(c ~= nil)
    stopButton:SetShown(c ~= nil)
    if not c then
        circuitHead:SetText("")
        circuitInfo:SetText("")
        circuitList:SetItems({})
        return
    end
    circuitHead:SetText(c.title or "")
    circuitInfo:SetText(L.GUIDE_CIRCUIT_HEAD:format(math.min(c.at, #c.stops), #c.stops,
        Circuit.Duration(Circuit.Remaining())))
    local items, Db = {}, ns.Quests.Db
    for i, s in ipairs(c.stops) do
        local mark
        -- (cochée : vraiment faite ; une étape à venir dont la quête n'est pas encore prise ne l'est
        -- pas, une étape passée exprès non plus)
        if i ~= c.at and Circuit.StopFinished(s) then
            mark = CHECK
        elseif i == c.at then
            mark = GOLD .. "> " .. i .. "|r"
        else
            mark = UI.Hex("textFaint") .. i .. "|r"
        end
        local first = s.quests and s.quests[1]
        local right = first and Db.Title(first) or ""
        if s.quests and #s.quests > 1 then right = right .. (" +%d"):format(#s.quests - 1) end
        items[#items + 1] = { label = mark .. "  " .. (s.label or ""), right = right, stop = s, index = i,
            selected = i == c.at }
        -- (juste sous l'étape en cours : où on en est, objectif par objectif)
        if i == c.at then
            for _, p in ipairs(Circuit.Progress(s)) do
                local color = p.done and "|cff40c040" or (p.ready and "|cff40ff40" or "|cffffffff")
                local tick = p.done and (CHECK .. " ") or ""
                items[#items + 1] = { label = "        " .. tick .. color .. p.text .. "|r", note = true, progress = true }
            end
        end
    end
    circuitList:SetItems(items)
    -- (l'étape en cours en vue, avec ses lignes)
    if c.at + 2 > #circuitList.rows then circuitList:SetOffset(c.at - 3) end
end

---------------------------------------------------------------------------
-- L'onglet Que faire ?
---------------------------------------------------------------------------
local function FillXP()
    local level = UnitLevel("player") or 1
    local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 1
    if level >= 60 or max <= 0 then
        xpBar.fill:SetWidth(1)
        xpBar.fill:Hide()
        xpLeft:SetText(L.GUIDE_MAX_LEVEL)
        xpRight:SetText("")
        return
    end
    local pct = math.max(0, math.min(1, cur / max))
    xpBar.fill:Show()
    xpBar.fill:SetWidth(math.max(1, (xpBar:GetWidth() - 2) * pct))
    xpLeft:SetText(("%d %%"):format(math.floor(pct * 100)))
    xpRight:SetText(L.GUIDE_XP_LEFT:format(S.Num(max - cur), level + 1))
end

local function FillNow(r)
    FillXP()
    diffLine:SetText(L.GUIDE_DIFFICULTY_LINE:format(r.lo, r.hi))
    paceButton:SetText(L.GUIDE_PACE_BUTTON:format(PaceName(r.pace)))
    for i, b in ipairs(cards) do
        local c = r.cards[i]
        if c then FillCard(b, c) else
            b.card = nil
            b:Hide()
        end
    end
    nowEmpty:SetShown(#r.cards == 0)
    nowEmpty:SetText(L.GUIDE_NONE)
end

---------------------------------------------------------------------------
-- Le contenu
---------------------------------------------------------------------------
-- La liste des quêtes de la carte est l'hôte, et elle a la manette
local function PadHere()
    local QP = ns.QuestPanel
    return host ~= nil and QP ~= nil and QP.GuideFocused ~= nil and QP.GuideFocused()
end

local function Fill()
    if not (root and root:IsShown()) then return end
    -- (les pastilles LT / RT : sur la carte, la manette branchée ; dans le suivi, la manette est au jeu)
    local pad = hostPad and ns.PadUI() or false
    lb:SetShown(pad)
    rb:SetShown(pad)
    tabs.now:ClearAllPoints()
    if pad then tabs.now:SetPoint("LEFT", lb, "RIGHT", 8, 0) else tabs.now:SetPoint("LEFT", bar, "LEFT", 4, 0) end
    for key, t in pairs(tabs) do
        t.text:SetFontObject(key == tab and "GameFontNormalLarge" or "GameFontDisable")
        t.line:SetShown(key == tab)
        t:SetWidth(t.text:GetStringWidth() + 8)
    end
    for key, body in pairs(bodies) do body:SetShown(key == tab) end
    if hostTitle then hostTitle:SetText(L.GUIDE_TITLE_LEVEL:format(UnitLevel("player") or 1)) end
    local r = S.Get(function() Fill() end)
    if tab == "now" then
        if r then FillNow(r) else
            FillXP()
            for _, b in ipairs(cards) do b:Hide() end
            nowEmpty:SetText(L.GUIDE_COMPUTING)
            nowEmpty:Show()
        end
    elseif tab == "circuit" then
        FillCircuit()
    elseif tab == "take" then
        if r then FillTake(r) else
            takeList:SetItems({ { label = UI.Hex("textDim") .. L.GUIDE_COMPUTING .. "|r", note = true } })
        end
    else
        FillRoute(Plan.Route(function() Fill() end))
    end
end
GP.Refresh = Fill

-- (ce qui change le contenu affiché : une fois, un peu après)
local pending = false
local function Soon()
    if pending or not (root and root:IsShown()) then return end
    pending = true
    C_Timer.After(REFRESH_DELAY, function()
        pending = false
        Fill()
    end)
end

local function FirstFocus()
    if not root then return nil end
    if tab == "now" then
        for _, b in ipairs(cards) do if b:IsShown() then return b end end
        return paceButton
    end
    if tab == "circuit" then
        local c = mod.Circuit.Active()
        if not c then return nil end
        for _, row in ipairs(circuitList.rows) do
            if row.item and row.item.index == c.at then return row end
        end
        return circuitList.rows[1]
    end
    local l = tab == "take" and takeList or routeList
    return l.rows[1]
end
GP.First = FirstFocus

local function FocusFirst()
    C_Timer.After(0.05, function()
        -- (dans le suivi, carte fermée, la manette est au jeu : pas de croix à poser)
        if not (root and root:IsShown()) or not PadHere() then return end
        local f = FirstFocus()
        if f and f:IsVisible() then F.SetCurrent(f) end
    end)
end

local function SetTab(key)
    tab = key
    Fill()
    FocusFirst()
end

GP.SetTab = SetTab

local function CycleTab(dir)
    local at = 1
    for i, k in ipairs(TABS) do if k == tab then at = i end end
    SetTab(TABS[(at - 1 + dir) % #TABS + 1])
end

local function CyclePace(dir)
    if not ns.db then return end
    local at = 2
    for i, k in ipairs(PACES) do if k == ns.db.options.guidePace then at = i end end
    ns.db.options.guidePace = PACES[(at - 1 + dir) % #PACES + 1]
    ns.Fire("OPTIONS")
    Fill()
end

-- La vue de la carte, si elle est ouverte (plein écran ou réduite), sinon nil
local function MapView()
    return ns.FullMap() and ns.MapShown() and ns.Map.View.Frame() or nil
end

-- Voir sur la carte : la carte ouverte, la vue y glisse. La carte fermée (le
-- Guide dans le suivi), l'endroit est retenu et la discussion dit d'ouvrir la
-- carte : la vue y glisse quand le joueur l'ouvre (MAP_SHOW, plus bas).
-- Jamais en ouvrant la carte d'ici (ToggleWorldMap) : son ouverture tournerait
-- au nom de l'addon, l'interface manette en prendrait son état, et le jeu
-- bloquerait ensuite SetPreferredGamepadInteractTarget jusqu'au /reload
-- (1.5.0, comme la fermeture par HideUIPanel : UI/MapChrome.lua).
local pendingShow
ShowThere = function(what)
    if not what then return end
    if MapView() then
        S.ShowOnMap(what)
        return
    end
    pendingShow = what
    ns.Print(L.GUIDE_SHOW_OPEN_MAP)
end

-- Y : la proposition, le donneur ou la zone choisis, sur la carte
local function ShowFocused()
    local f = F.Current()
    if not f then return end
    if f.card then
        ShowThere(f.card)
    elseif f.item and f.item.giver then
        ShowThere(f.item.giver)
    elseif f.item and f.item.stop then
        ShowThere({ spot = { f.item.stop.u, f.item.stop.v } })
    elseif f.item and f.item.step then
        ShowThere({ zone = f.item.step.zone })
    end
end

local function Tab(parent, key, label, prev)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(24)
    b.noGamepad = true           -- (LT / RT : la croix ne s'y arrête pas)
    b.text = UI.Text(b, "GameFontDisable", label)
    b.text:SetPoint("CENTER", 0, 1)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT", 0, 0)
    b.line:SetPoint("BOTTOMRIGHT", 0, 0)
    b.line:SetColorTexture(1, 0.82, 0, 1)
    b:SetScript("OnClick", function() SetTab(key) end)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 12, 0) end
    return b
end

local function Build()
    if root then return end
    root = CreateFrame("Frame", nil, UIParent)
    root:Hide()

    -- (les onglets, entre les pastilles LT et RT)
    bar = CreateFrame("Frame", nil, root)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", 0, 0)
    bar:SetHeight(TABS_H)
    lb = UI.CreateGlyph(bar, 18)
    lb:SetKey("PADLTRIGGER")
    lb:SetPoint("LEFT", 4, 0)
    tabs = {}
    local labels = { now = L.GUIDE_TAB_NOW, circuit = L.GUIDE_TAB_CIRCUIT, take = L.GUIDE_TAB_TAKE,
        route = L.GUIDE_TAB_ROUTE }
    local prev
    for _, key in ipairs(TABS) do
        local t = Tab(bar, key, labels[key], prev)
        tabs[key] = t
        prev = t
    end
    tabs.now:SetPoint("LEFT", lb, "RIGHT", 8, 0)
    rb = UI.CreateGlyph(bar, 18)
    rb:SetKey("PADRTRIGGER")
    rb:SetPoint("LEFT", prev, "RIGHT", 8, 0)

    bodies = {}
    for _, key in ipairs(TABS) do
        local body = CreateFrame("Frame", nil, root)
        body:SetPoint("TOPLEFT", 4, -(TABS_H + 8))
        body:SetPoint("BOTTOMRIGHT", -4, 4)
        body:Hide()
        bodies[key] = body
    end

    -- Que faire ? : l'XP, la difficulté et le rythme, les propositions
    local now = bodies.now
    xpBar = CreateFrame("Frame", nil, now)
    xpBar:SetHeight(10)
    xpBar:SetPoint("TOPLEFT", 0, 0)
    xpBar:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    local track = xpBar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    UI.Fill(track, "track", 1)
    UI.Border(xpBar, "edgeDim", 1)
    xpBar.fill = xpBar:CreateTexture(nil, "ARTWORK")
    xpBar.fill:SetPoint("TOPLEFT", 1, -1)
    xpBar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    xpBar.fill:SetWidth(1)
    UI.Gradient(xpBar.fill, "VERTICAL", 0.54, 0.43, 0.16, 1, 1, 0.82, 0, 1)
    xpLeft = UI.Text(now, "GameFontHighlightSmall")
    xpLeft:SetPoint("TOPLEFT", xpBar, "BOTTOMLEFT", 0, -4)
    xpRight = UI.DimText(now, "")
    xpRight:SetPoint("TOPRIGHT", xpBar, "BOTTOMRIGHT", 0, -4)
    diffLine = UI.DimText(now, "")
    diffLine:SetPoint("TOPLEFT", 0, -36)
    diffLine:SetPoint("RIGHT", now, "RIGHT", -160, 0)
    diffLine:SetJustifyH("LEFT")
    paceButton = UI.Button(now, "", 150, 22, "grey")
    paceButton:SetPoint("TOPRIGHT", 0, -32)
    paceButton:SetScript("OnClick", function() CyclePace(1) end)
    UI.Tip(paceButton, L.OPT_GUIDE_PACE, L.OPT_GUIDE_PACE_TIP)
    local list = CreateFrame("Frame", nil, now)
    list:SetPoint("TOPLEFT", 0, -64)
    list:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    list:SetHeight(3 * CARD_H + 2 * CARD_GAP)
    for i = 1, 3 do cards[i] = Card(list, i) end
    nowEmpty = UI.DimText(now, "", "GameFontHighlight")
    nowEmpty:SetPoint("TOPLEFT", 8, -80)
    nowEmpty:SetPoint("RIGHT", now, "RIGHT", -8, 0)
    nowEmpty:SetJustifyH("LEFT")
    local note = UI.DimText(now, L.GUIDE_NOW_NOTE)
    note:SetPoint("BOTTOMLEFT", 0, 4)
    note:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    note:SetJustifyH("LEFT")

    -- À prendre : les donneurs
    local take = bodies.take
    takeIntro = UI.DimText(take, "")
    takeIntro:SetPoint("TOPLEFT", 0, 0)
    takeIntro:SetPoint("RIGHT", take, "RIGHT", 0, 0)
    takeIntro:SetJustifyH("LEFT")
    takeList = List(take, function(item, button)
        if item.note then return end
        if button == "RightButton" then ShowThere(item.giver) else S.GoTo(item.giver) end
    end, GiverTip)
    takeList:SetPoint("TOPLEFT", 0, -34)
    takeList:SetPoint("BOTTOMRIGHT", 0, 0)

    -- Circuit : les étapes de la proposition lancée, ses deux boutons en bas
    local circuit = bodies.circuit
    circuitHead = UI.Text(circuit, "GameFontNormalLarge")
    circuitHead:SetPoint("TOPLEFT", 0, 0)
    circuitHead:SetPoint("RIGHT", circuit, "RIGHT", -170, 0)
    circuitHead:SetJustifyH("LEFT")
    circuitHead:SetWordWrap(false)
    circuitInfo = UI.DimText(circuit, "")
    circuitInfo:SetPoint("TOPRIGHT", 0, -3)
    circuitInfo:SetJustifyH("RIGHT")
    circuitEmpty = UI.DimText(circuit, L.GUIDE_CIRCUIT_NONE, "GameFontHighlight")
    circuitEmpty:SetPoint("TOPLEFT", 8, -16)
    circuitEmpty:SetPoint("RIGHT", circuit, "RIGHT", -8, 0)
    circuitEmpty:SetJustifyH("LEFT")
    circuitList = List(circuit, function(item, button)
        if not item.stop then return end
        if button == "RightButton" then
            ShowThere({ spot = { item.stop.u, item.stop.v } })
        else
            mod.Circuit.Jump(item.index)
        end
    end, StopTip, 150)
    circuitList:SetPoint("TOPLEFT", 0, -28)
    circuitList:SetPoint("BOTTOMRIGHT", 0, 34)
    -- (Passer et Arrêter : la moitié de la largeur chacun)
    skipButton = UI.Button(circuit, L.GUIDE_CIRCUIT_SKIP, 180, 24, "grey")
    skipButton:SetPoint("BOTTOMLEFT", 0, 4)
    skipButton:SetPoint("RIGHT", circuit, "BOTTOM", -3, 0)
    skipButton:SetScript("OnClick", function() mod.Circuit.Skip() end)
    stopButton = UI.Button(circuit, L.GUIDE_CIRCUIT_STOP, 180, 24, "grey")
    stopButton:SetPoint("BOTTOMRIGHT", 0, 4)
    stopButton:SetPoint("LEFT", circuit, "BOTTOM", 3, 0)
    stopButton:SetScript("OnClick", function() mod.Circuit.Stop() end)

    -- Ta route : les zones, puis les donjons en bas
    local route = bodies.route
    routeNote = UI.DimText(route, L.GUIDE_ROUTE_INTRO)
    routeNote:SetPoint("TOPLEFT", 0, 0)
    routeNote:SetPoint("RIGHT", route, "RIGHT", 0, 0)
    routeNote:SetJustifyH("LEFT")
    routeList = List(route, function(item)
        if item.step then ShowThere({ zone = item.step.zone }) end
    end)
    routeList:SetPoint("TOPLEFT", 0, -34)
    routeList:SetPoint("BOTTOMRIGHT", 0, 72)
    routeDungeons = UI.Text(route, "GameFontHighlightSmall")
    routeDungeons:SetPoint("TOPLEFT", routeList, "BOTTOMLEFT", 0, -8)
    routeDungeons:SetPoint("RIGHT", route, "RIGHT", 0, 0)
    routeDungeons:SetJustifyH("LEFT")
    routeDungeons:SetSpacing(2)
end

-- Le contenu posé dans un cadre de l'hôte, sur toute sa surface :
--   opts.title   la ligne de titre de l'hôte, qui dit « Le Guide · niveau N »
--   opts.pad     les pastilles LT / RT des onglets (la liste de la carte)
-- Un seul hôte à la fois : posé ailleurs, il y passe.
function GP.Attach(parent, opts)
    if not (parent and ns.Ready()) then return end
    opts = opts or {}
    -- (déjà là : rien à refaire, le suivi le redemande à chaque mise à jour)
    if root and host == parent and root:IsShown() then
        hostTitle = opts.title
        return
    end
    Build()
    host, hostTitle, hostPad = parent, opts.title, opts.pad and true or false
    root:SetParent(parent)
    root:ClearAllPoints()
    root:SetAllPoints(parent)
    root:SetFrameStrata(parent:GetFrameStrata())
    root:SetFrameLevel(parent:GetFrameLevel() + 2)
    root:Show()
    Fill()
    FocusFirst()
end

-- Rendu par son hôte (seulement par celui où il est)
function GP.Detach(parent)
    if not root or (parent and parent ~= host) then return end
    host, hostTitle, hostPad = nil, nil, false
    GameTooltip_Hide()
    root:Hide()
    root:SetParent(UIParent)
    root:ClearAllPoints()
end

function GP.Shown() return root ~= nil and root:IsShown() end

-- Le nombre de ses propositions (la pastille « 3 idées » de l'onglet du
-- Guide), ou nil tant qu'elles se calculent (par tranches : Suggest.lua, qui
-- dit GUIDE_SUGGEST quand elles sont prêtes)
function GP.Count()
    local r = S.Get()
    return r and #r.cards or nil
end

-- La carte s'ouvre : la vue y glisse vers ce qu'on voulait voir (le Guide
-- était dans le suivi) ; elle se ferme : on l'oublie
ns.On("MAP_SHOW", function()
    C_Timer.After(0.1, function()
        local what = pendingShow
        pendingShow = nil
        if what and MapView() then S.ShowOnMap(what) end
    end)
end)
ns.On("MAP_HIDE", function() pendingShow = nil end)

-- La manette dans le Guide, sur la carte (la liste des quêtes l'a : RT y
-- entre, RB y met le Guide) : la croix et A, ceux des fenêtres ; LT / RT ses
-- onglets (Que faire ?, Circuit...), LB ou B l'onglet Quêtes (un 2e B, la
-- carte), Y voir sur la carte, View passer l'étape (Circuit), X la taille de
-- la carte. Le rythme : la croix jusqu'à son bouton, puis A
P.DefineContext("guide", 53, function() return GP.Shown() and PadHere() end, "window")
local A_HINTS = { now = "GUIDE_HINT_LAUNCH", circuit = "GUIDE_HINT_JUMP", take = "GUIDE_HINT_GO", route = "GUIDE_HINT_SHOW" }
P.SetAction("guide", "PAD1", function() F.Activate("LeftButton") end, function() return A_HINTS[tab] end)
P.SetAction("guide", "PADLTRIGGER", function() CycleTab(-1) end)
P.SetAction("guide", "PADRTRIGGER", function() CycleTab(1) end, "HINT_TABS")
P.SetAction("guide", "PADLSHOULDER", function() ns.QuestPanel.SetGuide(false, true) end)
-- (RB : l'onglet du Guide, où l'on est déjà)
P.SetAction("guide", "PADRSHOULDER", function() end)
P.SetAction("guide", "PAD4", ShowFocused, "GUIDE_HINT_SHOW")
P.SetAction("guide", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
-- (View, dans l'onglet Circuit : passer l'étape en cours)
P.SetAction("guide", "PADBACK", function() if tab == "circuit" then mod.Circuit.Skip() end end,
    function() return tab == "circuit" and mod.Circuit.Active() and "GUIDE_HINT_SKIP" or nil end)
P.SetAction("guide", "PAD2", function() ns.QuestPanel.SetGuide(false, true) end, "HINT_QUESTS_LIST")
F.WINDOW_CONTEXTS.guide = true

-- (ce qui change le contenu affiché)
for _, e in ipairs({ "QUESTS_CHANGED", "OPTIONS", "GUIDE_ROUTE", "GUIDE_SUGGEST", "TRAVEL", "GUIDE_CIRCUIT" }) do ns.On(e, Soon) end
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", Soon)
