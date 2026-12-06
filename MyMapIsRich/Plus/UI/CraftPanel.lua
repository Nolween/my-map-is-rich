-- Les Métiers dans le panneau de droite de la carte (2.2.1, maquettes
-- « Carte-Objectifs » et « Panneau-Metiers ») : l'objectif Métiers
-- (Goals/Crafts.lua) à la place de la liste des quêtes, logé par
-- UI/QuestPanel.lua sous son en-tête, comme le Donjon et l'Équipement :
--   le résumé     « Minage 58 → 75 » à la couleur de l'objectif, « Régler › »
--                 (l'écran Métiers), une phrase grise, la barre du niveau
--   la récolte    « Autour de toi · 5 » : les filons ou plantes les plus proches
--                 qui donnent encore des points, à ta couleur (orange, jaune,
--                 vert), la distance ; « La boucle au chemin » les y met tous
--   la fabrication la phrase dit quoi faire maintenant (2.3.4, CG.NowText :
--                 « Fais 13 × … », apprendre, réunir) ; puis « Ta tournée » :
--                 apprendre, et les arrêts jusqu'au prochain maître (un
--                 marchand, l'hôtel des ventes, à récolter), leurs composants
--                 dessous ; sans recette qui donne des points, le maître
--   les boutons   la boucle (récolte), sinon Passer l'étape ou Reprendre
--                 (View) ; Itinéraire (Y) vers la ligne choisie ; A l'écran Métiers
-- Écart : « vu il y a 4 min » d'un filon n'est pas connu (les nœuds récoltés
-- par d'autres ne se voient pas de loin).
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local L = ns.L
local UI = ns.UI
local F = ns.Focus
local P = ns.Pad

local CP = {}
ns.CraftPanel = CP

local HEAD_H = 26
local ROW_H = 26
local MARK_W = 16
local GREEN, RED = { 0.25, 1, 0.25 }, { 1, 0.38, 0.38 }
local NODE_COLORS = { [0] = { 1, 0.6, 0.3 }, [1] = { 1, 1, 0.3 }, [2] = { 0.4, 0.9, 0.4 } }

local root_, host
local lines = {}
local picks = {}             -- les lignes qu'on choisit : { point, name, step }
local sel = 1

local function CG() return ns.CraftGoal end
local function T() return ns.Travel end
local function Selected() return picks[sel] end

local function Far(p)
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    if here and p and here.x and p.x and here.cont == p.cont and ns.RouteHud then
        return ns.RouteHud.Yards(math.sqrt((here.x - p.x) ^ 2 + (here.y - p.y) ^ 2))
    end
    return p and ns.TravelPlanner and ns.TravelPlanner.ZoneName(p) or ""
end

local function Gathering()
    local id = CG() and CG().Chosen()
    return id ~= nil and CG().Gathering(id)
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
function CP.Route()
    local it = Selected()
    if not (it and it.point and T()) then return end
    local dest = T().Copy(it.point)
    dest.name = it.name
    T().Go(dest, true)
end

local function MainLabel()
    if not (CG() and CG().Chosen()) then return L.CRAFT_OPEN_SCREEN end
    if Gathering() then return #picks > 0 and L.CRAFT_LOOP or nil end
    if ns.Path and ns.Path.Paused and ns.Path.Paused() then return L.LEVEL_GO_RESUME end
    if Selected() and Selected().step then return L.PATH_SKIP end
end

function CP.Screen()
    if ns.CraftScreen then ns.CraftScreen.Open() end
end

-- View : la boucle des nœuds au chemin (récolte) ; sinon reprendre ou passer
function CP.Main()
    if not (CG() and CG().Chosen()) then
        CP.Screen()
        return
    end
    if Gathering() then
        if not T() then return end
        for _, it in ipairs(picks) do
            if it.point then
                local g = T().Copy(it.point)
                g.name = it.name
                T().Enqueue(g)
            end
        end
        ns.Print(L.CRAFT_LOOP_DONE:format(#picks))
        return
    end
    if ns.Path and ns.Path.Paused and ns.Path.Paused() then
        ns.Path.SetPaused(false)
        ns.Path.Drive(true)
        return
    end
    local it = Selected()
    if it and it.step then CG().SkipKey(it.step.key) end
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
    r.mark = UI.Text(r, "GameFontNormal")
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
    f.set:SetScript("OnClick", CP.Screen)
    f.set.noGamepad = true
    f.title:SetPoint("RIGHT", f.set, "LEFT", -6, 0)
    f.sub = UI.DimText(f, "")
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    f.sub:SetJustifyH("LEFT")
    local bar = CreateFrame("Frame", nil, f)
    bar:SetHeight(6)
    bar:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -5)
    bar:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    UI.Fill(bar.bg, "well", 1)
    UI.Border(bar, "edgeDim", 1)
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT", 1, -1)
    bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    f.bar = bar
    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -6)
    f.body:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    f.empty = UI.DimText(f.body, "")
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
    f.main:SetScript("OnClick", CP.Main)
    f.route = Button(f, L.FICHE_ROUTE, 120, "grey", "PAD4")
    f.route:SetPoint("BOTTOMRIGHT", -4, 6)
    f.route:SetScript("OnClick", CP.Route)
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
    local HEAD_H, ROW_H = UI.LineH(HEAD_H), UI.LineH(ROW_H)
    if not (root_ and root_:IsShown() and CG()) then return end
    local f = root_
    local pad = ns.PadUI() and CP.Focused()
    local Gl = ns.Goals
    local r, g, b = 0.36, 0.83, 0.36
    if Gl then r, g, b = Gl.Color("craft") end
    f.title:SetTextColor(r, g, b)
    f.bar.fill:SetColorTexture(r, g, b, 1)
    local n, y = 0, 0
    local fh = f:GetHeight() or 0
    if fh < 200 then fh = 500 end
    local room = fh - 60 - 56
    local function Head(text)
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
        row.state:SetText("")
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", f.body, "RIGHT", 0, 0)
        row.text:ClearAllPoints()
        row.text:SetPoint("BOTTOMLEFT", 2, 4)
        row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row:Show()
        y = y + HEAD_H
        return true
    end
    local function Item(mark, mc, text, tc, state, sc, pick)
        if y + ROW_H > room then return false end
        n = n + 1
        local row = Line(n)
        row.pick = pick
        row:SetHeight(ROW_H)
        row:EnableMouse(pick ~= nil)
        row.edge:SetShown(pick ~= nil and pick == sel)
        row.mark:SetText(mark or "")
        row.mark:SetTextColor(mc[1], mc[2], mc[3])
        row.text:SetFontObject(UI.Font("GameFontHighlight", row.text))
        row.text:SetText(text or "")
        row.text:SetTextColor(tc[1], tc[2], tc[3])
        row.state:SetText(state or "")
        row.state:SetTextColor(sc[1], sc[2], sc[3])
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", f.body, "RIGHT", 0, 0)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", MARK_W + 8, 0)
        row.text:SetPoint("RIGHT", row.state, "LEFT", -8, 0)
        row:Show()
        y = y + ROW_H + 1
        return true
    end
    wipe(picks)
    local WHITE, DIM = { 1, 1, 1 }, { UI.RGB("textDim") }
    local id, p = CG().Chosen()
    if p then
        local target = CG().Target() or 0
        f.title:SetText(L.CRAFT_ST:format(p.name or "?", p.skill or 0, target))
        local bw = f.bar:GetWidth() or 0
        if bw < 50 then bw = 376 end
        f.bar.fill:SetWidth(math.max(1, (bw - 2) * math.min(1, (p.skill or 0) / math.max(1, target))))
        f.bar:Show()
        if CG().Gathering(id) then
            f.sub:SetText(L.CRAFT_SUB_GATHER)
            local near = ns.Gathering and ns.Gathering.Nearby(6) or {}
            local mine = {}
            for _, x in ipairs(near) do if x.prof == id then mine[#mine + 1] = x end end
            if Head(L.CRAFT_AROUND:format(#mine)) then
                for _, x in ipairs(mine) do
                    picks[#picks + 1] = { point = x.point, name = x.name }
                    local c = NODE_COLORS[x.color] or NODE_COLORS[2]
                    if not Item("·", c, x.name or "?", c, Far(x.point), DIM, #picks) then break end
                end
            end
        else
            -- (2.3.4 : ce qu'il faut faire maintenant, comme la Boussole ; puis la
            -- tournée jusqu'au prochain maître, un arrêt par ligne, ses composants dessous)
            local line = CG().NowText()
            f.sub:SetText(line or L.CRAFT_NO_RECIPE)
            local steps = CG().Steps()
            if #steps > 0 and Head(L.CRAFT_COURSES) then
                for _, st in ipairs(steps) do
                    picks[#picks + 1] = { point = st.point, name = st.where or st.label, step = st }
                    local label = st.stop and #st.stop.items > 1 and (st.where or st.label) or st.label
                    if not Item(tostring(st.index or #picks), { r, g, b }, label, WHITE, Far(st.point), DIM, #picks) then break end
                    local ok = true
                    if st.stop and #st.stop.items > 1 then
                        for _, x in ipairs(st.stop.items) do
                            ok = Item("", DIM, "   " .. (GetItemInfo(x.item) or "…"), DIM, "× " .. x.missing, DIM)
                            if not ok then break end
                        end
                    end
                    if not ok then break end
                end
            end
            -- (ce qui n'a pas de source connue : en gris, à la fin)
            for _, s in ipairs(CG().Courses().stops) do
                if s.kind == "none" then
                    for _, x in ipairs(s.items) do
                        if not Item("?", DIM, GetItemInfo(x.item) or "…", DIM, "× " .. x.missing, RED) then break end
                    end
                end
            end
        end
        f.empty:Hide()
    else
        f.title:SetText(L.GOAL_CRAFT)
        f.sub:SetText("")
        f.bar:Hide()
        f.empty:SetText(L.CRAFT_EMPTY_PROFS)
        f.empty:Show()
    end
    if sel > #picks then sel = 1 end
    for i = 1, n do lines[i].edge:SetShown(lines[i].pick ~= nil and lines[i].pick == sel) end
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
    -- (aucun métier choisi : le bouton vers l'écran Métiers, en gros sous la phrase)
    if ns.QuestPanel then ns.QuestPanel.SetupButton(f, p == nil, w, pad) end
    f.route:SetEnabled(hasRoute and Selected().point ~= nil)
end

---------------------------------------------------------------------------
-- Logé par le panneau (UI/QuestPanel.lua)
---------------------------------------------------------------------------
function CP.Attach(parent)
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

function CP.Detach(parent)
    if not root_ or (parent and parent ~= host) then return end
    host = nil
    root_:Hide()
    root_:SetParent(UIParent)
    root_:ClearAllPoints()
end

function CP.Shown() return root_ ~= nil and root_:IsShown() end
function CP.Refresh() Fill() end

function CP.First()
    for _, r in ipairs(lines) do
        if r:IsShown() and r.pick == sel then return r end
    end
    for _, r in ipairs(lines) do
        if r:IsShown() and r.pick then return r end
    end
    return nil
end

function CP.Focused()
    local QP = ns.QuestPanel
    return CP.Shown() and QP ~= nil and QP.CraftFocused ~= nil and QP.CraftFocused()
end

P.DefineContext("craftpanel", 53, function() return CP.Focused() end, "window")
P.SetAction("craftpanel", "PAD1", CP.Screen, "CRAFT_HINT_SCREEN")
P.SetAction("craftpanel", "PAD4", CP.Route, function() return Selected() and "FICHE_ROUTE" or nil end)
P.SetAction("craftpanel", "PADBACK", CP.Main, function() return MainLabel() end)
-- (Menu : tes étapes à toi, Ton chemin, s'il y en a)
P.SetAction("craftpanel", "PADFORWARD", function()
    if ns.Path and ns.Path.Mine and ns.Path.Mine() > 0 then ns.QuestPanel.ShowPath(true) end
end, function()
    return (ns.Path and ns.Path.Mine and ns.Path.Mine() > 0) and "PATH_HINT_OPEN" or nil
end)
P.SetAction("craftpanel", "PADLTRIGGER", function() if ns.GoalPicker then ns.GoalPicker.Open() end end, "HINT_GOAL")
P.SetAction("craftpanel", "PADRTRIGGER", function() ns.QuestPanel.PadMenu() end, "HINT_BACK_MAP")
P.SetAction("craftpanel", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
P.SetAction("craftpanel", "PAD2", function() ns.QuestPanel.Blur() end, "HINT_BACK_MAP")
F.WINDOW_CONTEXTS.craftpanel = true

local soon = false
local function Soon()
    if soon or not CP.Shown() then return end
    soon = true
    C_Timer.After(0.3, function()
        soon = false
        Fill()
    end)
end
for _, e in ipairs({ "PATH", "GOAL", "GOAL_STEPS", "CRAFTS", "TRAVEL", "OPTIONS", "THEME", "CONTEXT" }) do
    ns.On(e, Soon)
end

-- (la taille du texte a changé, 2.3.6 : les lignes se remettent en page)
ns.On("TEXT_SIZE", function() Fill() end)
