-- L'écran Donjon (1.15.0, maquette « Donjon ») : préparer un donjon. Une grande
-- fenêtre (le jeu reste visible autour, 2.3.3), comme l'écran Niveau du Guide
-- (MyMapIsRich_Guide/Level.lua) ; les deux s'ouvrent l'un l'autre par les
-- onglets de l'en-tête (LB / RB : ns.ObjectiveScreens, plus bas).
--   1 · Ce que tu vises      les donjons à ta portée (par niveau, leur zone, tes
--                            quêtes, conseillé / loin / plus tard) ; le donjon
--                            choisi : sa zone, ses niveaux, ses quêtes en clair
--   2 · Ce qu'il faut réunir avant d'entrer (Goals/Dungeon.lua, DG.Ready : le
--                            niveau conseillé, les chaînes, les quêtes à prendre,
--                            le groupe) ; toutes les quêtes du donjon (LT / RT :
--                            à faire, toutes), leur état
--   3 · Où la prendre, comment y aller
--                            la quête choisie : son donneur, pourquoi, sa chaîne,
--                            le trajet ; Cette quête au chemin (View), La carte du
--                            donjon (A) ; « Préparer ce donjon » : Tout ajouter au
--                            chemin (Menu) en fait ton objectif Donjon, dont le
--                            chemin suit les étapes (la chaîne, les quêtes à
--                            prendre, l'entrée)
-- Le butin est dans la carte du donjon (onglet Butin, 2.5.0) ; l'addon ne monte pas ton groupe.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

---------------------------------------------------------------------------
-- Les écrans d'objectif (Niveau dans le Guide, Donjon ici) : leurs onglets
---------------------------------------------------------------------------
local OS = { list = {} }
ns.ObjectiveScreens = OS

-- s = { key, label (clé L), Open(), Close(), Shown() }
function OS.Register(s)
    for i, o in ipairs(OS.list) do
        if o.key == s.key then
            OS.list[i] = s
            return
        end
    end
    OS.list[#OS.list + 1] = s
    table.sort(OS.list, function(a, b) return (a.order or 9) < (b.order or 9) end)
end

-- Passer à l'écran d'à côté (dir -1 / 1), depuis celui-ci
function OS.Cycle(fromKey, dir)
    local n = #OS.list
    if n < 2 then return end
    local at = 1
    for i, o in ipairs(OS.list) do if o.key == fromKey then at = i end end
    local nxt = OS.list[(at - 1 + dir) % n + 1]
    OS.list[at].Close()
    nxt.Open()
end

function OS.Switch(fromKey, toKey)
    if fromKey == toKey then return end
    for _, o in ipairs(OS.list) do
        if o.key == fromKey then o.Close() end
    end
    for _, o in ipairs(OS.list) do
        if o.key == toKey then o.Open() end
    end
end

-- Le cadre d'un écran d'objectif (2.3.3) : une fenêtre comme les autres, plus
-- de voile sur le jeu ni de clic bloqué autour. Le fond et le double liseré
-- des fenêtres (UI.WindowChrome) débordent de PAD px autour de l'en-tête et
-- des colonnes ; on la tire par l'en-tête, ce bord ou l'écart entre les
-- colonnes, elle reste dans l'écran, et les écrans gardent la même place
-- d'un onglet à l'autre, le temps de la session.
OS.PAD = 8
local spot      -- { point, point de l'écran, x, y } en pixels de l'écran (échelle 1)

function OS.Frame(win, head)
    local pad = OS.PAD
    local back = CreateFrame("Frame", nil, win)
    back:SetPoint("TOPLEFT", -pad, pad)
    back:SetPoint("BOTTOMRIGHT", pad, -pad)
    back:SetFrameLevel(math.max(0, win:GetFrameLevel() - 1))
    local bg = back:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAllPoints()
    UI.Fade(bg, "VERTICAL", "windowBottom", 1, "windowTop", 1)
    UI.Border(back, "windowEdge", 1, 0, "BORDER")
    UI.Border(back, "windowEdge", 1, 1, "BORDER")
    UI.Border(back, "windowInner", 1, 2, "BORDER")
    win:SetClampedToScreen(true)
    win:SetClampRectInsets(-pad, pad, pad, -pad)
    win:SetMovable(true)
    local function Start() win:StartMoving() end
    local function Stop()
        win:StopMovingOrSizing()
        if win.SetUserPlaced then win:SetUserPlaced(false) end   -- (pas dans la mise en page du jeu)
        local point, _, rel, x, y = win:GetPoint(1)
        local k = win:GetScale()
        if point then spot = { point, rel, (x or 0) * k, (y or 0) * k } end
    end
    for _, f in ipairs({ win, back, head }) do   -- (l'en-tête, le bord, l'écart entre les colonnes)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", Start)
        f:SetScript("OnDragStop", Stop)
    end
end

-- À l'ouverture : la taille selon l'écran (plus petit sur un petit écran),
-- et la place commune (au milieu tant qu'on ne l'a pas tirée)
function OS.Place(win)
    local pad = OS.PAD
    local w, h = win:GetSize()
    local k = math.min(1, (UIParent:GetWidth() - 20) / (w + 2 * pad), (UIParent:GetHeight() - 20) / (h + 2 * pad))
    win:SetScale(k)
    win:ClearAllPoints()
    if spot then
        win:SetPoint(spot[1], UIParent, spot[2], spot[3] / k, spot[4] / k)
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

-- Les onglets d'un en-tête : une rangée de boutons (fait par chaque écran)
function OS.Tabs(head, key, makeTab)
    head.tabs = head.tabs or {}
    for _, t in ipairs(head.tabs) do t:Hide() end
    local w, gap = 120, 4
    local n = #OS.list
    for i, o in ipairs(OS.list) do
        local t = head.tabs[i]
        if not t then
            t = makeTab(head)
            head.tabs[i] = t
        end
        t.text:SetText(L[o.label] or o.label)
        t:SetWidth(w)
        t:ClearAllPoints()
        t:SetPoint("CENTER", head, "CENTER", (i - (n + 1) / 2) * (w + gap), 0)
        t:SetSelected(o.key == key)
        t:SetScript("OnClick", function() OS.Switch(key, o.key) end)
        t:Show()
    end
end

---------------------------------------------------------------------------
-- L'écran Donjon
---------------------------------------------------------------------------
local DS = {}
ns.DungeonScreen = DS

local W, H = 1248, 680
local HEAD_H = 48
local COL1, COL2, COL3 = 300, 440, 484
local GAP = 12
local TOP = HEAD_H + GAP
local SEC_H = H - TOP
local MAX_DUNGEONS = 8
local MAX_QUESTS = 7
local KIND_COLORS = { walk = { 1, 0.82, 0 }, flight = { 0.18, 0.42, 0.88 }, boat = { 0.35, 0.62, 1 },
    zeppelin = { 1, 0.38, 0.32 }, portal = { 0.75, 0.45, 1 }, tram = { 0.65, 0.72, 0.8 }, teleport = { 0.45, 0.85, 1 } }
local STATUS = {
    log = { "DG_Q_LOG", { 0.25, 1, 0.25 } },
    offer = { "DG_Q_OFFER", { 1, 0.82, 0 } },
    lock = { "DG_Q_CHAIN", { 1, 0.5, 0.25 } },
    done = { "DG_Q_DONE", { 0.55, 0.52, 0.47 } },
    closed = { "DG_Q_CLOSED", { 0.55, 0.52, 0.47 } },
}
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"

local win
local dungeons = {}          -- les donjons montrés (colonne 1)
local dSel = 1               -- le donjon choisi dans la liste
local quests = {}            -- les quêtes montrées (colonne 2)
local qSel = 1               -- la quête choisie
local showAll = false        -- LT / RT : à faire, ou toutes
local pinned                 -- le donjon demandé à l'ouverture (la carte d'un donjon), gardé en tête
local dRows, qRows, preRows, chainRows = {}, {}, {}, {}

local function D() return ns.DungeonPlan end
local function Level() return UnitLevel("player") or 1 end

local function LevelColor(lo)
    local level = Level()
    local d = (lo or level) - level
    if d <= -3 then return 0.25, 0.75, 0.25 end
    if d <= 2 then return 1, 1, 0 end
    if d <= 4 then return 1, 0.5, 0.25 end
    return 1, 0.31, 0.31
end

-- Une section : le fond des panneaux, sa barre de titre en or
local function Section(x, w, title)
    local s = CreateFrame("Frame", nil, win)
    s:SetPoint("TOPLEFT", win, "TOPLEFT", x, -TOP)
    s:SetSize(w, SEC_H)
    s.bg = s:CreateTexture(nil, "BACKGROUND")
    s.bg:SetAllPoints()
    UI.Fade(s.bg, "VERTICAL", "panelBottom", 0.97, "panelTop", 0.97)
    UI.Border(s, "panelEdge", 1)
    s.bar = s:CreateTexture(nil, "BORDER")
    s.bar:SetPoint("TOPLEFT", 3, -3)
    s.bar:SetPoint("TOPRIGHT", -3, -3)
    s.bar:SetHeight(30)
    UI.Fade(s.bar, "VERTICAL", "headerBottom", 0.95, "headerTop", 0.95)
    s.title = UI.Text(s, "GameFontNormal", title)
    s.title:SetPoint("TOPLEFT", 15, -11)
    s.side = UI.DimText(s, "")
    s.side:SetPoint("TOPRIGHT", -15, -12)
    s.title:SetPoint("RIGHT", s.side, "LEFT", -8, 0)
    s.title:SetJustifyH("LEFT")
    s.title:SetWordWrap(false)
    return s
end

-- Un onglet de l'en-tête : le choisi en or
local function Tab(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(24)
    b.noGamepad = true
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edge = UI.Border(b, 1, 1, 1, 0.18)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.1)
    b.text = UI.Text(b, "GameFontNormalSmall")
    b.text:SetPoint("LEFT", 2, 0)
    b.text:SetPoint("RIGHT", -2, 0)
    b.text:SetWordWrap(false)
    function b:SetSelected(on)
        self.bg:SetColorTexture(on and 1 or 0, on and 0.82 or 0, 0, on and 0.18 or 0.55)
        self.edge:SetColor(1, on and 0.82 or 1, on and 0 or 1, on and 0.9 or 0.18)
        if on then self.text:SetTextColor(1, 1, 1) else self.text:SetTextColor(1, 0.82, 0) end
    end
    return b
end
OS.MakeTab = Tab

-- Un bouton de liste (un donjon, une quête) : fond, liseré d'or quand choisi
local function ListButton(parent, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(h)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    UI.Fade(b.bg, "VERTICAL", "panelBottom", 1, "panelTop", 1)
    b.edge = UI.Border(b, "panelEdge", 1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    function b:SetSelected(on)
        if on then self.edge:SetColor(1, 0.82, 0, 1) else self.edge:SetColor("panelEdge", 1) end
    end
    return b
end

---------------------------------------------------------------------------
-- Ce qu'il montre
---------------------------------------------------------------------------
-- Les donjons à ta portée : pas les raids, de quelques niveaux sous toi à
-- quelques niveaux au-dessus ; le choisi en tête s'il y en a un
local function Collect()
    wipe(dungeons)
    if not D() then return end
    local level = Level()
    if pinned then dungeons[1] = pinned end
    for _, d in ipairs(D().List()) do
        if d ~= pinned and not d.raid and d.lo and (d.hi or d.lo) >= level - 3 and d.lo <= level + 10 then
            dungeons[#dungeons + 1] = d
            if #dungeons >= MAX_DUNGEONS then break end
        end
    end
end

local function Selected() return dungeons[dSel] end

local function Note(d)
    local level = Level()
    local c = d.counts or {}
    local parts = {}
    local _, zone = D().Away(d)
    if zone then parts[#parts + 1] = zone end
    parts[#parts + 1] = L.DG_N_QUESTS:format((c.log or 0) + (c.offer or 0) + (c.lock or 0))
    if d.lo > level + 3 then
        parts[#parts + 1] = L.DG_LATER
    else
        local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
        local _, _, p = D().Entrance(d)
        if here and p and p.cont ~= here.cont then parts[#parts + 1] = L.DG_FAR end
    end
    return table.concat(parts, " · ")
end

-- Les quêtes du donjon choisi (à faire, ou toutes)
local function CollectQuests(d)
    wipe(quests)
    if not d then return end
    for _, e in ipairs(D().Quests(d).list) do
        local status = e.status
        if status == "lock" then
            local road = D().Road(e.id)
            if road.status == "closed" then status = "closed" end
        end
        if showAll or (status ~= "done" and status ~= "closed") then
            quests[#quests + 1] = { e = e, status = status }
        end
    end
end

local function GiverText(e)
    local DN = ns.Dungeons
    local name = e.giver and ns.Quests.Db.Name(e.giver) or ""
    local zone = DN and DN.GiverZone and DN.GiverZone(e)
    if e.status == "log" then return L.DG_Q_IN_LOG_WHERE end
    return zone and (name .. " · " .. zone) or name
end

---------------------------------------------------------------------------
-- Les colonnes
---------------------------------------------------------------------------
local function FillDungeons(s)
    for _, b in ipairs(dRows) do b:Hide() end
    local level = Level()
    for i, d in ipairs(dungeons) do
        local b = dRows[i]
        if not b then
            b = ListButton(s, 44)
            b:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -(62 + (i - 1) * 48))
            b:SetPoint("RIGHT", s, "RIGHT", -10, 0)
            b.name = UI.Text(b, "GameFontHighlight")
            b.name:SetPoint("TOPLEFT", 10, -7)
            b.lvl = UI.Text(b, "GameFontHighlightSmall")
            b.lvl:SetPoint("TOPRIGHT", -10, -8)
            b.name:SetPoint("RIGHT", b.lvl, "LEFT", -6, 0)
            b.name:SetJustifyH("LEFT")
            b.name:SetWordWrap(false)
            b.note = UI.DimText(b, "")
            b.note:SetPoint("TOPLEFT", 10, -25)
            b.note:SetPoint("RIGHT", b, "RIGHT", -10, 0)
            b.note:SetJustifyH("LEFT")
            b.note:SetWordWrap(false)
            b:SetScript("OnClick", function(self)
                dSel, qSel = self.index, 1
                DS.Refresh()
            end)
            b:SetScript("OnEnter", function(self)
                if F.Current and F.Current() == self and dSel ~= self.index then
                    dSel, qSel = self.index, 1
                    DS.Refresh()
                end
            end)
            dRows[i] = b
        end
        b.index = i
        b.name:SetText(d.name)
        b.lvl:SetText((d.lo or "?") .. "-" .. (d.hi or d.lo or "?"))
        b.lvl:SetTextColor(LevelColor(d.lo))
        b.note:SetText(Note(d))
        b:SetSelected(i == dSel)
        b:Show()
    end
    s.empty:SetShown(#dungeons == 0)
    -- (le donjon choisi : sa zone, ses niveaux, ses quêtes en clair)
    local d = Selected()
    local y = 62 + #dungeons * 48 + 8
    s.well:ClearAllPoints()
    s.well:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
    s.well:SetPoint("RIGHT", s, "RIGHT", -10, 0)
    if d then
        s.well.name:SetText(d.name)
        local secs, zone = D().Away(d)
        s.well.desc:SetText(L.DG_DESC:format(zone or "?", d.lo or 0, d.hi or d.lo or 0,
            ns.RouteHud and secs and ns.RouteHud.Duration(secs) or "?"))
        local c = d.counts or {}
        s.well.count:SetText(L.DG_COUNTS:format((c.log or 0) + (c.offer or 0) + (c.lock or 0), c.log or 0, c.offer or 0, c.lock or 0))
        s.well:SetHeight(12 + 16 + 4 + math.ceil(s.well.desc:GetStringHeight()) + 8 + math.ceil(s.well.count:GetStringHeight()) + 12)
        s.well:Show()
    else
        s.well:Hide()
    end
end

local function FillNeeds(s)
    local d = Selected()
    for _, r in ipairs(preRows) do r:Hide() end
    for _, b in ipairs(qRows) do b:Hide() end
    if not d then
        s.side:SetText("")
        s.preWell:Hide()
        return
    end
    -- (avant d'entrer)
    local list = ns.DungeonGoal and ns.DungeonGoal.Ready(d) or {}
    local todo = 0
    for i, p in ipairs(list) do
        if i > 6 then break end
        if not p.ok then todo = todo + 1 end
        local r = preRows[i]
        if not r then
            r = CreateFrame("Frame", nil, s.preWell)
            r:SetHeight(28)
            r:SetPoint("TOPLEFT", s.preWell, "TOPLEFT", 10, -(4 + (i - 1) * 28))
            r:SetPoint("RIGHT", s.preWell, "RIGHT", -10, 0)
            r.mark = UI.Text(r, "GameFontHighlight")
            r.mark:SetPoint("LEFT", 0, 0)
            r.mark:SetWidth(14)
            r.state = UI.Text(r, "GameFontHighlightSmall")
            r.state:SetPoint("RIGHT", 0, 0)
            r.text = UI.Text(r, "GameFontHighlightSmall")
            r.text:SetPoint("LEFT", 22, 0)
            r.text:SetPoint("RIGHT", r.state, "LEFT", -8, 0)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            preRows[i] = r
        end
        local cr, cg, cb = 1, 0.82, 0
        if p.ok then cr, cg, cb = 0.25, 1, 0.25 elseif i == 1 then cr, cg, cb = 1, 0.5, 0.25 end
        r.mark:SetText(p.ok and CHECK or (i == 1 and "!" or "·"))
        r.mark:SetTextColor(cr, cg, cb)
        r.text:SetText(p.text)
        r.state:SetText(p.state or "")
        r.state:SetTextColor(cr, cg, cb)
        r:Show()
    end
    s.side:SetText(L.DG_TODO:format(todo))
    local n = math.min(6, #list)
    s.preWell:SetHeight(8 + n * 28)
    s.preWell:Show()
    -- (toutes les quêtes du donjon)
    local y = 70 + 8 + n * 28 + 14
    s.qLabel:ClearAllPoints()
    s.qLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -y)
    s.qFilter:ClearAllPoints()
    s.qFilter:SetPoint("TOPRIGHT", s, "TOPRIGHT", -14, -y)
    s.qFilter:SetText(showAll and L.DG_FILTER_ALL or L.DG_FILTER_TODO)
    y = y + 18
    for i, q in ipairs(quests) do
        if i > MAX_QUESTS then break end
        local b = qRows[i]
        if not b then
            b = ListButton(s, 46)
            b.lvl = UI.Text(b, "GameFontHighlightSmall")
            b.lvl:SetPoint("LEFT", 10, 0)
            b.lvl:SetWidth(32)
            b.lvl:SetJustifyH("LEFT")
            b.tag = UI.Tag(b, "")
            b.tag:SetPoint("RIGHT", -10, 0)
            b.title = UI.Text(b, "GameFontHighlight")
            b.title:SetPoint("TOPLEFT", 46, -8)
            b.title:SetPoint("RIGHT", b.tag, "LEFT", -8, 0)
            b.title:SetJustifyH("LEFT")
            b.title:SetWordWrap(false)
            b.giver = UI.DimText(b, "")
            b.giver:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3)
            b.giver:SetPoint("RIGHT", b.tag, "LEFT", -8, 0)
            b.giver:SetJustifyH("LEFT")
            b.giver:SetWordWrap(false)
            b:SetScript("OnClick", function(self)
                qSel = self.index
                DS.Refresh()
            end)
            b:SetScript("OnEnter", function(self)
                if F.Current and F.Current() == self and qSel ~= self.index then
                    qSel = self.index
                    DS.Refresh()
                end
            end)
            qRows[i] = b
        end
        b.index = i
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
        b:SetPoint("RIGHT", s, "RIGHT", -10, 0)
        local e = q.e
        b.lvl:SetText("[" .. (e.level or "?") .. "]")
        b.lvl:SetTextColor(LevelColor(e.level))
        b.title:SetText(e.name)
        b.giver:SetText(GiverText(e))
        local st = STATUS[q.status] or STATUS.offer
        b.tag:SetText(L[st[1]])
        b.tag.text:SetTextColor(st[2][1], st[2][2], st[2][3])
        b:SetSelected(i == qSel)
        b:Show()
        y = y + 49
    end
    s.qEmpty:ClearAllPoints()
    s.qEmpty:SetPoint("TOPLEFT", s, "TOPLEFT", 16, -y)
    s.qEmpty:SetShown(#quests == 0)
end

local function SelectedQuest() return quests[qSel] end

local function TargetPoint(q, d)
    local DN = ns.Dungeons
    if q and q.status ~= "log" and q.status ~= "done" then
        local p = DN and DN.GiverPoint and DN.GiverPoint(q.e)
        if p then return p end
    end
    local _, _, p = d and D().Entrance(d)
    return p
end

local function FillWhere(s)
    local d = Selected()
    local q = SelectedQuest()
    for _, r in ipairs(chainRows) do r:Hide() end
    for _, g in ipairs(s.legs) do g:Hide() end
    s.chainLabel:Hide()
    s.legsLabel:Hide()
    if not (d and q) then
        s.qTitle:SetText(d and d.name or "")
        s.qGiver:SetText("")
        s.qWhy:SetText(d and L.DG_NO_QUEST or "")
    else
        local e = q.e
        s.qTitle:SetText(e.name)
        s.qGiver:SetText(GiverText(e))
        local road
        if q.status == "lock" or q.status == "closed" then road = D().Road(e.id) end
        local why
        if q.status == "log" then why = L.DG_WHY_LOG
        elseif q.status == "offer" then why = L.DG_WHY_OFFER
        elseif q.status == "done" then why = L.DG_WHY_DONE
        elseif road and road.status == "closed" then why = road.why or L.DG_WHY_CLOSED
        else why = road and road.level and L.DG_WHY_LEVEL:format(road.level) or L.DG_WHY_CHAIN end
        s.qWhy:SetText(why)
    end
    local y = 44 + 22 + 16 + math.ceil(s.qWhy:GetStringHeight()) + 10
    -- (la chaîne avant)
    local road = q and q.status == "lock" and D().Road(q.e.id) or nil
    if road and road.status == "lock" and #road.quests > 0 then
        s.chainLabel:ClearAllPoints()
        s.chainLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -y)
        s.chainLabel:SetText(UI.Upper(L.DG_CHAIN:format(#road.quests)))
        s.chainLabel:Show()
        y = y + 18
        for i, x in ipairs(road.quests) do
            if i > 5 then break end
            local r = chainRows[i]
            if not r then
                r = CreateFrame("Frame", nil, s)
                r:SetHeight(28)
                r.ring = UI.Disc(r, 20, "ARTWORK", 0)
                r.ring:ClearAllPoints()
                r.ring:SetPoint("LEFT", 0, 0)
                r.ring:SetColorTexture(1, 1, 1, 1)
                r.hole = UI.Disc(r, 18, "ARTWORK", 1)
                r.hole:ClearAllPoints()
                r.hole:SetPoint("CENTER", r.ring, "CENTER")
                r.hole:SetColorTexture(0.06, 0.05, 0.04, 1)
                r.n = UI.Text(r, "GameFontNormalSmall")
                r.n:SetPoint("CENTER", r.ring, "CENTER")
                r.text = UI.Text(r, "GameFontHighlightSmall")
                r.text:SetPoint("LEFT", r.ring, "RIGHT", 8, 0)
                r.text:SetPoint("RIGHT", r, "RIGHT", 0, 0)
                r.text:SetJustifyH("LEFT")
                r.text:SetWordWrap(false)
                chainRows[i] = r
            end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", s, "TOPLEFT", 12, -y)
            r:SetPoint("RIGHT", s, "RIGHT", -12, 0)
            r.ring:SetVertexColor(x.inLog and 0.25 or 1, x.inLog and 1 or 0.82, x.inLog and 0.25 or 0, 1)
            r.n:SetText(x.inLog and "" or tostring(i))
            r.n:SetTextColor(1, 0.82, 0)
            r.text:SetText((x.inLog and (CHECK .. " ") or "") .. ns.Quests.Db.Title(x.id))
            r:Show()
            y = y + 30
        end
    end
    -- (comment y aller : le trajet jusqu'au donneur, ou jusqu'à l'entrée)
    local point = d and TargetPoint(q, d)
    local p = point and ns.Travel and ns.Travel.Preview and ns.Travel.Preview(point)
    if p and p.legs and #p.legs > 0 then
        s.legsLabel:ClearAllPoints()
        s.legsLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -(y + 8))
        s.legsLabel:SetText(UI.Upper(L.LEVEL_HOW_TO_GO:format(ns.RouteHud and ns.RouteHud.Duration(p.secs) or "")))
        s.legsLabel:Show()
        y = y + 8 + 18
        local total = 0
        for _, leg in ipairs(p.legs) do total = total + math.max(1, leg.secs or 1) end
        local width = COL3 - 28 - (#p.legs - 1) * 3
        local x = 14
        for k, leg in ipairs(p.legs) do
            if k > #s.legs then break end
            local g = s.legs[k]
            local w = math.max(30, math.floor(width * math.max(1, leg.secs or 1) / total))
            g:ClearAllPoints()
            g:SetPoint("TOPLEFT", s, "TOPLEFT", x, -y)
            g:SetWidth(w)
            local c = KIND_COLORS[leg.kind] or KIND_COLORS.walk
            g.bar:SetColorTexture(c[1], c[2], c[3], 1)
            g.how:SetText(ns.Travel.LegText(leg))
            g.time:SetText(ns.RouteHud and ns.RouteHud.Duration(leg.secs or 0) or "")
            g:Show()
            x = x + w + 3
        end
        y = y + 44
    end
    s.queue:ClearAllPoints()
    s.queue:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -(y + 10))
    s.queue:SetEnabled(point ~= nil)
    s.map:ClearAllPoints()
    s.map:SetPoint("LEFT", s.queue, "RIGHT", 6, 0)
    s.map:SetEnabled(d ~= nil)
    -- (préparer ce donjon)
    local chosen = ns.DungeonGoal and ns.DungeonGoal.Chosen()
    local isGoal = d and chosen and chosen.mapID == d.mapID and ns.Goals and ns.Goals.Active() == "dungeon"
    s.prepTitle:SetText(L.DG_PREPARE)
    s.prepSide:SetText(isGoal and L.DG_IS_GOAL or "")
    s.all:SetText(isGoal and L.DG_ALL_DONE or L.DG_ALL)
    s.all:SetEnabled(d ~= nil and not isGoal)
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
-- View : la quête choisie au chemin (son donneur, ou l'entrée)
function DS.QueueQuest()
    local d = Selected()
    local q = SelectedQuest()
    local point = d and TargetPoint(q, d)
    if not (point and ns.Travel) then return end
    local g = ns.Travel.Copy(point)
    g.name = g.name or (q and q.e.name) or d.name
    ns.Travel.Enqueue(g)
    ns.Print(L.LEVEL_ADDED:format(g.name))
end

-- A : la carte du donjon (Layers/DungeonView.lua)
function DS.OpenMap()
    local d = Selected()
    if not (d and ns.DungeonView) then return end
    DS.Close()
    ns.DungeonView.Open(d.inst)
end

-- Menu : tout ajouter au chemin = ce donjon devient ton objectif ; le chemin
-- suit ses étapes (la chaîne, les quêtes à prendre, l'entrée)
function DS.AddAll()
    local d = Selected()
    if not (d and ns.DungeonGoal) then return end
    ns.DungeonGoal.Choose(d.mapID, true)
    ns.Print(L.DG_GOAL_SET:format(d.name))
    DS.Refresh()
end

-- Y : l'entrée du donjon sur la carte
function DS.Show()
    local d = Selected()
    if not d then return end
    local u, v = D().Entrance(d)
    local view = ns.Map and ns.Map.View
    if not (u and view and ns.MapShown() and view.Glide) then return end
    -- (la carte ouverte glisse jusqu'à l'entrée ; l'écran se ferme pour la laisser voir)
    DS.Close()
    if ns.MapNav and ns.MapNav.SetFollow then ns.MapNav.SetFollow(false) end
    local _, _, zoom = view.Now()
    view.Glide(u, v, math.max(14, zoom or 1))
end

function DS.Filter()
    showAll = not showAll
    qSel = 1
    DS.Refresh()
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Build()
    if win then return end
    win = CreateFrame("Frame", "MyMapIsRichDungeon", UIParent)
    -- (2.3.6 : la fenêtre grossit d'un bloc avec la taille du texte)
    UI.Zoom(win)
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetFrameLevel(8700)
    win:SetToplevel(true)
    win:EnableMouse(true)
    win:Hide()
    -- (l'en-tête)
    local head = CreateFrame("Frame", nil, win)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(HEAD_H)
    OS.Frame(win, head)
    head.bg = head:CreateTexture(nil, "BACKGROUND")
    head.bg:SetAllPoints()
    UI.Fade(head.bg, "VERTICAL", "headerBottom", 0.97, "headerTop", 0.97)
    UI.Border(head, "panelEdge", 1)
    head.name = UI.Text(head, "GameFontNormalLarge")
    head.name:SetPoint("LEFT", 16, 0)
    head.who = UI.DimText(head, "")
    head.who:SetPoint("LEFT", head.name, "RIGHT", 6, -1)
    head.close = UI.CloseButton(head, 26, function() DS.Close() end)
    head.close:SetPoint("RIGHT", -10, 0)
    head.close.noGamepad = true
    head.where = UI.DimText(head, "")
    head.where:SetPoint("RIGHT", head.close, "LEFT", -12, 0)
    win.head = head
    -- 1
    local c1 = Section(0, COL1, L.LEVEL_COL1)
    c1.label = UI.Label(c1, L.DG_IN_REACH)
    c1.label:SetPoint("TOPLEFT", 12, -44)
    c1.empty = UI.DimText(c1, L.DG_NONE_IN_REACH)
    c1.empty:SetPoint("TOPLEFT", 14, -64)
    c1.empty:SetPoint("RIGHT", c1, "RIGHT", -14, 0)
    c1.empty:SetJustifyH("LEFT")
    c1.well = UI.Well(c1)
    c1.well.name = UI.Text(c1.well, "GameFontNormal")
    c1.well.name:SetPoint("TOPLEFT", 12, -12)
    c1.well.desc = UI.DimText(c1.well, "")
    c1.well.desc:SetPoint("TOPLEFT", 12, -32)
    c1.well.desc:SetPoint("RIGHT", c1.well, "RIGHT", -12, 0)
    c1.well.desc:SetJustifyH("LEFT")
    c1.well.count = UI.Text(c1.well, "GameFontHighlightSmall")
    c1.well.count:SetPoint("TOPLEFT", c1.well.desc, "BOTTOMLEFT", 0, -8)
    c1.well.count:SetPoint("RIGHT", c1.well, "RIGHT", -12, 0)
    c1.well.count:SetJustifyH("LEFT")
    c1.foot = UI.Text(c1, "GameFontDisableSmall", L.DG_FOOT1)
    c1.foot:SetPoint("BOTTOMLEFT", 12, 12)
    c1.foot:SetPoint("RIGHT", c1, "RIGHT", -12, 0)
    c1.foot:SetJustifyH("LEFT")
    win.c1 = c1
    -- 2
    local c2 = Section(COL1 + GAP, COL2, L.DG_COL2)
    c2.preLabel = UI.Label(c2, L.DG_BEFORE)
    c2.preLabel:SetPoint("TOPLEFT", 14, -46)
    c2.preWell = UI.Well(c2)
    c2.preWell:SetPoint("TOPLEFT", 10, -64)
    c2.preWell:SetPoint("RIGHT", c2, "RIGHT", -10, 0)
    c2.qLabel = UI.Label(c2, L.DG_ALL_QUESTS)
    c2.qFilter = UI.Text(c2, "GameFontDisableSmall")
    c2.qEmpty = UI.DimText(c2, L.DG_NO_QUESTS)
    c2.foot = UI.Text(c2, "GameFontDisableSmall", L.DG_FOOT2)
    c2.foot:SetPoint("BOTTOMLEFT", 14, 12)
    c2.foot:SetPoint("RIGHT", c2, "RIGHT", -14, 0)
    c2.foot:SetJustifyH("LEFT")
    win.c2 = c2
    -- 3
    local c3 = Section(COL1 + GAP + COL2 + GAP, COL3, L.DG_COL3)
    c3.qTitle = UI.Text(c3, "GameFontNormalLarge")
    c3.qTitle:SetPoint("TOPLEFT", 14, -44)
    c3.qTitle:SetPoint("RIGHT", c3, "RIGHT", -14, 0)
    c3.qTitle:SetJustifyH("LEFT")
    c3.qTitle:SetWordWrap(false)
    c3.qGiver = UI.DimText(c3, "")
    c3.qGiver:SetPoint("TOPLEFT", c3.qTitle, "BOTTOMLEFT", 0, -4)
    c3.qWhy = UI.DimText(c3, "", "GameFontHighlightSmall")
    c3.qWhy:SetPoint("TOPLEFT", c3.qGiver, "BOTTOMLEFT", 0, -6)
    c3.qWhy:SetPoint("RIGHT", c3, "RIGHT", -14, 0)
    c3.qWhy:SetJustifyH("LEFT")
    c3.chainLabel = UI.Text(c3, "GameFontDisableSmall")
    c3.legsLabel = UI.Text(c3, "GameFontDisableSmall")
    c3.legs = {}
    for k = 1, 4 do
        local g = CreateFrame("Frame", nil, c3)
        g:SetHeight(40)
        g.bar = g:CreateTexture(nil, "ARTWORK")
        g.bar:SetPoint("TOPLEFT")
        g.bar:SetPoint("TOPRIGHT")
        g.bar:SetHeight(6)
        g.how = UI.Text(g, "GameFontHighlightSmall")
        g.how:SetPoint("TOPLEFT", 0, -10)
        g.how:SetPoint("RIGHT", g, "RIGHT", 0, 0)
        g.how:SetJustifyH("LEFT")
        g.how:SetWordWrap(false)
        g.time = UI.DimText(g, "")
        g.time:SetPoint("TOPLEFT", g.how, "BOTTOMLEFT", 0, -2)
        g:Hide()
        c3.legs[k] = g
    end
    local half = math.floor((COL3 - 20 - 6) / 2)
    local function Btn(text, style, key, w, h)
        local b = UI.Button(c3, text, w, h, style)
        b.glyph = UI.CreateGlyph(b, 18)
        b.glyph:SetPoint("LEFT", 8, 0)
        b.glyph:SetKey(key)
        b.noGamepad = true
        return b
    end
    c3.queue = Btn(L.DG_QUEUE_QUEST, "grey", "PADBACK", half, 30)
    c3.queue:SetScript("OnClick", function() DS.QueueQuest() end)
    c3.map = Btn(L.DG_OPEN_MAP, "grey", "PAD1", half, 30)
    c3.map:SetScript("OnClick", function() DS.OpenMap() end)
    -- (en bas : préparer ce donjon)
    local prep = UI.Well(c3)
    prep:SetPoint("BOTTOMLEFT", 10, 10)
    prep:SetPoint("BOTTOMRIGHT", -10, 10)
    prep:SetHeight(110)
    c3.prepTitle = UI.Text(prep, "GameFontNormal")
    c3.prepTitle:SetPoint("TOPLEFT", 12, -10)
    c3.prepSide = UI.DimText(prep, "")
    c3.prepSide:SetPoint("TOPRIGHT", -12, -11)
    c3.prepText = UI.DimText(prep, L.DG_PREPARE_TEXT)
    c3.prepText:SetPoint("TOPLEFT", 12, -30)
    c3.prepText:SetPoint("RIGHT", prep, "RIGHT", -12, 0)
    c3.prepText:SetJustifyH("LEFT")
    c3.all = UI.Button(prep, L.DG_ALL, COL3 - 44, 34, "red")
    c3.all:SetPoint("BOTTOMLEFT", 12, 10)
    c3.all.glyph = UI.CreateGlyph(c3.all, 18)
    c3.all.glyph:SetPoint("LEFT", 8, 0)
    c3.all.glyph:SetKey("PADFORWARD")
    c3.all.noGamepad = true
    c3.all:SetScript("OnClick", function() DS.AddAll() end)
    win.c3 = c3
    F.RegisterWindow(win, {
        onBack = function() DS.Close() end,
        onY = function() DS.Show() end,
        yHint = "LEVEL_SHOW",
        first = function() return qRows[qSel] or dRows[dSel] end,
    })
    if ns.Map then ns.Map.Cursor.AddRoot(win) end
end

function DS.Refresh()
    if not (win and win:IsShown()) then return end
    local head = win.head
    head.name:SetText(UnitName("player") or "")
    head.who:SetText(L.LEVEL_WHO:format(UnitRace and UnitRace("player") or "", UnitClass and UnitClass("player") or "", Level()))
    local zone, sub = GetRealZoneText and GetRealZoneText() or "", GetSubZoneText and GetSubZoneText() or ""
    head.where:SetText(sub ~= "" and sub ~= zone and (zone .. " · " .. sub) or zone)
    OS.Tabs(head, "dungeon", Tab)
    Collect()
    if dSel > #dungeons then dSel = 1 end
    CollectQuests(Selected())
    if qSel > #quests then qSel = 1 end
    FillDungeons(win.c1)
    FillNeeds(win.c2)
    FillWhere(win.c3)
    local pad = ns.PadUI()
    for _, b in ipairs({ win.c3.queue, win.c3.map, win.c3.all }) do
        b.glyph:SetShown(pad)
        b:GetFontString():ClearAllPoints()
        if pad then b:GetFontString():SetPoint("LEFT", 32, 0) else b:GetFontString():SetPoint("CENTER") end
    end
end

-- mapID : ce donjon choisi d'office (« Préparer ce donjon » de la carte d'un
-- donjon, 1.15.2), en tête s'il n'est pas à ta portée
function DS.Open(mapID)
    if not (ns.db and D()) then return end
    Build()
    OS.Place(win)
    -- (ce donjon-là, sinon celui de ton objectif, sinon le plus proche de ton niveau)
    pinned = type(mapID) == "number" and D().Find(mapID) or nil
    Collect()
    dSel, qSel = 1, 1
    local chosen = pinned or (ns.DungeonGoal and ns.DungeonGoal.Chosen())
    local level, best = Level(), nil
    for i, d in ipairs(dungeons) do
        if chosen and d.mapID == chosen.mapID then dSel = i break end
        local gap = math.abs((d.lo or level) - level)
        if not best or gap < best then best, dSel = gap, i end
    end
    win:Show()
    win:Raise()
    DS.Refresh()
end

function DS.Close() if win then win:Hide() end end
function DS.Shown() return win ~= nil and win:IsShown() end
function DS.Toggle() if DS.Shown() then DS.Close() else DS.Open() end end

OS.Register({ key = "dungeon", label = "GOAL_DUNGEON", order = 2, Open = DS.Open, Close = DS.Close, Shown = DS.Shown })

-- À la manette (carte ouverte) : la croix d'un élément à l'autre, A les presse ;
-- View la quête au chemin, Menu tout ajouter, LT / RT le filtre, LB / RB
-- l'objectif d'à côté, Y l'entrée sur la carte, B ferme
-- (A : sur un donjon ou une quête, la ligne suit déjà la croix (OnEnter) ; A
-- y ouvre la carte du donjon, le bouton marqué A ; ailleurs, A presse
-- l'élément choisi)
local function OnRow()
    local cur = F.Current and F.Current()
    if not cur then return false end
    for _, b in ipairs(dRows) do if b == cur then return true end end
    for _, b in ipairs(qRows) do if b == cur then return true end end
    return false
end

P.DefineContext("dungeonscreen", 58, function() return DS.Shown() and F.Top() == win end, "window")
P.SetAction("dungeonscreen", "PAD1", function()
    if OnRow() and Selected() then DS.OpenMap() else F.Activate("LeftButton") end
end, function()
    return (OnRow() and Selected()) and "DG_OPEN_MAP" or "HINT_SELECT"
end)
P.SetAction("dungeonscreen", "PADBACK", function() DS.QueueQuest() end, "LEVEL_HINT_ADD")
P.SetAction("dungeonscreen", "PADFORWARD", function() DS.AddAll() end, "DG_HINT_ALL")
P.SetAction("dungeonscreen", "PADLTRIGGER", function() DS.Filter() end)
P.SetAction("dungeonscreen", "PADRTRIGGER", function() DS.Filter() end, "DG_HINT_FILTER")
P.SetAction("dungeonscreen", "PADLSHOULDER", function() OS.Cycle("dungeon", -1) end)
P.SetAction("dungeonscreen", "PADRSHOULDER", function() OS.Cycle("dungeon", 1) end, function()
    return #OS.list > 1 and "DG_HINT_GOAL" or nil
end)
P.SetAction("dungeonscreen", "PAD2", function() DS.Close() end, "HINT_CLOSE")
F.WINDOW_CONTEXTS.dungeonscreen = true

for _, e in ipairs({ "QUESTS_CHANGED", "GOAL", "GOAL_STEPS", "DUNGEON_GOAL", "OPTIONS" }) do
    ns.On(e, function() if DS.Shown() then DS.Refresh() end end)
end
