-- L'itinéraire sur la minimap : des points le long du trajet qui reste, à
-- partir du joueur (la marche le long des routes, les vols, les bateaux), et
-- la destination, posée au bord quand elle est hors de vue.
-- Le placement est celui de HereBeDragons (Questie, GatherMate...) : le
-- rayon de vue de la minimap en yards (C_Minimap.GetViewRadius, sinon la
-- table de son zoom), la rotation quand la minimap tourne (rotateMinimap,
-- GetPlayerFacing) et sa forme (GetMinimapShape : ronde ou carrée).
-- Rien n'est écrit dans la minimap du jeu : nos points sont sur un cadre à
-- nous, posé par-dessus (même place, même strate, un peu plus haut).
local _, root = ...
local ns = root.Plus
local Pl = ns.TravelPlanner
local R = ns.TravelRoute

local MM = {}
ns.TravelMinimap = MM

local EVERY = 0.05           -- s entre deux mises à jour
local MAX_DOTS = 160
local DOT = 5                -- px
local GOAL_SIZE = 16         -- px
local EDGE = 0.92            -- (les points s'arrêtent un peu avant le bord)
local SPACING = 1 / 11       -- l'écart entre deux points, en part du rayon de vue
local COLORS = {
    walk = { 1, 0.82, 0.25 },
    flight = { 0.95, 0.78, 0.35 },
    boat = { 0.35, 0.62, 1 },
    zeppelin = { 1, 0.38, 0.32 },
    portal = { 0.75, 0.45, 1 },
    tram = { 0.65, 0.72, 0.8 },
    teleport = { 0.45, 0.85, 1 },
}
-- (le diamètre de la vue, en yards, à chaque zoom : HereBeDragons)
local VIEW = {
    outdoor = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 },
    indoor = { [0] = 300, 240, 180, 120, 80, 50 },
}

local STILL = 1              -- yards : moins que ça (un tiers de px), les points ne bougent pas

local frame, goal, goalShadow
local dots, shadows = {}, {}
local lastView, drawn = {}, {} -- (la vue et le trajet de la dernière mise à jour : MM.Moved)

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Look(tex, atlas, texture)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        tex:SetAtlas(atlas)
    else
        tex:SetTexture(texture)
    end
end

local function Build()
    local mm = _G.Minimap
    if frame or not mm then return frame end
    frame = CreateFrame("Frame", nil, UIParent)
    frame:SetAllPoints(mm)
    frame:EnableMouse(false)
    frame:Hide()
    goalShadow = frame:CreateTexture(nil, "OVERLAY", nil, 6)
    goal = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    Look(goalShadow, "Waypoint-MapPin-Untracked", "Interface\\Minimap\\Ping\\ping5")
    Look(goal, "Waypoint-MapPin-Untracked", "Interface\\Minimap\\Ping\\ping5")
    goalShadow:SetVertexColor(0, 0, 0, 0.7)
    goal:SetVertexColor(1, 0.85, 0.3)
    return frame
end

local function Dot(i)
    local d = dots[i]
    if not d then
        shadows[i] = frame:CreateTexture(nil, "OVERLAY", nil, 2)
        d = frame:CreateTexture(nil, "OVERLAY", nil, 3)
        Look(shadows[i], "WhiteCircle-RaidBlips", "Interface\\Buttons\\WHITE8X8")
        Look(d, "WhiteCircle-RaidBlips", "Interface\\Buttons\\WHITE8X8")
        shadows[i]:SetVertexColor(0, 0, 0, 0.75)
        shadows[i]:SetSize(DOT + 2, DOT + 2)
        d:SetSize(DOT, DOT)
        dots[i] = d
    end
    return d, shadows[i]
end

local function HideFrom(n)
    for i = n, #dots do
        dots[i]:Hide()
        shadows[i]:Hide()
    end
end

-- Le rayon de vue de la minimap, en yards
-- (un réglage du jeu : C_CVar d'abord, le global ensuite, comme ailleurs)
local function CVar(name)
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    if not get then return nil end
    local ok, v = pcall(get, name)
    return ok and Plain(v) or nil
end

local function ViewRadius(mm)
    if C_Minimap and C_Minimap.GetViewRadius then
        local ok, r = pcall(C_Minimap.GetViewRadius)
        r = ok and Plain(r) or nil
        if type(r) == "number" and r > 0 then return r end
    end
    local zoom = mm:GetZoom() or 0
    local outdoor = tonumber(CVar("minimapZoom")) == zoom
    local list = outdoor and VIEW.outdoor or VIEW.indoor
    return (list[zoom] or VIEW.outdoor[0]) / 2
end

-- La vue de la minimap en ce moment (nil : cachée, ou ta place inconnue) :
-- here (ta place), radius (yards), scale (px par yard), limit (un peu avant
-- le bord), square, View(x, y) (un point du monde vu sur la minimap, en yards
-- vers l'est et le nord) et Inside(sx, sy). Aussi pour les quêtes sur la
-- minimap (Layers/QuestMinimap.lua). on : le cadre où l'on dessine (posé sur la
-- minimap : ses px à lui)
-- (1.6.1) Une vue gardée par cadre et remise à jour à chaque appel : pas de
-- table ni de fonction neuves dix fois par seconde. Elle ne sert que le temps
-- d'une mise à jour.
local viewers = {}

local function NewViewer()
    local v = {}
    function v.View(x, y)
        local e, n = v.py - y, x - v.px
        if v.facing then return e * v.cos + n * v.sin, n * v.cos - e * v.sin end
        return e, n
    end
    function v.Inside(sx, sy)
        local limit = v.limit
        if v.square then return math.abs(sx) <= limit and math.abs(sy) <= limit end
        return sx * sx + sy * sy <= limit * limit
    end
    return v
end

function MM.Viewer(on)
    local mm = _G.Minimap
    if not (mm and mm:IsVisible()) then return end
    local here = Pl.PlayerPoint()
    local rotate = CVar("rotateMinimap") == "1"
    local facing = rotate and GetPlayerFacing and Plain(GetPlayerFacing()) or nil
    if not here or (rotate and not facing) then return end
    local radius = ViewRadius(mm)
    local half = (on or mm):GetWidth() / 2
    if not (radius and radius > 0 and half > 0) then return end
    local v = viewers[on or mm]
    if not v then
        v = NewViewer()
        viewers[on or mm] = v
    end
    v.here, v.radius, v.scale, v.limit = here, radius, half / radius, radius * EDGE
    v.square = GetMinimapShape and GetMinimapShape() == "SQUARE"
    v.px, v.py, v.facing = here.x, here.y, facing
    v.sin, v.cos = 0, 1
    if facing then v.sin, v.cos = math.sin(facing), math.cos(facing) end
    return v
end

-- La vue a-t-elle changé depuis la dernière fois (last : une table à soi,
-- remise à jour) ? Bougé de plus de `yards`, tourné, zoomé, changé de
-- continent ou de forme
function MM.Moved(last, v, yards)
    local moved = last.cont ~= v.here.cont or last.radius ~= v.radius or last.scale ~= v.scale
        or last.square ~= v.square or last.facing ~= v.facing
        or (last.px - v.px) ^ 2 + (last.py - v.py) ^ 2 >= yards * yards
    if moved then
        last.cont, last.radius, last.scale, last.square, last.facing = v.here.cont, v.radius, v.scale, v.square, v.facing
        last.px, last.py = v.px, v.py
    end
    return moved
end

-- Un point du monde (u, v) vers les yards d'un continent du jeu : la projection
-- est linéaire (Map/Coords.lua : FromYards), inversée une fois par appel
-- (les icônes de la minimap : Layers/QuestMinimap.lua, MyMapIsRich_Gathering/GatherMinimap.lua)
function MM.Projector(cont)
    local K = ns.Map.Coords
    local x0, y0 = K.FromYards(cont, 0, 0)
    local x1, y1 = K.FromYards(cont, 1000, 0)
    local x2, y2 = K.FromYards(cont, 0, 1000)
    if not (x0 and x1 and x2) then return end
    local ax, ay, bx, by = (x1 - x0) / 1000, (y1 - y0) / 1000, (x2 - x0) / 1000, (y2 - y0) / 1000
    local det = ax * by - bx * ay
    if det == 0 then return end
    return function(u, v)
        local du, dv = u - x0, v - y0
        return (du * by - bx * dv) / det, (ax * dv - du * ay) / det
    end
end

-- La case (de cell yards de côté) d'un point en yards : la clé où il est rangé
function MM.CellOf(x, y, cell)
    return (math.floor(x / cell) + 1000) * 4096 + math.floor(y / cell) + 1000
end

local function Update()
    local mm = _G.Minimap
    local T = ns.Travel
    local plan, index, proj, target
    if T and ns.db and ns.db.options.travel and ns.db.options.travelMinimap then
        plan, index, proj, target = T.Live()
    end
    local viewer = plan and Build() and MM.Viewer(frame)
    if not viewer then
        if frame then frame:Hide() end
        lastView.cont = nil
        return
    end
    -- (1.6.1 : rien à refaire si tu n'as pas bougé ni tourné, et que le trajet,
    -- son étape et le tracé de celle-ci sont les mêmes)
    local leg = plan.legs[index]
    local geom = leg and R.Geometry(leg)
    local moved = MM.Moved(lastView, viewer, STILL)
    if not moved and frame:IsShown() and drawn.plan == plan and drawn.index == index and drawn.target == target
        and drawn.geom == geom and drawn.refined == (leg and leg.refined) then
        return
    end
    drawn.plan, drawn.index, drawn.target, drawn.geom, drawn.refined = plan, index, target, geom, leg and leg.refined
    frame:SetFrameStrata(mm:GetFrameStrata())
    frame:SetFrameLevel(mm:GetFrameLevel() + 8)
    frame:Show()
    local here, radius, scale, limit, square = viewer.here, viewer.radius, viewer.scale, viewer.limit, viewer.square
    local px, py, cont = here.x, here.y, here.cont
    local View, Inside = viewer.View, viewer.Inside

    local count = 0
    local step = radius * SPACING
    local far = radius * 1.5
    local estimate = false       -- (l'étape tracée : une marche estimée, ses points pâles)
    -- (des points tous les `step` yards le long d'un tracé)
    local function Trail(pts, first, color)
        local carry = 0
        for i = first, #pts - 1 do
            local a, b = pts[i], pts[i + 1]
            local dx, dy = b.x - a.x, b.y - a.y
            local len = math.sqrt(dx * dx + dy * dy)
            local ax, ay = a.x - px, a.y - py
            local bx, by = b.x - px, b.y - py
            -- (un segment loin de la vue : rien à poser)
            if math.min(ax * ax + ay * ay, bx * bx + by * by) > (far + len) * (far + len) then
                carry = 0
            else
                local at = carry
                while at <= len and count < MAX_DOTS do
                    local f = len > 0 and at / len or 0
                    local sx, sy = View(a.x + dx * f, a.y + dy * f)
                    if Inside(sx, sy) then
                        count = count + 1
                        local d, s = Dot(count)
                        d:ClearAllPoints()
                        d:SetPoint("CENTER", frame, "CENTER", sx * scale, sy * scale)
                        s:ClearAllPoints()
                        s:SetPoint("CENTER", d, "CENTER")
                        d:SetVertexColor(color[1], color[2], color[3], estimate and 0.4 or 1)
                        d:Show()
                        s:Show()
                    end
                    at = at + step
                end
                carry = at - len
            end
        end
    end

    for i = index, #plan.legs do
        local leg = plan.legs[i]
        local geom = R.Geometry(leg)
        -- (un portail, un tram : pas de chemin au sol entre ses deux bouts)
        if geom and leg.from.cont == cont and leg.kind ~= "portal" and leg.kind ~= "tram"
            and leg.kind ~= "teleport" then
            local color = COLORS[leg.kind] or COLORS.walk
            -- (une marche que la grille n'a pas encore précisée : une estimation, pâle)
            estimate = leg.kind == "walk" and leg.refined ~= true
            if i == index and proj and leg.kind == "walk" and proj.j < #geom then
                -- (l'étape en cours : du joueur, il rejoint le tracé en biais un peu
                -- plus loin que son point le plus proche, puis la suite : Route.Rejoin)
                Trail(R.Rejoin(geom, { j = proj.j, x = proj.x, y = proj.y, px = px, py = py }), 1, color)
            else
                Trail(geom, 1, color)
            end
        end
    end
    HideFrom(count + 1)

    -- (la destination : à sa place, ou au bord dans sa direction)
    if target and target.cont == cont then
        local sx, sy = View(target.x, target.y)
        local size = GOAL_SIZE
        if not Inside(sx, sy) then
            local k = square and limit / math.max(math.abs(sx), math.abs(sy))
                or limit / math.sqrt(sx * sx + sy * sy)
            sx, sy, size = sx * k, sy * k, GOAL_SIZE * 0.8
        end
        goal:ClearAllPoints()
        goal:SetPoint("CENTER", frame, "CENTER", sx * scale, sy * scale)
        goal:SetSize(size, size)
        goalShadow:ClearAllPoints()
        goalShadow:SetPoint("CENTER", goal, "CENTER", 0, -1)
        goalShadow:SetSize(size + 3, size + 3)
        goal:Show()
        goalShadow:Show()
    else
        goal:Hide()
        goalShadow:Hide()
    end
end

local driver = CreateFrame("Frame")
driver:Hide()
local wait = 0
driver:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = EVERY
    local ok, err = pcall(Update)
    if not ok then
        driver:Hide()
        if frame then frame:Hide() end
        if geterrorhandler then geterrorhandler()(err) end
    end
end)

-- (actif pendant un itinéraire seulement)
local function Refresh()
    local on = ns.Travel and ns.Travel.Active() and ns.db and ns.db.options.travelMinimap
    driver:SetShown(on and true or false)
    if not on and frame then frame:Hide() end
end
ns.On("TRAVEL", Refresh)
ns.On("OPTIONS", Refresh)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(driver, "OnUpdate", "Travel/Minimap")
