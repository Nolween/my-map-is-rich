-- La fenêtre « Tes objectifs » (1.10.0 ; aux maquettes « Carte-Objectifs » et
-- « Suivi » en 1.13.0). Un seul objectif à la fois : ton chemin
-- (Path/Path.lua), le panneau de droite de la carte (UI/QuestPanel.lua) et le
-- suivi en jeu (UI/Tracker.lua) prennent celui que tu choisis.
--   la fenêtre  sur la carte, 520 px : une phrase, puis une
--               ligne de 44 px par objectif de Goals.ORDER (Goals/Goals.lua) :
--               son signe dans un rond à sa couleur, son nom, où il t'emmène
--               (2.6.0, choisir = partir : « → Tuer · Voleurs défias · 190 m » ;
--               sans étape, son état « 8 quêtes au journal ») ; le choisir vide
--               ton chemin et y part tout de suite. Celui en cours a un trait à
--               gauche, son nom en or et « suivi maintenant » ; à droite
--               « Régler › » (l'onglet de /mmir qui le règle). Dessous, un
--               bouton pour ton chemin (2.6.0, à la manette aussi) : « Annuler :
--               remettre tes 3 étapes » les 10 s après qu'il a été vidé, sinon
--               « Reprendre le chemin » s'il est vide et « Vider ton chemin
--               (12 étapes) », qui demande d'abord (2.7.2). En bas, à la
--               manette : croix choisir, A suivre cet objectif, Y régler, B fermer.
--               Elle s'ouvre par « Objectif » en haut du panneau (LT), ou le
--               raccourci MYMAPISRICH_GOAL carte ouverte.
-- Carte fermée, le raccourci et le bouton « Objectif » du suivi ouvrent la
-- fenêtre de l'addon sur Tes objectifs (2.7.0, UI/GoalsHome.lua ; le petit
-- menu du suivi est parti). GP.Mark dessine le signe d'un objectif.
-- Sans le module Guide, la montée guidée n'y est pas : une ligne grise le dit.
-- « Régler › » est un bouton gris (2.3.4), sur toute ligne qui a de quoi se
-- régler (Goals.HasSettings : un onglet de /mmir ou l'écran de l'objectif).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus

local GP = {}
ns.GoalPicker = GP

local W = 520
local ROW_H = 44
local SET_H = 26             -- px : le bouton « Régler › », centré sur la ligne
local PAD = 10               -- px : les lignes, depuis les bords
local ARROW = "Interface\\AddOns\\MyMapIsRich\\Media\\Arrow"
local DESC = { level = "GOAL_LEVEL_DESC", free = "GOAL_FREE_DESC", dungeon = "GOAL_DUNGEON_DESC", gear = "GOAL_GEAR_DESC",
    craft = "GOAL_CRAFT_DESC", raid = "GOAL_RAID_DESC", none = "GOAL_NONE_DESC" }

local win
local rows = {}

---------------------------------------------------------------------------
-- Le signe d'un objectif : « ! », « · », ou la flèche de l'addon vers la
-- droite (les polices n'ont pas « ➜ ») ; dans un rond à sa couleur (ring)
---------------------------------------------------------------------------
function GP.Mark(parent, size, ring)
    local m = CreateFrame("Frame", nil, parent)
    m:SetSize(size, size)
    if ring then
        m.ring = UI.Disc(m, size, "ARTWORK", 0)
        m.ring:SetColorTexture(1, 1, 1, 1)
        m.hole = UI.Disc(m, size - 2, "ARTWORK", 1)
        m.hole:SetColorTexture(0.05, 0.04, 0.03, 1)
    end
    m.text = UI.Text(m, "GameFontNormal")
    m.text:SetPoint("CENTER", 0, 0)
    m.arrow = m:CreateTexture(nil, "OVERLAY")
    m.arrow:SetSize(math.floor(size * 0.6), math.floor(size * 0.6))
    m.arrow:SetPoint("CENTER")
    m.arrow:SetTexture(ARROW)
    m.arrow:SetRotation(-math.pi / 2)
    -- (le losange de l'objectif Donjon : un carré tourné ; la police n'a pas « ◆ »)
    m.diamond = m:CreateTexture(nil, "OVERLAY")
    m.diamond:SetSize(math.floor(size * 0.34), math.floor(size * 0.34))
    m.diamond:SetPoint("CENTER")
    m.diamond:SetColorTexture(1, 1, 1, 1)
    if m.diamond.SetRotation then m.diamond:SetRotation(math.pi / 4) end
    function m:Set(key)
        local G = ns.Goals
        local r, g, b = G.Color(key)
        local glyph = G.Glyph(key)
        if self.ring then self.ring:SetVertexColor(r, g, b, 1) end
        -- (« up » : la même flèche vers le haut, l'objectif Équipement, 2.1.0)
        self.arrow:SetShown(glyph == "arrow" or glyph == "up")
        self.arrow:SetRotation(glyph == "up" and 0 or -math.pi / 2)
        self.arrow:SetVertexColor(r, g, b, 1)
        self.diamond:SetShown(glyph == "diamond")
        self.diamond:SetVertexColor(r, g, b, 1)
        local text = glyph ~= "arrow" and glyph ~= "diamond" and glyph ~= "up"
        self.text:SetShown(text)
        self.text:SetText(text and glyph or "")
        self.text:SetTextColor(r, g, b)
    end
    return m
end

-- Les objectifs proposés, dans l'ordre (ceux qui sont là)
function GP.Keys()
    local G = ns.Goals
    local out = {}
    if not G then return out end
    for _, key in ipairs(G.ORDER) do
        if G.Get(key) and G.Available(key) then out[#out + 1] = key end
    end
    return out
end

-- (2.6.0, choisir = partir) Ce qu'on lit sous un objectif : où il t'emmène
-- (« → Tuer · Voleurs défias · 190 m »), sinon son état en direct ; celui qui
-- est fini le dit. Aussi pour le menu du suivi (UI/Tracker.lua)
function GP.Line(key)
    local G = ns.Goals
    if not G then return "" end
    if G.Done(key) then return G.Status(key) end
    local label, point = G.Preview(key)
    if not label then return G.Status(key) end
    local Pl = ns.TravelPlanner
    local here = Pl and Pl.PlayerPoint()
    if here and point and point.cont == here.cont and point.x and ns.RouteHud then
        local d = math.sqrt((here.x - point.x) ^ 2 + (here.y - point.y) ^ 2)
        label = label .. " · " .. ns.RouteHud.Yards(d)
    elseif point and Pl then
        local zone = Pl.ZoneName(point)
        if zone then label = label .. " · " .. zone end
    end
    return L.GOAL_GO_TO:format(label)
end

local function Pick(key)
    if ns.Goals then ns.Goals.Set(key) end
    win:Hide()
end

local function Settings(key)
    if not (key and ns.Goals and ns.Goals.HasSettings(key)) then return end
    win:Hide()
    ns.Goals.OpenSettings(key)
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, win.content)
    r:SetHeight(ROW_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.edge = r:CreateTexture(nil, "BORDER")
    r.edge:SetPoint("TOPLEFT")
    r.edge:SetPoint("BOTTOMLEFT")
    r.edge:SetWidth(3)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    r.mark = GP.Mark(r, 22, true)
    r.mark:SetPoint("LEFT", 13, 0)
    r.now = UI.Text(r, "GameFontHighlightSmall")
    r.now:SetPoint("RIGHT", -10, 0)
    r.name = UI.Text(r, "GameFontHighlight")
    r.name:SetPoint("BOTTOMLEFT", r.mark, "RIGHT", 10, 1)
    r.name:SetPoint("RIGHT", r.now, "LEFT", -8, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.status = UI.DimText(r, "")
    r.status:SetPoint("TOPLEFT", r.mark, "RIGHT", 10, -2)
    r.status:SetPoint("RIGHT", r.now, "LEFT", -8, 0)
    r.status:SetJustifyH("LEFT")
    r.status:SetWordWrap(false)
    r:SetScript("OnClick", function(self) if self.key then Pick(self.key) end end)
    r:SetScript("OnEnter", function(self)
        if not self.key then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.Goals.Name(self.key), 1, 0.82, 0)
        local desc = L[DESC[self.key] or ""]
        if desc then GameTooltip:AddLine(desc, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (« Régler › », à droite de la ligne : un vrai bouton, qu'on voie qu'il se
    -- règle, 2.3.4)
    r.set = UI.Button(win.content, L.GOAL_SETTINGS, 90, SET_H, "grey")
    r.set:SetWidth(math.max(84, math.ceil(r.set:GetFontString():GetStringWidth()) + 24))
    r.set:SetScript("OnClick", function(self) Settings(self.key) end)
    rows[i] = r
    return r
end

-- (en bas, à la manette : ce que font les boutons)
local HINTS = {
    { "PADDDOWN", "GOAL_HINT_PICK" }, { "PAD1", "GOAL_HINT_FOLLOW" }, { "PAD4", "GOAL_HINT_SET" }, { "PAD2", "GOAL_HINT_CLOSE" },
}

local function Fill()
    local G = ns.Goals
    if not G then return end
    local active = G.Active()
    local keys = GP.Keys()
    local y = win.intro:GetStringHeight() + 18
    for i, key in ipairs(keys) do
        local r = Row(i)
        local cr, cg, cb = G.Color(key)
        local on = key == active
        r.key, r.set.key = key, key
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", win.content, "TOPLEFT", PAD - 6, -y)
        r.mark:Set(key)
        r.name:SetText(G.Name(key))
        if on then r.name:SetTextColor(1, 0.82, 0) else r.name:SetTextColor(1, 1, 1) end
        r.status:SetText(GP.Line(key))
        r.now:SetText(on and L.GOAL_NOW or "")
        r.now:SetTextColor(cr, cg, cb)
        r.edge:SetColorTexture(cr, cg, cb, on and 1 or 0)
        r.bg:SetColorTexture(1, 0.82, 0, on and 0.08 or 0)
        local hasSet = G.HasSettings(key)
        r.set:ClearAllPoints()
        r.set:SetPoint("TOPRIGHT", win.content, "TOPRIGHT", -PAD, -(y + math.floor((ROW_H - SET_H) / 2)))
        r.set:SetShown(hasSet)
        r:SetPoint("RIGHT", hasSet and r.set or win.content, hasSet and "LEFT" or "RIGHT", hasSet and -8 or -(PAD - 6), 0)
        r:Show()
        y = y + ROW_H
    end
    for i = #keys + 1, #rows do
        rows[i]:Hide()
        rows[i].set:Hide()
    end
    -- (2.6.0 : ton chemin, à la manette aussi : Annuler, 10 s après qu'il a été
    -- vidé ; Vider, s'il a des étapes à toi)
    -- (2.7.2 : Vider prend tout le chemin, après une question ; vidé, Reprendre)
    local Pa = ns.Path
    local cleared = Pa and Pa.Cleared and Pa.Cleared()
    local mine, goalN = 0, 0
    if Pa and Pa.ClearCounts then mine, goalN = Pa.ClearCounts() end
    local undo = cleared ~= nil and cleared.n > 0
    win.undo:SetShown(undo)
    win.resume:SetShown(not undo and Pa ~= nil and Pa.Emptied ~= nil and Pa.Emptied())
    win.clear:SetShown(not undo and mine + goalN > 0)
    for _, b in ipairs({ win.undo, win.resume, win.clear }) do
        if b:IsShown() then
            if b == win.undo then
                b:SetText(L.PATH_UNDO_N:format(cleared.n))
            elseif b == win.resume then
                b:SetText(L.LEVEL_GO_RESUME)
            else
                b:SetText(L.PATH_ALL_CLEAR:format(mine + goalN))
            end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", win.content, "TOPLEFT", PAD, -(y + 8))
            b:SetPoint("RIGHT", win.content, "RIGHT", -PAD, 0)
            y = y + 8 + b:GetHeight()
        end
    end
    -- (le module Guide décoché : pas de montée guidée, on le dit)
    local noGuide = not G.Get("level")
    win.note:ClearAllPoints()
    win.note:SetPoint("TOPLEFT", win.content, "TOPLEFT", 12, -(y + 8))
    win.note:SetPoint("RIGHT", win.content, "RIGHT", -12, 0)
    win.note:SetShown(noGuide)
    if noGuide then y = y + 8 + win.note:GetStringHeight() end
    -- (les boutons, à la manette)
    local pad = ns.PadUI()
    win.hints:SetShown(pad)
    if pad then
        win.hints:ClearAllPoints()
        win.hints:SetPoint("TOPLEFT", win.content, "TOPLEFT", 12, -(y + 10))
        y = y + 10 + 16
    end
    win:SetHeight(32 + 4 + y + 14)
end

local function Build()
    if win then return end
    -- (une fenêtre comme les autres : ni voile sur le reste de l'écran, ni clic
    -- dehors qui la ferme, 2.3.3)
    win = UI.MapWindow("MyMapIsRichGoalPicker", W, 300, L.GOAL_PICK_TITLE, nil, 8800)
    win.intro = UI.DimText(win.content, L.GOAL_PICK_INTRO)
    win.intro:SetPoint("TOPLEFT", 12, -8)
    win.intro:SetPoint("RIGHT", win.content, "RIGHT", -12, 0)
    win.intro:SetJustifyH("LEFT")
    win.note = UI.DimText(win.content, L.GOAL_NO_GUIDE, "GameFontDisableSmall")
    win.note:SetJustifyH("LEFT")
    -- (sous les objectifs : remettre ton chemin, ou le vider ; la croix y descend)
    win.undo = UI.Button(win.content, "", 200, 26, "grey")
    win.undo:SetScript("OnClick", function() if ns.Path then ns.Path.Undo() end end)
    win.undo:Hide()
    win.resume = UI.Button(win.content, "", 200, 26, "grey")
    win.resume:SetScript("OnClick", function() if ns.Path then ns.Path.Resume() end end)
    UI.Tip(win.resume, L.LEVEL_GO_RESUME, L.PATH_RESUME_TIP)
    win.resume:Hide()
    win.clear = UI.Button(win.content, "", 200, 26, "grey")
    win.clear:SetScript("OnClick", function() if ns.Path then ns.Path.AskClear() end end)
    UI.Tip(win.clear, L.PATH_CLEAR_ALL, L.PATH_CLEAR_TIP)
    win.clear:Hide()
    win.hints = CreateFrame("Frame", nil, win.content)
    win.hints:SetSize(W - 40, 16)
    local x = 0
    for _, h in ipairs(HINTS) do
        local g = UI.CreateGlyph(win.hints, 16)
        g:SetPoint("LEFT", x, 0)
        g:SetKey(h[1])
        local t = UI.Text(win.hints, "GameFontDisableSmall", L[h[2]])
        t:SetPoint("LEFT", g, "RIGHT", 4, 0)
        x = x + 16 + 4 + math.ceil(t:GetStringWidth()) + 14
    end
    win.close:SetScript("OnClick", function() win:Hide() end)
    F.RegisterWindow(win, {
        onBack = function() win:Hide() end,
        -- (Y : régler l'objectif choisi)
        onY = function(cur) Settings(cur and cur.key) end,
        yHint = "GOAL_HINT_SET",
        first = function()
            for _, r in ipairs(rows) do
                if r:IsShown() and r.key == ns.Goals.Active() then return r end
            end
            return rows[1]
        end,
    })
end

function GP.Open()
    if not (ns.db and ns.Goals) then return end
    -- (carte fermée : la fenêtre de l'addon sur Tes objectifs, 2.7.0)
    if not ns.MapShown() and ns.UI and ns.UI.ShowPage then
        ns.UI.ShowPage("goals", "home")
        return
    end
    Build()
    Fill()
    win:ClearAllPoints()
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    win:Show()
    win:Raise()
end

function GP.Shown() return win and win:IsShown() or false end

function GP.Toggle()
    if GP.Shown() then win:Hide() return end
    if not ns.MapShown() and ns.GoalsHome and ns.GoalsHome.Toggle then
        ns.GoalsHome.Toggle()
        return
    end
    GP.Open()
end

-- (l'objectif changé ailleurs pendant qu'elle est ouverte : elle suit ; son
-- état en direct aussi, le chemin ou le journal changés)
for _, e in ipairs({ "GOAL", "GOAL_STEPS", "MODULES", "QUESTS_CHANGED", "PATH", "TRAVEL", "PATH_CLEARED" }) do
    ns.On(e, function() if GP.Shown() then Fill() end end)
end
