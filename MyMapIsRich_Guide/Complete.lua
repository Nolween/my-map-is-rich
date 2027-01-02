-- Le Guide de My Map Is Rich (module MyMapIsRich_Guide) : l'objectif
-- « Complétion des quêtes » (demandé par un joueur, #6). Tu choisis une zone,
-- n'importe laquelle, et le Guide te fait faire toutes ses quêtes, étape par
-- étape : à tous les niveaux (les grises aussi), les élites selon le réglage
-- questElites ; pas celles de raid, ni de donjon qui se font dedans (Inside),
-- de métier, ni les répétables (aucun titre ne les demande, le joueur le 28
-- décembre 2026), ni celles que l'addon ne propose jamais. Une quête fermée
-- par une chaîne que le Guide sait faire, d'autres zones comprises, est à
-- faire : sa chaîne d'abord (Road).
-- Son écran : CompleteScreen.lua (Objectifs › Complétion).
--   CP.Zones()        les zones qui ont des quêtes pour toi, faites comprises :
--                     { { zone, name, lo, hi, total, done, now, open }, ... },
--                     par niveau (lo, puis hi), puis par nom
--   CP.Count(zone)    la zone : { total, done, now, open, states } ou nil
--   CP.Quests(zone)   ses quêtes rangées : { turnin, log, now, later, done },
--                     des listes de { id, state, level, why }
--   CP.Bucket(zone)   ce que son circuit prend (Circuit.lua : BuildZone, Grow) :
--                     toutes les quêtes à prendre maintenant, et celles du journal
--   CP.Start(zone)    en faire ton objectif : son circuit est lancé (le circuit
--                     du Guide, Circuit.lua, marqué c.goal = "complete")
--   CP.Zone()         la zone suivie (ns.char.completeZone)
--   CP.Next(zone)     la zone d'après qui a des quêtes à faire maintenant
--   CP.Ended(c)       son circuit est fini (Circuit.lua, Done) : refait s'il reste
--                     à faire, sinon il le dit et propose la zone d'après
-- L'objectif reprend les étapes du circuit comme la montée guidée (Module.lua,
-- mod.LevelGoal) ; la zone faite, son étape est « Zone suivante » : y arriver
-- lance sa complétion, et tout de suite si tu y es déjà.
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not ns then return end
local L = ns.L

local CP = {}
mod.Complete = CP

local Db, Log, Offers = ns.Quests.Db, ns.Quests.Log, ns.Quests.Offers
local COLOR = { 0.3, 0.85, 0.8 }   -- #4dd9cc, la couleur de l'objectif
CP.COLOR = COLOR
local END_DELAY = 1                -- s : le circuit fini, on regarde ce qui reste
local RESUME = 5                   -- s après que la carte est prête (le trajet reprend à 3 s : Travel/Guide.lua)

local function Pl() return ns.TravelPlanner end
local function T() return ns.Travel end
local function Plan() return mod.Plan end
local function Ci() return mod.Circuit end
local function S() return mod.Suggest end

---------------------------------------------------------------------------
-- Les quêtes de chaque zone
---------------------------------------------------------------------------
local function Bit(n) return n and n > 0 and 2 ^ (n - 1) or 0 end
local function Has(mask, b)
    if not mask or mask == 0 or b == 0 then return true end
    return bit.band(mask, b) ~= 0
end

-- (un de ces PNJ ou objets a un point hors d'une instance ; side : de ta faction)
local function Out(refs, side)
    for _, ref in ipairs(refs) do
        if not side or bit.band(Db.React(ref), side) ~= 0 then
            for _, p in ipairs(Db.Places(ref, true)) do
                if not p.inside then return true end
            end
        end
    end
    return false
end

-- Une quête de raid, ou de donjon qui ne se fait que dedans. (le joueur, 28
-- décembre 2026, de Bandanas de soie rouge : « ce n'est pas une quête de
-- donjon ») Celle de donjon compte si tout a un point dehors (Db.Places :
-- inside, l'entrée d'une instance) : un donneur de ta faction (sauf taken : au
-- journal), un preneur, chaque cible, chaque objet (qui le lâche ou le vend),
-- ses lieux à explorer. Pas si la base n'y dit rien à faire (ou n'y cite que
-- son donneur) et qu'on la rend à qui la donne : elle ne dit pas ce qu'elle
-- demande (des objets du donjon ; « Mother's Milk », le poison de Mère
-- Smolderweb). Une quête JcJ (l'étiquette 41) suit la règle du donjon : celles
-- d'Alterac, d'Arathi et du Goulet se font dans leur champ de bataille ; celles
-- des Maleterres de l'Est ou de Silithus, dehors, comptent
local PVP = 41
local function Inside(id, side, taken)
    local kind = Db.Instance(id)
    local q = Db.Quest(id)
    if not kind and q and q.tag == PVP then kind = "dungeon" end
    q = kind == "dungeon" and q
    if not q then return kind == "raid" end
    if not ((taken or Out(q.starts, side)) and Out(q.ends)) then return true end
    local said = #q.items
    for _, refs in ipairs(q.goals) do
        if not Out(refs) then return true end
        for _, ref in ipairs(refs) do
            if ref ~= q.starts[1] and ref ~= q.ends[1] then
                said = said + 1
                break
            end
        end
    end
    if said == 0 and not q.explore and q.starts[1] == q.ends[1] then return true end
    for _, item in ipairs(q.items) do
        local refs = {}
        for _, s in ipairs(Db.Sources(item)) do refs[#refs + 1] = s[1] end
        if not Out(refs) then return true end
    end
    return q.explore ~= nil and #Db.Explore(id) == 0
end

-- (comme Plan.Mine, sans ce qui est fait : la quête est pour ce personnage, sa
-- race, sa classe, un donneur de sa faction là où le Guide peut aller (un
-- point dehors : pas ceux de l'île de Zephras, hors de la carte du monde) ;
-- ni de raid, ni de donjon qui se fait dedans, ni de métier, ni répétable, ni
-- une de celles que l'addon ne propose jamais)
local function ForMe(id, me)
    local q = Db.Quest(id)
    if not q or q.hidden or q.skill or q.repeatable or #q.starts == 0 then return false end
    if not (Has(q.races, me.race) and Has(q.classes, me.class)) then return false end
    if Inside(id, me.side) then return false end
    return Out(q.starts, me.side)
end

-- [zone] = { id, ... } : les cartes de Data/Zones.lua, rangées dans leur zone
-- (Plan.ZoneOf) ; (le joueur, 29 décembre 2026) une capitale dans la sienne,
-- celle de Data/Map/Banners.lua (MapCityZones : Hurlevent dans la forêt
-- d'Elwynn, Orgrimmar dans Durotar...) : son parent est le continent, ses
-- quêtes n'étaient dans aucune zone. Fait une fois (la race, la classe, la
-- faction ne changent pas)
local byZone
local function Lists()
    if byZone then return byZone end
    if not (Db.Has() and mod.QuestZones and Plan()) then return {} end
    local _, _, raceID = UnitRace("player")
    local _, _, classID = UnitClass("player")
    local me = { race = Bit(raceID), class = Bit(classID), side = UnitFactionGroup("player") == "Horde" and 2 or 1 }
    local cities = ns.Map.Data.CityZones() or {}
    local out, seen = {}, {}
    for mapID, list in pairs(mod.QuestZones) do
        local zone = Plan().ZoneOf(cities[mapID] or mapID)
        if zone then
            out[zone] = out[zone] or {}
            seen[zone] = seen[zone] or {}
            local ids, had = out[zone], seen[zone]
            for _, id in ipairs(list) do
                if not had[id] and ForMe(id, me) then
                    had[id] = true
                    ids[#ids + 1] = id
                end
            end
        end
    end
    byZone = out
    return out
end

-- (le joueur, 28 décembre 2026 : « les étapes doivent dire comment débloquer
-- les quêtes ») Une quête fermée par des quêtes d'avant que le Guide sait
-- faire faire : sa feuille de route (le cœur, Goals/DungeonData.lua : D.Road),
-- d'autres zones comprises, chacune au journal ou chez un donneur de ta
-- faction. Pas si la route demande un niveau, une quête que commence un objet
-- (la base ne dit pas lequel), de raid ou de donjon qui se fait dedans
-- (Inside), répétable, une élite
-- écartée, ou une quête fermée pour autre chose que ses quêtes d'avant (une
-- réputation, un sort). Ni (le joueur, 28 décembre 2026) une quête de la route
-- prise ou rendue seulement sur un autre continent que celui de la zone : elle
-- reste « pas encore », et ses étapes disent toujours la chaîne. La route, ou nil
local PRE = { WHY_Q_PRE = true, WHY_Q_PRE_ANY = true, WHY_Q_START_WITH = true }
-- (l'un de ces PNJ ou objets a-t-il un point sur le continent cont ? ceux de
-- ta faction, side ; nil : tous)
local function OnCont(refs, side, cont)
    for _, ref in ipairs(refs or {}) do
        for _, p in ipairs((not side or bit.band(Db.React(ref), side) ~= 0) and Db.Places(ref) or {}) do
            if ns.Quests.Where.ContAt(p[1], p[2]) == cont then return true end
        end
    end
    return false
end

local function Road(id, zone)
    local D = ns.DungeonPlan
    if not (D and PRE[Offers.Check(id) or ""]) then return nil end
    local r = D.Road(id)
    if r.status ~= "lock" or r.level or r.item or #r.quests == 0 then return nil end
    local side = UnitFactionGroup("player") == "Horde" and 2 or 1
    local m = zone and Plan().Middle(zone)
    local cont = m and ns.Quests.Where.ContAt(m.u, m.v)
    for _, x in ipairs(r.quests) do
        local q, key = Db.Quest(x.id), not x.inLog and Offers.Check(x.id)
        local out = Offers.EliteOut and Offers.EliteOut(x.id)
        if not q or q.repeatable or Inside(x.id, side, x.inLog) or (key and not PRE[key])
            or not (x.inLog or (not out and CP.Giver(x.id, side)))
            or (cont and not (OnCont(q.ends, side, cont) and (x.inLog or OnCont(q.starts, side, cont)))) then
            return nil
        end
    end
    return r
end

-- (le donjon d'une quête : le premier point dedans de ses PNJ ou de ses
-- objets, Db.Places : inside ; nil si la base n'en a pas)
local function DungeonOf(q)
    local lists = { q.starts, q.ends, unpack(q.goals) }
    for _, item in ipairs(q.items) do
        local from = {}
        for _, s in ipairs(Db.Sources(item)) do from[#from + 1] = s[1] end
        lists[#lists + 1] = from
    end
    for _, refs in ipairs(lists) do
        for _, ref in ipairs(refs) do
            for _, p in ipairs(Db.Places(ref)) do
                local d = p.inside and ns.DungeonPlan.Find(p.inside)
                if d then return d end
            end
        end
    end
end

-- (le joueur, 29 décembre 2026, de la seconde « Destruction in Deadmines » :
-- « ne les écarte pas, mets juste une note ») Une quête dont la route passe
-- par une quête de raid, ou de donjon qui se fait dedans (Inside), reste « pas
-- encore » et compte comme avant ; sa ligne nomme celle-là, et son donjon.
-- Rien quand elle est faite (elle n'est plus sur la route) ou au journal. La
-- note, ou nil
local function After(id)
    local r = ns.DungeonPlan and ns.DungeonPlan.Road(id)
    local side = UnitFactionGroup("player") == "Horde" and 2 or 1
    for _, x in ipairs(r and r.status == "lock" and r.quests or {}) do
        if not x.inLog and Inside(x.id, side) then
            local d = DungeonOf(Db.Quest(x.id))
            -- (dedans sans instance : une quête de champ de bataille, JcJ)
            local kind = Db.Instance(x.id)
            local key = kind == "raid" and "GUIDE_COMPLETE_AFTER_RAID"
                or (not kind and "GUIDE_COMPLETE_AFTER_PVP") or "GUIDE_COMPLETE_AFTER_DUNGEON"
            return L[key]:format(Db.Title(x.id) .. (d and ns.SEP .. d.name or ""))
        end
    end
end

-- (le joueur, 29 décembre 2026 : elles comptent, avec une note) Une quête de
-- la zone prise (sauf taken : au journal) ou rendue seulement sur l'autre
-- continent : ses donneurs de ta faction, ou ses preneurs, y ont un point et
-- aucun sur celui de la zone (« ... and that note you found », de la marche
-- de l'Ouest, se rend aux Tarides). Les preneurs de toutes les factions : la
-- base n'a pas celle de chacun (Krolg, de Raene's Cleansing) ; un preneur
-- sans point (Freshly Dug Dirt) ne dit rien. Elle compte comme avant ; sa
-- ligne le dit. La note, ou nil
local function Far(id, zone, taken)
    local q = Db.Quest(id)
    local m = q and Plan().Middle(zone)
    local cont = m and ns.Quests.Where.ContAt(m.u, m.v)
    if not cont then return nil end
    local side = UnitFactionGroup("player") == "Horde" and 2 or 1
    -- (deux continents : 0 et 1, Where.ContAt)
    local function Away(refs, who) return not OnCont(refs, who, cont) and OnCont(refs, who, 1 - cont) end
    if (not taken and Away(q.starts, side)) or Away(q.ends) then return L.LEVEL_WHY_FAR end
end

-- L'état d'une quête : "turnin" (finie, à rendre), "log" (au journal), "done"
-- (rendue, ou fermée par une autre), "now" (à prendre maintenant, ou sa chaîne
-- d'abord : Road), "later" (pas encore : un niveau, une quête d'avant) ; nil :
-- elle ne compte pas (une élite écartée, une quête que tu as cachée, une quête
-- que tu as dépassée, ou que ses quêtes d'avant ferment pour toi : D.Road
-- "closed", une d'une autre race, une que l'addon ne propose jamais)
local function State(id, inLog, zone)
    local lq = inLog[id]
    if lq then return lq.complete and "turnin" or "log" end
    if Log.Done(id) or (Offers.Gone and Offers.Gone(id, inLog)) then return "done" end
    if (Offers.Hidden and Offers.Hidden(id)) or (Offers.EliteOut and Offers.EliteOut(id)) then return nil end
    local key = Offers.Check(id)
    if not key then return "now" end
    if key == "WHY_Q_LEVEL_HIGH" then return nil end
    if Road(id, zone) then return "now" end
    local r = ns.DungeonPlan and ns.DungeonPlan.Road(id)
    if r and r.status == "closed" and r.closed then return nil end
    return "later"
end

-- (refait quand ton journal bouge : Log.Sig a ton niveau, tes quêtes rendues
-- et leurs objectifs ; ou le réglage des élites, tes quêtes cachées)
local all, allKey
local function Key()
    local o = ns.db and ns.db.options
    return table.concat({ Log.Sig and Log.Sig() or "", tostring(o and o.questElites),
        tostring(Offers.NumHidden and Offers.NumHidden() or 0) }, "|")
end

local function All()
    local key = Key()
    if all and allKey == key then return all end
    local inLog = Log.Quests()
    local out = {}
    for zone, ids in pairs(Lists()) do
        local z = { zone = zone, total = 0, done = 0, now = 0, open = 0, states = {} }
        for _, id in ipairs(ids) do
            local st = State(id, inLog, zone)
            if st then
                z.total = z.total + 1
                z.states[id] = st
                if st == "done" then
                    z.done = z.done + 1
                else
                    z.open = z.open + 1
                    if st ~= "later" then z.now = z.now + 1 end
                end
            end
        end
        if z.total > 0 then out[zone] = z end
    end
    all, allKey = out, key
    return out
end

function CP.Count(zone) return zone and All()[zone] or nil end

local function Name(zone) return S() and S().ZoneName(zone) or tostring(zone) end

-- (gardée tant que All ne change pas : le suivi la lit souvent, CP.Next)
local zonesList, zonesOf
function CP.Zones()
    local now = All()
    if zonesList and zonesOf == now then return zonesList end
    local list = {}
    for zone, z in pairs(now) do
        local lo, hi = Plan().Levels(zone)
        list[#list + 1] = { zone = zone, name = Name(zone), lo = lo, hi = hi, total = z.total, done = z.done,
            now = z.now, open = z.open }
    end
    -- (le niveau de la zone d'abord, du plus bas au plus haut ; à niveaux égaux, son nom)
    table.sort(list, function(a, b)
        local alo, blo = a.lo or 99, b.lo or 99
        if alo ~= blo then return alo < blo end
        local ahi, bhi = a.hi or alo, b.hi or blo
        if ahi ~= bhi then return ahi < bhi end
        local an, bn = a.name:lower(), b.name:lower()
        if an ~= bn then return an < bn end
        return a.zone < b.zone
    end)
    zonesList, zonesOf = list, now
    return list
end

local function QuestLevel(id)
    local q = Db.Quest(id)
    if not q then return 0 end
    return q.level > 0 and q.level or q.minLevel
end

function CP.Quests(zone)
    local out = { turnin = {}, log = {}, now = {}, later = {}, done = {} }
    local z = CP.Count(zone)
    if not z then return out end
    for id, st in pairs(z.states) do
        local e = { id = id, state = st, level = QuestLevel(id) }
        -- (prise ou rendue sur l'autre continent : la note, Far ; pas encore, ou
        -- à débloquer d'abord : pourquoi, après la note ; après une quête de
        -- donjon faite dedans, laquelle, seule : After)
        local far = st ~= "done" and Far(id, zone, st == "log" or st == "turnin") or nil
        e.why = far
        if st == "later" or (st == "now" and Offers.Check(id)) then
            local why = Offers.Why and Offers.Why(id) or nil
            e.why = (st == "later" and After(id)) or (far and why and far .. ns.SEP .. why) or far or why
            local q = Db.Quest(id)
            e.need = q and (q.minLevel > 0 and q.minLevel or q.level) or 0
        end
        e.title = Db.Title(id) or tostring(id)
        table.insert(out[st], e)
    end
    local function ByLevel(a, b)
        if a.level ~= b.level then return a.level < b.level end
        if a.title ~= b.title then return a.title < b.title end
        return a.id < b.id
    end
    for key, list in pairs(out) do
        if key == "later" then
            table.sort(list, function(a, b)
                if a.need ~= b.need then return a.need < b.need end
                return ByLevel(a, b)
            end)
        else
            table.sort(list, ByLevel)
        end
    end
    return out
end

-- La zone d'après, dans l'ordre de la liste, qui a des quêtes à faire maintenant
-- (sinon la première qui en a, plus bas dans la liste)
function CP.Next(zone)
    local list, at = CP.Zones(), 0
    for i, z in ipairs(list) do if z.zone == zone then at = i end end
    for k = 1, #list do
        local z = list[(at + k - 1) % #list + 1]
        if z.zone ~= zone and z.now > 0 then return z end
    end
end

function CP.Zone() return ns.char and ns.char.completeZone or nil end

---------------------------------------------------------------------------
-- Le circuit d'une zone
---------------------------------------------------------------------------
-- (le point d'un donneur le plus proche de toi, pas dans une instance)
local function Nearest(spots, hu, hv)
    local best, bestD
    for _, p in ipairs(spots or {}) do
        if not p.inside then
            local d = hu and (p[1] - hu) ^ 2 + (p[2] - hv) ^ 2 or 0
            if not bestD or d < bestD then best, bestD = p, d end
        end
    end
    return best, bestD
end
CP.Nearest = Nearest

-- (le donneur de ta faction le plus proche, que la carte n'a pas vu démentir la quête)
local function Giver(id, side, hu, hv)
    local q = Db.Quest(id)
    local Learn = ns.Quests.Learn
    local best, bestSpot, bestD
    for _, ref in ipairs(q and q.starts or {}) do
        if bit.band(Db.React(ref), side) ~= 0 and not (Learn and Learn.NotOffered and Learn.NotOffered(id, ref)) then
            local spot, d = Nearest(Db.Places(ref), hu, hv)
            if spot and (not bestD or d < bestD) then best, bestSpot, bestD = ref, spot, d end
        end
    end
    return best, bestSpot
end
CP.Giver = Giver

local function Here()
    local here = Pl() and Pl().PlayerPoint()
    local hu, hv
    if here then hu, hv = Pl().UV(here) end
    return hu, hv
end
CP.Here = Here

-- (la quête id demande-t-elle la quête before : une de ses quêtes d'avant, ou
-- celle à commencer avant elle ? Une route range ses quêtes d'avant les unes
-- derrière les autres, pas chacune derrière celle qu'elle demande : deux
-- routes les rangeaient à l'envers, pred tournait en rond et le circuit
-- n'était plus rangé, Strangleronce 203 et 204)
local function Needs(id, before)
    local q = Db.Quest(id)
    if not q then return false end
    if q.startWith == before then return true end
    for _, p in ipairs(q.preAny) do
        if p == before then return true end
    end
    for _, p in ipairs(q.preAll) do
        if math.abs(p) == before then return true end
    end
    return false
end

-- (la dernière quête de la route, avant la i-ième, que id demande)
local function Before(road, i, id)
    for k = i - 1, 1, -1 do
        if Needs(id, road[k].id) then return road[k].id end
    end
end

-- (x ferme id et id ferme x : deux quêtes au choix, Summon Felsteed à
-- Ironforge ou à Stormwind ; une qui en ferme une autre sans retour, elles
-- restent toutes les deux, la première d'abord : CP.Bucket)
local function Either(id, x)
    local q = Db.Quest(x)
    for _, y in ipairs(q and q.exclusive or {}) do
        if y == id then return true end
    end
    return false
end

-- Ce que prend le circuit (la forme d'un seau de Suggest.lua) : toutes les
-- quêtes à prendre maintenant (chosen : le circuit les prend toutes, pas
-- seulement celles du rythme), celles du journal ; une quête à débloquer,
-- sa chaîne avant elle (pred : la quête -> celle d'avant qu'elle demande,
-- c.pred du circuit)
function CP.Bucket(zone)
    local b = { zone = zone, offers = {}, log = {}, pred = {} }
    b.chosen = b.offers
    local z = CP.Count(zone)
    if not z then return b end
    local hu, hv = Here()
    local side = UnitFactionGroup("player") == "Horde" and 2 or 1
    local inLog, seen, kept, same = Log.Quests(), {}, {}, {}
    -- (une fois chacune : la même quête d'avant en ouvre parfois plusieurs ;
    -- de deux quêtes au choix, une seule, Either ; same : celle que le circuit
    -- prend à sa place)
    local function Add(id)
        if seen[id] then return end
        seen[id] = true
        local q = Db.Quest(id)
        for _, x in ipairs(q and q.exclusive or {}) do
            if kept[x] and Either(id, x) then
                same[id] = x
                return
            end
        end
        if inLog[id] then
            kept[id] = true
            b.log[#b.log + 1] = { id = id, done = inLog[id].complete and true or false, xp = Db.XP(id) or 0 }
            return
        end
        local ref, spot = Giver(id, side, hu, hv)
        if ref then
            kept[id] = true
            b.offers[#b.offers + 1] = { id = id, ref = ref, spot = spot, xp = Db.XP(id) or 0 }
        end
    end
    local function Pred(road, i, id)
        local p = Before(road, i, id)
        return p and same[p] or p
    end
    local ids = {}
    for id in pairs(z.states) do ids[#ids + 1] = id end
    table.sort(ids)
    -- (celles de la zone d'abord, puis les chaînes à débloquer : de deux
    -- quêtes au choix, celle de la zone ; « Camping 101: Cooking » de Dun Morogh
    -- demande une des « The Great Outdoors », la route prenait celle d'Elwynn)
    for _, id in ipairs(ids) do
        local st = z.states[id]
        if st == "log" or st == "turnin" or (st == "now" and not Offers.Check(id)) then Add(id) end
    end
    for _, id in ipairs(ids) do
        if z.states[id] == "now" and Offers.Check(id) then
            local road = (Road(id, zone) or {}).quests or {}
            for i, x in ipairs(road) do
                Add(x.id)
                b.pred[x.id] = b.pred[x.id] or Pred(road, i, x.id)
            end
            b.pred[id] = Pred(road, #road + 1, id) or b.pred[id]
            Add(id)
        end
    end
    -- (x ferme id sans retour, 287 Frostmane Hold ferme 282 Senir's
    -- Observations : x attend id, sinon id est perdue ; pas si id attend déjà
    -- x, elle ne se fera pas : une voie d'Ahn'Qiraj, l'autre choisie)
    local function Waits(id, x)
        for _ = 1, #b.offers + 1 do
            id = b.pred[id]
            if not id or id == x then return id ~= nil end
        end
        return true
    end
    for _, o in ipairs(b.offers) do
        for _, x in ipairs(Db.Quest(o.id).exclusive) do
            if kept[x] and not b.pred[x] and not Either(o.id, x) and not Waits(o.id, x) then b.pred[x] = o.id end
        end
    end
    return b
end

-- Une suite de chaîne que la complétion laisse (Predict, Circuit.lua) :
-- répétable, de raid, qui se fait dedans (Inside), ou au choix avec une
-- quête du circuit (has : [id] = vrai)
function CP.Leaves(id, has)
    local q = Db.Quest(id)
    if not q or q.repeatable then return true end
    if Inside(id, UnitFactionGroup("player") == "Horde" and 2 or 1) then return true end
    for _, x in ipairs(q.exclusive) do
        if has[x] and Either(id, x) then return true end
    end
    return false
end

-- Le circuit en cours est-il celui de la complétion ?
local function Mine()
    local c = Ci() and Ci().Active()
    return (c and c.goal == "complete") and c or nil
end
CP.Mine = Mine

-- (les « Aller à <zone> » que l'écran Niveau met à ton chemin, View : ils
-- passeraient avant les étapes de la zone ; le trajet en cours aussi s'il y va)
local function DropZoneStops()
    local t = T()
    if not (t and t.Queue and t.Unqueue) then return end
    local function ZoneStop(g)
        return g ~= nil and g.path == "hand" and not g.questID and g.map ~= nil and g.mx == 0.5 and g.my == 0.5
            and g.name == Name(g.map)
    end
    local q = t.Queue()
    for i = #q, 1, -1 do
        if ZoneStop(q[i]) then t.Unqueue(i) end
    end
    -- (3.6.6 : aussi celui qui attend que le jeu redise où tu es, en donjon :
    -- T.Waiting ; il partirait à la sortie, avant les étapes de la zone)
    local g = t.Goal and t.Goal() or t.Waiting and t.Waiting()
    if t.Cancel and ZoneStop(g) then t.Cancel(false) end
end

local starting = false       -- (CP.Start en cours : Begin ne le refait pas)
local lastEnd                -- (le dernier circuit refait de lui-même : sa zone et ton journal)
local Arrived                -- (plus bas : dans la zone d'après, sa complétion commence)

-- Ce qui reste dans la zone, dit dans la discussion
local function Tell(zone)
    local z = CP.Count(zone)
    local name = Name(zone)
    if not z or z.open == 0 then
        local n = CP.Next(zone)
        if n then ns.Print(L.GUIDE_COMPLETE_ZONE_DONE, name, n.name) else ns.Print(L.GUIDE_COMPLETE_ZONE_DONE_LAST, name) end
    elseif z.now == 0 then
        ns.Print(L.GUIDE_COMPLETE_LATER, name, z.open)
    else
        ns.Print(L.GUIDE_COMPLETE_LEFT, name, z.open)
    end
end

-- En faire ton objectif : la zone suivie, son circuit lancé ; rien à y faire
-- maintenant, l'objectif la suit quand même et dit ce qui reste
function CP.Start(zone)
    if not (zone and ns.char and Ci()) then return false end
    starting = true
    ns.char.completeZone = zone
    DropZoneStops()
    local hereZone = Plan() and Plan().HereZone()
    local card = { kind = zone == hereZone and "here" or "zone", zone = zone, title = Name(zone), bucket = CP.Bucket(zone),
        goal = "complete" }
    local ok, c = pcall(Ci().Build, card)
    if not ok then
        if geterrorhandler then geterrorhandler()(c) end
        c = nil
    end
    local started = false
    if c and c.stops and #c.stops > 0 then
        c.goal = "complete"
        if ns.Path and ns.Path.SetPaused then ns.Path.SetPaused(false) end
        started = Ci().Start(c) and true or false
    else
        -- (pas de circuit : celui d'une autre zone s'arrête)
        if Mine() then Ci().Stop() end
    end
    local G = ns.Goals
    if G and G.Active() ~= "complete" then G.Set("complete") end
    starting = false
    if not started then
        Tell(zone)
        -- (rien à y faire maintenant, et déjà dans la zone d'après : elle
        -- commence ici, comme à la fin d'un circuit)
        Arrived(nil)
    end
    if G then G.Changed() end
    return started
end

-- (Circuit.lua, Done) Le circuit de la zone est fini : s'il y reste à faire
-- maintenant (une quête ouverte en route), il est refait, une fois par état de
-- ton journal ; sinon on le dit, et l'étape devient la zone d'après
function CP.Ended(c)
    if not (c and c.zone) then return end
    C_Timer.After(END_DELAY, function()
        local G = ns.Goals
        if not (G and G.Active() == "complete") or Ci().Active() or CP.Zone() ~= c.zone then return end
        local b = CP.Bucket(c.zone)
        local key = tostring(c.zone) .. ":" .. Key()
        if #b.offers + #b.log > 0 and lastEnd ~= key then
            lastEnd = key
            CP.Start(c.zone)
            return
        end
        Tell(c.zone)
        -- (déjà dans la zone d'après, sans changement de zone pour le dire :
        -- elle commence ici, pas au milieu de sa carte)
        Arrived(nil)
        G.Changed()
    end)
end

---------------------------------------------------------------------------
-- La zone faite : l'étape « Zone suivante »
---------------------------------------------------------------------------
local offerOf = {}           -- [zone] = son point (le même d'une fois à l'autre : le trajet le reconnaît)
local function Offer()
    if Mine() then return nil end
    local zone = CP.Zone()
    local z = zone and CP.Count(zone)
    if not zone or (z and z.now > 0) then return nil end
    local n = CP.Next(zone)
    if not n then return nil end
    local point = offerOf[n.zone]
    if not point then
        point = Pl() and Pl().WorldOf and Pl().WorldOf(n.zone, 0.5, 0.5)
        if not point then return nil end
        point.name = n.name
        offerOf[n.zone] = point
    end
    return { kind = "go", label = L.GUIDE_COMPLETE_NEXT:format(n.name, n.open), point = point, index = 1,
        current = true, zone = n.zone }
end

-- (dans la zone proposée, ou arrivé à son point : sa complétion commence)
function Arrived(goal)
    local G = ns.Goals
    if not (G and G.Active() == "complete") or Mine() then return end
    local o = Offer()
    if not o then return end
    local inZone = Plan() and Plan().HereZone() == o.zone
    local atPoint = goal ~= nil and goal.x == o.point.x and goal.y == o.point.y
    if inZone or atPoint then CP.Start(o.zone) end
end
ns.On("TRAVEL_ARRIVED", function(goal) Arrived(goal) end)
local zones = CreateFrame("Frame")
zones:RegisterEvent("ZONE_CHANGED_NEW_AREA")
zones:SetScript("OnEvent", function() C_Timer.After(END_DELAY, function() Arrived(nil) end) end)
-- (une connexion, un /reload : aucun changement de zone non plus ; une fois
-- le trajet gardé repris, comme le circuit, Circuit.lua)
ns.On("READY", function() C_Timer.After(RESUME, function() Arrived(nil) end) end)

-- (un autre objectif : le circuit de la complétion s'arrête, la montée guidée
-- ne le reprend pas pour elle)
ns.On("GOAL", function(key)
    if key ~= "complete" and Mine() then Ci().Stop() end
end)

---------------------------------------------------------------------------
-- L'objectif (Plus/Goals/Goals.lua) : les étapes de son circuit, comme la
-- montée guidée (mod.LevelGoal, Module.lua), seulement quand c'est le sien
---------------------------------------------------------------------------
local function LG() return mod.LevelGoal end
local function Own(name, ...)
    local g = LG()
    if Mine() and g and g[name] then return g[name](...) end
end

local Goal = {
    label = "GOAL_COMPLETE",
    color = COLOR,
    glyph = "check",
    OpenSettings = function()
        if mod.CompleteScreen then mod.CompleteScreen.Open() else error("no screen") end
    end,
    Available = function() return true end,
    Status = function()
        local zone = CP.Zone()
        if not zone then return L.GUIDE_COMPLETE_ST_NONE end
        local name = Name(zone)
        local c = Mine()
        if c and c.stops[c.at] then return L.GOAL_ST_LEVEL:format(name, c.at, #c.stops) end
        local z = CP.Count(zone)
        if not z or z.open == 0 then
            local n = CP.Next(zone)
            return n and L.GUIDE_COMPLETE_ST_NEXT:format(name, n.name) or name
        end
        return L.GUIDE_COMPLETE_ST:format(name, z.done, z.total)
    end,
    Steps = function()
        if Mine() then return Own("Steps") or {} end
        local o = Offer()
        return o and { o } or {}
    end,
    Current = function()
        if Mine() then return Own("Current") end
        return Offer()
    end,
    -- (pas encore suivi : ce qu'il lancerait, la zone suivie ou la tienne)
    Preview = function()
        if Mine() then return nil end
        local zone = CP.Zone() or (Plan() and Plan().HereZone())
        if zone and CP.Count(zone) then return L.GUIDE_COMPLETE_TITLE:format(Name(zone)) end
    end,
    Begin = function()
        if starting or Mine() then return end
        local zone = CP.Zone() or (Plan() and Plan().HereZone())
        if zone and CP.Count(zone) then CP.Start(zone) end
    end,
    Quests = function() return Own("Quests") or {} end,
    Skip = function() Own("Skip") end,
    Go = function(i) Own("Go", i) end,
    Stop = function() Own("Stop") end,
    Progress = function() return Own("Progress") or {} end,
    Place = function()
        if Mine() then return Own("Place") end
        if Offer() then return 1, 1 end
    end,
    History = function(n) return Own("History", n) or {} end,
    StepInfo = function(i) return Own("StepInfo", i) end,
    -- (le titre du suivi : la zone, faite, ou plus rien à y faire pour l'instant)
    Title = function()
        local zone = CP.Zone()
        if not zone then return nil end
        local z = CP.Count(zone)
        if not Mine() and (not z or z.open == 0) then return L.GUIDE_COMPLETE_DONE_TITLE:format(Name(zone)) end
        if not Mine() and z.now == 0 then return L.GUIDE_COMPLETE_LATER_TITLE:format(Name(zone)) end
        return L.GUIDE_COMPLETE_TITLE:format(Name(zone))
    end,
    Why = function()
        if Mine() then return Own("Why") end
        local zone, o = CP.Zone(), Offer()
        if not (zone and o) then return nil end
        local z = CP.Count(zone)
        if z and z.open > 0 then return L.GUIDE_COMPLETE_LATER_TITLE:format(Name(zone)) end
        return L.GUIDE_COMPLETE_DONE_TITLE:format(Name(zone))
    end,
    Remaining = function() return Own("Remaining") end,
    LevelAt = function() return Own("LevelAt") end,
    -- (« Ensuite » du suivi : la zone d'après, ce qu'il y reste)
    NextZone = function()
        local zone = CP.Zone()
        if not (zone and Mine()) then return nil end
        local n = CP.Next(zone)
        if n then return L.GUIDE_COMPLETE_THEN:format(n.name, n.open) end
    end,
    -- (la zone suivie n'a plus rien d'ouvert : c'est fait)
    Done = function()
        local zone = CP.Zone()
        if not zone or Mine() then return false end
        local z = CP.Count(zone)
        return z == nil or z.open == 0
    end,
}
CP.Goal = Goal

ns.Goals.Register("complete", Goal)
