-- « Ta route » (1.13.1, maquette « Main ») : dans le panneau de droite de la
-- carte (UI/QuestPanel.lua, qui le loge sous son en-tête comme le Guide), en
-- montée guidée avec un circuit, ton chemin (Path/Path.lua) :
--   le résumé   « Marche de l'Ouest · niveau 15 · 62 % » et « Régler › » ; la
--               barre d'XP (6 px, un dégradé d'or) ; à droite, en gris, « ≈ 38 min
--               en tout · niveau 16 à l'étape 5 »
--   les étapes  des lignes de 30 px : un rond de 20 px (fait : la coche verte ;
--               en cours : plein d'or, son numéro sombre ; à venir : son numéro
--               en or, cerclé), la nature sur 62 px (« Tuer »), la chose
--               (« Voleurs défias »), le compte à droite (« 4 / 15 »). Les deux
--               dernières faites (barrées, pâles), celle en cours (liseré d'or),
--               puis les suivantes ; tes propres étapes (View, Ctrl+clic) en tête
--   la case     l'étape choisie : sa nature et la chose en or, son temps à
--               droite ; où (la zone, la distance, la direction) ; « Pourquoi »
--               en vert et sa raison ; Itinéraire (Y), Passer l'étape ou Retirer
--               (View), Fiche (A)
--   le pied     « Se refait tout seul quand ton journal change. Menu : ranger,
--               vider. » : le bouton Menu (ou un clic droit) range ou vide tes
--               étapes, ou arrête le circuit
-- À la manette (RT y entre, comme dans la liste) : la croix choisit une étape,
-- A sa fiche, Y l'itinéraire, View passer ou retirer, Menu le menu, LT ⇄
-- Objectif, B ou RT revient à la carte, X la taille de la carte.
-- Écarts : « Reprendre le chemin » (maquette « Carte-Objectifs ») n'y est pas,
-- Itinéraire sur l'étape en cours le fait ; une raison n'est dite que si on la
-- connaît (plusieurs quêtes au même endroit, le niveau d'après).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus
local P = ns.Pad

local PV = {}
ns.PathView = PV

local ROW_H = 30
local ROW_GAP = 1
local KIND_W = 62
local HISTORY = 2            -- les dernières étapes faites, montrées barrées
local GOLD = { 1, 0.82, 0 }
local GOOD = { 0.25, 1, 0.25 }

local root_, host
local rows = {}
local list = {}              -- les étapes montrées : { step, done, current, hand, index }
local sel = 1                -- la ligne choisie

local function T() return ns.Travel end
local function G() return ns.Goals end

-- (la nature et la chose d'une étape : son nom « Tuer · Voleurs défias » coupé en deux)
local function Split(step)
    local label = step.label or ""
    local kind, what = label:match("^(.-) · (.+)$")
    if not kind then
        if step.source == "hand" or step.source == "travel" then return L.GUIDE_STEP_GO, label end
        return "", label
    end
    return kind, what
end

local function Dist(a, b)
    if not (a and b and a.cont == b.cont and a.x and b.x) then return end
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

local DIRS = { "DIR_N", "DIR_NW", "DIR_W", "DIR_SW", "DIR_S", "DIR_SE", "DIR_E", "DIR_NE" }
local function Direction(here, p)
    if not (here and p and here.cont == p.cont) then return end
    local a = math.atan2(p.y - here.y, p.x - here.x)
    return L[DIRS[math.floor((a / (2 * math.pi)) * 8 + 0.5) % 8 + 1]]
end

-- « Mine de Jango, 190 m au nord-ouest »
local function Where(p)
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local zone = ns.TravelPlanner and ns.TravelPlanner.ZoneName(p) or ""
    local d = Dist(here, p)
    if d and ns.RouteHud then
        return L.PATH_WHERE:format(zone, ns.RouteHud.Yards(d), Direction(here, p) or "")
    end
    return zone
end

-- La quête d'une étape, si elle est dans le journal (sa fiche)
local function QuestOf(item)
    local Log = ns.Quests and ns.Quests.Log
    if not Log then return nil end
    local log = Log.Quests()
    local s = item.step
    local id = s.point and s.point.questID
    if id and log[id] then return id end
    local info = item.info
    for _, qid in ipairs(info and info.quests or s.quests or {}) do
        if log[qid] then return qid end
    end
end

---------------------------------------------------------------------------
-- Ce qu'il montre
---------------------------------------------------------------------------
local function Collect()
    wipe(list)
    local Gl = G()
    for _, s in ipairs(Gl and Gl.Call("History", HISTORY) or {}) do
        list[#list + 1] = { step = s, done = true }
    end
    local first = true
    for i, s in ipairs(ns.Path and ns.Path.Steps() or {}) do
        local hand = s.source == "hand" or s.source == "travel"
        -- (current : la première du chemin, ce que tu fais maintenant ; goalCurrent :
        -- l'étape en cours de l'objectif, qui se passe)
        -- (handIndex : la place dans la file ; 0 : le trajet en cours, lancé à la main)
        local item = { step = s, current = first, hand = hand, handIndex = hand and (s.index or 0) or nil,
            goalCurrent = (not hand) and s.current and true or false }
        first = false
        if not hand and s.index and Gl then item.info = Gl.Call("StepInfo", s.index) end
        list[#list + 1] = item
        if i >= 40 then break end
    end
    -- (au départ, la ligne choisie est celle en cours)
    if sel < 1 or sel > #list then sel = 1 end
end

local function CurrentIndex()
    for i, it in ipairs(list) do if it.current then return i end end
    return 1
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
local function Selected() return list[sel] end

-- Y : l'itinéraire jusqu'à l'étape (celle en cours de l'objectif : le chemin
-- reprend, Path.Drive)
function PV.Route()
    local it = Selected()
    if not (it and it.step.point and T()) then return end
    if it.current and not it.hand and ns.Path then
        if ns.Path.SetPaused then ns.Path.SetPaused(false) end
        ns.Path.Drive(true)
        return
    end
    local dest = T().Copy(it.step.point)
    dest.name = dest.name or select(2, Split(it.step))
    T().Go(dest, true)
end

-- View : retirer une de tes étapes, ou passer l'étape en cours de l'objectif
local function SkipLabel(it)
    if not it or it.done then return nil end
    if it.handIndex then return L.PATH_REMOVE end
    if it.goalCurrent then return L.PATH_SKIP end
end

function PV.Skip()
    local it = Selected()
    if not it or it.done then return end
    if it.handIndex then
        if it.handIndex == 0 then T().Cancel(true) else T().Unqueue(it.handIndex) end
    elseif it.goalCurrent and G() then
        G().Call("Skip")
    end
end

-- LT / RT sur une de tes étapes (2.3.5, décision du 5 décembre) : la monter
-- ou la descendre dans ta file ; la ligne choisie la suit
local function Mine(it) return it ~= nil and not it.done and (it.handIndex or 0) >= 1 end
function PV.Move(dir)
    local it = Selected()
    if not (Mine(it) and T()) then return end
    local from = it.handIndex
    local to = T().MoveQueued(from, dir)
    if to == from then return end
    sel = sel + (to - from)
    -- (PV.Refresh : Fill est déclarée plus bas, nil ici)
    if PV.Shown() then
        PV.Refresh()
        if F.SetCurrent and rows[sel] then F.SetCurrent(rows[sel]) end
    end
end

-- A : la fiche de la quête de l'étape (la liste des quêtes)
function PV.Sheet()
    local it = Selected()
    local id = it and QuestOf(it)
    if id and ns.QuestPanel then ns.QuestPanel.OpenID(id) end
end

-- Menu : ranger ou vider tes étapes, arrêter le circuit
function PV.Menu(anchor)
    local hand = #(T() and T().Queue() or {}) > 0
    -- (2.6.0 : Vider prend aussi le trajet que tu as lancé, et s'annule 10 s : Path.Clear)
    local mine = ns.Path and ns.Path.Mine and ns.Path.Mine() or 0
    -- (2.3.5 : « Tout mon journal au chemin », chaque quête du journal)
    local items = { { L.PATH_MENU_ALL_LOG, function() if ns.Path and ns.Path.QueueLog then ns.Path.QueueLog() end end } }
    if hand then items[#items + 1] = { L.PATH_MENU_SORT, function() T().Optimize() end } end
    if mine > 0 then items[#items + 1] = { L.PATH_MENU_CLEAR, function() ns.Path.Clear() end } end
    hand = hand or mine > 0
    local QP = ns.QuestPanel
    if QP and QP.PathOpen and QP.PathOpen() then
        -- (ton chemin ouvert à la main : retour à tes quêtes)
        items[#items + 1] = { L.PATH_HINT_BACK, function() QP.ClosePath(false) end, sep = hand }
    else
        items[#items + 1] = { L.PATH_MENU_STOP, function() if G() then G().Call("Stop") end end, sep = hand }
    end
    local x, y = GetCursorPosition()
    local m = UI.ShowMenu(items, x, y, L.PANEL_TITLE_ROUTE)
    if m and anchor then
        m:ClearAllPoints()
        m:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -6, 0)
    end
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
local Fill                   -- (plus bas)

local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, root_.steps)
    r:SetHeight(ROW_H)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.edge = UI.Border(r, 1, 0.82, 0, 1)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.06)
    -- (le rond : un disque cerclé, ou plein d'or pour l'étape en cours)
    r.ring = UI.Disc(r, 20, "ARTWORK", 0)
    r.ring:ClearAllPoints()
    r.ring:SetPoint("LEFT", 8, 0)
    r.ring:SetColorTexture(1, 1, 1, 1)
    r.hole = UI.Disc(r, 18, "ARTWORK", 1)
    r.hole:ClearAllPoints()
    r.hole:SetPoint("CENTER", r.ring, "CENTER")
    r.hole:SetColorTexture(1, 1, 1, 1)
    r.num = UI.Text(r, "GameFontNormalSmall")
    r.num:SetPoint("CENTER", r.ring, "CENTER", 0, 0)
    r.check = r:CreateTexture(nil, "OVERLAY")
    r.check:SetSize(14, 14)
    r.check:SetPoint("CENTER", r.ring, "CENTER")
    r.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    r.kind = UI.Text(r, "GameFontHighlightSmall")
    r.kind:SetPoint("LEFT", r.ring, "RIGHT", 8, 0)
    r.kind:SetWidth(KIND_W)
    r.kind:SetJustifyH("LEFT")
    r.kind:SetWordWrap(false)
    r.count = UI.Text(r, "GameFontHighlightSmall")
    r.count:SetPoint("RIGHT", -8, 0)
    r.what = UI.Text(r, "GameFontHighlightSmall")
    r.what:SetPoint("LEFT", r.kind, "RIGHT", 8, 0)
    r.what:SetPoint("RIGHT", r.count, "LEFT", -6, 0)
    r.what:SetJustifyH("LEFT")
    r.what:SetWordWrap(false)
    r.strike = r:CreateTexture(nil, "OVERLAY")
    r.strike:SetHeight(1)
    r.strike:SetPoint("LEFT", r.what, "LEFT", 0, 0)
    r.strike:SetColorTexture(0.6, 0.6, 0.6, 0.8)
    r:SetScript("OnClick", function(self, button)
        sel = self.index
        if button == "RightButton" then
            PV.Menu(self)
        end
        Fill()
    end)
    -- (la croix ou la souris dessus : elle devient l'étape choisie)
    r:SetScript("OnEnter", function(self)
        if sel ~= self.index then
            sel = self.index
            Fill()
        end
    end)
    rows[i] = r
    return r
end

local function Button(parent, text, w, style, key)
    local b = UI.Button(parent, text, w, 28, style)
    b.glyph = UI.CreateGlyph(b, 18)
    b.glyph:SetPoint("LEFT", 6, 0)
    b.glyph:SetKey(key)
    b.noGamepad = true
    return b
end

local function Build()
    if root_ then return end
    local f = CreateFrame("Frame", nil, UIParent)
    root_ = f
    f:Hide()
    -- (le résumé)
    f.sum = UI.Text(f, "GameFontHighlightSmall")
    f.sum:SetPoint("TOPLEFT", 4, -2)
    f.sum:SetJustifyH("LEFT")
    f.sum:SetWordWrap(false)
    f.set = CreateFrame("Button", nil, f)
    f.set:SetHeight(16)
    f.set:SetPoint("TOPRIGHT", -4, 0)
    f.set.text = UI.Text(f.set, "GameFontNormalSmall", L.GOAL_SETTINGS)
    f.set.text:SetPoint("RIGHT")
    f.set:SetWidth(math.ceil(f.set.text:GetStringWidth()) + 4)
    f.set:SetScript("OnClick", function() if G() then G().OpenSettings() end end)
    f.set.noGamepad = true
    f.sum:SetPoint("RIGHT", f.set, "LEFT", -6, 0)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetHeight(6)
    bar:SetPoint("TOPLEFT", 4, -20)
    bar:SetPoint("TOPRIGHT", -4, -20)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    UI.Fill(bar.bg, "well", 1)
    UI.Border(bar, "edgeDim", 1)
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT", 1, -1)
    bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    UI.Gradient(bar.fill, "VERTICAL", 0.54, 0.43, 0.16, 1, 1, 0.82, 0, 1)
    f.bar = bar
    f.total = UI.DimText(f, "")
    f.total:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -4)
    f.total:SetJustifyH("RIGHT")
    -- (les étapes)
    f.steps = CreateFrame("Frame", nil, f)
    f.steps:SetPoint("TOPLEFT", 0, -50)
    f.steps:SetPoint("RIGHT", 0, 0)
    -- (la case de l'étape choisie)
    local well = UI.Well(f)
    well:SetPoint("LEFT", 0, 0)
    well:SetPoint("RIGHT", 0, 0)
    f.well = well
    well.title = UI.Text(well, "GameFontNormal")
    well.title:SetPoint("TOPLEFT", 10, -8)
    well.title:SetJustifyH("LEFT")
    well.title:SetWordWrap(false)
    well.time = UI.DimText(well, "")
    well.time:SetPoint("TOPRIGHT", -10, -9)
    well.title:SetPoint("RIGHT", well.time, "LEFT", -8, 0)
    well.where = UI.DimText(well, "")
    well.where:SetPoint("TOPLEFT", well.title, "BOTTOMLEFT", 0, -5)
    well.where:SetPoint("RIGHT", -10, 0)
    well.where:SetJustifyH("LEFT")
    well.where:SetWordWrap(false)
    well.whyLabel = UI.Text(well, "GameFontHighlightSmall", L.PATH_WHY)
    well.whyLabel:SetTextColor(GOOD[1], GOOD[2], GOOD[3])
    well.why = UI.Text(well, "GameFontHighlightSmall")
    well.why:SetJustifyH("LEFT")
    well.route = Button(well, L.FICHE_ROUTE, 10, "red", "PAD4")
    well.route:SetScript("OnClick", PV.Route)
    well.skip = Button(well, "", 10, "grey", "PADBACK")
    well.skip:SetScript("OnClick", PV.Skip)
    well.sheet = Button(well, L.PATH_SHEET, 86, "grey", "PAD1")
    well.sheet:SetScript("OnClick", PV.Sheet)
    -- (le pied)
    f.foot = UI.Text(f, "GameFontHighlightSmall")
    UI.OnTheme(f.foot, function() f.foot:SetTextColor(UI.RGB("textFaint")) end)
    f.foot:SetPoint("BOTTOMLEFT", 4, 4)
    f.foot:SetPoint("RIGHT", -4, 0)
    f.foot:SetJustifyH("LEFT")
end

-- (un bouton : sa pastille à la manette, son texte après)
local function Fit(b, text, pad)
    b:SetText(text)
    b.glyph:SetShown(pad)
    local fs = b:GetFontString()
    fs:ClearAllPoints()
    if pad then fs:SetPoint("LEFT", 28, 0) else fs:SetPoint("CENTER") end
end

Fill = function()
    -- (les hauteurs des lignes à la taille du texte réglée, 2.3.6)
    local ROW_H = UI.LineH(ROW_H)
    if not (root_ and root_:IsShown()) then return end
    local f = root_
    local Gl = G()
    local pad = ns.PadUI() and PV.Focused()
    Collect()
    -- (le résumé : ta zone, ton niveau et ton XP ; le temps du circuit, le niveau d'après)
    local xp, max = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
    local pct = max > 0 and xp / max or 0
    local zone = GetRealZoneText and GetRealZoneText() or ""
    local level = UnitLevel and UnitLevel("player") or 1
    f.sum:SetText(L.PATH_SUM:format(zone, level, math.floor(pct * 100)))
    f.bar.fill:SetWidth(math.max(1, (f.bar:GetWidth() - 2) * pct))
    local parts = {}
    local secs = Gl and Gl.Call("Remaining")
    if secs and secs > 0 and ns.RouteHud then parts[#parts + 1] = L.PATH_TOTAL:format(ns.RouteHud.Duration(secs)) end
    local lvl, at = nil, nil
    if Gl then lvl, at = Gl.Call("LevelAt") end
    if lvl and at then parts[#parts + 1] = L.TRACKER_XP_AT:format(lvl, at) end
    f.total:SetText(table.concat(parts, " · "))
    -- (le pied)
    f.foot:SetText(L.PATH_FOOT .. " " .. UI.Hex("textDim") .. L.PATH_FOOT_MENU .. "|r")
    -- (la case : sa hauteur d'abord, les étapes prennent le reste)
    local H = f:GetHeight() or 400
    local footH = math.ceil(f.foot:GetStringHeight()) + 10
    local wellH = UI.LineH(8 + 14 + 5 + 12 + 6 + 14 + 8) + 28 + 8
    local stepsH = H - 50 - wellH - 8 - footH - 4
    local maxRows = math.max(3, math.floor((stepsH + ROW_GAP) / (ROW_H + ROW_GAP)))
    -- (les lignes montrées : la choisie reste visible)
    local cur = CurrentIndex()
    local first = math.max(1, math.min(cur - HISTORY, #list - maxRows + 1))
    if sel < first then first = sel end
    if sel > first + maxRows - 1 then first = sel - maxRows + 1 end
    local n = 0
    local numBase = 0
    for i = first, math.min(#list, first + maxRows - 1) do
        local it = list[i]
        n = n + 1
        local r = Row(n)
        r.index = i
        local s = it.step
        local kind, what = Split(s)
        local info = it.info
        r:ClearAllPoints()
        r:SetHeight(ROW_H)
        r.kind:SetWidth(UI.LineH(KIND_W))
        r:SetPoint("TOPLEFT", f.steps, "TOPLEFT", 0, -((n - 1) * (ROW_H + ROW_GAP)))
        r:SetPoint("RIGHT", f.steps, "RIGHT", 0, 0)
        r.kind:SetText(kind)
        r.what:SetText(what)
        r.count:SetText(info and info.count or "")
        -- (le numéro : celui de l'étape dans le circuit ; tes étapes, leur rang)
        local num = it.hand and tostring(it.handIndex or 1) or tostring(s.index or i)
        r.num:SetText(it.done and "" or num)
        r.check:SetShown(it.done and true or false)
        r.edge:SetShown(it.current or i == sel)
        if it.current then
            r.edge:SetColor(1, 0.82, 0, 1)
            r.bg:SetColorTexture(1, 0.82, 0, 0.08)
            r.ring:SetVertexColor(1, 0.82, 0, 1)
            r.hole:SetVertexColor(1, 0.82, 0, 1)
            r.num:SetTextColor(0.05, 0.04, 0.03)
            r.kind:SetTextColor(1, 0.82, 0)
        else
            r.edge:SetColor(1, 0.82, 0, 0.5)
            r.bg:SetColorTexture(0, 0, 0, 0)
            r.ring:SetVertexColor(1, 0.86, 0.5, it.done and 0 or 1)
            r.hole:SetVertexColor(0.05, 0.04, 0.03, it.done and 0 or 1)
            r.num:SetTextColor(1, 0.82, 0)
            if it.done then r.kind:SetTextColor(UI.RGB("textFaint")) else r.kind:SetTextColor(UI.RGB("textDim")) end
        end
        if it.done then
            r.what:SetTextColor(UI.RGB("textFaint"))
            r.count:SetTextColor(UI.RGB("textFaint"))
            r.strike:SetWidth(math.min(r.what:GetStringWidth(), r.what:GetWidth() or 200))
            r.strike:Show()
        else
            r.what:SetTextColor(1, 1, 1)
            if it.current then r.count:SetTextColor(1, 0.82, 0) else r.count:SetTextColor(UI.RGB("textDim")) end
            r.strike:Hide()
        end
        r:Show()
        numBase = numBase + 1
    end
    for i = n + 1, #rows do rows[i]:Hide() end
    f.steps:SetHeight(math.max(1, n * (ROW_H + ROW_GAP)))
    -- (la case de l'étape choisie)
    local well = f.well
    local it = Selected()
    well:ClearAllPoints()
    well:SetPoint("TOPLEFT", f.steps, "BOTTOMLEFT", 0, -8)
    well:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    if it then
        local kind, what = Split(it.step)
        well.title:SetText((kind ~= "" and (kind .. " ") or "") .. what)
        local secs2 = it.step.secs
        well.time:SetText(it.done and L.PATH_DONE or (secs2 and secs2 > 0 and L.PATH_MIN:format(math.max(1, math.ceil(secs2 / 60))) or ""))
        well.where:SetText(it.step.point and Where(it.step.point) or "")
        local why = it.info and it.info.why
        local y = 8 + math.ceil(well.title:GetStringHeight()) + 5 + math.ceil(well.where:GetStringHeight()) + 6
        well.whyLabel:SetShown(why ~= nil)
        well.why:SetShown(why ~= nil)
        if why then
            well.whyLabel:ClearAllPoints()
            well.whyLabel:SetPoint("TOPLEFT", well, "TOPLEFT", 10, -y)
            well.why:ClearAllPoints()
            well.why:SetPoint("TOPLEFT", well.whyLabel, "TOPRIGHT", 6, 0)
            well.why:SetPoint("RIGHT", well, "RIGHT", -10, 0)
            well.why:SetText(why)
            y = y + math.ceil(math.max(well.why:GetStringHeight(), 12)) + 6
        end
        -- (les boutons : Itinéraire, Passer ou Retirer, Fiche)
        local skip = SkipLabel(it)
        local w = (well:GetWidth() or 380) - 20
        local sheetW = 86
        local gap = 6
        local half = skip and math.floor((w - sheetW - 2 * gap) / 2) or (w - sheetW - gap)
        Fit(well.route, L.FICHE_ROUTE, pad)
        well.route:SetWidth(half)
        well.route:ClearAllPoints()
        well.route:SetPoint("TOPLEFT", well, "TOPLEFT", 10, -(y + 3))
        well.skip:SetShown(skip ~= nil)
        if skip then
            Fit(well.skip, skip, pad)
            well.skip:SetWidth(half)
            well.skip:ClearAllPoints()
            well.skip:SetPoint("LEFT", well.route, "RIGHT", gap, 0)
        end
        Fit(well.sheet, L.PATH_SHEET, pad)
        well.sheet:SetWidth(sheetW)
        well.sheet:ClearAllPoints()
        well.sheet:SetPoint("LEFT", skip and well.skip or well.route, "RIGHT", gap, 0)
        well.sheet:SetEnabled(QuestOf(it) ~= nil)
        well.route:SetEnabled(it.step.point ~= nil and not it.done)
        well:SetHeight(y + 3 + 28 + 8)
        well:Show()
    else
        well:Hide()
    end
end

---------------------------------------------------------------------------
-- Logé par le panneau (UI/QuestPanel.lua)
---------------------------------------------------------------------------
function PV.Attach(parent)
    if not parent then return end
    Build()
    if host == parent and root_:IsShown() then
        Fill()
        return
    end
    host = parent
    root_:SetParent(parent)
    root_:ClearAllPoints()
    root_:SetAllPoints(parent)
    root_:SetFrameStrata(parent:GetFrameStrata())
    root_:SetFrameLevel(parent:GetFrameLevel() + 2)
    sel = 0
    root_:Show()
    Collect()
    sel = CurrentIndex()
    Fill()
end

function PV.Detach(parent)
    if not root_ or (parent and parent ~= host) then return end
    host = nil
    root_:Hide()
    root_:SetParent(UIParent)
    root_:ClearAllPoints()
end

function PV.Shown() return root_ ~= nil and root_:IsShown() end
function PV.Refresh() Fill() end

-- La première ligne choisie par la manette (RT) : l'étape en cours
function PV.First()
    for _, r in ipairs(rows) do
        if r:IsShown() and r.index == sel then return r end
    end
    return rows[1]
end

-- (la manette dans « Ta route » : le panneau a la manette et le montre)
function PV.Focused()
    local QP = ns.QuestPanel
    return PV.Shown() and QP ~= nil and QP.RouteFocused ~= nil and QP.RouteFocused()
end

P.DefineContext("route", 53, function() return PV.Focused() end, "window")
P.SetAction("route", "PAD1", PV.Sheet, function()
    local it = Selected()
    return it and QuestOf(it) and "PATH_SHEET" or nil
end)
-- (Y annoncé seulement quand le bouton Itinéraire l'est aussi : une étape qui a
-- un lieu, pas encore faite)
P.SetAction("route", "PAD4", PV.Route, function()
    local it = Selected()
    return (it and it.step.point and not it.done) and "FICHE_ROUTE" or nil
end)
P.SetAction("route", "PADBACK", PV.Skip, function() return SkipLabel(Selected()) end)
P.SetAction("route", "PADFORWARD", function() PV.Menu(root_) end, "PATH_HINT_MENU")
-- (LT / RT : sur une de tes étapes, la monter / la descendre ; ailleurs, LT
-- Objectif et RT la carte, comme dans les autres panneaux)
P.SetAction("route", "PADLTRIGGER", function()
    if Mine(Selected()) then PV.Move(-1) elseif ns.GoalPicker then ns.GoalPicker.Open() end
end, function() return not Mine(Selected()) and "HINT_GOAL" or nil end)
P.SetAction("route", "PADRTRIGGER", function()
    if Mine(Selected()) then PV.Move(1) else ns.QuestPanel.PadMenu() end
end, function() return Mine(Selected()) and "PATH_HINT_MOVE" or "HINT_BACK_MAP" end)
P.SetAction("route", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
-- (B : ton chemin ouvert à la main revient à tes quêtes ; sinon, à la carte)
P.SetAction("route", "PAD2", function()
    local QP = ns.QuestPanel
    if QP.PathOpen and QP.PathOpen() then QP.ClosePath(true) else QP.Blur() end
end, function()
    local QP = ns.QuestPanel
    return (QP.PathOpen and QP.PathOpen()) and "PATH_HINT_BACK" or "HINT_BACK_MAP"
end)
F.WINDOW_CONTEXTS.route = true

-- (ce qui change le contenu : le chemin, le journal, l'XP, la zone)
local soon = false
local function Soon()
    if soon or not PV.Shown() then return end
    soon = true
    C_Timer.After(0.2, function()
        soon = false
        Fill()
    end)
end
for _, e in ipairs({ "PATH", "GOAL_STEPS", "QUESTS_CHANGED", "TRAVEL", "OPTIONS", "THEME", "CONTEXT" }) do
    ns.On(e, Soon)
end
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", Soon)

-- (la taille du texte a changé, 2.3.6 : les lignes se remettent en page)
ns.On("TEXT_SIZE", function() Fill() end)
