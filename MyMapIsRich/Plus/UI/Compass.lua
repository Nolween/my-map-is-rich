-- La Boussole (1.11.0, la 2.0) : en jeu, une petite bande à la charte avec
-- une flèche qui montre la direction de ce que tu suis, par rapport à là où
-- tu regardes (verte dans l'axe), une ligne de texte et la distance. Elle
-- remplace la flèche GPS du panneau de trajet (même réglage : travelArrow,
-- « Boussole », onglet Trajets). Ses états, du plus pressant au moins :
--   en combat         la flèche seule, sans texte (la bande se réduit)
--   étape faite       une coche, « Étape faite », 2 s après une arrivée
--   nouvel objectif   « Nouvel objectif : … » à sa couleur, 3 s (Goals/Goals.lua)
--   destination du    un membre du groupe te propose un lieu (Travel/Share.lua) :
--   groupe            son nom ; la carte ouverte, sa fenêtre répond (A, View, B)
--   en route          un trajet vers une étape de ton chemin : son nom, le
--                     temps qu'il reste ; à la couleur de ton objectif (tes
--                     étapes en blanc)
--   itinéraire hors   un trajet lancé à la main, hors du chemin : en bleu
--   du chemin
--   sur place         la prochaine étape du chemin est là : son nom, sans flèche
--   hors du chemin    une étape du chemin, sans trajet en cours : la flèche
--                     droit vers elle, sa distance
--   quêtes suivies    en quêtes libres, sans chemin : la quête suivie la plus
--                     proche (Quests/Where.lua)
-- Rien à suivre : cachée. La carte plein écran la cache aussi. On la glisse à
-- la souris (hors de la carte) ; /mmir boussole la remet à sa place.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local CO = {}
ns.Compass = CO

local DISC = 52
local WIDTH = 280
local HEIGHT = 60
local HERE = 25                  -- yd : l'étape est « sur place »
local EVERY = 0.05               -- s : la flèche (20 fois par seconde, comme la flèche du panneau de trajet)
local STATE_EVERY = 0.5          -- s : ce qu'elle montre
local ON_COURSE = math.rad(15)   -- d'aussi près dans l'axe : verte
local DEFAULT_POS = { "TOP", 0, -110 }
local HAND = { 0.95, 0.93, 0.88 }
local BLUE = { 0.56, 0.72, 1 }   -- #8fb8ff : un itinéraire hors du chemin (la spécification de la 2.0)
local GOLD = { 1, 0.82, 0 }
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"

local frame
local state                      -- ce qu'elle montre : { kind, title, sub, target, color }
local flash                      -- un état de quelques secondes : { kind, title, sub, color, untilT }
local aimed = {}

local function Opt() return ns.db and ns.db.options or {} end

local function Facing()
    if not GetPlayerFacing then return end
    local ok, f = pcall(GetPlayerFacing)
    if not ok or type(f) ~= "number" or (issecretvalue and issecretvalue(f)) then return end
    return f
end

local function Dist(a, b)
    if not (a and b and a.cont == b.cont and a.x and b.x) then return end
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

local function Yards(d) return ns.RouteHud and ns.RouteHud.Yards and ns.RouteHud.Yards(d) or tostring(math.floor(d)) end
local function Duration(s) return ns.RouteHud and ns.RouteHud.Duration and ns.RouteHud.Duration(s) or "" end

---------------------------------------------------------------------------
-- La place
---------------------------------------------------------------------------
local function Place()
    if not frame then return end
    local p = ns.db and ns.db.compassPos or DEFAULT_POS
    frame:ClearAllPoints()
    frame:SetPoint(p[1] or "TOP", UIParent, p[1] or "TOP", p[2] or 0, p[3] or -110)
end

function CO.ResetPosition()
    if ns.db then ns.db.compassPos = nil end
    Place()
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
local function Build()
    if frame then return end
    local f = UI.Overlay(UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetSize(WIDTH, HEIGHT)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not ns.MapShown() then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, _, x, y = self:GetPoint(1)
        if ns.db then ns.db.compassPos = { point, x, y } end
    end)
    -- (la flèche : un disque sombre au liseré du panneau, un cran doré en
    -- haut pour « devant toi », la flèche de l'addon, Media/Arrow.tga)
    local a = CreateFrame("Frame", nil, f)
    a:SetSize(DISC, DISC)
    a:SetPoint("LEFT", 4, 0)
    UI.Fill(UI.Disc(a, DISC, "BACKGROUND", 0), "panelEdge", 1)
    UI.Fade(UI.Disc(a, DISC - 2, "BACKGROUND", 1), "VERTICAL", "panelBottom", 0.95, "panelTop", 0.95)
    a.notch = a:CreateTexture(nil, "BORDER")
    a.notch:SetSize(2, 5)
    a.notch:SetPoint("TOP", 0, -3)
    UI.Fill(a.notch, "goldDim", 1)
    a.tex = a:CreateTexture(nil, "ARTWORK")
    a.tex:SetSize(DISC - 12, DISC - 12)
    a.tex:SetPoint("CENTER")
    a.tex:SetTexture("Interface\\AddOns\\MyMapIsRich\\Media\\Arrow")
    a.icon = a:CreateTexture(nil, "ARTWORK", nil, 1)
    a.icon:SetSize(DISC - 24, DISC - 24)
    a.icon:SetPoint("CENTER")
    a.icon:Hide()
    f.arrow = a
    -- (le texte : le nom en couleur, la distance et le temps en gris)
    f.title = UI.Text(f, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", a, "TOPRIGHT", 8, -10)
    f.title:SetPoint("RIGHT", -10, 0)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    f.sub = UI.DimText(f, nil, "GameFontHighlightSmall")
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.sub:SetPoint("RIGHT", -10, 0)
    f.sub:SetJustifyH("LEFT")
    f.sub:SetWordWrap(false)
    f:Hide()
    frame = f
    Place()
end

---------------------------------------------------------------------------
-- Ce qu'elle montre
---------------------------------------------------------------------------
local function GoalColor(key)
    if ns.Goals and ns.Goals.Get(key) then return { ns.Goals.Color(key) } end
    return GOLD
end

-- La couleur d'un trajet : celle de l'étape du chemin qu'il suit
local function TravelColor(goal)
    if goal.path == "hand" then return HAND end
    if goal.path == "goal" then return GoalColor(ns.Goals and ns.Goals.Active()) end
    return BLUE
end

-- En quêtes libres, la quête suivie la plus proche (au plus 8 regardées)
local function NearestWatched(here)
    local Q = ns.Quests
    if not (Q and Q.Log and Q.Where and here) then return end
    local best, bestD, n = nil, math.huge, 0
    for id, q in pairs(Q.Log.Quests()) do
        if n >= 8 then break end
        if Q.Log.IsWatched(id, q.index) then
            n = n + 1
            local p = Q.Where.Point(id)
            local d = p and Dist(here, p)
            if d and d < bestD then best, bestD = { id = id, title = q.title, point = p }, d end
        end
    end
    if best then best.dist = bestD end
    return best
end

local function Compute()
    if flash and GetTime() < flash.untilT then return flash end
    flash = nil
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    -- (une destination du groupe, en attente de réponse)
    local share = ns.TravelShare and ns.TravelShare.Pending and ns.TravelShare.Pending()
    if share then
        return { kind = "group", title = share.name or "", sub = L.COMPASS_GROUP:format(share.colored or share.from or "?"),
            target = share.goal, color = GOLD }
    end
    -- (un trajet en cours)
    local T = ns.Travel
    local st = T and T.Status()
    if st then
        local g = st.goal
        local off = g.path ~= "hand" and g.path ~= "goal" and not g.corpse
        return { kind = off and "off" or "route", title = T.GoalName(g),
            sub = st.remaining and Duration(st.remaining) or "", target = T.Target(),
            color = g.corpse and HAND or TravelColor(g) }
    end
    -- (la prochaine étape du chemin, sans trajet)
    local step = ns.Path and ns.Path.Steps()[1]
    if step and step.point then
        local d = Dist(here, step.point)
        local color = (step.source == "hand" or step.source == "travel") and HAND or GoalColor(step.source)
        if d and d <= HERE then
            return { kind = "here", title = step.label or "", sub = L.COMPASS_HERE, color = color }
        end
        return { kind = "path", title = step.label or "", target = step.point, color = color,
            sub = d and (Yards(d) .. " · " .. L.COMPASS_NO_ROUTE) or L.COMPASS_NO_ROUTE }
    end
    -- (quêtes libres : la suivie la plus proche)
    if ns.Goals and ns.Goals.Active() == "free" then
        local w = NearestWatched(here)
        if w then
            return { kind = "watched", title = w.title or "", target = w.point, color = GOLD,
                sub = Yards(w.dist) .. " · " .. L.COMPASS_WATCHED }
        end
    end
end

local function Wanted()
    if not (ns.db and ns.Ready and ns.Ready()) or ns.Conflict() then return false end
    if Opt().travelArrow == false then return false end
    if ns.MapShown() and ns.FullMap() then return false end
    return true
end

function CO.Refresh()
    if not Wanted() then
        if frame then frame:Hide() end
        state = nil
        return
    end
    state = Compute()
    if not state then
        if frame then frame:Hide() end
        return
    end
    Build()
    local f = frame
    local combat = InCombatLockdown()
    -- (en combat : la flèche seule)
    f:SetWidth(combat and DISC + 8 or WIDTH)
    f.title:SetShown(not combat)
    f.sub:SetShown(not combat)
    local c = state.color or GOLD
    f.title:SetText(state.title or "")
    f.title:SetTextColor(c[1], c[2], c[3])
    f.sub:SetText(state.sub or "")
    -- (sans cible : une icône au centre du disque, pas de flèche)
    local icon = (state.kind == "here" or state.kind == "done") and CHECK or nil
    f.arrow.icon:SetShown(icon ~= nil)
    if icon then f.arrow.icon:SetTexture(icon) end
    f.arrow.tex:SetShown(state.target ~= nil)
    aimed.target = nil
    f:Show()
end

-- La flèche, 20 fois par seconde : la direction de la cible, par rapport à
-- là où regarde le personnage. Les points du monde (Pl.WorldOf) : x vers le
-- nord, y vers l'ouest ; l'angle depuis le nord, dans le sens inverse des
-- aiguilles d'une montre, comme GetPlayerFacing
local function Turn()
    local a = frame and frame.arrow
    local target = state and state.target
    if not (a and target and a.tex:IsShown()) then return end
    local here = ns.TravelPlanner.PlayerPoint()
    local facing = here and Facing()
    -- (une téléportation : rien à suivre, le bouton de voyage la lance)
    local leg
    if state.kind == "route" or state.kind == "off" then
        local plan, index = ns.Travel.Live()
        leg = plan and plan.legs[index]
    end
    if not (facing and here.cont == target.cont) or (leg and leg.kind == "teleport") then
        a.tex:SetAlpha(0.25)
        return
    end
    local north, west = target.x - here.x, target.y - here.y
    if north * north + west * west < 1 then return end
    if aimed.target == target and aimed.facing == facing and aimed.cont == here.cont
        and (aimed.x - here.x) ^ 2 + (aimed.y - here.y) ^ 2 < 0.25 and a.tex:GetAlpha() > 0.99 then
        return
    end
    aimed.target, aimed.facing, aimed.cont, aimed.x, aimed.y = target, facing, here.cont, here.x, here.y
    local turn = math.atan2(west, north) - facing
    a.tex:SetRotation(turn)
    local off = math.abs((turn + math.pi) % (2 * math.pi) - math.pi)
    local c = state.color or GOLD
    if off <= ON_COURSE then a.tex:SetVertexColor(0.35, 1, 0.35) else a.tex:SetVertexColor(c[1], c[2], c[3]) end
    a.tex:SetAlpha(1)
end

local ticker = CreateFrame("Frame")
local turnWait, stateWait = 0, 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    stateWait = stateWait - elapsed
    if stateWait <= 0 then
        stateWait = STATE_EVERY
        CO.Refresh()
    end
    if not (frame and frame:IsShown()) then return end
    turnWait = turnWait - elapsed
    if turnWait > 0 then return end
    turnWait = EVERY
    -- (le trajet a changé de cible depuis le dernier état : la suivre tout de suite)
    if state and (state.kind == "route" or state.kind == "off") and ns.Travel and ns.Travel.Target() then
        state.target = ns.Travel.Target()
    end
    Turn()
end)

-- (quelques secondes : une étape faite, un nouvel objectif)
local function Flash(kind, title, sub, color, secs)
    flash = { kind = kind, title = title, sub = sub, color = color, untilT = GetTime() + secs }
    CO.Refresh()
end

ns.On("TRAVEL_ARRIVED", function(goal)
    if goal and not goal.corpse then Flash("done", L.COMPASS_DONE, ns.Travel.GoalName(goal), { 0.35, 1, 0.35 }, 2) end
end)
ns.On("GOAL", function(key)
    if not ns.Goals then return end
    local step = ns.Path and ns.Path.Steps()[1]
    Flash("goal", L.COMPASS_NEW_GOAL:format(ns.Goals.Name(key)), step and step.label or "", GoalColor(key), 3)
end)
for _, e in ipairs({ "TRAVEL", "PATH", "OPTIONS", "MAP_SHOW", "MAP_HIDE", "MAP_SIZE" }) do
    ns.On(e, function() stateWait = 0 end)
end
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function() stateWait = 0 end)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(ticker, "OnUpdate", "UI/Compass")
