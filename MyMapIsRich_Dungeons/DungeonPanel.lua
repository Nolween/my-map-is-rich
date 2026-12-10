-- Le Donjon dans le panneau de droite de la carte (1.15.1, maquettes
-- « Carte-Objectifs » et « Panneau-Donjon ») : l'objectif Donjon
-- (MyMapIsRich_Dungeons/Dungeon.lua) à la place de la liste des quêtes, logé par
-- UI/QuestPanel.lua sous son en-tête, comme « Ta route » :
--   le résumé     « Préparer Les Mortemines » à la couleur de l'objectif et
--                 « Régler › » (l'écran Donjon) ; dessous, en gris, « 2 sur 6
--                 prêts · ≈ 40 min encore » ; la barre des prêts (6 px)
--   avant d'entrer  des lignes de 28 px : la coche verte et le texte pâle pour
--                 ce qui est prêt, › pour l'étape en cours, · le reste ; l'état
--                 à droite (« tu es 15 », « à monter », « 8 min »)
--   les PNJ à voir  les donneurs des étapes (« ! Gryan Fortmantel · la chaîne »,
--                 la distance ou la zone), puis l'entrée (la flèche, le temps) ;
--                 la croix ou la souris en choisit un
--   le butin      un bouton violet : la carte du donjon, à son onglet Butin
--                 (ce que lâche chaque boss, depuis la 2.5.0)
--   les boutons   Reprendre le chemin (le chemin en pause) ou Passer l'étape
--                 (View), Itinéraire (Y) vers le PNJ choisi
-- Aucun donjon choisi : « Choisis un donjon » et un bouton vers l'écran Donjon.
-- À la manette (RT y entre) : la croix choisit un PNJ, A l'écran Donjon, Y
-- l'itinéraire, View reprendre ou passer, Menu le butin, LT ⇄ Objectif, B ou
-- RT revient à la carte, X la taille de la carte.
-- Écarts : « Tout ajouter au chemin » de la maquette est fait d'office (les
-- étapes de l'objectif sont dans ton chemin) : le bouton reprend le chemin ou
-- passe l'étape ; les vols à apprendre ne sont pas dans « Avant d'entrer » ;
-- le butin n'a pas sa liste ici (elle est dans la carte du donjon) ; « ⚔ » et « ▼ » sont absents
-- des polices (la flèche est une texture).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus
local P = ns.Pad

local DP = {}
ns.DungeonPanel = DP

local HEAD_H = 26
local ROW_H = 28
local MARK_W = 16
local MAX_PNJ = 6
local GOOD = { 0.25, 1, 0.25 }
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"

local root_, host
local lines = {}             -- les lignes montrées (rubriques, prêts, PNJ)
local pnj = {}               -- les PNJ : { step, point, name, entrance }
local sel = 1                -- le PNJ choisi

local function DG() return ns.DungeonGoal end
local function T() return ns.Travel end
local function Chosen() return DG() and DG().Chosen() or nil end

local function Selected() return pnj[sel] end

-- « 320 yd », ou la zone quand c'est loin (un autre continent)
local function Far(p)
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    if here and p and here.cont == p.cont and ns.RouteHud then
        return ns.RouteHud.Yards(math.sqrt((here.x - p.x) ^ 2 + (here.y - p.y) ^ 2))
    end
    return p and ns.TravelPlanner and ns.TravelPlanner.ZoneName(p) or ""
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
-- Y : l'itinéraire vers le PNJ choisi (l'étape en cours : le chemin repart)
function DP.Route()
    local it = Selected()
    if not (it and it.point and T()) then return end
    local cur = ns.Goals and ns.Goals.Call("Current")
    if cur and cur == it.step and ns.Path then
        if ns.Path.SetPaused then ns.Path.SetPaused(false) end
        ns.Path.Drive(true)
        return
    end
    local dest = T().Copy(it.point)
    dest.name = dest.name or it.name
    T().Go(dest, true)
end

-- View : le chemin en pause, il reprend ; sinon, passer l'étape choisie
local function MainLabel()
    if not Chosen() then return L.DG_PICK end
    if ns.Path and ns.Path.Held and ns.Path.Held() then return L.LEVEL_GO_RESUME end
    local it = Selected()
    if it and it.step then return L.PATH_SKIP end
end

function DP.Main()
    if not Chosen() then
        if ns.DungeonScreen then ns.DungeonScreen.Open() end
        return
    end
    if ns.Path and ns.Path.Held and ns.Path.Held() then
        ns.Path.SetPaused(false)
        ns.Path.Drive(true)
        return
    end
    local it = Selected()
    if it and it.step and it.step.key then DG().SkipKey(it.step.key) end
end

-- A : l'écran Donjon
function DP.Screen()
    if ns.DungeonScreen then ns.DungeonScreen.Open() end
end

-- Menu : la carte du donjon, à son onglet Butin
function DP.Loot()
    local d = Chosen()
    if not (d and ns.DungeonView) then return end
    if ns.Map.Settings and ns.Map.Settings.Set then ns.Map.Settings.Set("dungeonTab", "loot") end
    ns.DungeonView.Open(d.inst)
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
local Fill                   -- (plus bas)

local function Button(parent, text, w, style, key)
    local b = UI.Button(parent, text, w, 30, style)
    b.glyph = UI.CreateGlyph(b, 18)
    b.glyph:SetPoint("LEFT", 6, 0)
    b.glyph:SetKey(key)
    b.noGamepad = true
    return b
end

-- Une ligne : une rubrique (en or, petite, en capitales), ou une ligne de
-- 28 px (la marque, le texte, l'état à droite) ; un PNJ se choisit
local function Line(i)
    local r = lines[i]
    if r then return r end
    r = CreateFrame("Button", nil, root_.body)
    r:SetHeight(ROW_H)
    r.edge = UI.Border(r, 1, 0.82, 0, 0.6)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 0.82, 0, 0.06)
    r.line = r:CreateTexture(nil, "BACKGROUND")
    r.line:SetHeight(1)
    r.line:SetPoint("BOTTOMLEFT", 0, 0)
    r.line:SetPoint("BOTTOMRIGHT", 0, 0)
    r.line:SetColorTexture(1, 1, 1, 0.05)
    r.mark = UI.Text(r, "GameFontNormalSmall")
    r.mark:SetPoint("LEFT", 2, 0)
    r.mark:SetWidth(MARK_W)
    r.mark:SetJustifyH("CENTER")
    r.arrow = r:CreateTexture(nil, "ARTWORK")
    r.arrow:SetSize(9, 8)
    r.arrow:SetPoint("CENTER", r.mark, "CENTER", 0, 0)
    r.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
    r.arrow:SetTexCoord(0, 0.5625, 0, 1)
    r.state = UI.Text(r, "GameFontHighlightSmall")
    r.state:SetPoint("RIGHT", -4, 0)
    r.text = UI.Text(r, "GameFontHighlight")
    r.text:SetPoint("LEFT", MARK_W + 10, 0)
    r.text:SetPoint("RIGHT", r.state, "LEFT", -8, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r:SetScript("OnClick", function(self)
        if not self.pnj then return end
        sel = self.pnj
        Fill()
    end)
    -- (la croix ou la souris dessus : il devient le PNJ choisi)
    r:SetScript("OnEnter", function(self)
        if self.pnj and sel ~= self.pnj then
            sel = self.pnj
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
    -- (le résumé)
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
    f.set:SetScript("OnClick", DP.Screen)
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
    -- (les lignes)
    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -6)
    f.body:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    f.empty = UI.DimText(f.body, "")
    f.empty:SetPoint("TOPLEFT", 4, -4)
    f.empty:SetPoint("RIGHT", -4, 0)
    f.empty:SetJustifyH("LEFT")
    -- (le butin : un bouton violet)
    local loot = CreateFrame("Button", nil, f)
    loot:SetHeight(30)
    loot:SetPoint("BOTTOMLEFT", 4, 48)
    loot:SetPoint("BOTTOMRIGHT", -4, 48)
    loot.bg = loot:CreateTexture(nil, "BACKGROUND")
    loot.bg:SetAllPoints()
    loot.bg:SetColorTexture(0.64, 0.21, 0.93, 0.14)
    UI.Border(loot, 0.64, 0.21, 0.93, 1)
    local lhl = loot:CreateTexture(nil, "HIGHLIGHT")
    lhl:SetAllPoints()
    lhl:SetColorTexture(0.64, 0.21, 0.93, 0.12)
    loot.text = UI.Text(loot, "GameFontHighlight", L.DG_LOOT)
    loot.text:SetTextColor(0.88, 0.78, 1)
    loot.glyph = UI.CreateGlyph(loot, 16)
    loot.glyph:SetKey("PADFORWARD")
    loot:SetScript("OnClick", DP.Loot)
    loot.noGamepad = true
    f.loot = loot
    -- (les boutons, sous un liseré)
    f.sep = f:CreateTexture(nil, "ARTWORK")
    f.sep:SetHeight(1)
    f.sep:SetPoint("BOTTOMLEFT", 0, 42)
    f.sep:SetPoint("BOTTOMRIGHT", 0, 42)
    UI.Fill(f.sep, "edgeDim", 1)
    f.main = Button(f, "", 10, "red", "PADBACK")
    f.main:SetPoint("BOTTOMLEFT", 4, 6)
    f.main:SetScript("OnClick", DP.Main)
    f.route = Button(f, L.FICHE_ROUTE, 120, "grey", "PAD4")
    f.route:SetPoint("BOTTOMRIGHT", -4, 6)
    f.route:SetScript("OnClick", DP.Route)
end

-- (un bouton : sa pastille à la manette, son texte après)
local function Fit(b, text, pad)
    b:SetText(text)
    b.glyph:SetShown(pad)
    local fs = b:GetFontString()
    fs:ClearAllPoints()
    if pad then fs:SetPoint("LEFT", 28, 0) else fs:SetPoint("CENTER") end
end

-- Les PNJ à voir : les donneurs des étapes (un par PNJ), puis l'entrée
local function CollectPnj()
    wipe(pnj)
    local seen = {}
    for _, st in ipairs(DG().Steps()) do
        if st.entrance then
            pnj[#pnj + 1] = { step = st, point = st.point, entrance = true, name = st.point and st.point.name }
        elseif st.point and #pnj < MAX_PNJ then
            local who = st.giver or st.quest or st.label
            local key = st.giver or st.key
            if not seen[key] then
                seen[key] = true
                local what = st.chain and L.DG_PNJ_CHAIN or st.quest
                pnj[#pnj + 1] = { step = st, point = st.point, name = who,
                    text = what and (who .. ns.SEP .. what) or who }
            end
        end
    end
    if sel > #pnj then sel = 1 end
end

Fill = function()
    -- (les hauteurs des lignes à la taille du texte réglée, 2.3.6)
    local HEAD_H, ROW_H = UI.LineH(HEAD_H), UI.LineH(ROW_H)
    if not (root_ and root_:IsShown()) then return end
    local f = root_
    local pad = ns.PadUI() and DP.Focused()
    local Gl = ns.Goals
    local r, g, b = 0.75, 0.54, 1
    if Gl then r, g, b = Gl.Color("dungeon") end
    local d = Chosen()
    f.title:SetTextColor(r, g, b)
    f.bar.fill:SetColorTexture(r, g, b, 1)
    local n = 0
    local y = 0
    -- (la place des lignes : jusqu'au bouton du butin)
    -- (une hauteur pas encore connue, à la première ouverture : 500)
    local fh = f:GetHeight() or 0
    if fh < 200 then fh = 500 end
    local room = fh - 60 - 90
    local function Head(text)
        if y + HEAD_H + ROW_H > room then return end
        n = n + 1
        local row = Line(n)
        row.pnj = nil
        row:SetHeight(HEAD_H)
        row:EnableMouse(false)
        row.edge:SetShown(false)
        row.line:Hide()
        row.mark:SetText("")
        row.arrow:Hide()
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
    end
    local function Item(mark, text, state, opts)
        if y + ROW_H > room then return end
        n = n + 1
        local row = Line(n)
        row.pnj = opts.pnj
        row:SetHeight(ROW_H)
        row:EnableMouse(opts.pnj ~= nil)
        row.edge:SetShown(opts.pnj ~= nil and opts.pnj == sel)
        row.line:Show()
        row.mark:SetText(mark or "")
        row.mark:SetTextColor(opts.mr or r, opts.mg or g, opts.mb or b)
        row.arrow:SetShown(opts.arrow and true or false)
        row.arrow:SetVertexColor(r, g, b, 1)
        row.text:SetFontObject(UI.Font("GameFontHighlight", row.text))
        row.text:SetText(text or "")
        if opts.faint then row.text:SetTextColor(UI.RGB("textFaint")) else row.text:SetTextColor(1, 1, 1) end
        row.state:SetText(state or "")
        if opts.ok then row.state:SetTextColor(GOOD[1], GOOD[2], GOOD[3]) else row.state:SetTextColor(UI.RGB("textDim")) end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", f.body, "RIGHT", 0, 0)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", MARK_W + 10, 0)
        row.text:SetPoint("RIGHT", row.state, "LEFT", -8, 0)
        row:Show()
        y = y + ROW_H + 1
    end
    if d then
        local list, ready = DG().Ready(d, true)
        f.title:SetText(L.DG_TITLE:format(d.name))
        local sub = L.DG_PANEL_SUB:format(ready, #list)
        local secs = Gl and Gl.Call("Remaining")
        if secs and secs > 0 and ns.RouteHud then sub = sub .. ns.SEP .. L.DG_LEFT:format(ns.RouteHud.Duration(secs)) end
        f.sub:SetText(sub)
        local bw = f.bar:GetWidth() or 0
        if bw < 50 then bw = 376 end
        f.bar.fill:SetWidth(math.max(1, (bw - 2) * (#list > 0 and ready / #list or 0)))
        f.bar:Show()
        CollectPnj()
        -- (avant d'entrer)
        Head(L.DG_BEFORE)
        local cur = Gl and Gl.Call("Current")
        local marked = false
        for _, p in ipairs(list) do
            if p.ok then
                Item(CHECK, p.text, p.state, { ok = true, faint = true })
            else
                local mark = ns.DOT
                if not marked and cur and ((p.kind == "entrance" and cur.entrance)
                    or (p.id and cur.quests and cur.quests[1] == p.id) or (p.kind == "chain" and cur.chain ~= nil)) then
                    mark, marked = "›", true
                end
                Item(mark, p.text, p.state, { mr = 1, mg = 0.82, mb = 0 })
            end
        end
        -- (les PNJ à voir, puis l'entrée)
        if #pnj > 0 then
            Head(L.DG_PNJ)
            for i, it in ipairs(pnj) do
                if it.entrance then
                    local secs2, zone = ns.DungeonPlan.Away(d)
                    local state = DG().AtEntrance(d) and L.DG_STATE_HERE or (secs2 and ns.RouteHud and ns.RouteHud.Duration(secs2)) or ""
                    Item("", zone and L.DG_PRE_ENTRANCE:format(zone) or L.DG_PRE_ENTRANCE_ANY, state, { pnj = i, arrow = true })
                else
                    Item("!", it.text, Far(it.point), { pnj = i, mr = 1, mg = 0.82, mb = 0 })
                end
            end
        end
        f.empty:Hide()
    else
        wipe(pnj)
        f.title:SetText(L.DG_CHOOSE)
        f.sub:SetText("")
        f.bar:Hide()
        f.empty:SetText(L.DG_PANEL_NONE)
        f.empty:Show()
    end
    for i = n + 1, #lines do
        lines[i].pnj = nil
        lines[i]:Hide()
    end
    f.body:SetHeight(math.max(1, y))
    -- (les boutons)
    f.loot:SetShown(d ~= nil and ns.DungeonView ~= nil)
    f.loot.glyph:SetShown(pad)
    f.loot.text:ClearAllPoints()
    if pad then
        local w = 16 + 8 + math.ceil(f.loot.text:GetStringWidth())
        f.loot.glyph:ClearAllPoints()
        f.loot.glyph:SetPoint("CENTER", f.loot, "CENTER", -w / 2 + 8, 0)
        f.loot.text:SetPoint("LEFT", f.loot.glyph, "RIGHT", 8, 0)
    else
        f.loot.text:SetPoint("CENTER")
    end
    local main = MainLabel()
    local w = f:GetWidth() or 0
    if w < 100 then w = 384 end
    w = w - 8
    local hasRoute = d ~= nil and Selected() ~= nil
    f.route:SetShown(hasRoute)
    Fit(f.route, L.FICHE_ROUTE, pad)
    f.main:SetShown(main ~= nil)
    if main then
        Fit(f.main, main, pad)
        f.main:SetWidth(hasRoute and (w - 120 - 6) or w)
    end
    -- (aucun donjon choisi : le bouton vers l'écran Donjon, en gros sous la phrase)
    if ns.QuestPanel then ns.QuestPanel.SetupButton(f, d == nil, w, pad) end
    f.route:SetEnabled(hasRoute and Selected().point ~= nil)
end

---------------------------------------------------------------------------
-- Logé par le panneau (UI/QuestPanel.lua)
---------------------------------------------------------------------------
function DP.Attach(parent)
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

function DP.Detach(parent)
    if not root_ or (parent and parent ~= host) then return end
    host = nil
    root_:Hide()
    root_:SetParent(UIParent)
    root_:ClearAllPoints()
end

function DP.Shown() return root_ ~= nil and root_:IsShown() end
function DP.Refresh() Fill() end

-- La première ligne choisie par la manette (RT) : le PNJ choisi
function DP.First()
    for _, r in ipairs(lines) do
        if r:IsShown() and r.pnj == sel then return r end
    end
    for _, r in ipairs(lines) do
        if r:IsShown() and r.pnj then return r end
    end
    return nil
end

-- (la manette dans le Donjon : le panneau a la manette et le montre)
function DP.Focused()
    local QP = ns.QuestPanel
    return DP.Shown() and QP ~= nil and QP.DungeonFocused ~= nil and QP.DungeonFocused()
end

P.DefineContext("dungeonpanel", 53, function() return DP.Focused() end, "window")
P.SetAction("dungeonpanel", "PAD1", DP.Screen, "DG_HINT_SCREEN")
P.SetAction("dungeonpanel", "PAD4", DP.Route, function() return (Chosen() and Selected()) and "FICHE_ROUTE" or nil end)
P.SetAction("dungeonpanel", "PADBACK", DP.Main, function() return MainLabel() end)
P.SetAction("dungeonpanel", "PADFORWARD", DP.Loot, function() return Chosen() and "DG_HINT_LOOT" or nil end)
P.SetAction("dungeonpanel", "PADLTRIGGER", function() if ns.GoalPicker then ns.GoalPicker.Open() end end, "HINT_GOAL")
P.SetAction("dungeonpanel", "PADRTRIGGER", function() ns.QuestPanel.PadMenu() end, "HINT_BACK_MAP")
P.SetAction("dungeonpanel", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
P.SetAction("dungeonpanel", "PAD2", function() ns.QuestPanel.Blur() end, "HINT_BACK_MAP")
F.WINDOW_CONTEXTS.dungeonpanel = true

-- (ce qui change le contenu : le chemin, le journal, le donjon choisi, la zone)
local soon = false
local function Soon()
    if soon or not DP.Shown() then return end
    soon = true
    C_Timer.After(0.2, function()
        soon = false
        Fill()
    end)
end
for _, e in ipairs({ "PATH", "GOAL", "GOAL_STEPS", "DUNGEON_GOAL", "QUESTS_CHANGED", "TRAVEL", "OPTIONS", "THEME", "CONTEXT" }) do
    ns.On(e, Soon)
end
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEVEL_UP", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", Soon)

-- (la taille du texte a changé, 2.3.6 : les lignes se remettent en page)
ns.On("TEXT_SIZE", function() Fill() end)
