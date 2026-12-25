-- Les donjons, pour se préparer avant d'y entrer (1.6.0 dans le module Guide ;
-- passé dans le cœur en 1.15.0 pour l'objectif Donjon, MyMapIsRich_Dungeons/Dungeon.lua, qui
-- marche le module décoché ; le Guide le reprend : MyMapIsRich_Guide/Dungeons.lua) :
--   D.List()       tous les donjons et raids, par niveau : un par instance (les
--                  ailes du Monastère, de Hache-Tripes, du Pic Rochenoire en
--                  un seul), avec ses niveaux, son entrée, et le compte de tes
--                  quêtes (faites, dans ton journal, à prendre, pas encore)
--   D.Find(mapID)  le donjon de cette instance
--   D.Entrance(d)  son entrée : u, v, et son point
--   D.Away(d)      le temps jusqu'à son entrée, et sa zone
--   D.Quests(d)    les quêtes d'un donjon pour ton personnage (ta faction, ta
--                  race, ta classe : Layers/Dungeons.lua, DN.BaseQuests), avec
--                  leur statut, et combien sont pour d'autres
--   D.InReach(d, level)  un donjon à ta portée (3 niveaux au plus au-dessus de toi)
--   D.Near(level)  les donjons à ta portée, le plus proche de ton niveau d'abord
--   D.Road(id)     la feuille de route d'une quête que tu n'as pas : les
--                  quêtes à faire avant (sa chaîne, remontée jusqu'à ce que tu
--                  peux prendre maintenant), le niveau qu'il te faut ; ou
--                  pourquoi elle n'est plus pour toi
--   D.RoadXP(road) l'XP des quêtes de la route
--   D.Opens(road, d)  les autres quêtes du donjon que la même route ouvre
-- Gardé jusqu'au prochain changement de la signature du journal (Log.Sig) ou
-- de niveau. Rien n'est pris ni rendu à ta place.
local _, root = ...
local ns = root.Plus

local D = {}
ns.DungeonPlan = D

local Db, Log, Offers = ns.Quests.Db, ns.Quests.Log, ns.Quests.Offers
local K = ns.Map.Coords

local MAX_DEPTH = 25            -- quêtes en chaîne, au plus, avant d'abandonner
local FAR_SECS = 600            -- s : une entrée sur un autre continent
local REACH = 3                 -- niveaux : à ta portée, sous toi et au-dessus
local DETOUR = 1.3              -- la marche réelle par rapport à la ligne droite

local function Pl() return ns.TravelPlanner end

local list                      -- D.List(), gardée
local quests = {}               -- mapID -> D.Quests
local roads = {}                -- questID -> D.Road

local function Forget()
    list = nil
    wipe(quests)
    wipe(roads)
end
D.Forget = Forget

---------------------------------------------------------------------------
-- Les donjons
---------------------------------------------------------------------------
-- Le nom d'un donjon dans ta langue (celui du jeu ; les ailes, le nom du donjon)
local function Name(d)
    if GetRealZoneText then
        local ok, name = pcall(GetRealZoneText, d.mapID)
        if ok and not (issecretvalue and issecretvalue(name)) and type(name) == "string" and name ~= "" then return name end
    end
    return (d.inst[2]:gsub(" %- .*$", ""))
end

-- Tes quêtes d'un donjon, comptées : d.counts = { done, log, offer, lock, total }
local function Count(d)
    local s = D.Quests(d)
    local c = { done = 0, log = 0, offer = 0, lock = 0, total = #s.list }
    for _, e in ipairs(s.list) do c[e.status] = c[e.status] + 1 end
    return c
end

function D.List()
    if list then return list end
    list = {}
    local byMap = {}
    local P = ns.Map.Data.Places and ns.Map.Data.Places()
    for _, g in ipairs(P and P.instances or {}) do
        for _, inst in ipairs(g[4] or {}) do
            local id = inst[1]
            if id and id > 0 then
                local d = byMap[id]
                local hi = inst[5] or inst[4]
                if not d then
                    d = { mapID = id, inst = inst, entrance = g, raid = inst[3] and true or false, lo = inst[4], hi = hi }
                    byMap[id] = d
                    list[#list + 1] = d
                else
                    if inst[4] and (not d.lo or inst[4] < d.lo) then d.lo = inst[4] end
                    if hi and (not d.hi or hi > d.hi) then d.hi = hi end
                end
            end
        end
    end
    for _, d in ipairs(list) do
        d.name = Name(d)
        d.counts = Count(d)
    end
    table.sort(list, function(a, b)
        if (a.lo or 0) ~= (b.lo or 0) then return (a.lo or 0) < (b.lo or 0) end
        return a.name < b.name
    end)
    return list
end

-- Ses quêtes pour toi, comptées (l'écran Donjon, le suivi) : { log, offer, lock
-- (pas encore : une chaîne avant, ton niveau), mine (les trois) }. Celles qui ne
-- sont plus pour toi n'y sont pas ; d.counts, lui, compte tout. Calculé quand on
-- le montre : la route de chaque quête, pour tous les donjons, serait long
function D.Counts(d)
    if d.open then return d.open end
    local c = { log = 0, offer = 0, lock = 0 }
    for _, e in ipairs(D.Quests(d).list) do
        if c[e.status] and not (e.status == "lock" and D.Road(e.id).status == "closed") then
            c[e.status] = c[e.status] + 1
        end
    end
    c.mine = c.log + c.offer + c.lock
    d.open = c
    return c
end

-- Au-dessus de toi, un donjon de plus tard ; en dessous, un donjon trop bas ; à
-- ta portée, entre les deux (3.5.0 : la même règle dans l'écran Donjon et dans
-- Tes objectifs)
function D.Later(d, level) return d.lo ~= nil and d.lo > level + REACH end
function D.TooLow(d, level) return (d.hi or d.lo or level) < level - REACH end
function D.InReach(d, level)
    return d.lo ~= nil and not D.Later(d, level) and not D.TooLow(d, level)
end

-- Les donjons à ta portée (sans les raids), le plus proche de ton niveau
-- d'abord : celui dont le premier niveau est le plus près du tien ; à égalité,
-- celui d'en dessous. Une liste neuve (3.5.3 : les choix de Tes objectifs)
function D.Near(level)
    local out = {}
    for i, d in ipairs(D.List()) do
        if not d.raid and D.InReach(d, level) then out[#out + 1] = { d = d, gap = math.abs(d.lo - level), i = i } end
    end
    table.sort(out, function(a, b)
        if a.gap ~= b.gap then return a.gap < b.gap end
        return a.i < b.i
    end)
    for i, x in ipairs(out) do out[i] = x.d end
    return out
end

-- Le donjon de cette instance (mapID), ou nil
function D.Find(mapID)
    for _, d in ipairs(D.List()) do
        if d.mapID == mapID then return d end
    end
end

-- Son entrée : u, v du monde, et son point (pour un itinéraire)
function D.Entrance(d)
    local u, v = K.EntranceAt(d.entrance)
    if not u then return end
    local p = Pl() and Pl().PointAtUV(u, v)
    if p then p.name = d.name end
    return u, v, p
end

-- Le temps d'un point à un autre (s), à vol d'oiseau avec le détour ; un
-- autre continent : FAR_SECS
function D.Secs(a, b)
    if not (a and b) then return FAR_SECS end
    if a.cont ~= b.cont then return FAR_SECS end
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) * DETOUR / (Pl().Speed() or 7)
end

-- Le temps jusqu'à son entrée (s), à vol d'oiseau, et la zone de l'entrée
function D.Away(d)
    local _, _, p = D.Entrance(d)
    if not p then return end
    return D.Secs(Pl().PlayerPoint(), p), Pl().ZoneName and Pl().ZoneName(p) or nil
end

---------------------------------------------------------------------------
-- Les quêtes d'un donjon
---------------------------------------------------------------------------
-- { list = { { id, name, level, minLevel, giver, status, ready } }, others }
-- status : "log" (dans ton journal ; ready : prête à rendre), "offer" (à
-- prendre), "lock" (pas encore), "done". others : les quêtes du donjon pour
-- une autre faction, race ou classe
function D.Quests(d)
    local s = quests[d.mapID]
    if s then return s end
    local DN = ns.Dungeons
    local mine = DN and DN.BaseQuests and DN.BaseQuests(d.inst) or {}
    local inLog = Log.Quests()
    local seen = {}
    for _, e in ipairs(mine) do
        seen[e.id] = true
        if e.inLog then
            e.status = "log"
            e.ready = inLog[e.id] and inLog[e.id].complete or false
        elseif e.done then
            e.status = "done"
        elseif e.offer then
            e.status = "offer"
        else
            e.status = "lock"
        end
    end
    local others = 0
    for _, id in ipairs(Db.DungeonQuests(d.mapID)) do
        local q = Db.Quest(id)
        if q and not q.hidden and not seen[id] then others = others + 1 end
    end
    s = { list = mine, others = others }
    quests[d.mapID] = s
    return s
end

---------------------------------------------------------------------------
-- La feuille de route
---------------------------------------------------------------------------
local band = bit and bit.band

-- Une quête que ton personnage peut prendre un jour : ta race, ta classe, un
-- donneur de ta faction
local function Mine(q)
    local _, _, race = UnitRace("player")
    local _, _, class = UnitClass("player")
    if q.races ~= 0 and race and band(q.races, 2 ^ (race - 1)) == 0 then return false end
    if q.classes ~= 0 and class and band(q.classes, 2 ^ (class - 1)) == 0 then return false end
    local side = UnitFactionGroup("player") == "Horde" and 2 or 1
    for _, ref in ipairs(q.starts) do
        if band(Db.React(ref), side) ~= 0 then return true end
    end
    return false
end

-- r = { id, status, quests = { { id, inLog, item } } (celles d'avant d'abord),
-- level (le niveau qu'il te faut, s'il est plus haut que le tien), item (une
-- quête de la route que commence un objet à trouver), closed (la quête qui
-- ferme la route), why (pourquoi, en clair) }
-- status : "done", "log", "offer" (rien à faire avant), "lock" (une route),
-- "closed" (plus pour toi : une voisine prise, une autre classe...)
function D.Road(id)
    local r = roads[id]
    if r then return r end
    r = { id = id, quests = {} }
    roads[id] = r
    local q = Db.Quest(id)
    local inLog = Log.Quests()
    local level = UnitLevel("player") or 1
    if inLog[id] then
        r.status = "log"
        return r
    end
    if q and not q.repeatable and Log.Done(id) then
        r.status = "done"
        return r
    end
    if Offers.Check(id) == nil then
        r.status = "offer"
        return r
    end
    local seen, added, order = {}, {}, r.quests
    local function Rollback(no, na)
        for i = #order, no + 1, -1 do order[i] = nil end
        for i = #added, na + 1, -1 do
            seen[added[i]] = nil
            added[i] = nil
        end
    end
    -- (faite, ou déjà sur la route)
    local function Has(qid) return Log.Done(qid) or seen[qid] end
    local function GroupHas(p)
        if p < 0 then return Has(-p) end
        if Has(p) then return true end
        local pq = Db.Quest(p)
        for _, other in ipairs(pq and pq.exclusive or {}) do
            if Log.Done(other) then return true end
        end
        return false
    end
    local Open
    -- (une quête à finir avant : sa propre route, puis elle. Une quête que
    -- commence un objet trouvé, souvent dans le donjon : pas de donneur où
    -- aller ; elle est sur la route, à trouver, et le circuit ne peut pas partir)
    local function Need(qid, depth)
        if Has(qid) then return true end
        if depth > MAX_DEPTH then return false end
        seen[qid] = true
        added[#added + 1] = qid
        if inLog[qid] then
            order[#order + 1] = { id = qid, inLog = true }
            return true
        end
        local oq = Db.Quest(qid)
        if oq and not oq.hidden and #oq.starts == 0 then
            r.item = r.item or qid
            order[#order + 1] = { id = qid, item = true }
            return true
        end
        if not Open(qid, depth) then return false end
        order[#order + 1] = { id = qid }
        return true
    end
    -- (la route fermée par cette quête ; notMine : pas pour ta race, ta classe, ta faction)
    local function Close(qid, notMine)
        if not r.closed then r.closed, r.notMine = qid, notMine end
        return false
    end
    -- (ce qu'il faut pour pouvoir la prendre)
    Open = function(qid, depth)
        local oq = Db.Quest(qid)
        if not (oq and not oq.hidden and not oq.skill and #oq.starts > 0) then return Close(qid) end
        if not Mine(oq) then return Close(qid, true) end
        local need = oq.minLevel > 0 and oq.minLevel or oq.level
        if need > level then r.level = math.max(r.level or 0, need) end
        if oq.maxLevel > 0 and level > oq.maxLevel then return Close(qid) end
        -- (ce qui la ferme pour de bon : sa suite, une voisine, ce qu'elle annonçait)
        if oq.nextInChain and (inLog[oq.nextInChain] or Log.Done(oq.nextInChain)) then return Close(qid) end
        for _, x in ipairs(oq.exclusive) do
            if inLog[x] or Log.Done(x) then return Close(qid) end
        end
        if oq.breadcrumb and (inLog[oq.breadcrumb] or Log.Done(oq.breadcrumb)) then return Close(qid) end
        if oq.untilDone and Log.Done(oq.untilDone) then return Close(qid) end
        if oq.disabledBy and inLog[oq.disabledBy] then return Close(qid) end
        if #oq.preAny > 0 then
            local any = false
            for _, p in ipairs(oq.preAny) do
                if Has(p) then
                    any = true
                    break
                end
            end
            if not any then
                -- (une parmi plusieurs : celle de ton journal, sinon la première qui a une route)
                local tries = {}
                for _, p in ipairs(oq.preAny) do
                    if inLog[p] then table.insert(tries, 1, p) else tries[#tries + 1] = p end
                end
                for _, p in ipairs(tries) do
                    local no, na = #order, #added
                    if Need(p, depth + 1) then
                        any = true
                        break
                    end
                    Rollback(no, na)
                end
                if not any then return false end
            end
        else
            for _, p in ipairs(oq.preAll) do
                if not GroupHas(p) and not Need(math.abs(p), depth + 1) then return false end
            end
        end
        if oq.startWith and not (inLog[oq.startWith] or Has(oq.startWith)) then
            if not Need(oq.startWith, depth + 1) then return false end
        end
        return true
    end
    if q and Open(id, 0) then
        r.status = "lock"
        if r.level and r.level <= level then r.level = nil end
    else
        r.status = "closed"
        local L = ns.L
        if r.closed and r.closed ~= id then
            r.why = (r.notMine and L.GUIDE_DG_WHY_NOT_MINE or L.GUIDE_DG_WHY_CLOSED):format(Db.Title(r.closed))
        else
            r.why = Offers.Why(id)
        end
        wipe(order)
    end
    return r
end

-- L'XP des quêtes à faire sur la route (à ton niveau)
function D.RoadXP(road)
    local n = 0
    for _, e in ipairs(road.quests) do n = n + (Db.XP(e.id) or 0) end
    return n
end

-- Les autres quêtes du donjon que la même route ouvre : { e, ... } (pas encore
-- pour toi, et toute leur route est sur celle-ci)
function D.Opens(road, d)
    local out = {}
    if not (road and road.status == "lock" and d) then return out end
    local on = { [road.id] = true }
    for _, e in ipairs(road.quests) do on[e.id] = true end
    for _, e in ipairs(D.Quests(d).list) do
        if e.status == "lock" and e.id ~= road.id then
            local other = D.Road(e.id)
            local inside = other.status == "lock" and #other.quests > 0
                and (other.level or 0) <= (road.level or UnitLevel("player") or 1)
            for _, x in ipairs(other.quests) do
                if not on[x.id] then
                    inside = false
                    break
                end
            end
            if inside then out[#out + 1] = e end
        end
    end
    return out
end

-- (ce qui change les listes : le journal, tes quêtes faites, ton niveau ; pas
-- un compteur d'objectif, 1.6.1 : Quests/Log.lua)
ns.On("QUESTS_CHANGED", function(sigChanged)
    if sigChanged == false then return end
    Forget()
end)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:SetScript("OnEvent", Forget)
