-- L'objectif « Donjon » (1.15.0, maquettes « Donjon », « Carte-Objectifs »,
-- « Suivi ») : préparer un donjon choisi. Dans le cœur : il marche le module
-- Guide décoché (les donjons et leurs quêtes : Goals/DungeonData.lua).
--   le donjon choisi   ns.char.goalDungeon (le mapID de son instance), dans
--                      l'écran Donjon (MyMapIsRich_Dungeons/DungeonScreen.lua) par « Préparer ce
--                      donjon » ou « Tout ajouter au chemin »
--   ses étapes         les quêtes à prendre, celles des chaînes qui les ouvrent
--                      et celles déjà prises (à finir hors du donjon, à
--                      rendre), dans l'ordre le plus court depuis toi, zone
--                      par zone (Order, 3.5.0), puis l'entrée. Le chemin
--                      (Path/Path.lua) les suit après tes étapes ; elles se
--                      refont quand le journal change
--   juste l'entrée     (2.8.1) DG.Direct / DG.SetDirect, gardé par donjon
--                      (ns.char.dungeonDirect) : une seule étape, l'entrée ;
--                      les quêtes ne comptent plus avant d'entrer
--   avant d'entrer     DG.Ready(d, entrance) : le niveau conseillé, la chaîne,
--                      les quêtes à prendre, le groupe de 5, et l'entrée pour
--                      le panneau et le suivi (1.15.1) ; « 2 sur 6 prêts ».
--                      Ses lignes sont dans l'ordre du chemin, numérotées (n)
--   un clic sur une ligne  DG.Go(p) : le chemin vers ce qu'elle demande ;
--                      DG.Tip(p) : ce qu'il faut y faire, chez qui et où
--   passer une étape   DG.SkipKey(key) : mise de côté, sous « Passées », hors
--                      des comptes ; un clic la reprend (DG.Unskip, 3.5.0)
--   c'est fait         toutes les quêtes que tu peux faire dans ce donjon sont
--                      prises (AllTaken, 3.5.0) ; ni le niveau, ni le groupe
--   le temps           DG.Remaining() : de toi d'étape en étape jusqu'à l'entrée,
--                      à vol d'oiseau avec le détour (DungeonData.lua, D.Secs)
-- Rien n'est pris ni rendu à ta place ; l'addon ne monte pas ton groupe.
local _, root = ...
local ns = root.Plus
local L = ns.L

local DG = {}
ns.DungeonGoal = DG

local COLOR = { 0.75, 0.54, 1 }          -- #c08aff, la couleur de l'objectif Donjon (maquette « Carte-Objectifs »)
local MAX_STEPS = 40                     -- l'entrée comprise (comme Path.lua)
local MAX_SOURCES = 40                   -- les sources d'un objet regardées (comme Quests/Where.lua)
local MAX_NAMES = 3                      -- les noms écrits dans un indice (qui lâche l'objet)
local WATCH = 3                          -- s : où tu es, regardé
local MOVED = 400                        -- yd : assez loin pour refaire l'ordre, sans trajet en cours
local AT_ENTRANCE = 120                  -- yd : « tu y es »
local cache                              -- (les étapes, gardées jusqu'à ce qui les change)
local stepOf = {}                        -- quête (ou « entrance ») -> son étape, avec cache

local function D() return ns.DungeonPlan end

-- Le donjon choisi, ou nil
function DG.Chosen()
    local id = ns.char and ns.char.goalDungeon
    return id and D() and D().Find(id) or nil
end

-- « Juste l'entrée » (2.8.1) : ce donjon se suit sans sa chaîne ni ses
-- quêtes à prendre ; le choix est gardé par donjon (ns.char.dungeonDirect)
function DG.Direct(d)
    local id = d and d.mapID
    return id ~= nil and ns.char ~= nil and ns.char.dungeonDirect ~= nil and ns.char.dungeonDirect[id] == true
end

local function StoreDirect(mapID, on)
    if not (ns.char and mapID) then return end
    ns.char.dungeonDirect = ns.char.dungeonDirect or {}
    ns.char.dungeonDirect[mapID] = on and true or nil
end

-- Choisir un donjon (et, s'il le faut, en faire l'objectif) ; direct (non
-- nil) : avec ses quêtes (false) ou juste l'entrée (true)
function DG.Choose(mapID, makeGoal, direct)
    if not ns.char then return end
    ns.char.goalDungeon = mapID
    ns.char.dungeonSkip = {}
    if direct ~= nil then StoreDirect(mapID, direct) end
    cache = nil
    if makeGoal and ns.Goals and ns.Goals.Active() ~= "dungeon" then
        ns.Goals.Set("dungeon")
    elseif ns.Goals then
        -- (déjà l'objectif, un autre donjon suivi exprès : un chemin vidé se
        -- remplit, comme quand on suit un autre objectif, 2.7.2)
        if makeGoal and ns.Goals.Emptied and ns.Goals.Emptied() then ns.Goals.Empty(false) end
        ns.Goals.Changed()
        -- (choisir, c'est partir : comme un nouvel objectif, Path/Path.lua)
        if makeGoal and ns.Path then ns.Path.Drive() end
    end
    ns.Fire("DUNGEON_GOAL", mapID)
end

-- Le point du donneur d'une quête (le plus proche de toi)
local function GiverPoint(e)
    local DN = ns.Dungeons
    return DN and DN.GiverPoint and DN.GiverPoint(e) or nil
end

local function Skipped(key) return ns.char and ns.char.dungeonSkip and ns.char.dungeonSkip[key] end

-- Une étape : { kind, label, point, index, quests, key, giver (le nom du PNJ),
-- quest (le titre de sa quête) }
local function Step(kind, label, point, quests, key)
    return { kind = kind, label = label, point = point, quests = quests, key = key }
end

local function GiverName(id)
    local Db = ns.Quests.Db
    return id and Db.Name and Db.Name(id) or nil
end

local function Forget() cache = nil end

---------------------------------------------------------------------------
-- L'ordre le plus court : de toi à l'entrée, par toutes les étapes, une zone
-- finie avant la suivante, et d'abord celle où tu es (zone, si elle a des
-- étapes ; demandé par le joueur, 3.5.0). Le plus proche d'abord, puis on déplace un arrêt
-- (ou plusieurs qui se suivent) tant que cela raccourcit. Une quête de chaîne
-- reste après celles qui l'ouvrent (after). À vol d'oiseau : le vrai trajet se
-- calcule au départ
---------------------------------------------------------------------------
local CROSS = 3000                       -- s : changer de continent, cher (on finit d'abord celui où tu es)
local SWITCH = 1e5                       -- s : changer de zone, si cher qu'on n'y revient pas
local PASSES = 4                         -- tours d'amélioration, au plus
local MAX_BLOCK = 12                     -- arrêts déplacés ensemble, au plus (une zone entière)

local function Order(nodes, from, to, zone)
    local n = #nodes
    if n < 2 then return nodes end
    local function Cost(a, b)
        if not (a and b) then return 0 end
        if a.cont ~= b.cont then return CROSS end
        return D().Secs(a, b)
    end
    -- (0 : toi ; n + 1 : l'entrée)
    local at, rank = { [0] = from, [n + 1] = to }, {}
    for i, st in ipairs(nodes) do at[i], rank[st] = st.point, i end
    local cost, needs = {}, {}
    for i = 0, n + 1 do
        cost[i] = {}
        for j = 0, n + 1 do
            local a, b = nodes[i], nodes[j]
            local left = a and a.zone or (i == 0 and zone)
            cost[i][j] = Cost(at[i], at[j]) + ((left and b and left ~= b.zone) and SWITCH or 0)
        end
    end
    for i, st in ipairs(nodes) do
        needs[i] = {}
        for _, x in ipairs(st.after or {}) do
            -- (avant elle, mais d'un autre groupe : déjà passée)
            if rank[x] then needs[i][rank[x]] = true end
        end
    end
    -- (le plus proche qu'on peut déjà faire)
    local path, placed = { [0] = 0 }, {}
    for k = 1, n do
        local best, bestC
        for i = 1, n do
            if not placed[i] then
                local free = true
                for x in pairs(needs[i]) do
                    if not placed[x] then free = false break end
                end
                local c = cost[path[k - 1]][i]
                if free and (not bestC or c < bestC) then best, bestC = i, c end
            end
        end
        path[k], placed[best] = best, true
    end
    path[n + 1] = n + 1
    -- (le nœud x a-t-il besoin d'un arrêt du bloc i..k ; le bloc a-t-il besoin de x)
    local function NeedsBlock(x, i, k)
        for m = i, k do if needs[x][path[m]] then return true end end
        return false
    end
    local function BlockNeeds(x, i, k)
        for m = i, k do if needs[path[m]][x] then return true end end
        return false
    end
    for _ = 1, PASSES do
        local moved = false
        for len = 1, math.min(MAX_BLOCK, n - 1) do
            for i = 1, n - len + 1 do
                local k = i + len - 1
                local s, e = path[i], path[k]
                local a, b = path[i - 1], path[k + 1]
                local gain = cost[a][s] + cost[e][b] - cost[a][b]
                local best, where = 1, nil
                for j = k + 1, n do
                    local x, y = path[j], path[j + 1]
                    if NeedsBlock(x, i, k) then break end
                    local g = gain - (cost[x][s] + cost[e][y] - cost[x][y])
                    if g > best then best, where = g, j - len + 1 end
                end
                for j = i - 1, 1, -1 do
                    local x, y = path[j - 1], path[j]
                    if BlockNeeds(y, i, k) then break end
                    local g = gain - (cost[x][s] + cost[e][y] - cost[x][y])
                    if g > best then best, where = g, j end
                end
                if where then
                    local block = {}
                    for m = 1, len do block[m] = table.remove(path, i) end
                    for m = 1, len do table.insert(path, where + m - 1, block[m]) end
                    moved = true
                end
            end
        end
        if not moved then break end
    end
    local out = {}
    for k = 1, n do out[k] = nodes[path[k]] end
    return out
end

-- Ce PNJ ou cet objet n'est que dans ce donjon
local function IsInside(ref, d)
    local spots = d and ref and ns.Quests.Db.Places(ref) or {}
    for _, p in ipairs(spots) do
        if p.inside ~= d.mapID then return false end
    end
    return #spots > 0
end

-- Où faire une quête que le jeu ne relie pas à la base : le plus proche de ses
-- monstres, de ses objets ou de leurs sources ; inside : tout est dans ce donjon
local function BasePoint(q, d)
    local Db = ns.Quests.Db
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local best, bestD, inside
    local function Try(ref)
        if IsInside(ref, d) then
            inside = true
            return
        end
        local p = GiverPoint({ giver = ref })
        local secs = p and (here and D().Secs(here, p) or 0)
        if p and (not bestD or secs < bestD) then best, bestD = p, secs end
    end
    for _, goal in ipairs(q.goals) do
        for _, ref in ipairs(goal) do Try(ref) end
    end
    for _, item in ipairs(q.items) do
        for i, src in ipairs(Db.Sources(item)) do
            if i > MAX_SOURCES then break end
            Try(src[1])
        end
    end
    local spot = not best and Db.Explore(q.id)[1]
    if spot then best = ns.TravelPlanner.PointAtUV(spot[1], spot[2]) end
    return best, not best and inside or false
end

-- Une quête de ton journal : où finir ce qu'il lui reste ("goal"), ou à qui la
-- rendre ("turnin"). Tout se passe dans ce donjon : nil, "inside". Le jeu n'en
-- relie pas toujours l'objectif (« écouter une histoire ») : la base dit alors où
-- aller, sinon celui qui la reprend, pour que la ligne ne se perde pas (3.5.0)
local function LogPoint(id, d)
    local Where, Db, Log = ns.Quests.Where, ns.Quests.Db, ns.Quests.Log
    local w = Where and Where.Of(id)
    if w and w.kind ~= "poi" then
        if d and w.inside == d.mapID then return nil, "inside" end
        return Where.Point(id), w.kind
    end
    local q = Db.Quest(id)
    if not q then return w and Where.Point(id) or nil, "poi" end
    local function Mark(point)
        point.questID, point.title = id, Db.Title(id)
        return point
    end
    local mine = Log.Quests()[id]
    local todo = not (mine and mine.complete)
    if todo and (#q.goals > 0 or #q.items > 0 or q.explore) then
        local point, inside = BasePoint(q, d)
        if point then return w and Where.Point(id) or Mark(point), "goal" end
        if inside or Db.IsDungeonQuest(id) then return nil, "inside" end
    end
    -- (rien à y faire que d'aller voir quelqu'un : à rendre, même si le jeu ne la
    -- dit pas finie)
    local kind = (todo and #Log.Goals(id) > 0) and "goal" or "turnin"
    local to = q.ends[1]
    if IsInside(to, d) then return nil, "inside" end
    if kind == "goal" and w then return Where.Point(id), kind end
    local point = to and GiverPoint({ giver = to })
    if point then return Mark(point), kind end
    return w and Where.Point(id) or nil, "poi"
end

-- Le premier donneur de cette quête qui t'est amical
local function GiverOf(id)
    local Db = ns.Quests.Db
    local q = Db.Quest(id)
    local side = UnitFactionGroup("player") == "Horde" and 2 or 1
    for _, ref in ipairs(q and q.starts or {}) do
        if bit.band(Db.React(ref), side) ~= 0 then return ref end
    end
end

DG.GiverOf = GiverOf

local function LevelOK(id)
    local q = ns.Quests.Db.Quest(id)
    if not q then return false end
    local need = q.minLevel > 0 and q.minLevel or q.level
    return need <= (UnitLevel("player") or 1)
end

-- Toutes les étapes de ce donjon, sans ordre, et la table quête -> étape.
-- Une quête qu'on ne peut pas encore prendre (ton niveau, un objet à trouver,
-- une étape sans lieu connu ou passée avant elle), ou qui se prend dans le
-- donjon, n'y est pas
local function Collect(d)
    local Db = ns.Quests.Db
    local nodes, byId = {}, {}
    local _, _, entrance = D().Entrance(d)
    local function Add(st, id)
        -- (devant la porte du donjon, souvent sous une montagne : la zone de l'entrée)
        local p = st.point
        if entrance and p.cont == entrance.cont
            and (p.x - entrance.x) ^ 2 + (p.y - entrance.y) ^ 2 <= AT_ENTRANCE ^ 2 then
            p.city = entrance.city or ns.TravelPlanner.MapPoint(entrance)
        end
        st.zone = ns.TravelPlanner.ZoneName(p)
        nodes[#nodes + 1], byId[id] = st, st
        return st
    end
    local function Take(id, giver, after, chain)
        -- (son donneur est dans le donjon : à prendre une fois dedans)
        if IsInside(giver, d) then return nil end
        local point = giver and GiverPoint({ giver = giver })
        if not point then return nil end
        local title = Db.Title(id)
        local st = Step("take", L.GUIDE_STEP_TAKE .. ns.SEP .. title, point, { id }, id)
        st.giver, st.quest, st.after, st.chain = GiverName(giver), title, after, chain
        return Add(st, id)
    end
    -- (une quête de ton journal : la finir, ou la rendre)
    local function Finish(id, point, kind, chain)
        if not point then return nil end
        local title = Db.Title(id)
        local verb = kind == "turnin" and L.GUIDE_STEP_TURNIN or L.GUIDE_DG_STEP_FINISH
        local st = Step(kind == "turnin" and "turnin" or "go", verb .. ns.SEP .. title, point, { id }, id)
        st.quest, st.chain = title, chain
        return Add(st, id)
    end
    -- (juste l'entrée : ni la chaîne ni les quêtes à prendre)
    local list = DG.Direct(d) and {} or D().Quests(d).list
    for _, e in ipairs(list) do
        if not Skipped(e.id) then
            if e.status == "offer" then
                Take(e.id, e.giver)
            elseif e.status == "log" then
                -- (une quête du donjon déjà prise : à rendre, ou à finir ailleurs que
                -- dedans ; le point du jeu seul, « poi », ne dit pas si c'est dedans)
                local point, kind = LogPoint(e.id, d)
                if kind ~= "poi" then Finish(e.id, point, kind) end
            end
        end
    end
    for _, e in ipairs(list) do
        local road = e.status == "lock" and D().Road(e.id)
        if road and road.status == "lock" then
            local before, cut = {}, false
            for _, x in ipairs(road.quests) do
                local st = byId[x.id]
                if not st and not Skipped(x.id) then
                    if x.inLog then
                        local point, kind = LogPoint(x.id, d)
                        st = Finish(x.id, point, kind, e.name)
                    elseif not x.item then
                        if ns.Quests.Offers.Check(x.id) == nil then
                            st = Take(x.id, GiverOf(x.id), nil, e.name)
                        elseif #before > 0 and not cut and LevelOK(x.id) then
                            local after = {}
                            for i, b in ipairs(before) do after[i] = b end
                            st = Take(x.id, GiverOf(x.id), after, e.name)
                        end
                    end
                end
                if st then before[#before + 1] = st else cut = true end
            end
        end
    end
    return nodes, byId
end

-- Les étapes du donjon choisi : ce que tu peux faire maintenant, dans l'ordre
-- le plus court, zone par zone ; puis la suite des chaînes (elle remonte dans
-- la liste dès que la quête d'avant est rendue) ; puis l'entrée
local orderAt                            -- { point, zone } : d'où l'ordre a été fait

function DG.Steps()
    if cache then return cache end
    local out = {}
    stepOf = {}
    local d = DG.Chosen()
    if d and D() then
        local _, _, entrance = D().Entrance(d)
        local nodes, byId = Collect(d)
        local now, later = {}, {}
        for _, st in ipairs(nodes) do
            local list = st.after and later or now
            list[#list + 1] = st
        end
        local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
        local zone = here and ns.TravelPlanner.ZoneName(here) or nil
        orderAt = here and { point = here, zone = zone } or nil
        nodes = Order(now, here, #later == 0 and entrance or nil, zone)
        local last = nodes[#nodes]
        for _, st in ipairs(Order(later, last and last.point or here, entrance, last and last.zone or zone)) do nodes[#nodes + 1] = st end
        stepOf = byId
        for i, st in ipairs(nodes) do
            st.index, st.current = i, i == 1
            if i < MAX_STEPS then out[i] = st end
        end
        if entrance and not Skipped("entrance") then
            local st = Step("go", L.GUIDE_STEP_GO .. ns.SEP .. d.name, entrance, nil, "entrance")
            st.entrance, st.index, st.current = true, #nodes + 1, #nodes == 0
            st.zone = ns.TravelPlanner.ZoneName(entrance)
            stepOf.entrance = st
            out[#out + 1] = st
        end
    end
    cache = out
    return out
end

-- L'étape d'une ligne d'« Avant d'entrer » (DG.Ready) : sa quête, la première
-- à faire de sa chaîne, ou l'entrée ; nil : pas (ou plus) sur le chemin
local function StepOf(p)
    DG.Steps()
    if p.skipped then return nil end
    if p.kind == "entrance" then return stepOf.entrance end
    if p.kind == "do" or (p.kind == "take" and not p.ok) then return stepOf[p.id] end
    if p.kind ~= "chain" then return nil end
    local best
    for _, x in ipairs(D().Road(p.id).quests) do
        local st = stepOf[x.id]
        if st and (not best or st.index < best.index) then best = st end
    end
    return best
end

-- Tu es à l'entrée du donjon, ou dedans
function DG.AtEntrance(d)
    if not d then return false end
    local DN = ns.Dungeons
    if DN and DN.Inside and DN.Inside(d.inst) then return true end
    local _, _, p = D().Entrance(d)
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    return p ~= nil and here ~= nil and here.cont == p.cont
        and math.sqrt((here.x - p.x) ^ 2 + (here.y - p.y) ^ 2) <= AT_ENTRANCE
end

-- Une quête de ton journal, pour ce donjon : le point où la finir (« go ») ou la
-- rendre (« turnin ») hors du donjon ; nil : elle se finit dedans (l'écran Donjon)
function DG.LogState(id, d)
    local point, kind = LogPoint(id, d)
    if not point or kind == "poi" then return nil end
    return point, kind == "turnin" and "turnin" or "go"
end

-- Le donneur de cette quête (e, DungeonData.lua) est dans ce donjon
function DG.TakenInside(e, d) return IsInside(e.giver, d) end

-- Les quêtes passées d'une ligne, dans l'ordre : la sienne, celles de sa chaîne
local function SkipsOf(p)
    local out = {}
    if Skipped(p.id) then out[1] = p.id end
    for _, x in ipairs(p.kind == "chain" and D().Road(p.id).quests or {}) do
        if Skipped(x.id) and x.id ~= p.id then out[#out + 1] = x.id end
    end
    return out
end

-- Ce que demande une quête d'une chaîne maintenant : la prendre, la finir ou la rendre
local function ChainLabel(id, d)
    local verb = L.GUIDE_STEP_TAKE
    if ns.Quests.Log.Quests()[id] then
        local _, kind = DG.LogState(id, d)
        verb = kind == "turnin" and L.GUIDE_STEP_TURNIN or L.GUIDE_DG_STEP_FINISH
    end
    return verb .. ns.SEP .. ns.Quests.Db.Title(id)
end

-- Les lignes qui demandent la même chose maintenant, réunies dans la première
local function Merge(rows)
    local out, by = {}, {}
    for _, p in ipairs(rows) do
        p.ids = { p.id }
        local key
        if not p.ok and not p.skipped and p.kind ~= "wait" then
            local x = p.kind == "chain" and D().Road(p.id).quests[1]
            key = p.step or (x and x.id) or p.id
        end
        local first = key and by[key]
        if first then
            first.also = first.also or {}
            first.also[#first.also + 1] = p.text
            first.ids[#first.ids + 1] = p.id
        else
            if key then by[key] = p end
            out[#out + 1] = p
        end
    end
    return out
end

-- Avant d'entrer : { { ok, text, state, kind, id, step, n }, ... }, le nombre
-- de prêts, et combien comptent (tout, sauf les étapes passées : skipped, la
-- clé de l'étape) ; entrance : l'entrée en dernier (le panneau, le suivi, l'état).
-- Le niveau et le groupe, puis les quêtes à faire dans l'ordre du chemin (step,
-- l'étape ; n, son numéro) pour le donjon choisi, l'entrée, celles qui se
-- prennent ou se font dedans (inside), les quêtes pas encore pour toi (later), et celles déjà prises (ok)
-- all (3.6.0) : les quêtes même quand tu vas juste à l'entrée (l'écran Donjon, le
-- panneau de la carte les montrent toujours). Deux quêtes qui demandent la même
-- chose maintenant (leur chaîne commence pareil) font une seule ligne, comptée
-- une fois : also, les autres ; ids, toutes
function DG.Ready(d, entrance, all)
    d = d or DG.Chosen()
    local out = {}
    if not (d and D()) then return out, 0, 0 end
    local level = UnitLevel("player") or 1
    local lo = d.lo or level
    out[#out + 1] = { kind = "level", ok = level >= lo, text = L.DG_PRE_LEVEL:format(lo),
        state = level >= lo and L.DG_STATE_OK or L.DG_STATE_LEVEL:format(level) }
    -- (juste l'entrée : les quêtes ne comptent pas)
    local list = DG.Direct(d) and not all and {} or D().Quests(d).list
    local chosen = DG.Chosen()
    local mine = chosen ~= nil and chosen.mapID == d.mapID
    -- (son chemin passe par ses quêtes)
    local follows = mine and not DG.Direct(d)
    local Db, Offers = ns.Quests.Db, ns.Quests.Offers
    local rows = {}
    for _, e in ipairs(list) do
        if e.status == "lock" then
            local road = D().Road(e.id)
            if road.status == "lock" and #road.quests > 0 then
                -- (sa quête du moment se fait, ou se prend, dans le donjon)
                local x = road.quests[1]
                local label
                if mine and x.inLog then
                    local _, kind = LogPoint(x.id, d)
                    if kind == "inside" then label = L.GUIDE_DG_STEP_FINISH .. ns.SEP .. Db.Title(x.id) end
                elseif mine and not x.item and Offers.Check(x.id) == nil and IsInside(GiverOf(x.id), d) then
                    label = L.GUIDE_STEP_TAKE .. ns.SEP .. Db.Title(x.id)
                end
                rows[#rows + 1] = { kind = "chain", id = e.id, ok = false, text = L.DG_PRE_CHAIN:format(e.name),
                    inside = label ~= nil, label = label,
                    state = #road.quests == 1 and L.TRAVEL_ONE_STEP or L.DG_STATE_STEPS:format(#road.quests) }
            elseif road.status == "lock" then
                -- (rien à faire avant elle : il te manque le niveau)
                rows[#rows + 1] = { kind = "wait", id = e.id, ok = false, text = L.DG_PRE_TAKE:format(e.name),
                    state = road.level and L.GUIDE_DG_LEVEL:format(road.level) or L.GUIDE_DG_L_LOCK }
            end
        elseif e.status == "offer" then
            rows[#rows + 1] = { kind = "take", id = e.id, ok = false, text = L.DG_PRE_TAKE:format(e.name), state = L.DG_STATE_TODO,
                inside = IsInside(e.giver, d) }
        elseif e.status == "log" and mine and DG.Steps() and stepOf[e.id] then
            -- (prise, mais il reste à la finir hors du donjon, ou à la rendre)
            local st = stepOf[e.id]
            rows[#rows + 1] = { kind = "do", id = e.id, ok = false, text = st.label,
                state = st.kind == "turnin" and L.GUIDE_DG_READY or L.GUIDE_DG_TAG_LOG }
        elseif e.status == "log" and (not follows or Skipped(e.id)) and DG.LogState(e.id, d) then
            -- (de même pour une étape passée, ou un donjon qui n'est pas ton
            -- objectif : pas d'étape)
            local _, kind = DG.LogState(e.id, d)
            local turnin = kind == "turnin"
            rows[#rows + 1] = { kind = "do", id = e.id, ok = false,
                text = (turnin and L.GUIDE_STEP_TURNIN or L.GUIDE_DG_STEP_FINISH) .. ns.SEP .. e.name,
                state = turnin and L.GUIDE_DG_READY or L.GUIDE_DG_TAG_LOG }
        elseif e.status == "log" then
            rows[#rows + 1] = { kind = "take", id = e.id, ok = true, text = L.DG_PRE_TAKE:format(e.name), state = L.DG_STATE_TAKEN }
        end
    end
    -- (l'ordre du chemin ; à égalité, celui de la liste)
    for i, p in ipairs(rows) do
        p.step = mine and not p.skipped and StepOf(p) or nil
        -- (passée : la ligne même quand rien ne lui reste à faire ; sinon, une
        -- ligne de plus par quête passée de sa chaîne)
        for _, id in ipairs(mine and not p.ok and not p.skipped and SkipsOf(p) or {}) do
            local row = p
            if p.step or p.inside or p.skipped then
                row = { kind = p.kind, id = p.id, ok = false, text = p.text }
                rows[#rows + 1] = row
            end
            row.skipped, row.state = id, L.DG_STATE_SKIPPED
            if p.kind == "chain" then row.label = ChainLabel(id, d) end
        end
        p.sort = p.ok and 2e6 or p.skipped and 1.8e6 or p.step and p.step.index or p.inside and (mine and 5e5 or 1.2e6)
            or p.kind == "wait" and 1.5e6 or 1e6
        p.at = i
    end
    table.sort(rows, function(a, b)
        if a.sort ~= b.sort then return a.sort < b.sort end
        return a.at < b.at
    end)
    rows = Merge(rows)
    -- (le groupe avant les quêtes : il n'a pas de lieu)
    local size = (IsInGroup and IsInGroup() and GetNumGroupMembers and GetNumGroupMembers()) or 1
    out[#out + 1] = { kind = "group", ok = size >= 5, text = L.DG_PRE_GROUP, state = size >= 5 and L.DG_STATE_FULL or L.DG_STATE_GROUP:format(size) }
    -- (deux lignes à la même étape : le même numéro)
    local n, last, rest = 0, nil, #rows + 1
    for i, p in ipairs(rows) do
        if p.ok or p.inside or p.kind == "wait" or (follows and not p.step) then rest = i break end
        if p.step then
            if p.step ~= last then n, last = n + 1, p.step end
            p.n = n
        end
        out[#out + 1] = p
    end
    if entrance then
        local secs, zone = D().Away(d)
        local here = DG.AtEntrance(d)
        local text = zone and L.DG_PRE_ENTRANCE:format(zone) or L.DG_PRE_ENTRANCE_ANY
        local state = here and L.DG_STATE_HERE or (secs and ns.RouteHud and ns.RouteHud.Duration(secs)) or ""
        local skipped = mine and not here and Skipped("entrance") and "entrance" or nil
        if skipped then state = L.DG_STATE_SKIPPED end
        out[#out + 1] = { kind = "entrance", ok = here, text = text, state = state, zone = zone, skipped = skipped,
            step = mine and stepOf.entrance or nil }
    end
    for i = rest, #rows do
        rows[i].later = not rows[i].ok and not rows[i].inside and not rows[i].skipped
        out[#out + 1] = rows[i]
    end
    local ready, total = 0, 0
    for _, p in ipairs(out) do
        if p.ok then ready = ready + 1 end
        if not p.skipped then total = total + 1 end
    end
    return out, ready, total
end

-- Les lignes de DG.Ready(nil, true) rangées pour l'écran (le suivi, le panneau
-- de la carte) : { { key, title, rows }, ... }, une rubrique par zone dans
-- l'ordre du chemin (la tienne d'abord), « Avant d'entrer » (le niveau, le
-- groupe) et l'entrée, celles du
-- donjon même (inside), « Pas encore », « Passées » (un clic reprend l'étape), puis
-- celles de ton journal (taken : à montrer discrètement). Le texte d'une ligne
-- (show) dit l'étape à faire maintenant : pour une chaîne, sa quête à prendre, à
-- finir ou à rendre ; deux chaînes à la même étape font une seule ligne (also)
function DG.Groups(list)
    local groups, byKey = {}, {}
    for _, p in ipairs(list) do
        local key, title
        if p.kind == "level" or p.kind == "group" then
            key, title = "before", L.DG_BEFORE
        elseif p.skipped then
            key, title = "skipped", L.DG_SKIPPED
        elseif p.kind ~= "entrance" and p.ok then
            key, title = "taken", L.GUIDE_DG_L_LOG
        elseif p.inside then
            key, title = "inside", L.DG_INSIDE
        elseif p.later then
            key, title = "later", L.GUIDE_DG_TAG_LOCK
        else
            title = p.step and p.step.zone or p.zone or L.DG_PRE_ENTRANCE_ANY
            key = "zone:" .. title
            -- (l'entrée, au bout du chemin : pas remontée dans une zone d'avant)
            local last = groups[#groups]
            if p.kind == "entrance" and last and last.key ~= key then key = "entrance" end
        end
        local g = byKey[key]
        if not g then
            g = { key = key, title = title, taken = key == "taken", rows = {} }
            byKey[key], groups[#groups + 1] = g, g
        end
        p.show = p.kind == "chain" and (p.step and p.step.label or p.label) or p.text
        -- (sa zone est déjà le titre de la rubrique)
        if p.kind == "entrance" then p.show = L.DG_PRE_ENTRANCE_ANY end
        local prev = g.rows[#g.rows]
        for _, o in ipairs(p.skipped and g.rows or {}) do
            if o.skipped == p.skipped then prev = o end
        end
        if prev and ((p.step and prev.step == p.step) or (p.skipped and prev.skipped == p.skipped)) then
            prev.also = prev.also or {}
            prev.also[#prev.also + 1] = p.text
        else
            g.rows[#g.rows + 1] = p
        end
    end
    -- (les étapes passées, l'entrée comprise : après le reste, avant ton journal)
    if byKey.skipped then
        for i, g in ipairs(groups) do
            if g == byKey.skipped then table.remove(groups, i) break end
        end
        table.insert(groups, #groups + (byKey.taken and 0 or 1), byKey.skipped)
    end
    -- (le niveau et le groupe ne servent qu'à la porte : après les zones)
    local before = byKey.before
    if before then
        table.remove(groups, 1)
        local at = #groups + 1
        for i, g in ipairs(groups) do
            if not g.key:find("^zone:") then at = i break end
        end
        table.insert(groups, at, before)
    end
    return groups
end

---------------------------------------------------------------------------
-- Un clic sur une ligne d'« Avant d'entrer » : le chemin vers elle
---------------------------------------------------------------------------
-- (le niveau et le groupe n'ont pas de lieu)
function DG.CanGo(p) return p ~= nil and (p.kind == "take" or p.kind == "do" or p.kind == "chain" or p.kind == "entrance") end

-- Où mène une ligne : son étape ; sinon (étape passée, quête déjà prise ou pas
-- encore pour toi) sa quête elle-même. nil : pas de lieu connu
-- d : son donjon, s'il n'est pas celui que tu suis
local function PointOf(p, d)
    local chosen = DG.Chosen()
    d = d or chosen
    local st = d and chosen and d.mapID == chosen.mapID and StepOf(p)
    if st then return st.point, st end
    if not d then return nil end
    local function Giver(id)
        local giver = GiverOf(id)
        return giver and GiverPoint({ giver = giver }) or nil
    end
    if p.kind == "take" and not p.ok then return Giver(p.id) end
    if p.kind == "chain" then
        local quests = D().Road(p.id).quests
        local x = quests[1]
        for _, q in ipairs(p.skipped and quests or {}) do
            if q.id == p.skipped then x = q end
        end
        if not x or x.item then return nil end
        if not x.inLog then return Giver(x.id) end
        local point = LogPoint(x.id)
        return point
    end
    -- (déjà prise : là où elle se fait ou se rend, sinon l'entrée)
    local point = (p.kind == "take" or p.kind == "do") and LogPoint(p.id) or nil
    if not point then
        local _, _, entrance = D().Entrance(d)
        point = entrance
    end
    return point
end

DG.PointOf = PointOf

-- Lancer le chemin vers une étape ou un point. L'étape en cours de l'objectif :
-- le chemin reprend, sauf si tes propres étapes passeraient devant
local picked                             -- { dest, key, kind } : le trajet lancé d'un clic vers une étape

function DG.GoPoint(point, name, step)
    local t = ns.Travel
    if not (point and t) then return false end
    local goal = t.Goal()
    if step and ns.Path and ns.Goals and ns.Goals.Call("Current") == step and #t.Queue() == 0
        and not (goal and (goal.corpse or goal.path == "hand")) then
        ns.Path.SetPaused(false)
        ns.Path.Drive(true)
        if t.Goal() then return true end
    end
    local dest = t.Copy(point)
    dest.name = dest.name or name
    picked = step and { dest = dest, key = step.key, kind = step.kind } or nil
    return t.Go(dest)
end

-- L'étape choisie d'un clic est faite avant la fin du trajet : finie, le trajet
-- va la rendre ; prise ou rendue, il reprend l'ordre du donjon
local function FollowPicked()
    local t = ns.Travel
    local goal = t and t.Goal()
    if not (picked and goal) or goal ~= picked.dest then
        picked = nil
        return
    end
    if ns.Path and ns.Path.Paused and ns.Path.Paused() then return end
    DG.Steps()
    local st = stepOf[picked.key]
    if st and st.kind == picked.kind then return end
    if st and st.kind == "turnin" then
        DG.GoPoint(st.point, st.label, st)
    elseif ns.Path then
        picked = nil
        ns.Path.Drive(true)
    end
end

function DG.Go(p)
    if not DG.CanGo(p) then return false end
    -- (une étape passée : elle reprend sa place, sans changer le trajet en cours)
    if p.skipped then
        DG.Unskip(p.skipped)
        return true
    end
    local point, st = PointOf(p)
    if not point then
        ns.Print(L.DG_NO_POINT)
        return false
    end
    return DG.GoPoint(point, st and st.label or p.text, st)
end

-- Les indices d'une ligne (3.5.0, demandé par le joueur : « tous les indices pour
-- pouvoir l'exécuter »), des phrases : pour une quête de ton journal, ce que le jeu
-- en dit, ses objectifs qui restent, sur qui se trouve un objet, à qui la rendre ;
-- full (l'info-bulle, l'étape en cours) : aussi chez qui la prendre, et la suite
-- de sa chaîne
function DG.Hints(p, full)
    local out = {}
    local Db, Log = ns.Quests.Db, ns.Quests.Log
    local st = p and not p.ok and p.step
    local id = st and st.quests and st.quests[1]
    if not id then return out end
    full = full or st.current
    if st.kind == "take" then
        if full and st.giver then
            out[1] = st.zone and L.TRACKER_TAKE_AT:format(st.giver, st.zone) or L.TRACKER_TAKE:format(st.giver)
        end
    else
        local q = Db.Quest(id)
        local mine = Log.Quests()[id]
        local to = q and q.ends[1] and Db.Name(q.ends[1])
        if st.kind == "turnin" then
            if to then out[1] = st.zone and L.TRACKER_TURNIN_AT:format(to, st.zone) or L.TRACKER_TURNIN:format(to) end
        else
            local goals = {}
            for _, o in ipairs(Log.Goals(id)) do
                if not o.finished then goals[#goals + 1] = o end
            end
            local QP = ns.QuestPanel
            local summary = QP and QP.Summary and QP.Summary(id, mine and mine.index)
            if summary then out[#out + 1] = summary end
            for _, o in ipairs(goals) do
                out[#out + 1] = o.text
                local names, seen = {}, {}
                for _, src in ipairs(o.item and Db.Sources(o.item) or {}) do
                    local name = Db.Name(src[1])
                    if name and not seen[name] and #names < MAX_NAMES then
                        seen[name], names[#names + 1] = true, name
                    end
                end
                if #names > 0 then out[#out + 1] = L.DG_FROM:format(table.concat(names, ", ")) end
            end
            if to then out[#out + 1] = L.TRACKER_THEN_TURNIN:format(to) end
        end
    end
    if full and p.kind == "chain" then
        local quests = D().Road(p.id).quests
        for i, x in ipairs(quests) do
            if x.id == id and quests[i + 1] then out[#out + 1] = L.COMPASS_THEN:format(Db.Title(quests[i + 1].id)) end
        end
    end
    return out
end

-- L'info-bulle d'une ligne : les chaînes qu'elle fait avancer (ou nil) et ses indices, chez qui
-- et où (ou nil), et la phrase du clic
function DG.Tip(p)
    local point = PointOf(p)
    local click = p.skipped and L.DG_UNSKIP_TIP or nil
    local what
    if p.also or (p.show and p.show ~= p.text) then
        what = p.show ~= p.text and p.text or nil
        for _, text in ipairs(p.also or {}) do what = what and (what .. "\n" .. text) or text end
    end
    local st = p.step
    if st and st.kind ~= "take" then
        local hints = table.concat(DG.Hints(p, true), "\n")
        if hints ~= "" then what = what and (what .. "\n" .. hints) or hints end
    end
    if not point then return what, nil, click or L.DG_NO_POINT end
    local zone = ns.TravelPlanner and ns.TravelPlanner.ZoneName(point)
    local who = p.kind ~= "entrance" and point.name or nil
    local where = who and zone and (who .. ns.SEP .. zone) or who or zone
    return what, where, click or L.DG_GO_TIP
end

-- Le temps qui reste : de toi d'étape en étape jusqu'à l'entrée (s), ou nil
function DG.Remaining()
    local steps = DG.Steps()
    if #steps == 0 or not D().Secs then return nil end
    local at = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local secs = 0
    for _, st in ipairs(steps) do
        if st.point then
            if at then secs = secs + D().Secs(at, st.point) end
            at = st.point
        end
    end
    return secs
end

-- Avec ses quêtes, ou juste l'entrée (le bouton de la barre d'action de l'écran Donjon)
function DG.SetDirect(mapID, on)
    StoreDirect(mapID, on)
    Forget()
    if ns.Goals then ns.Goals.Changed() end
    ns.Fire("DUNGEON_GOAL", mapID)
end

-- Passer une étape (View dans le panneau) : mise de côté pour ce donjon
function DG.SkipKey(key)
    if not (key and ns.char) then return end
    ns.char.dungeonSkip = ns.char.dungeonSkip or {}
    ns.char.dungeonSkip[key] = true
    Forget()
    if ns.Goals then ns.Goals.Changed() end
end

-- La reprendre (un clic sous « Passées ») : elle retrouve sa place dans l'ordre
function DG.Unskip(key)
    if not (key and Skipped(key)) then return end
    ns.char.dungeonSkip[key] = nil
    Forget()
    if ns.Goals then ns.Goals.Changed() end
end

-- C'est fait (3.5.0, dit par le joueur) : tu as pris toutes les quêtes que tu
-- peux faire dans ce donjon, et leurs chaînes sont finies ; celles qui se
-- prennent dedans comptent. Ni le niveau, ni le groupe, ni l'entrée ; ni une
-- étape passée, ni une quête trop haute pour toi, ni une chaîne dont
-- l'addon ne sait pas le lieu. Aucune quête pour toi, ou juste l'entrée : quand
-- tu y es. Rend aussi combien sont dans ton journal
local function AllTaken(d)
    local taken, log = 0, 0
    for _, e in ipairs(DG.Direct(d) and {} or D().Quests(d).list) do
        if e.status == "log" then log = log + 1 end
        if e.status == "log" or e.status == "done" then taken = taken + 1 end
    end
    for _, p in ipairs(DG.Ready(d)) do
        if not p.ok and not p.skipped then
            if p.kind == "take" then return false, log end
            if p.kind == "chain" and (p.step or p.inside) and not D().Road(p.id).level then return false, log end
        end
    end
    return taken > 0 or DG.AtEntrance(d), log
end

-- Le fournisseur (Goals/Goals.lua)
local Provider = {
    label = "GOAL_DUNGEON",
    color = COLOR,
    glyph = "diamond",
    Available = function() return ns.DungeonPlan ~= nil end,
    Steps = function() return DG.Steps() end,
    Current = function() return DG.Steps()[1] end,
    -- (passer l'étape en cours : elle est mise de côté pour ce donjon)
    Skip = function()
        local st = DG.Steps()[1]
        if st then DG.SkipKey(st.key) end
    end,
    Remaining = function() return DG.Remaining() end,
    Place = function()
        local n = #DG.Steps()
        if n > 0 then return 1, n end
    end,
    Title = function()
        local d = DG.Chosen()
        return d and L.DG_TITLE:format(d.name) or L.DG_CHOOSE
    end,
    Done = function()
        local d = DG.Chosen()
        return d ~= nil and (AllTaken(d))
    end,
    Status = function()
        local d = DG.Chosen()
        if not d then return L.DG_ST_NONE end
        local done, log = AllTaken(d)
        if done then return log > 0 and L.DG_ST_DONE:format(d.name, log) or d.name end
        local _, ready, total = DG.Ready(d, true)
        return L.DG_ST:format(d.name, ready, total)
    end,
    OpenSettings = function()
        if ns.DungeonScreen then ns.DungeonScreen.Open() else error("no screen") end
    end,
}

ns.Goals.Register("dungeon", Provider)

-- (le journal, ton niveau, ton groupe changent : les étapes se refont)
local function Changed()
    Forget()
    if ns.Goals and ns.Goals.Active() == "dungeon" then
        ns.Goals.Changed()
        FollowPicked()
    end
end
ns.On("QUESTS_CHANGED", function(sigChanged)
    if sigChanged == false then return end
    Changed()
end)
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEVEL_UP", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", function(_, event)
    if event == "GROUP_ROSTER_UPDATE" then
        -- (le groupe ne change pas l'ordre : seulement sa ligne)
        if ns.Goals and ns.Goals.Active() == "dungeon" then ns.Goals.Changed() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- (un autre continent, une pierre de foyer, la sortie d'une instance :
        -- l'ordre repart d'où tu es, une fois ta position connue)
        C_Timer.After(2, Changed)
    else
        Changed()
    end
end)
-- (tu as changé de zone, ou tu t'es éloigné sans suivre le trajet : l'ordre
-- repart d'où tu es. Pas en vol, ni pour un pas de l'autre côté d'une limite :
-- la nouvelle zone doit tenir deux regards)
local seenZone
C_Timer.NewTicker(WATCH, ns.Metered("Tick Dungeon", function()
    if not (cache and orderAt and ns.Goals and ns.Goals.Active() == "dungeon" and DG.Chosen()) then return end
    if UnitOnTaxi and UnitOnTaxi("player") then return end
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    if not here then return end
    local zone = ns.TravelPlanner.ZoneName(here)
    if zone ~= orderAt.zone then
        if zone == seenZone then Changed() end
        seenZone = zone
        return
    end
    seenZone = nil
    local goal = ns.Travel and ns.Travel.Goal()
    if goal and goal.path == "goal" then return end
    local p = orderAt.point
    if p.cont ~= here.cont or (p.x - here.x) ^ 2 + (p.y - here.y) ^ 2 > MOVED ^ 2 then Changed() end
end))
ns.On("DUNGEON_GOAL", Forget)
