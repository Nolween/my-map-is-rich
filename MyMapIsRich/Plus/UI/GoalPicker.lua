-- Les objectifs (1.10.0) : leur signe, leur liste et ce qu'on lit sous chacun,
-- pour la colonne de la fenêtre de l'addon (UI/MainFrame.lua), la visite et le
-- tutoriel. Choisir un objectif se fait dans cette fenêtre, qui s'ouvre aussi
-- par-dessus la carte (3.6.0 : un par un dans sa colonne de gauche).
--   GP.Mark     le signe d'un objectif dans un rond à sa couleur
--   GP.Keys     les objectifs proposés, dans l'ordre de Goals.ORDER
--   GP.Line     où il t'emmène (« D'abord : Tuer · Voleurs défias · 190 m »)
--   GP.Open, GP.Toggle  cette fenêtre sur ton objectif, carte ouverte ou fermée : « Objectif »
--               en haut du panneau de la carte (LT), le bouton du suivi, le
--               raccourci MYMAPISRICH_GOAL. Avant la 2.8.0, carte ouverte, ils
--               ouvraient ici une petite fenêtre à part (« Tes objectifs » sur la
--               carte) : partie, il n'y a plus qu'un endroit pour choisir.
-- Sans le module Guide, la montée guidée n'y est pas (la colonne le dit).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local GP = {}
ns.GoalPicker = GP

local ARROW = "Interface\\AddOns\\MyMapIsRich\\Media\\Arrow"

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
    -- (la coche de la Complétion des quêtes, à sa couleur ; la police n'a pas « ✓ »)
    m.check = m:CreateTexture(nil, "OVERLAY")
    m.check:SetSize(math.floor(size * 0.6), math.floor(size * 0.6))
    m.check:SetPoint("CENTER")
    m.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    if m.check.SetDesaturated then m.check:SetDesaturated(true) end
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
        self.check:SetShown(glyph == "check")
        self.check:SetVertexColor(r, g, b, 1)
        local text = glyph ~= "arrow" and glyph ~= "diamond" and glyph ~= "up" and glyph ~= "check"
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
    -- (le joueur, 28 décembre 2026) Le trajet y va déjà : le temps de son
    -- itinéraire, vols, tram et bateaux compris, plutôt que la ligne droite
    local T = ns.Travel
    local goal = T and T.Goal and T.Goal()
    local left = point and goal and goal.x == point.x and goal.y == point.y and T.Remaining and T.Remaining()
    if left and ns.RouteHud then
        label = label .. ns.SEP .. ns.RouteHud.Duration(left)
    elseif here and point and point.cont == here.cont and point.x and ns.RouteHud then
        local d = math.sqrt((here.x - point.x) ^ 2 + (here.y - point.y) ^ 2)
        label = label .. ns.SEP .. ns.RouteHud.Yards(d)
    elseif point and Pl then
        local zone = Pl.ZoneName(point)
        if zone then label = label .. ns.SEP .. zone end
    end
    return L.GOAL_GO_TO:format(label)
end

-- La fenêtre de l'addon sur ton objectif (par-dessus la carte si elle est ouverte)
function GP.Open()
    if not (ns.db and ns.Goals) then return end
    if ns.GoalsHome and ns.GoalsHome.Show then ns.GoalsHome.Show() end
end

-- (un second appui la referme)
function GP.Toggle()
    if not (ns.db and ns.Goals) then return end
    if ns.GoalsHome and ns.GoalsHome.Toggle then ns.GoalsHome.Toggle() end
end
