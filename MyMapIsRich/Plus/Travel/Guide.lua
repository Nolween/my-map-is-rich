-- Le suivi d'un itinéraire (ns.Travel) : R3 sur la carte le lance vers le
-- point sous le curseur (Pad/MapNav.lua), R3 sur sa destination l'annule.
-- L'étape en cours pose le waypoint du jeu (sa flèche) au bout de l'étape :
-- le maître de vol, le quai, puis la destination ; pendant une marche qui
-- suit les routes, un peu devant toi sur le tracé. Il passe par OpenMap
-- (mod.TrackPoint : le waypoint de Blizzard, ou le sien, et TomTom) ; rien
-- n'est écrit dans la carte de Blizzard.
-- Toutes les secondes, pendant un trajet : le joueur arrivé au bout d'une
-- étape (ou d'une étape plus loin), on passe à la suivante. En vol, on
-- attend l'atterrissage (le temps qu'il reste est suivi, et une alerte
-- sonne avant). À la destination : un message, et la destination suivante
-- de la file, s'il y en a une.
-- Chaque étape, l'arrivée et la sortie du chemin font vibrer la manette
-- (Pad/Rumble.lua) et sonnent (réglages Vibrations et Sons).
-- La file : d'autres destinations après celle-ci, rangées dans l'ordre le
-- plus court (le plus proche d'abord, puis 2-opt) ; l'onglet File du
-- navigateur de lieux les montre (UI/Places.lua).
-- En fantôme : un itinéraire à pied jusqu'au corps ; le trajet d'avant
-- reprend après la résurrection.
-- La destination et la file sont gardées par personnage
-- (MyMapIsRichPlusCharDB.travel, travelQueue ; avant la 3.6.5 dans
-- MyMapIsRichPlusDB, sous « Nom-Royaume ») : après un /reload, le trajet est
-- recalculé depuis où tu es.
-- Le style de marche (Planner.Style) : celui choisi dans la fiche d'un point
-- (goal.style) suit l'itinéraire, ses recalculs et le /reload ; sans choix,
-- l'itinéraire prend le réglage, et le changer le recalcule (T.Restyle).
local _, root = ...
local ns = root.Plus
local L = ns.L
local G = ns.TravelGraph
local Pl = ns.TravelPlanner
local R = ns.TravelRoute

local T = {}
ns.Travel = T

local REACH = { walk = 30, flight = 90, boat = 70, zeppelin = 70, portal = 40, tram = 40, teleport = 80 }   -- yd : arrivé au bout d'une étape
local GOAL_REACH = 25        -- yd : arrivé à la destination
local CORPSE_REACH = 20      -- yd : arrivé près du corps
local CURSOR_ON_GOAL = 24    -- px : le curseur sur la destination (R3 l'annule)
local TICK = 1               -- s
local RESUME_DELAY = 3       -- s après la connexion
local OFF_ROUTE = 150        -- yd : plus loin du chemin d'une marche, on en est sorti...
local OFF_TICKS = 3          -- ... pendant autant de secondes de suite : recalculé
local REPLAN_GAP = 10        -- s entre deux recalculs...
local REPLAN_MAX = 60        -- ... doublé à chaque recalcul tant que tu restes loin du chemin, jusque-là (1.7.0)
local DRIFT = 40             -- yd : à côté du chemin d'une marche (tu coupes tout droit)...
local DRIFT_TICKS = 3        -- ... pendant autant de secondes de suite : la marche est recherchée de nouveau...
local DRIFT_GAP = 8          -- ... au plus toutes les autant de secondes
local REJOIN = 200           -- yd (1.7.0) : seul le bout jusqu'au tracé, autant devant toi, est recherché...
local REJOIN_LIMIT = 30000   -- ... en examinant autant de nœuds au plus (~0,3 s de calcul)...
local REJOIN_PAUSE = 30      -- ... et après un échec, plus de recherche pendant autant de secondes
local rejoinAfter = 0
local STAY = 20              -- s : un recalcul ne change de chemin (d'autres vols, bateaux,
                             -- téléportations) que s'il fait gagner au moins autant (comme Polestar)
local LAND_WARN = 10         -- s avant l'atterrissage d'un vol : l'alerte
local NEXT_DELAY = 1.5       -- s entre l'arrivée et la destination suivante de la file
local QUEUE_MAX = 20
local lastReplan = -REPLAN_GAP
local replanGap = REPLAN_GAP
local lastDrift = -DRIFT_GAP

local state                  -- { plan, index, goal, taxi }
local lastWaypoint           -- { mapID, x, y } : le waypoint posé par nous
local aimPending = false     -- à poser à la fin du combat
local lastPlan               -- le dernier calcul (pour /mmir trajet)
local queue = {}             -- les destinations suivantes
local stash                  -- la destination d'avant la mort (reprise à la résurrection)
-- (3.6.6) Ce qui attend que le jeu dise de nouveau où tu es (en donjon, il ne
-- le dit pas) : { goal } une destination, { } la suite de la file ; nil : rien
local waiting

---------------------------------------------------------------------------
-- Les textes
---------------------------------------------------------------------------
local function Zone(point)
    return Pl.ZoneName(point) or L.TRAVEL_DEST
end

local function NodeName(n)
    if n.kind == "flight" then
        -- (pas encore appris : on lui parle en arrivant, puis on s'envole)
        return (n.known == false and L.TRAVEL_FM_NEW or L.TRAVEL_FM):format(n.name or "?")
    end
    if n.kind == "dock" then return L.TRAVEL_DOCK:format(Zone(n)) end
    if n.kind == "passage" then
        return (n.passage == "tram" and L.TRAVEL_TRAM or L.TRAVEL_PORTAL):format(Zone(n))
    end
    if n.kind == "goal" then
        if n.corpse then return L.TRAVEL_CORPSE_DEST end
        -- (une quête : son titre ; un lieu, un PNJ : son nom)
        if n.title then return L.TRAVEL_QUEST_DEST:format(n.title) end
        if n.name then return n.name end
        return L.TRAVEL_DEST_IN:format(Zone(n))
    end
    return Zone(n)
end

-- Ce qu'il faut faire pendant une étape : « Va au maître de vol (Hurlevent) »
function T.LegText(leg)
    local to = leg.to
    if leg.kind == "flight" then return L.TRAVEL_LEG_FLIGHT:format(to.name or "?") end
    if leg.kind == "boat" then return L.TRAVEL_LEG_BOAT:format(Zone(to)) end
    if leg.kind == "zeppelin" then return L.TRAVEL_LEG_ZEPPELIN:format(Zone(to)) end
    if leg.kind == "portal" then return L.TRAVEL_LEG_PORTAL:format(Zone(to)) end
    if leg.kind == "tram" then return L.TRAVEL_LEG_TRAM:format(Zone(to)) end
    if leg.kind == "teleport" then return L.TRAVEL_LEG_TELEPORT:format(to.name or "?") end
    return L.TRAVEL_LEG_WALK:format(NodeName(to))
end

-- Le nom court d'une destination (la Boussole, la file) : son nom,
-- le titre de sa quête, sinon sa zone
function T.GoalName(goal)
    if not goal then return "" end
    if goal.corpse then return L.TRAVEL_CORPSE_NAME end
    if goal.name then return goal.name end
    if goal.title then return L.TRAVEL_QUEST_SHORT:format(goal.title) end
    return Zone(goal)
end

function T.ZoneOf(point) return Pl.ZoneName(point) end

---------------------------------------------------------------------------
-- Les retours : la manette vibre, un son (réglages)
---------------------------------------------------------------------------
local SOUNDS = {
    step = { "MAP_PING", 3175 },
    arrive = { "READY_CHECK", 8960 },
    off = { "IG_MAINMENU_OPTION_CHECKBOX_OFF", 857 },
    land = { "MAP_PING", 3175 },
}

-- Un message de suivi (une étape, l'arrivée...) : seulement sans la Boussole,
-- qui dit déjà l'étape (UI/Compass.lua) ; les erreurs, elles, s'écrivent
-- toujours (ns.Print)
function T.Say(msg, ...)
    if ns.db and ns.db.options.travelArrow == false then ns.Print(msg, ...) end
end

-- (un petit trajet tout près d'une arrivée déjà signalée ne sonne ni ne vibre :
-- goal.quiet, posé par Path/Path.lua, 3.5.1)
function T.Feedback(kind)
    if ns.Rumble then ns.Rumble.Play(kind) end
    if not (ns.db and ns.db.options.travelSound ~= false and PlaySound) then return end
    local s = SOUNDS[kind]
    local id = s and (SOUNDKIT and SOUNDKIT[s[1]] or s[2])
    if id then pcall(PlaySound, id, "Master") end
end

---------------------------------------------------------------------------
-- La destination et la file, gardées par personnage
---------------------------------------------------------------------------
-- (3.6.5) Une fois par personnage : ce qui était gardé sous « Nom-Royaume »
-- vient dans sa sauvegarde à lui. Le nom du royaume peut être vide (annoncé
-- sur Forever) : la clé est alors la seule qui commence par son nom
local function Migrate()
    if ns.char.travelOwn then return end
    ns.char.travelOwn = true
    local name = UnitName and UnitName("player")
    if type(name) ~= "string" then return end
    local realm = GetRealmName and GetRealmName()
    for _, field in ipairs({ "travel", "travelQueue" }) do
        local old = ns.db[field]
        if type(old) == "table" then
            local key = type(realm) == "string" and realm ~= "" and (name .. "-" .. realm) or nil
            if not key then
                local found = 0
                for k in pairs(old) do
                    if type(k) == "string" and k:sub(1, #name + 1) == name .. "-" then key, found = k, found + 1 end
                end
                if found ~= 1 then key = nil end
            end
            if key and old[key] ~= nil then
                if ns.char[field] == nil then ns.char[field] = old[key] end
                old[key] = nil
            end
        end
    end
end

-- (une destination sans ses champs de calcul : ce qui se garde ; spawn : une
-- apparition de monstre ou de PNJ, sans hauteur ; depth : dessus ou dessous,
-- choisi par le joueur ; path : « hand », une de tes étapes du chemin, ou
-- « goal », une étape de ton objectif (Path/Path.lua))
local function Copy(goal)
    return { cont = goal.cont, x = goal.x, y = goal.y, map = goal.map, mx = goal.mx, my = goal.my,
        title = goal.title, questID = goal.questID, name = goal.name, rally = goal.rally, style = goal.style,
        spawn = goal.spawn, depth = goal.depth, path = goal.path, city = goal.city }
end
T.Copy = Copy

---------------------------------------------------------------------------
-- Dessus ou dessous : une apparition (un monstre, un PNJ, sans hauteur) sur
-- une case de la grille qui a une surface recouverte et une à ciel ouvert
-- (une grotte sous la montagne) est visée dessous (Travel/Nav.lua) ; le
-- joueur peut choisir l'autre (T.FlipDepth : la roue)
---------------------------------------------------------------------------
-- Le joueur est-il à l'intérieur (une grotte, un bâtiment) ? nil si le jeu ne le dit pas
local function Inside()
    if not IsIndoors then return nil end
    local ok, inside = pcall(IsIndoors)
    if not ok then return nil end
    return inside and true or false
end
T.Inside = Inside

-- La case de la destination a-t-elle les deux sortes de surfaces ?
local function Stacked(goal)
    local Nav = ns.TravelNav
    return goal and Nav and Nav.Available() and Nav.Stack and Nav.Stack(goal.cont, goal.x, goal.y) or false
end

-- La destination est-elle visée dessous ?
local function Below(goal)
    if not goal or goal.depth == "over" then return false end
    if goal.depth == "under" then return true end
    return goal.spawn and Stacked(goal) or false
end
T.Below = Below

local function Valid(saved)
    return type(saved) == "table" and type(saved.cont) == "number" and type(saved.x) == "number" and type(saved.y) == "number"
end

local function Save(goal)
    if not ns.char then return end
    -- (le corps n'est pas gardé : la destination d'avant la mort l'est encore)
    if goal and goal.corpse then return end
    ns.char.travel = goal and Copy(goal) or nil
end

local function SaveQueue()
    if not ns.char then return end
    local list = {}
    for i, g in ipairs(queue) do list[i] = Copy(g) end
    ns.char.travelQueue = #list > 0 and list or nil
end

---------------------------------------------------------------------------
-- Le waypoint de l'étape en cours. Pendant une marche qui suit les routes,
-- il est posé sur le tracé, AHEAD yards devant le joueur (depuis le point du
-- tracé le plus proche de lui, sans jamais revenir en arrière) : la flèche
-- suit les virages de la route au lieu de pointer droit vers le bout.
---------------------------------------------------------------------------
local AHEAD = 200            -- yd : le waypoint d'une marche, devant le joueur sur le tracé
local MOVE = 60              -- yd : il n'est reposé que s'il a avancé d'autant
local WINDOW = 40            -- segments du tracé regardés après le dernier atteint

local function Project(ax, ay, bx, by, x, y)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local t = len2 > 0 and ((x - ax) * dx + (y - ay) * dy) / len2 or 0
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    local px, py = ax + t * dx, ay + t * dy
    return t, (x - px) * (x - px) + (y - py) * (y - py)
end

-- Le point visé pendant une étape : AHEAD yd devant le joueur sur le tracé
-- d'une marche, sinon le bout de l'étape
local function Target(leg, here)
    local pts = leg.points
    if leg.kind ~= "walk" or not (pts and #pts >= 2 and here and here.cont == leg.from.cont) then
        state.proj = nil
        return leg.to
    end
    local from = state.progress or 1
    local bestJ, bestT, bestD = from, 0, math.huge
    local function Scan(j0, j1)
        for j = j0, j1 do
            local t, d2 = Project(pts[j].x, pts[j].y, pts[j + 1].x, pts[j + 1].y, here.x, here.y)
            if d2 < bestD then bestJ, bestT, bestD = j, t, d2 end
        end
    end
    Scan(from, math.min(#pts - 1, from + WINDOW))
    -- (loin du tracé : tout ce qui reste est regardé)
    if bestD > 150 * 150 then Scan(from, #pts - 1) end
    state.progress = bestJ
    local a, b = pts[bestJ], pts[bestJ + 1]
    local x, y = a.x + bestT * (b.x - a.x), a.y + bestT * (b.y - a.y)
    -- (où en est le joueur : pour le tracé, le temps restant, l'écart au chemin)
    state.proj = { j = bestJ, x = x, y = y, dist = math.sqrt(bestD), px = here.x, py = here.y }
    local left, j = AHEAD, bestJ
    while j < #pts do
        local nx, ny = pts[j + 1].x, pts[j + 1].y
        local seg = math.sqrt((nx - x) * (nx - x) + (ny - y) * (ny - y))
        if seg >= left then
            local f = seg > 0 and left / seg or 0
            return { cont = leg.from.cont, x = x + (nx - x) * f, y = y + (ny - y) * f }
        end
        left = left - seg
        x, y, j = nx, ny, j + 1
    end
    return leg.to
end

local function Aim(say)
    if not state then return end
    local leg = state.plan.legs[state.index]
    if not leg then return end
    if say then
        T.Say(L.TRAVEL_STEP, state.index, #state.plan.legs, T.LegText(leg), R.Clock(leg.secs))
    end
    if InCombatLockdown() then
        aimPending = true
        return
    end
    aimPending = false
    local target = Target(leg, Pl.PlayerPoint())
    state.target = target
    local mapID, mx, my = Pl.MapPoint(target)
    if mapID and ns.Map.Waypoint.Track(mapID, mx, my, T.LegText(leg)) then
        lastWaypoint = { mapID, mx, my }
    end
end

-- (pendant une marche : où en est le joueur, et le waypoint reposé plus loin
-- quand il avance)
local function FollowWalk(here)
    local leg = state.plan.legs[state.index]
    if not (leg and leg.kind == "walk" and leg.points) then
        state.proj = nil
        return
    end
    local target = Target(leg, here)
    if InCombatLockdown() then return end
    local last = state.target
    if last == target then return end
    if last and last.cont == target.cont and G.Dist(last, target) < MOVE then return end
    Aim(false)
end

---------------------------------------------------------------------------
-- Le tracé suit le joueur : il part de lui, la partie faite disparaît, et
-- le temps restant se met à jour (redessiné quand il a bougé, carte ouverte)
---------------------------------------------------------------------------
local REDRAW_MOVE = 8        -- yd

local function LegLength(leg)
    if not leg.length then
        local pts, total = leg.points, 0
        for i = 2, #pts do
            local dx, dy = pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y
            total = total + math.sqrt(dx * dx + dy * dy)
        end
        leg.length = total
    end
    return leg.length
end

-- Ce qu'il reste d'une marche en cours (yd), d'après où en est le joueur
local function WalkLeft(leg, p)
    local pts = leg.points
    local nx, ny = pts[p.j + 1].x, pts[p.j + 1].y
    local rest = math.sqrt((nx - p.x) * (nx - p.x) + (ny - p.y) * (ny - p.y))
    for i = p.j + 1, #pts - 1 do
        local dx, dy = pts[i + 1].x - pts[i].x, pts[i + 1].y - pts[i].y
        rest = rest + math.sqrt(dx * dx + dy * dy)
    end
    return rest
end

-- En vol : le temps de vol qu'il reste (s), et le temps de tout le vol
local function FlightLeft()
    local taxi = state and state.taxi
    local leg = state and state.plan.legs[state.index]
    if not (taxi and leg and leg.kind == "flight") then return end
    local total = math.max(1, leg.secs)
    return math.max(0, total - (GetTime() - taxi.start)), total
end

-- Les marches au pas du moment : le plan suppose une vitesse (la monture dès
-- le niveau qui la permet) ; à pied, en monture ou en forme de voyage, le
-- temps des marches suit la vitesse qu'on a vraiment (réglage « auto » seulement)
local function WalkScale()
    local planned = state.plan.speed
    if not (planned and planned > 0 and Pl.AutoSpeed()) then return 1 end
    local live = Pl.LiveSpeed()
    if not live then return 1 end
    return planned / live
end

-- Le temps qu'il reste : l'étape en cours (une marche : la part qu'il en
-- reste ; un vol en l'air : le temps de vol qui reste), puis les suivantes
local function Remaining()
    local legs = state.plan.legs
    local scale = WalkScale()
    local total = 0
    for i = state.index, #legs do
        total = total + (legs[i].kind == "walk" and legs[i].secs * scale or legs[i].secs)
    end
    local leg, p = legs[state.index], state.proj
    if leg and leg.kind == "walk" and leg.points and p then
        local len = LegLength(leg)
        local secs = leg.secs * scale
        if len > 0 then total = total - secs + secs * math.min(1, WalkLeft(leg, p) / len) end
    elseif leg and leg.kind == "flight" and state.taxi then
        local left = FlightLeft()
        if left then total = total - leg.secs + left end
    end
    return total
end
T.Remaining = function() return state and Remaining() or nil end

local function Redraw(force)
    if not state then return end
    local p = state.proj
    if not (force or ns.MapShown()) then return end
    local live = p and { j = p.j, x = p.x, y = p.y, px = p.px, py = p.py } or nil
    R.Show(state.plan, state.index, live, Remaining())
    state.drawnX, state.drawnY = p and p.px, p and p.py
end

-- Pour la minimap (Travel/Minimap.lua) : le plan, l'étape en cours, et où en
-- est le joueur sur une marche
function T.Live()
    if not state then return end
    return state.plan, state.index, state.proj, state.goal
end

-- Où en est le trajet (la Boussole : UI/Compass.lua)
--   { plan, index, leg, goal, remaining, legLeft (yd d'une marche, sinon
--     nil), flight = { left, total } en l'air, queued, corpse }
function T.Status()
    if not state then return end
    local leg = state.plan.legs[state.index]
    local out = { plan = state.plan, index = state.index, leg = leg, goal = state.goal,
        remaining = Remaining(), queued = #queue, corpse = state.goal.corpse and true or false }
    if leg and leg.kind == "walk" then
        local p = state.proj
        if p and leg.points then
            out.legLeft = WalkLeft(leg, p)
            -- (l'entrée sous terre pas encore passée : ce qu'il reste jusqu'à elle, sur le tracé)
            local pts = leg.points
            for e = 1, #pts do
                if pts[e].entrance then
                    if p.j < e then
                        local nx, ny = pts[p.j + 1].x, pts[p.j + 1].y
                        local d = math.sqrt((nx - p.x) ^ 2 + (ny - p.y) ^ 2)
                        for k = p.j + 1, e - 1 do
                            d = d + math.sqrt((pts[k + 1].x - pts[k].x) ^ 2 + (pts[k + 1].y - pts[k].y) ^ 2)
                        end
                        out.entranceLeft = d
                    end
                    break
                end
            end
        else
            local here = Pl.PlayerPoint()
            if here and here.cont == leg.to.cont then out.legLeft = G.Dist(here, leg.to) end
        end
        -- (l'arrivée hors d'atteinte : le tracé s'arrête au plus près, Travel/Nav.lua)
        out.unreachable = leg.refined == true and leg.nav and leg.nav.unreachable or nil
    end
    out.canFlip = T.CanFlip and T.CanFlip() or false
    out.depth = out.canFlip and T.Depth() or nil
    if state.taxi then
        local left, total = FlightLeft()
        if left then out.flight = { left = left, total = total } end
    end
    return out
end

-- Le point que vise l'étape en cours (la Boussole : UI/Compass.lua) : celui
-- du waypoint, un peu devant sur la route pendant une marche, sinon le bout de
-- l'étape
function T.Target()
    if not state then return end
    local leg = state.plan.legs[state.index]
    return state.target or (leg and leg.to)
end

-- Le point de destination de la carte est-il toujours le nôtre ? (sinon il n'est pas effacé)
local function OurWaypoint()
    if not lastWaypoint then return false end
    local mapID, x, y = ns.Map.Waypoint.Point()
    if mapID ~= lastWaypoint[1] or not x then return false end
    return math.abs(x - lastWaypoint[2]) < 0.002 and math.abs(y - lastWaypoint[3]) < 0.002
end

---------------------------------------------------------------------------
-- Lancer, annuler
---------------------------------------------------------------------------
local ticker = CreateFrame("Frame")
ticker:Hide()

function T.Active() return state ~= nil end
function T.Goal() return state and state.goal end

---------------------------------------------------------------------------
-- Les chemins précis (Travel/Nav.lua) : l'itinéraire part tout de suite sur
-- son estimation par les routes, puis chaque marche, l'une après l'autre
-- (celle en cours d'abord, depuis où est le joueur), est recherchée sur la
-- grille de marche en tâche de fond. Un chemin trouvé remplace le tracé de
-- l'étape, son temps et la flèche ; sinon l'estimation reste.
---------------------------------------------------------------------------
local cancelSearch

local function StopSearch()
    if cancelSearch then cancelSearch() end
    cancelSearch = nil
end

local INSET = 90             -- yd : une seconde recherche part et arrive aussi loin à l'intérieur du tracé
local MIN_INSET_LEG = 300    -- yd : ... pour une marche au moins aussi longue

-- Le point d'un tracé à `d` yards de son début (ou de sa fin, `fromEnd`), et
-- le numéro du point du tracé qui le suit (ou le précède)
local function Along(points, d, fromEnd)
    local n = #points
    local first, last, step = 1, n, 1
    if fromEnd then first, last, step = n, 1, -1 end
    local left = d
    for i = first, last - step, step do
        local a, b = points[i], points[i + step]
        local seg = math.sqrt((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y))
        if seg >= left then
            local f = seg > 0 and left / seg or 0
            return { x = a.x + (b.x - a.x) * f, y = a.y + (b.y - a.y) * f }, i + step
        end
        left = left - seg
    end
end

-- Une marche précisée (ou recalculée par les routes) : son nouveau tracé ;
-- `nav` : ce qu'en dit la grille (pour /mmir trajet)
local function Replace(leg, i, points, secs, nav)
    local plan = state.plan
    leg.points, leg.secs, leg.nav = points, secs, nav
    leg.geom, leg.length = nil, nil
    local total = 0
    for _, l in ipairs(plan.legs) do total = total + l.secs end
    plan.secs = total
    if i == state.index then
        state.progress, state.target, state.proj = nil, nil, nil
        Aim(false)
    end
    Redraw(true)
    ns.Fire("TRAVEL")
end

local Refine

-- La grille n'a pas trouvé de chemin : le départ ou l'arrivée est peut-être
-- sur un petit étage laissé de côté (un ponton, une plateforme), ou dans un
-- coin que la grille ne relie pas. Une seconde recherche part et arrive un
-- peu à l'intérieur du tracé estimé, et les deux bouts estimés y sont
-- raccordés. Sinon, la marche est recalculée par les routes, la ligne droite
-- bien plus chère (Planner.WalkEstimate).
local function Failed(leg, i, from, mine)
    local Nav = ns.TravelNav
    local pts = leg.points
    if leg.refined == "searching" and pts and #pts >= 2 then
        local total = 0
        for k = 2, #pts do
            total = total + math.sqrt((pts[k].x - pts[k - 1].x) ^ 2 + (pts[k].y - pts[k - 1].y) ^ 2)
        end
        if total >= MIN_INSET_LEG then
            local a, ai = Along(pts, INSET, false)
            local b, bi = Along(pts, INSET, true)
            if a and b then
                leg.refined = "retry"
                local cont = leg.from.cont
                cancelSearch = Nav.Find(cont, { cont = cont, x = a.x, y = a.y }, { cont = cont, x = b.x, y = b.y },
                    state.plan.speed, function(path, why)
                        cancelSearch = nil
                        if state ~= mine then return end
                        leg.navFail = not path and why or nil
                        if path then
                            local out = {}
                            for k = 1, ai - 1 do out[#out + 1] = pts[k] end
                            for _, p in ipairs(path.points) do out[#out + 1] = p end
                            for k = bi + 1, #pts do out[#out + 1] = pts[k] end
                            local speed = state.plan.speed or 7
                            leg.refined = true
                            Replace(leg, i, out, path.secs + 2 * INSET * 1.3 / speed, path)
                        else
                            Failed(leg, i, from, mine)
                        end
                        Refine()
                    end, state.plan.style)
                return
            end
        end
    end
    leg.refined = "failed"
    local est = Pl.WalkEstimate(from, leg.to, state.plan.style)
    if est and est.points and #est.points > 2 then Replace(leg, i, est.points, est.secs) end
end

Refine = function()
    StopSearch()
    local Nav = ns.TravelNav
    if not (state and Nav and Nav.Available()) then return end
    local legs = state.plan.legs
    for i = state.index, #legs do
        local leg = legs[i]
        if leg.kind == "walk" and not leg.refined and leg.from.cont == leg.to.cont and Nav.Has(leg.from.cont) then
            local from = leg.from
            local here = i == state.index and Pl.PlayerPoint()
            if here and here.cont == from.cont then from = here end
            local mine = state
            leg.refined = "searching"
            -- (le départ garde sa couche, un bout de passage, ou sa carte, une ville sous terre ;
            -- le joueur à l'intérieur, une grotte, part de dessous)
            cancelSearch = Nav.Find(from.cont, { cont = from.cont, x = from.x, y = from.y, layer = from.layer, map = from.map,
                indoors = from == here and Inside() or nil },
                leg.to, state.plan.speed,
                function(path, why)
                    cancelSearch = nil
                    if state ~= mine then return end
                    leg.navFail = not path and why or nil
                    if path then
                        leg.refined = true
                        Replace(leg, i, path.points, path.secs, path)
                    else
                        Failed(leg, i, from, mine)
                        if leg.refined == "retry" then return end
                    end
                    Refine()
                end, state.plan.style)
            return
        end
    end
end

-- (1.7.0) Tu coupes à côté du tracé d'une marche : seul le bout de toi jusqu'au
-- tracé, REJOIN yards devant, est recherché, et la suite du tracé est gardée
-- (comme un GPS). Avant, toute la marche l'était, parfois plusieurs km : en
-- jeu, la recherche prenait jusqu'au tiers du temps. Près de la fin de la
-- marche, ou si elle échoue, le tracé reste tel qu'il est.
local function Rejoin(leg, here)
    local Nav = ns.TravelNav
    local pts, p = leg.points, state.proj
    if cancelSearch or GetTime() < rejoinAfter or not (Nav and pts and p and pts[p.j + 1]) then return end
    local j = p.j + 1
    local d = math.sqrt((pts[j].x - p.x) ^ 2 + (pts[j].y - p.y) ^ 2)
    while j < #pts and d < REJOIN do
        d = d + math.sqrt((pts[j + 1].x - pts[j].x) ^ 2 + (pts[j + 1].y - pts[j].y) ^ 2)
        j = j + 1
    end
    if j >= #pts then return end
    local to, cont, mine = pts[j], leg.from.cont, state
    local index = state.index
    cancelSearch = Nav.Find(cont, { cont = cont, x = here.x, y = here.y, indoors = Inside() },
        { cont = cont, x = to.x, y = to.y, depth = to.under and "under" or nil }, state.plan.speed,
        function(path)
            cancelSearch = nil
            if state ~= mine or state.index ~= index or state.plan.legs[index] ~= leg or leg.points ~= pts then return end
            if not (path and path.points and #path.points >= 2) then
                rejoinAfter = GetTime() + REJOIN_PAUSE
                return
            end
            -- (le temps : celui du bout recherché, et la part de l'ancien temps qui reste)
            local total, rest = LegLength(leg), 0
            for k = j, #pts - 1 do rest = rest + math.sqrt((pts[k + 1].x - pts[k].x) ^ 2 + (pts[k + 1].y - pts[k].y) ^ 2) end
            local out = {}
            for _, q in ipairs(path.points) do out[#out + 1] = q end
            for k = j + 1, #pts do out[#out + 1] = pts[k] end
            Replace(leg, index, out, path.secs + (leg.secs or 0) * (total > 0 and rest / total or 0), leg.nav)
        end, state.plan.style, REJOIN_LIMIT)
end

-- Le choix dessus / dessous : possible quand la marche jusqu'à la destination
-- arrive sur une case qui a une surface recouverte et une à ciel ouvert
function T.CanFlip()
    if not state then return false end
    local legs = state.plan.legs
    local leg = legs[#legs]
    if not (leg and leg.kind == "walk" and leg.from.cont == leg.to.cont) then return false end
    if leg.nav then return leg.nav.stack and true or false end
    return Stacked(state.goal)
end

-- La sorte visée par le trajet en cours : "under" (dessous) ou "over" (dessus)
function T.Depth()
    if not state then return end
    local legs = state.plan.legs
    local leg = legs[#legs]
    if leg and leg.nav and leg.nav.depth then return leg.nav.depth end
    return Below(state.goal) and "under" or "over"
end

-- Viser l'autre sorte : la dernière marche est recherchée de nouveau
function T.FlipDepth()
    if not T.CanFlip() then return false end
    local goal = state.goal
    goal.depth = T.Depth() == "under" and "over" or "under"
    Save(goal)
    local legs = state.plan.legs
    local leg = legs[#legs]
    leg.refined, leg.navFail, leg.nav = nil, nil, nil
    Refine()
    Redraw(true)
    ns.Fire("TRAVEL")
    return true
end

-- Les marches d'un plan qui n'est pas lancé (l'aperçu), précisées par la
-- grille l'une après l'autre au style du plan : leur tracé et leur temps
-- remplacés, le total refait ; progress(plan) après chacune, done(plan) à la
-- fin. Rend une fonction qui l'arrête (nil : rien à préciser, done est appelé).
function T.Measure(p, progress, done)
    local Nav = ns.TravelNav
    local usable = Nav and Nav.Available()
    local cancel, stopped = nil, false
    local function Total()
        local total = 0
        for _, l in ipairs(p.legs) do total = total + l.secs end
        p.secs = total
    end
    local function Next(i)
        if stopped then return end
        for k = i, #p.legs do
            local leg = p.legs[k]
            if usable and leg.kind == "walk" and leg.from.cont == leg.to.cont and Nav.Has(leg.from.cont) then
                local from = leg.from
                cancel = Nav.Find(from.cont, { cont = from.cont, x = from.x, y = from.y, layer = from.layer, map = from.map,
                        indoors = from.kind == "start" and Inside() or nil },
                    leg.to, p.speed, function(path)
                        cancel = nil
                        if stopped then return end
                        if path then
                            leg.points, leg.secs, leg.nav, leg.refined = path.points, path.secs, path, true
                            leg.geom, leg.length = nil, nil
                            Total()
                            if progress then progress(p) end
                        end
                        Next(k + 1)
                    end, p.style)
                return
            end
        end
        if done then done(p) end
    end
    Next(1)
    if stopped or not cancel then return nil end
    return function()
        stopped = true
        if cancel then cancel() end
        cancel = nil
    end
end

function T.Cancel(say)
    StopSearch()
    local was = state and state.goal or waiting and waiting.goal
    -- (le trajet vers le corps fini : ce qui attendait attend encore)
    if not (was and was.corpse) then waiting = nil end
    if state and OurWaypoint() then ns.Map.Waypoint.Clear() end
    state, lastWaypoint, aimPending = nil, nil, false
    R.Clear()
    -- (le trajet vers le corps annulé : la destination d'avant reste gardée)
    if not (was and was.corpse) then Save(nil) end
    ticker:Hide()
    if say then T.Say(L.TRAVEL_CANCELLED) end
    ns.Fire("TRAVEL")
    if was then ns.Fire("TRAVEL_END", was) end
end

-- mode : nil (un nouvel itinéraire), "resume" (après un /reload), "replan"
-- (recalculé : le joueur a quitté le chemin), "next" (la destination
-- suivante de la file), "corpse" (le retour au corps)
local MESSAGES = { resume = "TRAVEL_RESUMED", replan = "TRAVEL_REPLANNED", next = "TRAVEL_NEXT", corpse = "TRAVEL_CORPSE",
    update = "TRAVEL_UPDATED", skip = "TRAVEL_UPDATED" }

function T.Start(plan, goal, mode)
    local was = state and state.goal
    if not goal.corpse then
        was = was or waiting and waiting.goal
        waiting = nil
    end
    state = { plan = plan, index = 1, goal = goal }
    Save(goal)
    R.Show(plan, 1)
    local steps = #plan.legs
    if not goal.quiet then
        T.Say(L[MESSAGES[mode] or "TRAVEL_PLANNED"],
            steps == 1 and L.TRAVEL_ONE_STEP or L.TRAVEL_STEPS:format(steps), R.Clock(plan.secs))
    end
    -- (recalculé en chemin : l'étape n'est redite que si elle a changé)
    Aim(mode ~= "replan")
    Redraw(true)
    ticker:Show()
    ns.Fire("TRAVEL")
    if was and was ~= goal then ns.Fire("TRAVEL_END", was) end
    Refine()
end

-- Par où passe un plan à partir de l'étape i : les clés de ses arêtes hors
-- marche (vols, bateaux, passages, téléportations), dans l'ordre
local function Way(plan, i)
    local keys = {}
    for k = i or 1, #plan.legs do
        for _, key in ipairs(plan.legs[k].keys or {}) do keys[#keys + 1] = key end
    end
    return keys
end

local function SameWay(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do
        if a[i] ~= b[i] then return false end
    end
    return true
end

-- Calculer et lancer un trajet du joueur vers `goal` ; faux (et un message)
-- si ce n'est pas possible, et la raison ("here" : il y est déjà ; "nohere" :
-- sa position est inconnue ; "noroute"). mode : voir T.Start ;
-- "update" (le réglage, le niveau ont changé) et "skip" (une étape passée)
-- recalculent sans dire qu'on a quitté le chemin
local function Plan(goal, quiet, mode)
    local here = Pl.PlayerPoint()
    if not here then
        if not quiet then ns.Print(L.TRAVEL_NO_HERE) end
        return false, "nohere"
    end
    local reach = goal.corpse and CORPSE_REACH or GOAL_REACH
    -- (au-dessus d'une destination visée dessous, on n'y est pas encore)
    if here.cont == goal.cont and G.Dist(here, goal) <= reach and not (Below(goal) and Inside() == false) then
        if not quiet then ns.Print(L.TRAVEL_ALREADY) end
        return false, "here"
    end
    -- (un fantôme marche, et plus vite ; le style choisi pour cette destination,
    -- sinon le réglage ; sans les étapes passées, T.SkipLeg)
    local opts = goal.corpse and { walkOnly = true, speed = Pl.GHOST_SPEED } or {}
    opts.style, opts.exclude = goal.style, goal.exclude
    local plan, g = Pl.Best(here, goal, opts)
    -- (recalculé en chemin : un autre chemin ne remplace celui en cours que
    -- s'il fait gagner STAY ; sinon le même chemin, depuis où tu es)
    if plan and (mode == "replan" or mode == "update") and state and state.goal == goal then
        local old = Way(state.plan, state.index)
        if not SameWay(old, Way(plan, 1)) then
            local set = {}
            for _, key in ipairs(old) do set[key] = true end
            local o = {}
            for k, v in pairs(opts) do o[k] = v end
            o.only, o.hint = set, false
            local kept, kg = Pl.Find(here, goal, o)
            if kept and #kept.legs > 0 and SameWay(old, Way(kept, 1)) and kept.secs <= plan.secs + STAY then
                plan, g = kept, kg
            end
        end
    end
    lastPlan = { here = here, goal = goal, plan = plan, known = g and g.known or 0 }
    if not plan or #plan.legs == 0 then
        if not quiet then
            ns.Print(L.TRAVEL_NO_ROUTE)
            if not goal.corpse and (g and g.known or 0) == 0 then ns.Print(L.TRAVEL_NO_FLIGHTS) end
        end
        return false, "noroute"
    end
    T.Start(plan, goal, mode)
    return true
end

-- Le trajet vers un point du monde, calculé sans le lancer (la fiche d'un
-- point, l'aperçu : UI/PointCard.lua) : le plan, sinon nil et la raison
-- ("here" : tu y es ; "nohere" : ta position est inconnue ; "noroute") ;
-- style : un style de marche (nil : le réglage) ; hint : false, sans chercher
-- l'indice d'un vol qui manque (Planner.Best)
function T.Preview(goal, style, hint)
    if not (ns.db and ns.db.options.travel and goal) then return nil, "off" end
    local here = Pl.PlayerPoint()
    if not here then return nil, "nohere" end
    if here.cont == goal.cont and G.Dist(here, goal) <= GOAL_REACH and not (Below(goal) and Inside() == false) then
        return nil, "here"
    end
    local ok, plan = pcall(Pl.Best, here, goal, { style = style, hint = hint })
    if not ok or not plan or #plan.legs == 0 then return nil, "noroute" end
    plan.here = here
    return plan
end

-- Un trajet vers un point du monde (le navigateur de lieux, une
-- destination reçue du groupe...) ; vrai s'il est lancé. style : un style
-- de marche choisi pour lui (l'aperçu à trois choix), qu'il garde
function T.Go(goal, quiet, style)
    if not (ns.db and ns.db.options.travel and goal) then return false end
    if style then goal.style = style end
    return Plan(goal, quiet)
end

-- Le réglage du style de marche a changé : l'itinéraire en cours qui le
-- suit (sans style choisi pour lui) est recalculé ; vrai s'il l'est
function T.Restyle()
    if not (state and not state.goal.corpse and not state.goal.style) then return false end
    -- (en vol, on ne recalcule pas depuis le ciel : le prochain recalcul prendra le réglage)
    if UnitOnTaxi and UnitOnTaxi("player") then return false end
    return Plan(state.goal, true, "update") and true or false
end

-- Passer une étape (le bouton de voyage, /mmir trajet passer) : celle en
-- cours, ou, pendant la marche qui y mène, l'étape qui suit (un vol, un
-- bateau, une téléportation) ; l'itinéraire est refait sans elle depuis où
-- tu es, et ne la reprend plus jusqu'à la destination. Faux s'il n'y a rien à passer.
function T.SkipLeg()
    if not state or state.goal.corpse then return false end
    local legs = state.plan.legs
    local leg = legs[state.index]
    if leg and leg.kind == "walk" then leg = legs[state.index + 1] end
    if not (leg and leg.keys and #leg.keys > 0) then
        T.Say(L.TRAVEL_SKIP_NONE)
        return false
    end
    state.goal.exclude = state.goal.exclude or {}
    for _, key in ipairs(leg.keys) do state.goal.exclude[key] = true end
    T.Say(L.TRAVEL_SKIPPED, T.LegText(leg))
    return Plan(state.goal, true, "skip") and true or false
end

-- (un niveau de plus : les zones trop hautes ne sont plus les mêmes, le trajet est refait)
local levelUp = CreateFrame("Frame")
levelUp:RegisterEvent("PLAYER_LEVEL_UP")
levelUp:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        if state and not state.goal.corpse and not (UnitOnTaxi and UnitOnTaxi("player")) and ns.Ready() then
            Plan(state.goal, true, "update")
        end
    end)
end)

---------------------------------------------------------------------------
-- La file : les destinations suivantes, dans l'ordre le plus court. La
-- distance est celle à vol d'oiseau (un autre continent : très loin), assez
-- pour ranger quelques lieux ; le vrai trajet est calculé à chaque départ.
---------------------------------------------------------------------------
local FAR = 1e7

local function Cost(a, b)
    if not (a and b) then return 0 end
    if a.cont ~= b.cont then return FAR end
    return G.Dist(a, b)
end

-- Le plus proche d'abord depuis `start`, puis 2-opt (un morceau du chemin
-- retourné tant que cela le raccourcit) ; le point de départ ne bouge pas
local function Order(start, list)
    local n = #list
    if n < 2 then return list end
    local left, path, at = {}, {}, start
    for i, g in ipairs(list) do left[i] = g end
    while #left > 0 do
        local best, bestD = 1, math.huge
        for i, g in ipairs(left) do
            local d = Cost(at, g)
            if d < bestD then best, bestD = i, d end
        end
        at = table.remove(left, best)
        path[#path + 1] = at
    end
    local p = { start }
    for i, g in ipairs(path) do p[i + 1] = g end
    local improved, rounds = true, 0
    while improved and rounds < 50 do
        improved, rounds = false, rounds + 1
        for i = 2, n do
            for j = i + 1, n + 1 do
                local before = Cost(p[i - 1], p[i]) + (p[j + 1] and Cost(p[j], p[j + 1]) or 0)
                local after = Cost(p[i - 1], p[j]) + (p[j + 1] and Cost(p[i], p[j + 1]) or 0)
                if after < before - 0.5 then
                    local a, b = i, j
                    while a < b do
                        p[a], p[b] = p[b], p[a]
                        a, b = a + 1, b - 1
                    end
                    improved = true
                end
            end
        end
    end
    local out = {}
    for i = 2, n + 1 do out[#out + 1] = p[i] end
    return out
end

function T.Queue() return queue end

-- Ranger la file dans l'ordre le plus court, après la destination en cours
function T.Optimize()
    local start = state and not state.goal.corpse and state.goal or Pl.PlayerPoint()
    if start and #queue >= 2 then
        -- (Order rend une nouvelle liste : la file est remplie de nouveau)
        local ordered = Order(start, queue)
        wipe(queue)
        for i, g in ipairs(ordered) do queue[i] = g end
    end
    SaveQueue()
    ns.Fire("TRAVEL")
end

-- Ajouter une destination à tes étapes du chemin : sans trajet en cours,
-- elle est lancée tout de suite ; sinon elle va au bout de la file (depuis la
-- 1.9.0, sans retrier : l'ordre que tu as fait reste ; « Ranger » le fait)
function T.Enqueue(goal)
    if not (ns.db and ns.db.options.travel and goal) then return false end
    goal.path = "hand"
    if not state then return T.Go(goal) end
    if #queue >= QUEUE_MAX then
        ns.Print(L.TRAVEL_QUEUE_FULL, QUEUE_MAX)
        return false
    end
    queue[#queue + 1] = goal
    SaveQueue()
    ns.Fire("TRAVEL")
    T.Say(L.TRAVEL_QUEUED, T.GoalName(goal), #queue)
    return true
end

-- Plusieurs destinations d'un coup (tout le journal de quêtes : UI/Places.lua),
-- sans celles qui y sont déjà (la même quête) : rangées entre elles si la file
-- était vide (sinon au bout, l'ordre fait à la main reste) ; sans trajet en
-- cours, la première part. Rend le nombre ajouté
function T.EnqueueMany(goals)
    if not (ns.db and ns.db.options.travel) then return 0 end
    local wasEmpty = #queue == 0
    local have = {}
    if state and state.goal.questID then have[state.goal.questID] = true end
    for _, g in ipairs(queue) do if g.questID then have[g.questID] = true end end
    local added = 0
    for _, goal in ipairs(goals) do
        if #queue >= QUEUE_MAX then break end
        if not (goal.questID and have[goal.questID]) then
            goal.path = "hand"
            queue[#queue + 1] = goal
            added = added + 1
            if goal.questID then have[goal.questID] = true end
        end
    end
    if added == 0 then
        if #queue >= QUEUE_MAX then ns.Print(L.TRAVEL_QUEUE_FULL, QUEUE_MAX) else ns.Print(L.TRAVEL_QUEUED_NONE) end
        return 0
    end
    if wasEmpty then T.Optimize() else SaveQueue() end
    if not state and queue[1] then
        -- (la plus proche part ; pas possible maintenant : elle reprend sa place, rien n'est perdu)
        local first = table.remove(queue, 1)
        if Plan(first, true) then
            SaveQueue()
        else
            table.insert(queue, 1, first)
        end
    end

    ns.Print(L.TRAVEL_QUEUED_MANY, added)
    ns.Fire("TRAVEL")
    return added
end

function T.Unqueue(i)
    if not queue[i] then return end
    table.remove(queue, i)
    SaveQueue()
    ns.Fire("TRAVEL")
end

function T.ClearQueue()
    wipe(queue)
    if waiting and not waiting.goal then waiting = nil end
    SaveQueue()
    ns.Fire("TRAVEL")
end

-- (2.6.0) Remettre la file telle qu'elle était (« Annuler » après que ton
-- chemin a été vidé : Path/Path.lua) ; list : des copies (T.Copy)
function T.RestoreQueue(list)
    wipe(queue)
    for i, g in ipairs(list or {}) do
        if i > QUEUE_MAX then break end
        queue[i] = Copy(g)
    end
    SaveQueue()
    ns.Fire("TRAVEL")
end

-- Monter (dir -1) ou descendre (1) une destination ; rend sa nouvelle place
function T.MoveQueued(i, dir)
    local j = i + dir
    if not (queue[i] and queue[j]) then return i end
    queue[i], queue[j] = queue[j], queue[i]
    SaveQueue()
    ns.Fire("TRAVEL")
    return j
end

-- Y aller maintenant : elle passe devant ; la destination en cours revient
-- en tête de la file
function T.GoQueued(i)
    local goal = queue[i]
    if not goal then return end
    table.remove(queue, i)
    -- (une étape de l'objectif ne passe pas dans tes étapes : le chemin y revient seul)
    local back = state and not state.goal.corpse and state.goal.path ~= "goal"
    if back then table.insert(queue, 1, state.goal) end
    SaveQueue()
    if not Plan(goal, false) then
        -- (pas possible : elle reprend sa place, et celle en cours continue)
        if back then table.remove(queue, 1) end
        table.insert(queue, math.min(i, #queue + 1), goal)
        SaveQueue()
    end
    ns.Fire("TRAVEL")
end

---------------------------------------------------------------------------
-- Attendre ta position (3.6.6) : en donjon, le jeu ne dit pas où tu es, et
-- aucun trajet ne peut partir. La destination ou la file attend ; elle part
-- dès que le jeu redit où tu es, et reste dans la sauvegarde
---------------------------------------------------------------------------
local WAIT_EVERY = 2         -- s entre deux regards
local waitArmed = false
local NextInQueue, Resume

local function WaitTick()
    waitArmed = false
    if not waiting then return end
    if not ns.db.options.travel or (state and not state.goal.corpse) then
        waiting = nil
        return
    end
    if state or (UnitIsGhost and UnitIsGhost("player")) or not Pl.PlayerPoint() then
        waitArmed = true
        C_Timer.After(WAIT_EVERY, WaitTick)
        return
    end
    local goal = waiting.goal
    waiting = nil
    if goal then Resume(goal) else NextInQueue() end
    -- (rien n'a pu partir : la suite du chemin)
    if not state and not waiting and ns.Path then ns.Path.Drive() end
end

local function Wait(goal)
    waiting = { goal = goal }
    if goal then Save(goal) end
    if not waitArmed then
        waitArmed = true
        C_Timer.After(WAIT_EVERY, WaitTick)
    end
    ns.Fire("TRAVEL")
end
T.Wait = Wait

-- La destination qui attend ta position, ou nil
function T.Waiting() return not state and waiting and waiting.goal or nil end

-- Reprendre une destination gardée (un /reload, une résurrection, la sortie
-- d'un donjon) : ta position inconnue, elle attend au lieu d'être perdue
function Resume(goal)
    local ok, why = Plan(goal, true, "resume")
    if ok then return end
    if why == "nohere" then
        Wait(goal)
        return
    end
    Save(nil)
    if why == "here" and #queue > 0 then NextInQueue() end
end

-- La destination suivante de la file (après une arrivée : Path.Drive)
function NextInQueue()
    if #queue > 0 and not state and not Pl.PlayerPoint() then
        -- (ta position inconnue : la file attend, entière ; dit une fois)
        if not waiting then
            ns.Print(L.TRAVEL_NO_HERE)
            Wait()
        end
        return
    end
    while #queue > 0 and not state do
        local goal = table.remove(queue, 1)
        SaveQueue()
        local ok = Plan(goal, false, "next")
        if ok then return end
    end
    ns.Fire("TRAVEL")
end
T.Next = NextInQueue

-- Passer la destination en cours : la suivante de la file, s'il y en a une
function T.Skip()
    if state and state.goal.corpse then return end
    T.Cancel(true)
    NextInQueue()
end

-- Au bout d'une marche visée dessous, le joueur est-il encore au-dessus ?
-- Oui s'il est dehors (IsIndoors) et n'a pas passé, sur le tracé, l'entrée
-- sous terre (ou, sans entrée, le dernier morceau du tracé)
local function StillAbove(leg, j)
    if Inside() ~= false then return false end
    local nav = leg.nav
    if not ((nav and nav.depth == "under") or (not nav and Below(state.goal))) then return false end
    local pts, p = leg.points, state.proj
    if not (pts and p and j == state.index) then return true end
    local need = #pts - 1
    for e = 1, #pts do
        if pts[e].entrance then
            need = e
            break
        end
    end
    return p.j < need
end

local function Arrived()
    local goal = state.goal
    if not goal.quiet then T.Feedback("arrive") end
    if goal.corpse then
        T.Say(L.TRAVEL_CORPSE_REACHED)
        T.Cancel(false)
        return
    end
    if not goal.quiet then T.Say(L.TRAVEL_ARRIVED) end
    ns.Fire("TRAVEL_ARRIVED", goal)
    T.Cancel(false)
    -- (la suite du chemin : tes étapes, puis celles de ton objectif ; Path/Path.lua)
    C_Timer.After(NEXT_DELAY, function()
        if state then return end
        if ns.Path then ns.Path.Drive() elseif #queue > 0 then NextInQueue() end
    end)
end

-- Le curseur est-il sur la destination du trajet en cours ?
local function CursorOnGoal(u, v, pu, pv)
    if not (state and u and pu and pv and pu > 0 and pv > 0) then return false end
    local gu, gv = Pl.UV(state.goal)
    if not gu then return false end
    local dx, dy = (u - gu) / pu, (v - gv) / pv
    return dx * dx + dy * dy <= CURSOR_ON_GOAL * CURSOR_ON_GOAL
end

-- R3 sur la carte : un trajet vers le point sous le curseur, ou l'annuler
-- si le curseur est sur sa destination
function T.AtCursor()
    if not (ns.db and ns.db.options.travel) then return end
    local point, u, v, pu, pv = Pl.CursorPoint()
    if CursorOnGoal(u, v, pu, pv) then
        T.Cancel(true)
        return
    end
    if not point then
        ns.Print(L.TRAVEL_NO_THERE)
        return
    end
    Plan(point, false)
end

-- R3 sur une quête de la liste de droite (Travel/Quests.lua) : un trajet
-- jusqu'à elle, ou l'annuler si c'est déjà sa destination. Le point est
-- l'apparition la plus proche (Quests/Where.lua), celle dont la liste des
-- quêtes dit la distance ; sinon le point que le jeu donne à la quête
function T.AtQuest(questID)
    if not (ns.db and ns.db.options.travel) then return end
    if state and state.goal.questID == questID then
        T.Cancel(true)
        return
    end
    local Where = ns.Quests and ns.Quests.Where
    local near = Where and Where.Point(questID)
    if near then
        Plan(near, false)
        return
    end
    local point, title = ns.TravelQuests.Point(questID)
    if not point then
        ns.Print(L.TRAVEL_NO_QUEST:format(title or ("#" .. questID)))
        return
    end
    Plan(point, false)
end

-- Le libellé de R3 dans la barre d'aide
function T.HintLabel()
    if not (ns.db and ns.db.options.travel) then return nil end
    if state and CursorOnGoal(Pl.CursorUV()) then return "HINT_TRAVEL_CANCEL" end
    return "HINT_TRAVEL"
end

---------------------------------------------------------------------------
-- En fantôme : le trajet jusqu'au corps
---------------------------------------------------------------------------
local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

-- Où est le corps : sur la carte où est le joueur, sinon sur celles qui la
-- contiennent (la zone, le continent)
local function CorpsePoint()
    if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition and C_Map and C_Map.GetBestMapForUnit) then return end
    local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    mapID = ok and Plain(mapID) or nil
    local guard = 0
    while mapID and guard < 6 do
        guard = guard + 1
        local okP, pos = pcall(C_DeathInfo.GetCorpseMapPosition, mapID)
        if okP and pos then
            local okXY, x, y = pcall(pos.GetXY, pos)
            x, y = okXY and Plain(x), okXY and Plain(y)
            if x and y and (x ~= 0 or y ~= 0) then return Pl.WorldOf(mapID, x, y) end
        end
        local okI, info = pcall(C_Map.GetMapInfo, mapID)
        mapID = okI and type(info) == "table" and info.parentMapID or nil
        if mapID == 0 then mapID = nil end
    end
end

local function IsGhost()
    return UnitIsGhost and UnitIsGhost("player") and true or false
end

function T.CheckGhost()
    if not (ns.db and ns.db.options.travel) then return end
    if IsGhost() then
        if not ns.db.options.travelCorpse or (state and state.goal.corpse) then return end
        local point = CorpsePoint()
        if not point then return end
        point.corpse = true
        -- (la destination en cours attend la résurrection)
        if state then stash = state.goal end
        StopSearch()
        local ok = Plan(point, true, "corpse")
        if not ok and state and not state.goal.corpse then stash = nil end
    else
        if state and state.goal.corpse then T.Cancel(false) end
        if stash then
            local goal = stash
            stash = nil
            C_Timer.After(NEXT_DELAY, function()
                if not state and ns.db.options.travel then Resume(goal) end
            end)
        end
    end
end

---------------------------------------------------------------------------
-- Le suivi
---------------------------------------------------------------------------
local wait = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = TICK
    if not state then ticker:Hide() return end
    local legs = state.plan.legs
    -- (en vol : rien avant l'atterrissage, le trajet survole d'autres
    -- étapes ; le temps de vol est compté, l'alerte sonne avant la fin)
    if UnitOnTaxi and UnitOnTaxi("player") then
        if not state.taxi then
            -- (monté sur le vol depuis la marche qui y menait : l'étape du vol commence)
            local leg = legs[state.index]
            if leg and leg.kind ~= "flight" and legs[state.index + 1] and legs[state.index + 1].kind == "flight" then
                state.index = state.index + 1
                state.progress, state.target, state.proj = nil, nil, nil
                Redraw(true)
            end
            state.taxi = { start = GetTime() }
            ns.Fire("TRAVEL")
        end
        local left = FlightLeft()
        if left and left <= LAND_WARN and not state.taxi.warned then
            state.taxi.warned = true
            T.Feedback("land")
            T.Say(L.TRAVEL_LANDING)
        end
        return
    elseif state.taxi then
        state.taxi = nil
        ns.Fire("TRAVEL")
    end
    local here = Pl.PlayerPoint()
    if not here then return end
    for j = #legs, state.index, -1 do
        local leg = legs[j]
        -- (un vol atterrit, un bateau accoste, un peu à côté de leur point)
        local reach = REACH[leg.kind] or REACH.walk
        if j == #legs and leg.kind == "walk" then reach = state.goal.corpse and CORPSE_REACH or GOAL_REACH end
        if leg.to.cont == here.cont and G.Dist(here, leg.to) <= reach
            and not (j == #legs and leg.kind == "walk" and StillAbove(leg, j)) then
            if j == #legs then
                Arrived()
            else
                state.index = j + 1
                replanGap = REPLAN_GAP
                state.progress, state.target, state.proj, state.off = nil, nil, nil, 0
                if not state.goal.quiet then T.Feedback("step") end
                Aim(true)
                Redraw(true)
                ns.Fire("TRAVEL")
            end
            return
        end
    end
    FollowWalk(here)
    local p = state.proj
    -- (loin du chemin quelques secondes de suite : recalculé depuis où il est)
    if p and p.dist > OFF_ROUTE then

        state.off = (state.off or 0) + 1
        if state.off >= OFF_TICKS and GetTime() - lastReplan >= replanGap then
            lastReplan = GetTime()
            -- (tu restes loin du chemin, une quête à côté : les recalculs s'espacent)
            replanGap = math.min(REPLAN_MAX, replanGap * 2)
            if not state.goal.quiet then T.Feedback("off") end
            Plan(state.goal, true, "replan")
            return
        end
    else
        state.off = 0
        -- (revenu près du chemin : les recalculs reprennent leur rythme)
        if p and p.dist <= DRIFT then replanGap = REPLAN_GAP end
    end
    -- (un peu à côté du chemin quelques secondes de suite, sans l'avoir quitté :
    -- tu coupes tout droit. Le bout de toi jusqu'au tracé est recherché, sans
    -- bruit ; le reste du tracé et les autres étapes restent : Rejoin)
    local walk = state.plan.legs[state.index]
    if p and p.dist > DRIFT and p.dist <= OFF_ROUTE and walk and walk.kind == "walk" and walk.refined == true then
        state.drift = (state.drift or 0) + 1
        if state.drift >= DRIFT_TICKS and GetTime() - lastDrift >= DRIFT_GAP then
            lastDrift = GetTime()
            state.drift = 0
            Rejoin(walk, here)
        end
    else
        state.drift = 0
    end
    if p and not (state.drawnX and math.abs(p.px - state.drawnX) + math.abs(p.py - state.drawnY) < REDRAW_MOVE) then
        Redraw(false)
    end
end)

-- (la carte ouverte : le tracé tel qu'il est maintenant, une image plus tard
-- : la carte d'abord. Le premier tracé crée ses traits, 42 ms à la première
-- ouverture, mesuré le 2026-12-07)
ns.On("MAP_SHOW", function()
    C_Timer.After(0, ns.Timing("Guide.Redraw", function()
        if ns.MapShown() then Redraw(true) end
    end))
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_ALIVE")
events:RegisterEvent("PLAYER_UNGHOST")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if aimPending then Aim(false) end
    elseif ns.Ready() then
        -- (libéré : fantôme ; ressuscité : plus fantôme. Le corps est connu un instant après)
        C_Timer.After(0.5, T.CheckGhost)
    end
end)

-- Après un /reload : la destination gardée et la file, le trajet recalculé
-- (en fantôme : d'abord le corps)
ns.On("READY", function()
    if ns.db and ns.char then Migrate() end
    local savedQueue = ns.char and ns.char.travelQueue
    if type(savedQueue) == "table" then
        wipe(queue)
        for _, g in ipairs(savedQueue) do
            if Valid(g) then queue[#queue + 1] = Copy(g) end
        end
    end
    local saved = ns.char and ns.char.travel
    C_Timer.After(RESUME_DELAY, function()
        if state or not ns.db.options.travel then return end
        local goal = Valid(saved) and Copy(saved) or nil
        if IsGhost() and ns.db.options.travelCorpse then
            stash = goal
            T.CheckGhost()
            return
        end
        if goal then Resume(goal) end
    end)
end)

ns.On("OPTIONS", function()
    if state and ns.db and not ns.db.options.travel then T.Cancel(false) end
end)

---------------------------------------------------------------------------
-- /mmir trajet : où tu es, ce qui est sous le curseur, le dernier calcul
---------------------------------------------------------------------------
local function Where(p)
    if not p then return L.NONE end
    return ("%s (%d : %.0f, %.0f)"):format(Zone(p), p.cont, p.x, p.y)
end

function T.Report()
    ns.Print(L.TRAVEL_REPORT_HERE, Where(Pl.PlayerPoint()))
    if ns.MapShown() then
        local point = Pl.CursorPoint()
        ns.Print(L.TRAVEL_REPORT_CURSOR, Where(point))
    end
    ns.Print(L.TRAVEL_REPORT_FLIGHTS, G.Build().known, ("%.1f"):format(Pl.Speed()))
    if state and state.goal.corpse then ns.Print(L.TRAVEL_REPORT_CORPSE) end
    if stash then ns.Print(L.TRAVEL_REPORT_STASH, T.GoalName(stash)) end
    local shown = state and state.plan or lastPlan and lastPlan.plan
    if not shown then
        ns.Print(L.TRAVEL_NONE)
    else
        -- (le style de marche, et s'il a été choisi pour ce trajet dans l'aperçu)
        local KEYS = { fastest = "TRAVEL_STYLE_FASTEST", balanced = "TRAVEL_STYLE_BALANCED", roads = "TRAVEL_STYLE_ROADS" }
        local style = L[KEYS[Pl.Style(shown.style)]]
        local own = state and state.plan == shown and state.goal.style
        ns.Print(own and L.TRAVEL_REPORT_STYLE_OWN or L.TRAVEL_REPORT_STYLE, style)
        for i, leg in ipairs(shown.legs) do
            local mark = state and i == state.index and "|cffffd100>|r " or "  "
            ns.Print("%s%d. %s  |cffaaaaaa%s|r", mark, i, T.LegText(leg), R.Clock(leg.secs))
            -- (une marche précisée par la grille : ses étages, ses ascenseurs, la surface de ses bouts)
            local nav = leg.nav
            if nav then
                ns.Print("     |cff888888%s|r", L.TRAVEL_REPORT_NAV:format(nav.floors or 0, nav.lifts or 0,
                    nav.startLayer or 0, nav.goalLayer or 0, nav.alt and L.YES or L.NO))
                -- (par le graphe des passages : ses nœuds examinés, les cases de l'A* exact)
                if nav.portals then
                    ns.Print("     |cff888888%s|r", L.TRAVEL_REPORT_PORTALS:format(nav.portalNodes or 0, nav.cells or 0))
                end
            elseif leg.kind == "walk" and leg.refined then
                ns.Print("     |cff888888%s|r", L.TRAVEL_REPORT_NAV_NONE:format(tostring(leg.navFail or leg.refined)))
            end
        end
        ns.Print("  %s %s", L.TRAVEL_TOTAL, R.Clock(shown.secs))
    end
    if #queue > 0 then
        ns.Print(L.TRAVEL_REPORT_QUEUE, #queue)
        for i, g in ipairs(queue) do ns.Print("  %d. %s", i, T.GoalName(g)) end
    end
    if ns.TravelShare and ns.TravelShare.Report then ns.TravelShare.Report() end
end

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(ticker, "OnUpdate", "Travel/Guide")
