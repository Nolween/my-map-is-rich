-- L'Équipement dans le panneau de droite de la carte (2.1.1, maquettes
-- « Carte-Objectifs » et « Panneau-Equipement ») : l'objectif Équipement
-- (MyMapIsRich_Gear/Gear.lua) à la place de la liste des quêtes, logé par
-- UI/QuestPanel.lua sous son en-tête, comme le Donjon :
--   le résumé     « Ta liste · 4 objets » à la couleur de l'objectif et
--                 « Régler › » (l'écran Équipement) ; dessous, en gris, « Rangés
--                 par endroit, du plus proche au plus loin »
--   les endroits  une rubrique par endroit (« Les Mortemines · 8 min »), puis
--                 ses objets : le numéro de l'étape (celui du calque Ton
--                 chemin), le nom à la couleur de sa qualité, le gain ; dessous,
--                 en gris, la source (« récompense de La Milice populaire »)
--   les boutons   Reprendre le chemin (en pause) ou Passer l'étape (View),
--                 Itinéraire (Y) vers l'objet choisi
-- Liste vide : une phrase et un bouton vers l'écran Équipement.
-- À la manette (RT y entre) : la croix choisit un objet, A l'écran Équipement,
-- Y l'itinéraire, View reprendre ou passer, LT ⇄ Objectif, B ou RT revient à
-- la carte, X la taille de la carte.
-- Écarts : « Toute ma liste au chemin » de la maquette est fait d'office (les
-- étapes de l'objectif sont dans ton chemin), comme pour le Donjon ; l'étoile
-- « ★ » n'est pas dans les polices (le numéro de l'étape la remplace).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus
local P = ns.Pad

local GP = {}
ns.GearPanel = GP

local HEAD_H = 26
local ROW_H = 26
local SUB_H = 18
local MARK_W = 18
local GREEN, RED, GOLD = { 0.25, 1, 0.25 }, { 1, 0.38, 0.38 }, { 1, 0.82, 0 }

local root_, host
local lines = {}
local picks = {}             -- les objets montrés : { step, point, name }
local sel = 1

local function G() return ns.GearGoal end
local function T() return ns.Travel end
local function Selected() return picks[sel] end

local function QColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- « 320 yd » tout près, sinon le temps (« 8 min »), sinon la zone
local function Far(st)
    local p = st.point
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    if here and p and here.x and p.x and here.cont == p.cont and ns.RouteHud then
        local d = math.sqrt((here.x - p.x) ^ 2 + (here.y - p.y) ^ 2)
        if d < 1000 then return ns.RouteHud.Yards(d) end
    end
    if st.secs and st.secs < 1e6 and ns.RouteHud then return ns.RouteHud.Duration(st.secs) end
    return ""
end

-- L'endroit d'une étape : le donjon, sinon la zone du point
local function Place(st)
    local s = st.source
    if s and s.dungeon then return s.dungeon.name end
    return st.point and ns.TravelPlanner and ns.TravelPlanner.ZoneName(st.point) or (s and s.where) or ""
end

-- La source en clair, sous l'objet
local function Detail(s)
    if not s then return "" end
    if s.kind == "quest" then return L.GEAR_PANEL_QUEST:format(s.name or "?") end
    if s.kind == "vendor" then return L.GEAR_PANEL_VENDOR:format(s.name or "?") end
    if s.kind == "object" then return L.GEAR_PANEL_OBJECT:format(s.name or "?") end
    if s.kind == "ah" then return L.GEAR_PANEL_AH:format(ns.Prices.Money(s.price)) end
    return L.GEAR_PANEL_DROP:format(s.name or "?")
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
-- Y : l'itinéraire vers l'objet choisi (l'étape en cours : le chemin repart)
function GP.Route()
    local it = Selected()
    if not (it and it.point and T()) then return end
    local cur = ns.Goals and ns.Goals.Call("Current")
    if cur and cur == it.step and ns.Path then
        if ns.Path.SetPaused then ns.Path.SetPaused(false) end
        ns.Path.Drive(true)
        return
    end
    local dest = T().Copy(it.point)
    dest.name = it.name
    T().Go(dest, true)
end

local function MainLabel()
    if #G().Wish() == 0 then return L.GEAR_OPEN_SCREEN end
    if ns.Path and ns.Path.Held and ns.Path.Held() then return L.LEVEL_GO_RESUME end
    if Selected() then return L.PATH_SKIP end
end

-- View : le chemin en pause, il reprend ; sinon, passer l'objet choisi
function GP.Main()
    if #G().Wish() == 0 then
        GP.Screen()
        return
    end
    if ns.Path and ns.Path.Held and ns.Path.Held() then
        ns.Path.SetPaused(false)
        ns.Path.Drive(true)
        return
    end
    local it = Selected()
    if it and it.step then G().SkipKey(it.step.key) end
end

-- A : l'écran Équipement, sur Ma liste
function GP.Screen()
    if ns.GearScreen then ns.GearScreen.Open("wish") end
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
local Fill

local function Button(parent, text, w, style, key)
    local b = UI.Button(parent, text, w, 30, style)
    b.glyph = UI.CreateGlyph(b, 18)
    b.glyph:SetPoint("LEFT", 6, 0)
    b.glyph:SetKey(key)
    b.noGamepad = true
    return b
end

local function Line(i)
    local r = lines[i]
    if r then return r end
    r = CreateFrame("Button", nil, root_.body)
    r:SetHeight(ROW_H)
    r.edge = UI.Border(r, 1, 0.82, 0, 0.6)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 0.82, 0, 0.06)
    r.mark = UI.Text(r, "GameFontNormalSmall")
    r.mark:SetPoint("LEFT", 2, 0)
    r.mark:SetWidth(MARK_W)
    r.mark:SetJustifyH("CENTER")
    r.state = UI.Text(r, "GameFontHighlightSmall")
    r.state:SetPoint("RIGHT", -4, 0)
    r.text = UI.Text(r, "GameFontHighlight")
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r:SetScript("OnClick", function(self)
        if not self.pick then return end
        if sel == self.pick then
            GP.Screen()
            return
        end
        sel = self.pick
        Fill()
    end)
    r:SetScript("OnEnter", function(self)
        if self.pick and sel ~= self.pick then
            sel = self.pick
            Fill()
        end
    end)
    lines[i] = r
    return r
end

local function Build()
    if root_ then return end
    local f = CreateFrame("Frame", nil, UIParent)
    root_ = f
    f:Hide()
    f.title = UI.Text(f, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 4, -4)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    f.set = CreateFrame("Button", nil, f)
    f.set:SetHeight(16)
    f.set:SetPoint("TOPRIGHT", -4, -3)
    f.set.text = UI.Text(f.set, "GameFontNormalSmall", L.GOAL_SETTINGS)
    f.set.text:SetPoint("RIGHT")
    f.set:SetWidth(math.ceil(f.set.text:GetStringWidth()) + 4)
    f.set:SetScript("OnClick", GP.Screen)
    f.set.noGamepad = true
    f.title:SetPoint("RIGHT", f.set, "LEFT", -6, 0)
    f.sub = UI.DimText(f, L.GEAR_PANEL_SUB)
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    f.sub:SetJustifyH("LEFT")
    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -6)
    f.body:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    f.empty = UI.DimText(f.body, L.GEAR_PANEL_EMPTY)
    f.empty:SetPoint("TOPLEFT", 4, -4)
    f.empty:SetPoint("RIGHT", -4, 0)
    f.empty:SetJustifyH("LEFT")
    f.sep = f:CreateTexture(nil, "ARTWORK")
    f.sep:SetHeight(1)
    f.sep:SetPoint("BOTTOMLEFT", 0, 42)
    f.sep:SetPoint("BOTTOMRIGHT", 0, 42)
    UI.Fill(f.sep, "edgeDim", 1)
    f.main = Button(f, "", 10, "red", "PADBACK")
    f.main:SetPoint("BOTTOMLEFT", 4, 6)
    f.main:SetScript("OnClick", GP.Main)
    f.route = Button(f, L.FICHE_ROUTE, 120, "grey", "PAD4")
    f.route:SetPoint("BOTTOMRIGHT", -4, 6)
    f.route:SetScript("OnClick", GP.Route)
end

local function Fit(b, text, pad)
    b:SetText(text)
    b.glyph:SetShown(pad)
    local fs = b:GetFontString()
    fs:ClearAllPoints()
    if pad then fs:SetPoint("LEFT", 28, 0) else fs:SetPoint("CENTER") end
end

Fill = function()
    -- (les hauteurs des lignes à la taille du texte réglée, 2.3.6)
    local HEAD_H, ROW_H, SUB_H = UI.LineH(HEAD_H), UI.LineH(ROW_H), UI.LineH(SUB_H)
    if not (root_ and root_:IsShown() and G()) then return end
    local f = root_
    local pad = ns.PadUI() and GP.Focused()
    local Gl = ns.Goals
    local r, g, b = 0.29, 0.64, 1
    if Gl then r, g, b = Gl.Color("gear") end
    f.title:SetTextColor(r, g, b)
    local n, y = 0, 0
    local fh = f:GetHeight() or 0
    if fh < 200 then fh = 500 end
    local room = fh - 46 - 56
    local function Head(text, side)
        if y + HEAD_H + ROW_H > room then return false end
        n = n + 1
        local row = Line(n)
        row.pick = nil
        row:SetHeight(HEAD_H)
        row:EnableMouse(false)
        row.edge:SetShown(false)
        row.mark:SetText("")
        row.text:SetFontObject(UI.Font("GameFontNormalSmall", row.text))
        row.text:SetText(UI.Upper(text))
        row.text:SetTextColor(1, 0.82, 0)
        row.state:SetText(side or "")
        row.state:SetTextColor(UI.RGB("textDim"))
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", f.body, "RIGHT", 0, 0)
        row.text:ClearAllPoints()
        row.text:SetPoint("BOTTOMLEFT", 2, 4)
        row.text:SetPoint("RIGHT", row.state, "LEFT", -6, 0)
        row:Show()
        y = y + HEAD_H
        return true
    end
    local function Item(mark, text, state, opts)
        local h = opts.sub and SUB_H or ROW_H
        if y + h > room then return false end
        n = n + 1
        local row = Line(n)
        row.pick = opts.pick
        row:SetHeight(h)
        row:EnableMouse(opts.pick ~= nil)
        row.edge:SetShown(opts.pick ~= nil and opts.pick == sel)
        row.mark:SetText(mark or "")
        row.mark:SetTextColor(r, g, b)
        row.text:SetFontObject(UI.Font(opts.sub and "GameFontHighlightSmall" or "GameFontHighlight", row.text))
        row.text:SetText(text or "")
        if opts.sub then row.text:SetTextColor(UI.RGB("textDim")) else row.text:SetTextColor(opts.cr or 1, opts.cg or 1, opts.cb or 1) end
        row.state:SetText(state or "")
        local c = opts.stateColor or GOLD
        row.state:SetTextColor(c[1], c[2], c[3])
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", f.body, "RIGHT", 0, 0)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", MARK_W + 8, 0)
        row.text:SetPoint("RIGHT", row.state, "LEFT", -8, 0)
        row:Show()
        y = y + h + 1
        return true
    end
    wipe(picks)
    local wish = #G().Wish()
    f.title:SetText(wish == 0 and L.GOAL_ST_GEAR_NONE or (wish == 1 and L.GOAL_ST_GEAR_ONE or L.GOAL_ST_GEAR:format(wish)))
    local steps = G().Steps()
    local lastPlace
    for _, st in ipairs(steps) do
        local place = Place(st)
        if place ~= lastPlace then
            if not Head(place, Far(st)) then break end
            lastPlace = place
        end
        local name, q = G().Info(st.item)
        local slot = G().SlotOf(st.item)
        local gain = slot and G().Gain(st.item, slot)
        local up = gain and gain > G().SMALL
        local kind = st.source and st.source.kind
        local kindText = kind and L["GEAR_KIND_" .. kind:upper()] or nil
        picks[#picks + 1] = { step = st, point = st.point, name = name or st.label }
        local cr, cg, cb = QColor(q)
        -- (la sorte telle quelle : string.lower abîme l'UTF-8 sous Windows, et l'allemand garde ses majuscules)
        if not Item(tostring(st.index or #picks), (name or "…") .. (kindText and (ns.SEP .. kindText) or ""),
            gain and G().Pct(gain) or "", { pick = #picks, cr = cr, cg = cg, cb = cb,
            stateColor = up and GREEN or (gain and gain < -G().SMALL and RED or GOLD) }) then break end
        if not Item("", Detail(st.source), "", { sub = true }) then break end
    end
    if sel > #picks then sel = 1 end
    -- (la sélection redessinée : le liseré suit sel)
    for i = 1, n do
        local row = lines[i]
        row.edge:SetShown(row.pick ~= nil and row.pick == sel)
    end
    f.empty:SetText(wish == 0 and L.GEAR_PANEL_EMPTY or L.GEAR_PANEL_ALL_OWNED)
    f.empty:SetShown(#picks == 0)
    f.sub:SetShown(#picks > 0)
    for i = n + 1, #lines do
        lines[i].pick = nil
        lines[i]:Hide()
    end
    f.body:SetHeight(math.max(1, y))
    local main = MainLabel()
    local w = f:GetWidth() or 0
    if w < 100 then w = 384 end
    w = w - 8
    local hasRoute = Selected() ~= nil
    f.route:SetShown(hasRoute)
    Fit(f.route, L.FICHE_ROUTE, pad)
    f.main:SetShown(main ~= nil)
    if main then
        Fit(f.main, main, pad)
        f.main:SetWidth(hasRoute and (w - 120 - 6) or w)
    end
    -- (ta liste vide : le bouton vers l'écran Équipement, en gros sous la phrase)
    if ns.QuestPanel then ns.QuestPanel.SetupButton(f, wish == 0, w, pad) end
    f.route:SetEnabled(hasRoute and Selected().point ~= nil)
end

---------------------------------------------------------------------------
-- Logé par le panneau (UI/QuestPanel.lua)
---------------------------------------------------------------------------
function GP.Attach(parent)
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
    sel = 1
    root_:Show()
    Fill()
end

function GP.Detach(parent)
    if not root_ or (parent and parent ~= host) then return end
    host = nil
    root_:Hide()
    root_:SetParent(UIParent)
    root_:ClearAllPoints()
end

function GP.Shown() return root_ ~= nil and root_:IsShown() end
function GP.Refresh() Fill() end

function GP.First()
    for _, r in ipairs(lines) do
        if r:IsShown() and r.pick == sel then return r end
    end
    for _, r in ipairs(lines) do
        if r:IsShown() and r.pick then return r end
    end
    return nil
end

function GP.Focused()
    local QP = ns.QuestPanel
    return GP.Shown() and QP ~= nil and QP.GearFocused ~= nil and QP.GearFocused()
end

P.DefineContext("gearpanel", 53, function() return GP.Focused() end, "window")
P.SetAction("gearpanel", "PAD1", GP.Screen, "GEAR_HINT_SCREEN")
P.SetAction("gearpanel", "PAD4", GP.Route, function() return Selected() and "FICHE_ROUTE" or nil end)
P.SetAction("gearpanel", "PADBACK", GP.Main, function() return MainLabel() end)
-- (Menu : tes étapes à toi, Ton chemin, s'il y en a)
P.SetAction("gearpanel", "PADFORWARD", function()
    if ns.Path and ns.Path.Mine and ns.Path.Mine() > 0 then ns.QuestPanel.ShowPath(true) end
end, function()
    return (ns.Path and ns.Path.Mine and ns.Path.Mine() > 0) and "PATH_HINT_OPEN" or nil
end)
P.SetAction("gearpanel", "PADLTRIGGER", function() if ns.GoalPicker then ns.GoalPicker.Open() end end, "HINT_GOAL")
P.SetAction("gearpanel", "PADRTRIGGER", function() ns.QuestPanel.PadMenu() end, "HINT_BACK_MAP")
P.SetAction("gearpanel", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
P.SetAction("gearpanel", "PAD2", function() ns.QuestPanel.Blur() end, "HINT_BACK_MAP")
F.WINDOW_CONTEXTS.gearpanel = true

local soon = false
local function Soon()
    if soon or not GP.Shown() then return end
    soon = true
    C_Timer.After(0.2, function()
        soon = false
        Fill()
    end)
end
for _, e in ipairs({ "PATH", "GOAL", "GOAL_STEPS", "GEAR", "GEAR_ITEMS", "TRAVEL", "OPTIONS", "THEME", "CONTEXT" }) do
    ns.On(e, Soon)
end

-- (la taille du texte a changé, 2.3.6 : les lignes se remettent en page)
ns.On("TEXT_SIZE", function() Fill() end)
