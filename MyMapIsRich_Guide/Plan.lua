-- Le Guide de My Map Is Rich (module MyMapIsRich_Guide) : la grande ligne,
-- ta route de zones jusqu'au niveau 60, et ce qui sert à tout le guide (la
-- difficulté, la zone d'un point, l'XP d'un niveau à l'autre).
--
-- La route est calculée, pas écrite : depuis ta zone et ton niveau, on prend
-- la zone qui te ferait gagner le plus d'XP (2.7.2 : pesée par Plan.Ease, le
-- bas de ta difficulté compte plus que le haut) avec les quêtes qui te restent
-- (celles de ta faction, de ta race et de ta classe, pas encore faites ni
-- fermées par une autre ; sans celles de donjon ni les répétables, ni les élites
-- si le joueur les a écartées, 2.6.3), un peu moins si elle est loin ou sur un
-- autre continent ; on y fait ses quêtes dans l'ordre de leur niveau, tant
-- qu'elles sont dans ta difficulté, et on recommence depuis le niveau atteint.
-- La deuxième zone de chaque étape est l'autre choix. Une quête faite, un
-- niveau pris, une difficulté changée : la route se refait.
--   Plan.Window(level)    la difficulté : lo, hi, les niveaux des monstres que tu
--                         veux combattre (le réglage levelBelow / levelAbove du
--                         cœur, réglé dans l'écran Niveau)
--   Plan.Fit(id, lo, hi)  une quête dans la difficulté : "ok", "easy" (trop
--                         facile, ou grise) ou "hard" (ses monstres trop hauts)
--   Plan.Ease(id, lo, hi) (2.7.2) ce que compte son XP pour choisir : 1 au bas
--                         de la fourchette, EASE_TOP au haut
--   Plan.MobLevel(id)     le niveau du plus haut des monstres à tuer, ou nil
--   Plan.ZoneOf(mapID)    la zone d'une carte (une ville, une grotte : celle
--                         qui a des niveaux, Data/Map/Levels.lua ; 3.2.0 : sinon
--                         ceux pris de ses quêtes, mod.ZoneLevels), ou nil
--   Plan.Levels(mapID)    ses niveaux : lo, hi
--   Plan.QuestZone(id)    (3.2.0) la zone où se fait une quête d'après
--                         Data/Zones.lua (prise en ville : là où elle se fait), ou nil
--   Plan.Gain(level, xpIn, xp)  le niveau atteint (avec sa fraction) après xp
--   Plan.Route(done)      la route : { { zone, alt, from, to, n, here }, ... } ;
--                         nil tant qu'elle se calcule (done(route) une fois faite)
--   Plan.Mine(id, me)     une quête pour ce personnage (Plan.Me())
--   Plan.Swap(zone, alt)  (1.14.0) prendre l'autre zone d'une étape (⇄ de l'écran
--                         Niveau) ; encore une fois, la zone d'avant revient. Gardé
--                         par personnage (ns.char.guideSwap : les zones évitées)
-- Les données : Data/Zones.lua (tools/guide/build_guide.py), les quêtes de
-- chaque carte ; les quêtes elles-mêmes, leur XP : la base du cœur (Quests/Db.lua).
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not ns then return end

local Plan = {}
mod.Plan = Plan

local Db, Log = ns.Quests.Db, ns.Quests.Log
local K = ns.Map.Coords

local MAX_LEVEL = 60
local QUEST_SHARE = 0.65     -- la part des quêtes dans l'XP d'une montée (le reste : les monstres tués en route)
local MIN_GAIN = 0.5         -- niveaux : une étape de la route en fait gagner au moins autant
local MAX_STEPS = 50
local NEED_AHEAD = 1         -- niveau : une quête qui en demande un de plus que toi reste dans la zone (les monstres en route le donnent)
local FAR_CONTINENT = 0.75   -- une zone d'un autre continent compte pour autant
local FAR_PENALTY = 1.5      -- ... et la distance (en largeurs du monde) la baisse ainsi, au plus de FAR_MAX
local FAR_MAX = 0.35
local SLICE_EVERY = 40       -- quêtes passées en revue entre deux ns.Slice
local EASE_TOP = 0.6         -- (2.7.2) ce que compte l'XP d'une quête au haut de la fourchette (1 au bas : Plan.Ease)
Plan.EASE_TOP = EASE_TOP

-- L'XP pour passer chaque niveau (celle du jeu : de 1 à 2, de 2 à 3...)
Plan.XP_LEVEL = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400,
    16000, 17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400, 50800,
    54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800, 117500, 123200,
    129100, 135100, 141200, 147500, 153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800 }

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Level() return Plain(UnitLevel("player")) or 1 end

---------------------------------------------------------------------------
-- La difficulté
---------------------------------------------------------------------------
-- (2.7.2 : le haut peut être sous ton niveau, levelAbove négatif ; jamais sous le bas)
function Plan.Window(level)
    level = level or Level()
    local o = ns.db and ns.db.options or {}
    local below, above = tonumber(o.levelBelow) or 6, tonumber(o.levelAbove) or 3
    local lo = math.max(1, level - below)
    return lo, math.max(lo, level + above)
end

-- (le plus haut des monstres à tuer d'une quête : ses cibles, PNJ de la base)
local mobOf = {}
function Plan.MobLevel(id)
    local known = mobOf[id]
    if known ~= nil then return known or nil end
    local q = Db.Quest(id)
    local top = false
    for _, goal in ipairs(q and q.goals or {}) do
        local ref = goal[1]
        local npc = type(ref) == "number" and ref > 0 and Db.Npc(ref)
        -- (un monstre hostile seulement : un PNJ à qui parler ne compte pas)
        if npc and npc.react == 0 and (npc.maxLevel or 0) > 0 then
            top = math.max(top or 0, npc.maxLevel)
        end
    end
    mobOf[id] = top
    return top or nil
end

function Plan.Fit(id, lo, hi)
    local q = Db.Quest(id)
    if not q then return "ok" end
    local level = q.level > 0 and q.level or q.minLevel
    if level > 0 and level < lo then return "easy" end
    local mob = Plan.MobLevel(id)
    if (mob and mob > hi) or level > hi then return "hard" end
    return "ok"
end

-- (2.7.2) Le Guide préfère le bas de la fourchette : l'XP d'une quête compte
-- en entier au bas, pour EASE_TOP au haut (entre les deux, en ligne droite ;
-- son plus haut monstre ou son niveau). Seulement pour choisir : l'XP gagnée
-- reste la vraie.
function Plan.Ease(id, lo, hi)
    if hi <= lo then return 1 end
    local q = Db.Quest(id)
    if not q then return 1 end
    local d = math.max(q.level > 0 and q.level or q.minLevel, Plan.MobLevel(id) or 0)
    local pos = math.max(0, math.min(1, (d - lo) / (hi - lo)))
    return 1 - (1 - EASE_TOP) * pos
end

---------------------------------------------------------------------------
-- Les zones
---------------------------------------------------------------------------
local function LevelsTable() return ns.Map.Data.Levels and ns.Map.Data.Levels() or {} end
-- (3.2.0) Les zones que Data/Map/Levels.lua n'a pas encore (une zone nouvelle de Forever) :
-- leurs niveaux pris de leurs quêtes, Data/Zones.lua (tools/guide/build_guide.py)
local function Guessed() return mod.ZoneLevels or {} end

function Plan.Levels(mapID)
    local lv = mapID and (LevelsTable()[mapID] or Guessed()[mapID])
    if lv then return lv[1], lv[2] end
end

-- (3.2.0 : une zone de Levels.lua passe devant une zone devinée plus bas dans la
-- chaîne, une grotte qui aurait beaucoup de quêtes reste dans sa zone)
local zoneOf = {}
function Plan.ZoneOf(mapID)
    if not mapID then return end
    local known = zoneOf[mapID]
    if known ~= nil then return known or nil end
    local levels, guessed, at, found, guess = LevelsTable(), Guessed(), mapID, false, false
    for _ = 1, 6 do
        if levels[at] then
            found = at
            break
        end
        if guessed[at] and not guess then guess = at end
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(at)
        at = info and info.parentMapID
        if not at or at == 0 then break end
    end
    found = found or guess
    zoneOf[mapID] = found
    return found or nil
end

-- (3.2.0) La carte de chaque quête dans Data/Zones.lua, faite une fois : une quête
-- prise en ville y est rangée là où elle se fait
local mapOfQuest
function Plan.QuestZone(id)
    if not mapOfQuest then
        mapOfQuest = {}
        for mapID, list in pairs(mod.QuestZones or {}) do
            for _, q in ipairs(list) do mapOfQuest[q] = mapID end
        end
    end
    return Plan.ZoneOf(mapOfQuest[id])
end

-- Une zone de départ (ses niveaux commencent à 1 : celle d'une race). Le
-- guide ne la propose que si tu y es : ses quêtes sont faites pour une race,
-- et la base ne le dit pas toujours (celles des Zephras de Forever)
function Plan.StartZone(mapID)
    local lo = Plan.Levels(mapID)
    return lo ~= nil and lo <= 1
end

-- Le milieu d'une zone sur le monde, et son continent (yards du jeu)
local middle = {}
function Plan.Middle(mapID)
    local m = middle[mapID]
    if m == nil then
        m = false
        local u, v = K.ToWorld(mapID, 0.5, 0.5)
        local Pl = ns.TravelPlanner
        local w = Pl and Pl.WorldOf(mapID, 0.5, 0.5)
        if u then m = { u = u, v = v, cont = w and w.cont } end
        middle[mapID] = m
    end
    return m or nil
end

---------------------------------------------------------------------------
-- L'XP
---------------------------------------------------------------------------
-- Le niveau atteint, avec sa fraction (23.4 : niveau 23, 40 % du suivant),
-- depuis level et xpIn (l'XP déjà prise dans ce niveau), après xp de plus
function Plan.Gain(level, xpIn, xp)
    xpIn = (xpIn or 0) + (xp or 0)
    while level < MAX_LEVEL do
        local need = Plan.XP_LEVEL[level] or math.huge
        if xpIn < need then return level + xpIn / need, level, xpIn end
        xpIn = xpIn - need
        level = level + 1
    end
    return MAX_LEVEL, MAX_LEVEL, 0
end

-- Ton personnage, une fois pour une liste de quêtes
local function Bit(n) return n and n > 0 and 2 ^ (n - 1) or 0 end
function Plan.Me()
    local _, _, raceID = UnitRace("player")
    local _, _, classID = UnitClass("player")
    return { level = Level(), race = Bit(raceID), class = Bit(classID),
        side = UnitFactionGroup("player") == "Horde" and 2 or 1, inLog = Log.Quests() }
end

local function Has(mask, b)
    if not mask or mask == 0 or b == 0 then return true end
    return bit.band(mask, b) ~= 0
end

-- Une quête pour ce personnage, pas encore faite : sa race, sa classe, un
-- donneur de sa faction ; ni de donjon, ni répétable, ni de métier, ni de
-- celles que l'addon ne propose jamais ; ni fermée par une autre (2.6.1 : sa
-- suite, une exclusive, la quête où elle mène, faites ou dans ton journal)
local Offers = ns.Quests.Offers
function Plan.Mine(id, me)
    local q = Db.Quest(id)
    if not q or q.hidden or q.skill or q.repeatable or #q.starts == 0 then return false end
    if not (Has(q.races, me.race) and Has(q.classes, me.class)) then return false end
    if Db.Instance(id) then return false end
    local friendly = false
    for _, ref in ipairs(q.starts) do
        if bit.band(Db.React(ref), me.side) ~= 0 then
            friendly = true
            break
        end
    end
    if not friendly then return false end
    -- (2.6.3 : une élite écartée par le joueur, sauf déjà dans ton journal)
    if Offers and Offers.EliteOut and not me.inLog[id] and Offers.EliteOut(id) then return false end
    if Offers and Offers.Gone then return not Offers.Gone(id, me.inLog) end
    return not Log.Done(id)
end

---------------------------------------------------------------------------
-- La route
---------------------------------------------------------------------------
-- Les quêtes de chaque zone pour ce personnage, rangées par niveau :
-- { [zone] = { { id, level, mob }, ... } }
local function Pools(me)
    local pools, n = {}, 0
    for mapID, list in pairs(mod.QuestZones or {}) do
        local zone = Plan.ZoneOf(mapID)
        if zone then
            local pool = pools[zone] or {}
            pools[zone] = pool
            for _, id in ipairs(list) do
                n = n + 1
                if n % SLICE_EVERY == 0 then ns.Slice() end
                if Plan.Mine(id, me) then
                    local q = Db.Quest(id)
                    local level = q.level > 0 and q.level or q.minLevel
                    pool[#pool + 1] = { id = id, level = level, need = q.minLevel > 0 and q.minLevel or level,
                        mob = Plan.MobLevel(id) or level }
                end
            end
        end
    end
    for _, pool in pairs(pools) do
        table.sort(pool, function(a, b)
            if a.level ~= b.level then return a.level < b.level end
            return a.id < b.id
        end)
    end
    return pools
end

-- Les quêtes d'une zone faites dans l'ordre de leur niveau, depuis ce niveau :
-- le niveau atteint (avec sa fraction), l'XP prise dans ce niveau, le nombre
-- de quêtes, l'XP des quêtes. Une quête trop facile est laissée, une quête
-- dont un monstre est au-dessus de la difficulté aussi ; une quête trop haute
-- arrête la zone : les suivantes le sont aussi.
-- (mark : les quêtes faites sont notées dans taken, pour les étapes suivantes)
-- (2.7.2 : en cinquième, l'XP pesée par Plan.Ease, qui note la zone : le bas
-- de la fourchette passe devant)
local function Simulate(pool, level, xpIn, taken, mark)
    local n, total, eased = 0, 0, 0
    for _, e in ipairs(pool) do
        if not taken[e.id] then
            local lo, hi = Plan.Window(level)
            -- (rangées par niveau : une quête trop haute, les suivantes le sont aussi ; une
            -- quête dont un monstre seulement est trop haut est sautée)
            if e.need > level + NEED_AHEAD or e.level > hi then break end
            if e.level >= lo and e.mob <= hi then
                local xp = Db.XP(e.id, level) or 0
                if xp > 0 then
                    n, total = n + 1, total + xp
                    eased = eased + xp * Plan.Ease(e.id, lo, hi)
                    if mark then taken[e.id] = true end
                    local _, lv, rest = Plan.Gain(level, xpIn, xp / QUEST_SHARE)
                    level, xpIn = lv, rest
                    if level >= MAX_LEVEL then break end
                end
            end
        end
    end
    return level, xpIn, n, total, eased
end

local function Near(a, b)
    if not (a and b) or a == b then return 1 end
    local ma, mb = Plan.Middle(a), Plan.Middle(b)
    if not (ma and mb) then return FAR_CONTINENT end
    local k = (ma.cont and mb.cont and ma.cont ~= mb.cont) and FAR_CONTINENT or 1
    local d = math.sqrt((ma.u - mb.u) ^ 2 + (ma.v - mb.v) ^ 2)
    return k * (1 - math.min(FAR_MAX, d * FAR_PENALTY))
end

-- La zone où tu es (celle qui a des niveaux)
function Plan.HereZone()
    local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    mapID = ok and Plain(mapID) or nil
    return Plan.ZoneOf(mapID)
end

local function Build()
    local me = Plan.Me()
    local pools = Pools(me)
    local level = me.level
    local xpIn = Plain(UnitXP("player")) or 0
    local here, prev = Plan.HereZone(), nil
    local steps, taken = {}, {}
    for step = 1, MAX_STEPS do
        if level >= MAX_LEVEL then break end
        local best, second, small, mine
        -- (les zones autour de ton niveau ; 2.7.2 : autour du haut de la
        -- fourchette quand il est sous ton niveau, des zones plus basses entrent)
        local _, top = Plan.Window(level)
        top = math.min(level, top)
        for zone, pool in pairs(pools) do
            ns.Slice()
            local zlo, zhi = Plan.Levels(zone)
            if zlo and zhi >= top - 2 and zlo <= top + 4 and (zone == here or not Plan.StartZone(zone)) then
                local lv, rest, n, _, eased = Simulate(pool, level, xpIn, taken)
                local gain = (lv + rest / (Plan.XP_LEVEL[lv] or 1)) - (level + xpIn / (Plan.XP_LEVEL[level] or 1))
                local c = n > 0 and { zone = zone, score = eased * Near(prev or here, zone), level = lv, xpIn = rest, n = n }
                if c and (gain >= MIN_GAIN or lv >= MAX_LEVEL) then
                    if not best or c.score > best.score then
                        best, second = c, best
                    elseif not second or c.score > second.score then
                        second = c
                    end
                    if step == 1 and zone == here then mine = c end
                elseif c and (not small or c.score > small.score) then
                    -- (moins d'un demi-niveau : seulement si aucune zone ne fait mieux)
                    small = c
                end
            end
        end
        -- (la première étape : ta zone, si elle te fait encore monter ; l'autre choix, la meilleure ailleurs)
        if mine and best ~= mine then best, second = mine, best end
        -- (1.14.0 : une zone que tu as écartée par ⇄ laisse la place à l'autre)
        local avoid = ns.char and ns.char.guideSwap
        if avoid and best and second and avoid[best.zone] then best, second = second, best end
        best = best or small
        if not best then break end
        -- (les quêtes faites dans cette zone ne comptent plus pour les étapes suivantes ; la
        -- même zone deux fois de suite : une seule étape, plus longue)
        Simulate(pools[best.zone], level, xpIn, taken, true)
        local last = steps[#steps]
        if last and last.zone == best.zone then
            last.to, last.n = best.level, last.n + best.n
        else
            steps[#steps + 1] = { zone = best.zone, alt = second and second.zone, from = level, to = best.level,
                n = best.n, here = best.zone == here }
        end
        prev = best.zone
        level, xpIn = best.level, best.xpIn
    end
    return steps
end

-- (gardée jusqu'à ce qui la change : une quête prise ou rendue, un niveau, la difficulté)
local route, job, waiting = nil, nil, {}
function Plan.Route(done)
    if route then return route end
    if done then waiting[#waiting + 1] = done end
    if not job then
        job = ns.Job(Build, function(result)
            job = nil
            route = result
            local list = waiting
            waiting = {}
            for _, fn in ipairs(list) do pcall(fn, result) end
            ns.Fire("GUIDE_ROUTE")
        end)
    end
end

function Plan.Swap(zone, alt)
    if not (ns.char and zone) then return end
    ns.char.guideSwap = ns.char.guideSwap or {}
    local avoid = ns.char.guideSwap
    -- (la zone gardée avait été écartée pour celle-ci : on revient en arrière)
    if alt and avoid[alt] then avoid[alt] = nil else avoid[zone] = true end
    Plan.Forget()
    Plan.Route()
end

function Plan.Forget()
    route = nil
    if job then
        job.Cancel()
        job = nil
    end
end

-- Les donjons d'une tranche de niveaux (pas les raids) : { inst, ... } dans
-- l'ordre de leur niveau mini ; inst = { mapID d'instance, nom, raid, mini, maxi }
function Plan.Dungeons(from, to)
    local out, seen = {}, {}
    local P = ns.Map.Data.Places and ns.Map.Data.Places()
    for _, g in ipairs(P and P.instances or {}) do
        for _, inst in ipairs(g[4] or {}) do
            if not inst[3] and inst[4] and inst[4] <= to and (inst[5] or inst[4]) >= from and not seen[inst[2]] then
                seen[inst[2]] = true
                out[#out + 1] = { inst = inst, entrance = g }
            end
        end
    end
    table.sort(out, function(a, b) return a.inst[4] < b.inst[4] end)
    return out
end

-- (ce qui change la route)
local signature
ns.On("QUESTS_CHANGED", function(sigChanged)
    if sigChanged == false then return end   -- (un compteur d'objectif : rien, Quests/Log.lua)
    local ids = {}
    for id in pairs(Log.Quests()) do ids[#ids + 1] = id end
    table.sort(ids)
    -- (2.6.1 : la liste des quêtes faites, arrivée après la connexion, la change aussi)
    local epoch = Log.DoneEpoch and Log.DoneEpoch() or 0
    local sig = Level() .. ":" .. epoch .. ":" .. table.concat(ids, ",")
    if sig == signature then return end
    signature = sig
    Plan.Forget()
end)
ns.On("OPTIONS", function() Plan.Forget() end)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:SetScript("OnEvent", function() Plan.Forget() end)
