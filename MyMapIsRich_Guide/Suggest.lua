-- Le Guide de My Map Is Rich (module MyMapIsRich_Guide) : que faire
-- maintenant ? Deux ou trois propositions, chacune avec ce qu'elle rapporte,
-- le temps qu'elle prend et pourquoi :
--   Rester ici        les quêtes à prendre dans ta zone, et celles de ton
--                     journal à y finir ou à y rendre
--   Changer de zone   la zone qui rapporte le plus pour le temps, trajet compris
--                     (un peu plus si c'est la suite de ta route : Plan.lua)
--   Un donjon         de ton niveau, avec ses quêtes à prendre ou en cours
--                     (réglage guideDungeons)
-- Les quêtes sont celles que tu peux prendre (Quests/Offers.lua du cœur), dans
-- ta fourchette (Plan.Fit : 3.2.1, les quêtes de levelBelow à levelAbove
-- niveaux autour du tien) ; les autres sont dites dans le « Pourquoi ». Sans les
-- quêtes élites si le joueur les a écartées (2.6.3, Offers.EliteOut), ni les
-- répétables déjà faites une fois (3.3.2 : Log.Done les sait rendues).
-- Le rythme (guidePace) : fast, l'XP à l'heure (les quêtes qui rapportent peu
-- pour leur temps sont laissées) ; balanced, le même, avec un plus pour les
-- chaînes commencées et ta route ; all, toutes les quêtes (aussi les faciles).
-- (2.7.2) Sauf au plus rapide, les quêtes du bas de ta difficulté pèsent plus
-- que celles du haut (Plan.Ease) : le Guide va vers les zones plus faciles.
-- Et « À prendre » : les donneurs des quêtes que tu peux prendre, dans ta
-- difficulté, du plus proche au plus loin.
--   S.Get(done)      { cards, take, level, lo, hi, pace } ; nil tant qu'il se
--                    calcule (done(result) une fois fait)
--   S.CardFor(zone)  (2.6.1) la proposition pour une zone, n'importe laquelle
--                    (nil : pas prêt, ou rien à y faire)
--   S.ShowOnMap(x)   la carte glisse jusqu'à une proposition ou un donneur
--   S.GoTo(giver)    l'itinéraire jusqu'à un donneur
--   S.Explain()      /mmir guide pourquoi : les propositions et leurs raisons
-- Rien n'est pris ni rendu à ta place : le guide montre et emmène.
-- (1.6.1) Le calcul attend la route de zones (Plan.Route) au lieu de se faire
-- deux fois ; il est refait en arrière-plan, carte fermée, peu après ce qui le
-- change (la signature du journal, un niveau, une zone), pour que la carte le
-- trouve prêt ; les temps de trajet calculés sont gardés (TravelSecs).
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not ns then return end
local L = ns.L

local S = {}
mod.Suggest = S

local Plan = mod.Plan
local Db, Log, Offers = ns.Quests.Db, ns.Quests.Log, ns.Quests.Offers
local K = ns.Map.Coords

local QUEST_SECS = 300       -- s : une quête prise et faite (ses objectifs, la marche dans la zone)
local LOG_SECS = 240         -- s : une quête du journal à finir
local TURNIN_SECS = 45       -- s : une quête finie, à rendre
local DUNGEON_SECS = 2700    -- s : un donjon, en groupe
local DUNGEON_SHARE = 0.5    -- la part de ses quêtes dans l'XP d'un donjon (le reste : ses monstres)
local QUEST_SHARE = 0.65     -- ... dans l'XP d'une zone (comme Plan.lua)
local LOW_XP = 0.6           -- le plus rapide : une quête sous 60 % de l'XP moyenne de sa zone est laissée
local CHAIN_BONUS, CHAIN_MAX = 0.05, 0.3
local ROUTE_BONUS = 1.2      -- équilibré : la zone suivante de ta route
local HERE_BONUS = 1.1       -- ... et la tienne
local MIN_ZONE = 3           -- quêtes : une autre zone en propose au moins autant
local REFINE = 3             -- les meilleures zones dont le trajet est vraiment calculé
local FAR_SECS = 900         -- s : un trajet vers un autre continent, sans calcul
local TAKE_MAX = 40
local SLICE_EVERY = 25
local TRAVEL_CELL = 400      -- yd : d'aussi près, le même temps de trajet gardé
local TRAVEL_KEPT = 200      -- temps de trajet gardés au plus
local RESORT_MOVE = 100      -- yd : « À prendre » remis dans l'ordre quand tu as bougé d'autant
local WARM_AFTER = 2         -- s : refait en arrière-plan, après le dernier changement

local function Pl() return ns.TravelPlanner end
local function T() return ns.Travel end

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

---------------------------------------------------------------------------
-- Les textes
---------------------------------------------------------------------------
local function Num(n)
    n = math.floor((n or 0) + 0.5)
    return _G.BreakUpLargeNumbers and _G.BreakUpLargeNumbers(n) or tostring(n)
end
S.Num = Num

function S.XP(n) return L.QUESTS_XP_SHORT:format(Num(n)) end

function S.Duration(secs)
    local H = ns.RouteHud
    if H and H.Duration then return H.Duration(secs) end
    return ("%d min"):format(math.max(1, math.floor((secs or 0) / 60 + 0.5)))
end

-- « 1,5 » : un nombre à une décimale, avec la virgule de ta langue
function S.Decimal(x)
    local s = ("%.1f"):format(x or 0):gsub("%.0$", "")
    return (s:gsub("%.", L.GUIDE_DECIMAL))
end

function S.ZoneName(mapID)
    local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name or ("#" .. tostring(mapID))
end

---------------------------------------------------------------------------
-- Les points
---------------------------------------------------------------------------
-- Le point d'un donneur le plus proche de toi (u, v du monde)
local function Nearest(spots, hu, hv)
    local best, bestD
    for _, p in ipairs(spots or {}) do
        local d = hu and (p[1] - hu) ^ 2 + (p[2] - hv) ^ 2 or 0
        if not bestD or d < bestD then best, bestD = p, d end
    end
    return best
end

-- Le point du monde d'une place (pour un itinéraire), avec un nom
local function PointAt(spot, name)
    local p = spot and Pl() and Pl().PointAtUV(spot[1], spot[2])
    if p then p.name = name end
    return p
end

-- Le temps du trajet (s) : calculé (les vols, les bateaux, les routes ; sans la
-- grille de marche, plus rapide), sinon à vol d'oiseau
local function Rough(here, point)
    if not (here and point) then return FAR_SECS end
    if here.cont ~= point.cont then return FAR_SECS end
    local d = math.sqrt((here.x - point.x) ^ 2 + (here.y - point.y) ^ 2)
    return d * 1.3 / (Pl().Speed() or 7)
end

-- (1.6.1 : un trajet calculé est gardé, de ta case de TRAVEL_CELL yards jusqu'à
-- la case de la cible, jusqu'à un niveau, un vol appris ou un réglage changé)
local travelKept, travelCount = {}, 0
local function Cell(p) return p.cont .. ":" .. math.floor(p.x / TRAVEL_CELL) .. ":" .. math.floor(p.y / TRAVEL_CELL) end

local function Travel(here, point)
    if not (here and point) then return FAR_SECS end
    local key = Cell(here) .. ">" .. Cell(point)
    local secs = travelKept[key]
    if secs then return secs end
    -- (2.7.1 : le calcul s'arrête en route, quelques ms par image, au lieu de
    -- figer une image entière ; le même temps de trajet : ns.Sliced, Core.lua)
    local ok, plan = ns.Sliced(Pl().Find, { cont = here.cont, x = here.x, y = here.y },
        { cont = point.cont, x = point.x, y = point.y }, { blind = true, slice = true })
    if not (ok and plan and plan.secs) then return Rough(here, point) end
    if travelCount >= TRAVEL_KEPT then
        wipe(travelKept)
        travelCount = 0
    end
    travelKept[key] = plan.secs
    travelCount = travelCount + 1
    return plan.secs
end

local function ForgetTravel()
    wipe(travelKept)
    travelCount = 0
end

---------------------------------------------------------------------------
-- Le calcul
---------------------------------------------------------------------------
local function Bucket(zones, zone)
    local b = zones[zone]
    if not b then
        b = { zone = zone, offers = {}, log = {}, hard = 0, hardTop = 0, easy = 0, lowxp = 0 }
        zones[zone] = b
    end
    return b
end

-- (un donneur de ta faction, que la carte n'a pas vu démentir cette quête)
local function Giver(q, id, side)
    local Learn = ns.Quests.Learn
    for _, ref in ipairs(q.starts or {}) do
        if bit.band(Db.React(ref), side) ~= 0 and not (Learn and Learn.NotOffered(id, ref)) then
            if #Db.Places(ref) > 0 then return ref end
        end
    end
end

local function Weigh(b, pace, level)
    local list, kept = b.offers, {}
    if pace == "fast" and #list >= 3 then
        local sum = 0
        for _, o in ipairs(list) do sum = sum + o.xp end
        local floor = LOW_XP * sum / #list
        for _, o in ipairs(list) do
            if o.xp >= floor then kept[#kept + 1] = o else b.lowxp = b.lowxp + 1 end
        end
    else
        kept = list
    end
    b.chosen = kept
    local xp, chains, elite, eased, nEased = 0, 0, 0, 0, 0
    for _, o in ipairs(kept) do
        xp = xp + o.xp
        eased, nEased = eased + o.xp * (o.ease or 1), nEased + (o.ease or 1)
        local _, total = Db.ChainPlace(o.id)
        if total > 1 then chains = chains + 1 end
        if Db.IsElite(o.id) then elite = elite + 1 end
    end
    local turnin = 0
    for _, e in ipairs(b.log) do
        xp = xp + e.xp
        eased = eased + e.xp
        if e.done then turnin = turnin + 1 end
        local q = Db.Quest(e.id)
        if q and q.nextInChain then chains = chains + 1 end
    end
    b.xp, b.chains, b.elite = xp, chains, elite
    b.eased, b.nEased = eased, nEased
    b.n, b.nLog, b.nTurnin = #kept, #b.log, turnin
    b.secs = #kept * QUEST_SECS + (#b.log - turnin) * LOG_SECS + turnin * TURNIN_SECS
    -- (le donneur qui a le plus de quêtes : là où l'on va en arrivant ; 3.2.0 : un
    -- donneur de la zone d'abord, celui d'une ville seulement s'il n'y en a pas)
    local count, best, city = {}, nil, nil
    for _, o in ipairs(kept) do
        count[o.ref] = (count[o.ref] or 0) + 1
        if o.away then
            if not city or count[o.ref] > count[city.ref] then city = o end
        elseif not best or count[o.ref] > count[best.ref] then
            best = o
        end
    end
    b.hub = best or city
    b.level = level
end

local function Score(b, pace, nextZone, hereZone)
    local secs = math.max(60, b.secs + (b.travel or 0))
    -- (2.7.2 : sauf au plus rapide, les quêtes du bas de ta difficulté comptent
    -- plus, Plan.Ease ; celles de ton journal comptent en entier)
    if pace == "all" then return ((b.nEased or b.n) + b.nLog) / (1 + secs / 3600) end
    local s = (pace == "balanced" and b.eased or b.xp) / secs
    if pace == "balanced" then
        s = s * (1 + math.min(CHAIN_MAX, CHAIN_BONUS * b.chains))
        if b.zone == nextZone then s = s * ROUTE_BONUS end
        if b.zone == hereZone then s = s * HERE_BONUS end
    end
    return s
end

-- Les niveaux gagnés par tant d'XP de quêtes (avec ce que les monstres en
-- route rapportent), depuis où tu en es
local function Levels(level, xp, share)
    local xpIn = Plain(UnitXP("player")) or 0
    local now = level + xpIn / (Plan.XP_LEVEL[level] or 1)
    return Plan.Gain(level, xpIn, xp / (share or QUEST_SHARE)) - now
end

-- Les raisons d'une proposition : { { plus, texte }, ... }
local function Reasons(card, b)
    local why = {}
    local function Add(plus, text) why[#why + 1] = { plus, text } end
    if card.kind == "here" then
        Add(true, L.GUIDE_WHY_HERE)
    else
        Add(true, L.GUIDE_WHY_TRAVEL:format(S.Duration(card.travel)))
        if card.onRoute then Add(true, L.GUIDE_WHY_ROUTE) end
    end
    if b.n > 0 then Add(true, L.GUIDE_WHY_QUESTS:format(b.n)) end
    if b.nLog > 0 then Add(true, L.GUIDE_WHY_LOG:format(b.nLog)) end
    if b.chains > 0 then Add(true, L.GUIDE_WHY_CHAINS:format(b.chains)) end
    if card.xp > 0 then
        Add(true, L.GUIDE_WHY_XP:format(S.XP(card.xp), S.Duration(card.secs), S.XP(card.xp * 3600 / math.max(60, card.secs))))
    end
    if b.hard > 0 then Add(false, L.GUIDE_WHY_HARD:format(b.hard, b.hardTop)) end
    if b.easy > 0 then Add(false, L.GUIDE_WHY_EASY:format(b.easy)) end
    if b.lowxp > 0 then Add(false, L.GUIDE_WHY_LOWXP:format(b.lowxp)) end
    if b.elite > 0 then Add(false, L.GUIDE_WHY_ELITE:format(b.elite)) end
    return why
end

local function Facts(b)
    local parts = {}
    if b.n > 0 then parts[#parts + 1] = L.GUIDE_FACT_TAKE:format(b.n) end
    local doing = b.nLog - b.nTurnin
    if doing > 0 then parts[#parts + 1] = L.GUIDE_FACT_DO:format(doing) end
    if b.nTurnin > 0 then parts[#parts + 1] = L.GUIDE_FACT_TURNIN:format(b.nTurnin) end
    return table.concat(parts, ns.SEP)
end

local function ZoneCard(kind, b, level, nextZone)
    local lo, hi = Plan.Levels(b.zone)
    local card = { kind = kind, zone = b.zone, title = S.ZoneName(b.zone), lo = lo, hi = hi, bucket = b,
        travel = b.travel or 0, xp = b.xp, n = b.n, nLog = b.nLog, nTurnin = b.nTurnin, onRoute = b.zone == nextZone }
    card.secs = b.secs + card.travel
    card.gain = Levels(level, b.xp)
    card.facts = Facts(b)
    card.why = Reasons(card, b)
    if kind == "here" then
        card.short = b.chains > 0 and L.GUIDE_SHORT_HERE_CHAINS:format(b.chains) or L.GUIDE_SHORT_HERE
    elseif card.onRoute then
        card.short = L.GUIDE_SHORT_ROUTE
    else
        card.short = L.GUIDE_SHORT_XPH:format(S.XP(b.xp * 3600 / math.max(60, card.secs)))
    end
    return card
end

-- Le donjon de ton niveau qui rapporte le plus (ses quêtes à prendre ou en
-- cours), ou nil
local function DungeonCard(level, here, hu, hv, offered, side)
    local best
    local inLog = Log.Quests()
    for _, d in ipairs(Plan.Dungeons(level, level + 1)) do
        ns.Slice()
        local inst = d.inst
        if inst[1] and inst[1] > 0 and inst[4] <= level + 1 then
            local offers, nLog, xp, givers = 0, 0, 0, {}
            for _, id in ipairs(Db.DungeonQuests(inst[1])) do
                local q = Db.Quest(id)
                if q and q.level <= level + 5 then
                    if inLog[id] then
                        nLog, xp = nLog + 1, xp + (Db.XP(id) or 0)
                    elseif offered[id] then
                        offers, xp = offers + 1, xp + (Db.XP(id) or 0)
                        local ref = Giver(q, id, side)
                        if ref then givers[#givers + 1] = { ref = ref, id = id } end
                    end
                end
            end
            if offers + nLog > 0 then
                local u, v = K.EntranceAt(d.entrance)
                local entrance = u and PointAt({ u, v }, K.InstanceName(inst))
                local travel = Travel(here, entrance)
                local secs = travel + DUNGEON_SECS + #givers * QUEST_SECS / 2
                local score = xp / DUNGEON_SHARE / secs
                if entrance and (not best or score > best.score) then
                    best = { kind = "dungeon", inst = inst, title = K.InstanceName(inst), lo = inst[4], hi = inst[5],
                        entrance = entrance, eu = u, ev = v, travel = travel, secs = secs, xp = xp, n = offers,
                        nLog = nLog, givers = givers, score = score }
                end
            end
        end
    end
    if not best then return end
    best.gain = Levels(level, best.xp, DUNGEON_SHARE)
    best.facts = L.GUIDE_FACT_DUNGEON:format(best.n + best.nLog)
    best.why = { { true, L.GUIDE_WHY_TRAVEL:format(S.Duration(best.travel)) },
        { true, L.GUIDE_WHY_DUNGEON_QUESTS:format(best.n + best.nLog) } }
    if best.nLog > 0 then best.why[#best.why + 1] = { true, L.GUIDE_WHY_DUNGEON_LOG:format(best.nLog) } end
    best.why[#best.why + 1] = { true, L.GUIDE_WHY_XP:format(S.XP(best.xp), S.Duration(best.secs),
        S.XP(best.xp / DUNGEON_SHARE * 3600 / best.secs)) }
    best.why[#best.why + 1] = { false, L.GUIDE_WHY_GROUP }
    best.short = best.nLog > 0 and L.GUIDE_SHORT_DUNGEON_LOG:format(best.nLog) or L.GUIDE_SHORT_GROUP
    return best
end

local function Compute()
    local me = Plan.Me()
    local level = me.level
    local lo, hi = Plan.Window(level)
    local o = ns.db and ns.db.options or {}
    local pace = o.guidePace or "balanced"
    local allLevels = Plan.All()   -- (#6 : tous les niveaux, les quêtes grises aussi)
    local here = Pl() and Pl().PlayerPoint()
    local hu, hv
    if here then hu, hv = Pl().UV(here) end
    local hereZone = Plan.HereZone()
    local zones, givers, offered = {}, {}, {}
    local n = 0
    for _, offer in ipairs(Offers.List()) do
        n = n + 1
        if n % SLICE_EVERY == 0 then ns.Slice() end
        local id = offer.id
        local q = Db.Quest(id)
        -- (2.6.3 : une quête élite écartée par le joueur n'est ni proposée ni comptée ;
        -- 3.3.2 : ni une répétable déjà faite)
        if q and not Offers.Hidden(id) and not (Offers.EliteOut and Offers.EliteOut(id))
            and not (q.repeatable and Log.Done(id)) then
            offered[id] = true
            local fit = Plan.Fit(id, lo, hi)
            -- (grise : trop facile, sauf pour Toutes les quêtes qui reprend les faciles pas grises ;
            -- #6 : tous les niveaux, Plan.All, les grises aussi)
            if offer.trivial and not allLevels then fit = "easy" elseif fit == "easy" and pace == "all" then fit = "ok" end
            local ref = Giver(q, id, me.side)
            local spot = ref and Nearest(Db.Places(ref), hu, hv)
            if spot then
                local instance = Db.Instance(id)
                if fit == "ok" or instance then
                    local g = givers[ref]
                    if not g then
                        g = { ref = ref, spot = spot, quests = {}, xp = 0 }
                        givers[ref] = g
                    end
                    g.quests[#g.quests + 1] = id
                    g.xp = g.xp + (Db.XP(id) or 0)
                    g.dungeon = g.dungeon or (instance and true or false)
                end
                local zone = not spot.inside and Plan.ZoneOf((K.ZoneAt(spot[1], spot[2])))
                -- (3.2.0 : prise en ville, une quête compte dans la zone où elle se fait)
                local away = false
                if not zone and not spot.inside then
                    zone = Plan.QuestZone(id)
                    away = zone and true or false
                end
                if zone and not instance then
                    local b = Bucket(zones, zone)
                    if fit == "ok" then
                        b.offers[#b.offers + 1] = { id = id, ref = ref, spot = spot, xp = Db.XP(id) or 0,
                            ease = Plan.Ease(id, lo, hi), away = away }
                    elseif fit == "hard" then
                        b.hard = b.hard + 1
                        b.hardTop = math.max(b.hardTop, q.level > 0 and q.level or q.minLevel)
                    else
                        b.easy = b.easy + 1
                    end
                end
            end
        end
    end
    -- (ton journal : ce qui reste à faire ou à rendre, là où c'est)
    local Where = ns.Quests.Where
    for id, lq in pairs(Log.Quests()) do
        ns.Slice()
        if not Db.Instance(id) then
            local w = Where and Where.Of(id, here)
            local zone = w and Plan.ZoneOf((K.ZoneAt(w.u, w.v)))
            if zone then
                local b = Bucket(zones, zone)
                b.log[#b.log + 1] = { id = id, done = lq.complete and true or false, xp = Db.XP(id) or 0 }
            end
        end
    end
    -- (la suite de ta route : sa première zone qui n'est pas la tienne)
    local route = Plan.Route()
    local nextZone
    for _, step in ipairs(route or {}) do
        if step.zone ~= hereZone then
            nextZone = step.zone
            break
        end
    end
    -- (les zones : leur poids, le trajet à vol d'oiseau, puis calculé pour les meilleures)
    local others = {}
    for zone, b in pairs(zones) do
        Weigh(b, pace, level)
        if zone == hereZone then
            b.travel = 0
        elseif b.n >= MIN_ZONE and b.hub and (Plan.All() or not Plan.StartZone(zone)) then
            -- (pas la zone de départ d'une autre race : Plan.StartZone ; sauf
            -- tous les niveaux, Plan.All)
            b.hubPoint = PointAt(b.hub.spot, Db.Name(b.hub.ref))
            b.travel = Rough(here, b.hubPoint)
            others[#others + 1] = b
        end
    end
    local function ByScore(a, b) return a.score > b.score end
    for _, b in ipairs(others) do b.score = Score(b, pace, nextZone, hereZone) end
    table.sort(others, ByScore)
    for i = 1, math.min(REFINE, #others) do
        ns.Slice()
        others[i].travel = Travel(here, others[i].hubPoint)
        others[i].score = Score(others[i], pace, nextZone, hereZone)
    end
    table.sort(others, ByScore)
    -- (les propositions)
    local cards = {}
    local mine = hereZone and zones[hereZone]
    if mine and mine.n + mine.nLog > 0 then
        local c = ZoneCard("here", mine, level, nextZone)
        c.score = Score(mine, pace, nextZone, hereZone)
        cards[#cards + 1] = c
    end
    if others[1] then
        local c = ZoneCard("zone", others[1], level, nextZone)
        c.score = others[1].score
        cards[#cards + 1] = c
    end
    local dungeon = o.guideDungeons ~= false and DungeonCard(level, here, hu, hv, offered, me.side)
    if dungeon then
        -- (un donjon se compare en XP par seconde, comme une zone au plus rapide)
        dungeon.score = pace == "all" and (dungeon.n + dungeon.nLog) / (1 + dungeon.secs / 3600)
            or dungeon.xp / DUNGEON_SHARE * QUEST_SHARE / dungeon.secs
        -- (2.7.2 : sauf au plus rapide, pesé comme une quête au milieu de ta difficulté)
        if pace ~= "fast" then dungeon.score = dungeon.score * (1 + Plan.EASE_TOP) / 2 end
        cards[#cards + 1] = dungeon
    end
    if #cards < 3 and others[2] then
        local c = ZoneCard("zone", others[2], level, nextZone)
        c.score = others[2].score
        cards[#cards + 1] = c
    end
    local top
    for _, c in ipairs(cards) do
        if not top or c.score > top.score then top = c end
    end
    if top then top.best = true end
    -- (« À prendre » : les donneurs, du plus proche au plus loin)
    local take = {}
    n = 0
    for _, g in pairs(givers) do
        n = n + 1
        if n % SLICE_EVERY == 0 then ns.Slice() end
        g.point = PointAt(g.spot, Db.Name(g.ref))
        if g.point and here and g.point.cont == here.cont then
            g.dist = math.sqrt((g.point.x - here.x) ^ 2 + (g.point.y - here.y) ^ 2)
        end
        local zone = not g.spot.inside and K.ZoneAt(g.spot[1], g.spot[2])
        g.zoneName = zone and S.ZoneName(zone) or nil
        take[#take + 1] = g
    end
    table.sort(take, function(a, b)
        if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
        if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
        return a.ref < b.ref
    end)
    while #take > TAKE_MAX do table.remove(take) end
    -- (2.6.1 : les zones gardées, pour la proposition de n'importe laquelle : S.CardFor)
    return { cards = cards, take = take, level = level, lo = lo, hi = hi, pace = pace, routeReady = route ~= nil,
        here = here, zones = zones, hereZone = hereZone, nextZone = nextZone, byZone = {} }
end

-- (« À prendre » dans l'ordre de là où tu es, si tu as bougé depuis le calcul)
local function ByDist(a, b)
    if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
    if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
    return a.ref < b.ref
end

local function Resort(r)
    local here = Pl() and Pl().PlayerPoint()
    local was = r.here
    if not here or (was and was.cont == here.cont and (was.x - here.x) ^ 2 + (was.y - here.y) ^ 2 < RESORT_MOVE * RESORT_MOVE) then
        return
    end
    r.here = here
    for _, g in ipairs(r.take) do
        g.dist = nil
        if g.point and g.point.cont == here.cont then
            g.dist = math.sqrt((g.point.x - here.x) ^ 2 + (g.point.y - here.y) ^ 2)
        end
    end
    table.sort(r.take, ByDist)
end

local result, job, waiting = nil, nil, {}
local routeWait = false

local function Start()
    if job then return end
    job = ns.Job(Compute, function(r)
        job = nil
        result = r
        local list = waiting
        waiting = {}
        for _, fn in ipairs(list) do pcall(fn, r) end
        ns.Fire("GUIDE_SUGGEST")
    end)
end

function S.Get(done)
    if result then
        Resort(result)
        return result
    end
    if done then waiting[#waiting + 1] = done end
    if job then return end
    -- (la route de zones d'abord : sans elle, le calcul était refait une fois
    -- qu'elle arrivait, 1.6.1. Plan.Route() relance son travail s'il a été annulé)
    if routeWait then
        Plan.Route()
        return
    end
    if not Plan.Route() then
        routeWait = true
        Plan.Route(function()
            routeWait = false
            if not result then Start() end
        end)
        return
    end
    Start()
end

-- Le résultat s'il est prêt, sans rien lancer (la pastille « 3 idées »)
function S.Ready() return result end

-- (2.6.1) La proposition pour une zone, n'importe laquelle (l'écran Niveau :
-- choisir une zone lance son circuit, Level.lua) : celle des propositions si
-- elle y est, sinon faite pour elle, gardée jusqu'au prochain calcul. nil : le
-- calcul n'est pas prêt, ou rien à y faire dans ta difficulté
function S.CardFor(zone)
    local r = result
    if not (r and zone) then return end
    for _, c in ipairs(r.cards) do
        if c.zone == zone and c.kind ~= "dungeon" then return c end
    end
    local kept = r.byZone and r.byZone[zone]
    if kept ~= nil then return kept or nil end
    local b = r.zones and r.zones[zone]
    local card = false
    if b and b.n and b.n + b.nLog > 0 then
        card = ZoneCard(zone == r.hereZone and "here" or "zone", b, r.level, r.nextZone)
    end
    if r.byZone then r.byZone[zone] = card end
    return card or nil
end

function S.Forget()
    result = nil
    if job then
        job.Cancel()
        job = nil
    end
end

-- Refait en arrière-plan, carte fermée, un instant après le dernier changement,
-- hors combat et hors instance (la carte l'y attendra) : la carte le trouve prêt
local warmToken = 0
local function Warm(token)
    if token ~= warmToken or result or job then return end
    -- (rien d'avance en veille, ni en Métiers, Équipement et Raid, où les quêtes
    -- sont cachées (2.3.4) ; s'il est demandé quand même, la carte le calcule)
    if ns.Conflict and ns.Conflict() then return end
    local goal = ns.Goals and ns.Goals.Active()
    if goal == "craft" or goal == "gear" or goal == "raid" then return end
    -- (en combat, en vol : plus tard ; les zones défilent sous un vol)
    if InCombatLockdown() or (UnitOnTaxi and UnitOnTaxi("player")) then
        C_Timer.After(WARM_AFTER, function() Warm(token) end)
        return
    end
    local inside = IsInInstance and IsInInstance()
    if inside then return end
    S.Get()
end

local function Changed()
    S.Forget()
    warmToken = warmToken + 1
    local token = warmToken
    C_Timer.After(WARM_AFTER, function() Warm(token) end)
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
local function TravelOff()
    if ns.db and ns.db.options.travel then return false end
    ns.Print(L.GUIDE_TRAVEL_OFF)
    return true
end

function S.GoTo(giver)
    if not (giver and giver.point) or TravelOff() then return end
    T().Go(T().Copy(giver.point))
end

-- La carte glisse jusque-là : une zone entière, un donjon, un donneur
function S.ShowOnMap(what)
    local view = ns.Map.View
    if not (what and view) then return end
    if ns.MapNav and ns.MapNav.SetFollow then ns.MapNav.SetFollow(false) end
    local u, v
    if what.kind == "dungeon" then
        u, v = what.eu, what.ev
    elseif what.spot then
        u, v = what.spot[1], what.spot[2]
    elseif what.zone then
        local l, r, t, b = K.Rect(what.zone)
        if l then
            view.GlideToRect(l, t, r, b, 0.95)
            return
        end
    end
    if u then
        local _, _, zoom = view.Now()
        view.Glide(u, v, math.max(14, zoom or 1))
    end
end

-- /mmir guide pourquoi
function S.Explain()
    S.Get(function(r)
        ns.Print(L.GUIDE_EXPLAIN_HEAD:format(r.level, r.lo, r.hi, L["GUIDE_PACE_" .. r.pace:upper()] or r.pace))
        if #r.cards == 0 then ns.Print(L.GUIDE_NONE) end
        for _, c in ipairs(r.cards) do
            ns.Print("|cffffd100%s|r" .. ns.SEP .. "%s%s", L["GUIDE_KIND_" .. c.kind:upper()], c.title,
                c.best and ("  |cff40ff40" .. L.GUIDE_BEST .. "|r") or "")
            for _, w in ipairs(c.why) do
                ns.Print("   %s %s", w[1] and "|cff40ff40+|r" or "|cffff7060-|r", w[2])
            end
        end
    end)
    if not result then ns.Print(L.GUIDE_COMPUTING) end
end

-- (ce qui change les propositions ; 1.6.1 : un compteur d'objectif qui avance
-- ne les change pas, Quests/Log.lua)
ns.On("QUESTS_CHANGED", function(sigChanged)
    if sigChanged == false then return end
    Changed()
end)
ns.On("OPTIONS", function()
    ForgetTravel()
    Changed()
end)
ns.On("GUIDE_ROUTE", function() if result and not result.routeReady then Changed() end end)
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "TAXIMAP_CLOSED" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", function(_, event)
    -- (un niveau, un vol peut-être appris chez un maître de vol : les trajets changent)
    if event ~= "ZONE_CHANGED_NEW_AREA" then ForgetTravel() end
    if event ~= "TAXIMAP_CLOSED" then Changed() end
end)
