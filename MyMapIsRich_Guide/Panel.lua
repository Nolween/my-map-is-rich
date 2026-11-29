-- Le Guide de My Map Is Rich (module MyMapIsRich_Guide) : son panneau sur la
-- carte, à gauche, à côté du rail des calques (la maquette « Que faire
-- maintenant ? »). Trois onglets, LB / RB à la manette :
--   Que faire ?   ta barre d'XP, ta difficulté et ton rythme ; deux ou trois
--                 propositions (Suggest.lua), la meilleure marquée
--                 « Conseillé ». A (ou un clic) la lance, Y (ou un clic
--                 droit) la montre sur la carte ; son info-bulle dit pourquoi.
--                 LT / RT (ou le bouton Rythme) changent le rythme.
--   À prendre     les donneurs des quêtes que tu peux prendre, dans ta
--                 difficulté, du plus proche au plus loin : A y va, Y le montre.
--   Ta route      tes zones jusqu'au niveau 60 (Plan.lua), l'autre choix de
--                 chaque étape, les donjons de la route : A montre la zone.
-- Il s'ouvre par le bouton du Guide en haut à droite de la carte, par la roue
-- des actions (View), par « Où aller » des lieux, par /mmir guide. En jeu,
-- carte fermée (le bouton du panneau de trajet, /mmir guide), il s'ouvre en
-- fenêtre sur le côté de l'écran, qu'on glisse : il passe sur la carte quand on
-- l'ouvre et revient sur le côté quand on la ferme ; « voir sur la carte » ouvre
-- alors la carte. Là, il se joue à la souris : la manette reste au jeu tant que
-- la carte est fermée. Il reste ouvert quand on lance un itinéraire ou qu'on
-- montre un lieu : B et sa croix le ferment (ouvert sur la carte : la fermer
-- aussi). Rien n'est pris ni rendu à ta place.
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

local W, H = 440, 580
local CARD_H, CARD_GAP = 88, 6
local ROW_H = 26
local TAKE_ROWS, ROUTE_ROWS, CIRCUIT_ROWS = 15, 13, 14
local LEFT, TOP = 74, -66        -- px : la colonne de gauche de la carte, à droite du rail des calques (CHARTE)
local SCREEN_POS = { "LEFT", 24, 40 }  -- en jeu, carte fermée : sur le côté gauche de l'écran
local REFRESH_DELAY = 0.6        -- s : ce qui change (une quête, la zone) refait le panneau une fois
local TABS = { "now", "circuit", "take", "route" }
local PACES = { "fast", "balanced", "all" }
local GOLD = "|cffffd100"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"   -- (la coche : la police du jeu n'a pas « ✓ »)

local frame, tabs, bodies, foot
local tab = "now"
local cards = {}                 -- les boutons des propositions
local takeList, routeList        -- les listes
local circuitList, circuitHead, circuitInfo, circuitEmpty, skipButton, stopButton
local xpBar, xpLeft, xpRight, diffLine, paceButton, nowEmpty, routeDungeons, routeNote, takeIntro
local ShowThere                  -- (voir sur la carte, en l'ouvrant s'il le faut : plus bas)
local MapView                    -- (la vue de la carte ouverte, ou nil : plus bas)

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
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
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
        -- (le panneau reste ouvert : seuls B et sa croix le ferment)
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
-- Les listes (À prendre, Ta route)
---------------------------------------------------------------------------
-- (countW : la largeur de la colonne de droite ; 200 px sans rien dire)
local function List(parent, rows, onClick, onEnter, countW)
    local l = CreateFrame("Frame", nil, parent)
    l.rows, l.items, l.offset = {}, {}, 0
    for i = 1, rows do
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
        l.rows[i] = row
    end
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(self.offset - delta * 3) end)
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
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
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
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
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
-- Le panneau
---------------------------------------------------------------------------
local HINTS = {
    now = { { "PAD1", "GUIDE_HINT_LAUNCH" }, { "PAD4", "GUIDE_HINT_SHOW" }, { "PADLTRIGGER", "GUIDE_HINT_PACE" }, { "PAD2", "HINT_CLOSE" } },
    circuit = { { "PAD1", "GUIDE_HINT_JUMP" }, { "PAD4", "GUIDE_HINT_SHOW" }, { "PADBACK", "GUIDE_HINT_SKIP" }, { "PAD2", "HINT_CLOSE" } },
    take = { { "PAD1", "GUIDE_HINT_GO" }, { "PAD4", "GUIDE_HINT_SHOW" }, { "PAD2", "HINT_CLOSE" } },
    route = { { "PAD1", "GUIDE_HINT_SHOW" }, { "PAD2", "HINT_CLOSE" } },
}

local function DrawFoot()
    -- (en jeu, carte fermée, la manette est au jeu : pas de boutons de manette à dire)
    foot:SetShown(MapView() ~= nil)
    for i, g in ipairs(foot.items) do
        local hint = HINTS[tab][i]
        if hint then
            g.glyph:SetKey(hint[1])
            g.text:SetText(L[hint[2]])
            g:SetWidth(22 + g.text:GetStringWidth())
            g:Show()
        else
            g:Hide()
        end
    end
end

local function Fill()
    if not (frame and frame:IsShown()) then return end
    for key, t in pairs(tabs) do
        t.text:SetFontObject(key == tab and "GameFontNormalLarge" or "GameFontDisable")
        t.line:SetShown(key == tab)
        t:SetWidth(t.text:GetStringWidth() + 8)
    end
    for key, body in pairs(bodies) do body:SetShown(key == tab) end
    frame.title:SetText(L.GUIDE_TITLE_LEVEL:format(UnitLevel("player") or 1))
    DrawFoot()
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

-- (ce qui change le panneau ouvert : une fois, un peu après)
local pending = false
local function Soon()
    if pending or not (frame and frame:IsShown()) then return end
    pending = true
    C_Timer.After(REFRESH_DELAY, function()
        pending = false
        Fill()
    end)
end

local function FirstFocus()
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

local function FocusFirst()
    C_Timer.After(0.05, function()
        -- (en jeu, carte fermée, la manette est au jeu : pas de croix à poser)
        if not (frame and frame:IsShown()) or not MapView() then return end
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
MapView = function()
    return ns.FullMap() and ns.MapShown() and ns.Map.View.Frame() or nil
end

-- Le panneau a deux places : sur la carte, dans sa colonne de gauche ; en jeu,
-- carte fermée, une fenêtre sur le côté de l'écran, qu'on glisse par sa barre
-- de titre et qui garde sa place (ns.db.options.guidePos). Ouvert en jeu, il
-- passe sur la carte quand on l'ouvre et revient sur le côté quand on la ferme ;
-- ouvert sur la carte, il se ferme avec elle.
local onScreen = false           -- ouvert en jeu (sinon : sur la carte)
local function Place()
    frame:ClearAllPoints()
    local view = MapView()
    if view then
        frame:SetPoint("TOPLEFT", view, "TOPLEFT", LEFT, TOP)
        return
    end
    local pos = ns.db and ns.db.options.guidePos
    if type(pos) ~= "table" then pos = SCREEN_POS end
    frame:SetPoint(pos[1] or "LEFT", UIParent, pos[1] or "LEFT", pos[2] or 24, pos[3] or 40)
end

local function SavePos()
    if not (frame and ns.db) or MapView() then return end
    local point, _, _, x, y = frame:GetPoint(1)
    ns.db.options.guidePos = { point or "LEFT", math.floor(x or 0), math.floor(y or 0) }
end

-- Voir sur la carte : la carte ouverte, la vue y glisse. La carte fermée (le
-- panneau en jeu), l'endroit est retenu et la discussion dit d'ouvrir la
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
    b.noGamepad = true           -- (LB / RB : la croix ne s'y arrête pas)
    b.text = UI.Text(b, "GameFontDisable", label)
    b.text:SetPoint("CENTER", 0, 1)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT", 0, 0)
    b.line:SetPoint("BOTTOMRIGHT", 0, 0)
    b.line:SetColorTexture(1, 0.82, 0, 1)
    b:SetScript("OnClick", function() SetTab(key) end)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 14, 0) end
    return b
end

local function Build()
    if frame then return end
    frame = UI.MapWindow("MyMapIsRichGuidePanel", W, H, L.GUIDE_TITLE)
    frame.close:SetScript("OnClick", function() GP.Hide() end)
    -- (glissé en jeu : il garde sa place sur le côté de l'écran)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePos()
    end)
    local c = frame.content

    -- (les onglets, entre les pastilles LB et RB)
    local lb = UI.CreateGlyph(c, 18)
    lb:SetKey("PADLSHOULDER")
    lb:SetPoint("TOPLEFT", 4, -6)
    tabs = {}
    local labels = { now = L.GUIDE_TAB_NOW, circuit = L.GUIDE_TAB_CIRCUIT, take = L.GUIDE_TAB_TAKE,
        route = L.GUIDE_TAB_ROUTE }
    local prev
    for _, key in ipairs(TABS) do
        local t = Tab(c, key, labels[key], prev)
        if not prev then t:SetPoint("LEFT", lb, "RIGHT", 10, 0) end
        tabs[key] = t
        prev = t
    end
    local rb = UI.CreateGlyph(c, 18)
    rb:SetKey("PADRSHOULDER")
    rb:SetPoint("LEFT", prev, "RIGHT", 10, 0)

    bodies = {}
    for _, key in ipairs(TABS) do
        local body = CreateFrame("Frame", nil, c)
        body:SetPoint("TOPLEFT", 4, -38)
        body:SetPoint("BOTTOMRIGHT", -4, 34)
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
    takeList = List(take, TAKE_ROWS, function(item, button)
        if item.note then return end
        if button == "RightButton" then ShowThere(item.giver) else S.GoTo(item.giver) end
    end, GiverTip)
    takeList:SetPoint("TOPLEFT", 0, -34)
    takeList:SetPoint("BOTTOMRIGHT", 0, 0)

    -- Circuit : les étapes de la proposition lancée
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
    circuitList = List(circuit, CIRCUIT_ROWS, function(item, button)
        if not item.stop then return end
        if button == "RightButton" then
            ShowThere({ spot = { item.stop.u, item.stop.v } })
        else
            mod.Circuit.Jump(item.index)
        end
    end, StopTip, 150)
    circuitList:SetPoint("TOPLEFT", 0, -28)
    circuitList:SetPoint("RIGHT", circuit, "RIGHT", 0, 0)
    circuitList:SetHeight(CIRCUIT_ROWS * ROW_H)
    skipButton = UI.Button(circuit, L.GUIDE_CIRCUIT_SKIP, 200, 24, "grey")
    skipButton:SetPoint("BOTTOMLEFT", 0, 4)
    skipButton:SetScript("OnClick", function() mod.Circuit.Skip() end)
    stopButton = UI.Button(circuit, L.GUIDE_CIRCUIT_STOP, 200, 24, "grey")
    stopButton:SetPoint("BOTTOMRIGHT", 0, 4)
    stopButton:SetScript("OnClick", function() mod.Circuit.Stop() end)

    -- Ta route
    local route = bodies.route
    routeNote = UI.DimText(route, L.GUIDE_ROUTE_INTRO)
    routeNote:SetPoint("TOPLEFT", 0, 0)
    routeNote:SetPoint("RIGHT", route, "RIGHT", 0, 0)
    routeNote:SetJustifyH("LEFT")
    routeList = List(route, ROUTE_ROWS, function(item)
        if item.step then ShowThere({ zone = item.step.zone }) end
    end)
    routeList:SetPoint("TOPLEFT", 0, -34)
    routeList:SetPoint("RIGHT", route, "RIGHT", 0, 0)
    routeList:SetHeight(ROUTE_ROWS * ROW_H)
    routeDungeons = UI.Text(route, "GameFontHighlightSmall")
    routeDungeons:SetPoint("TOPLEFT", routeList, "BOTTOMLEFT", 0, -8)
    routeDungeons:SetPoint("RIGHT", route, "RIGHT", 0, 0)
    routeDungeons:SetJustifyH("LEFT")
    routeDungeons:SetSpacing(2)

    -- (en bas : les boutons de l'onglet)
    foot = CreateFrame("Frame", nil, c)
    foot:SetPoint("BOTTOMLEFT", 4, 4)
    foot:SetPoint("BOTTOMRIGHT", -4, 4)
    foot:SetHeight(26)
    local line = foot:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.18)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 0, 2)
    line:SetPoint("TOPRIGHT", 0, 2)
    foot.items = {}
    local last
    for i = 1, 4 do
        local g = CreateFrame("Frame", nil, foot)
        g:SetHeight(20)
        g.glyph = UI.CreateGlyph(g, 18)
        g.glyph:SetPoint("LEFT", 0, 0)
        g.text = UI.Text(g, "GameFontHighlightSmall")
        g.text:SetPoint("LEFT", g.glyph, "RIGHT", 4, 0)
        if last then g:SetPoint("LEFT", last, "RIGHT", 14, 0) else g:SetPoint("LEFT", foot, "LEFT", 4, 0) end
        foot.items[i] = g
        last = g
    end

    F.RegisterWindow(frame, { onBack = function() GP.Hide() end, onTab = CycleTab, first = FirstFocus })
end

function GP.Show(which)
    if not ns.Ready() then return end
    Build()
    if which then tab = which end
    onScreen = MapView() == nil
    Place()
    frame:Show()
    Fill()
    FocusFirst()
    P.Dirty()
end

function GP.Hide()
    if frame then frame:Hide() end
    GameTooltip_Hide()
    P.Dirty()
end

function GP.Shown() return frame and frame:IsShown() or false end

function GP.Toggle()
    if GP.Shown() then GP.Hide() else GP.Show() end
end

-- La carte s'ouvre : le panneau ouvert en jeu passe dessus (la vue posée
-- d'abord), et y glisse vers ce qu'on voulait voir ; elle se ferme : il
-- revient sur le côté de l'écran, ou se ferme s'il avait été ouvert sur elle
ns.On("MAP_SHOW", function()
    C_Timer.After(0.1, function()
        if GP.Shown() then
            Place()
            Fill()
        end
        local what = pendingShow
        pendingShow = nil
        if what and MapView() then S.ShowOnMap(what) end
    end)
end)
ns.On("MAP_HIDE", function()
    pendingShow = nil
    if not GP.Shown() then return end
    if onScreen then
        Place()
        Fill()
    else
        GP.Hide()
    end
end)

-- Le contexte du panneau : celui des fenêtres (la croix, A, LB / RB les
-- onglets), plus Y (voir sur la carte), LT / RT (le rythme), X (la taille de
-- la carte), B (fermer)
P.DefineContext("guide", 53, function() return GP.Shown() and F.Top() == frame end, "window")
P.SetAction("guide", "PAD4", ShowFocused, "GUIDE_HINT_SHOW")
P.SetAction("guide", "PADLTRIGGER", function() if tab == "now" then CyclePace(-1) end end)
P.SetAction("guide", "PADRTRIGGER", function() if tab == "now" then CyclePace(1) end end,
    function() return tab == "now" and "GUIDE_HINT_PACE" or nil end)
P.SetAction("guide", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
-- (View, dans l'onglet Circuit : passer l'étape en cours)
P.SetAction("guide", "PADBACK", function() if tab == "circuit" then mod.Circuit.Skip() end end,
    function() return tab == "circuit" and mod.Circuit.Active() and "GUIDE_HINT_SKIP" or nil end)
P.SetAction("guide", "PAD2", function() GP.Hide() end, "HINT_CLOSE")
F.WINDOW_CONTEXTS.guide = true

-- (ce qui change le panneau ouvert)
for _, e in ipairs({ "QUESTS_CHANGED", "OPTIONS", "GUIDE_ROUTE", "GUIDE_SUGGEST", "TRAVEL", "GUIDE_CIRCUIT" }) do ns.On(e, Soon) end
ns.On("MAP_SIZE", function() if GP.Shown() then Place() end end)
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", Soon)
