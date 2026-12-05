-- La récolte (2.2.1, objectif Métiers) : les filons et les plantes, le niveau
-- de métier qu'ils demandent, ta couleur sur chacun, les plus proches de toi ;
-- et le maître de ton métier.
--   les nœuds       les objets du monde de la base (Data/Quests.lua, gardés par
--                   tools/quests/build_quests.py avec les composants), reconnus
--                   par leur nom anglais ; le niveau qu'ils demandent est celui
--                   du jeu (une table fixe, ci-dessous)
--   ta couleur      comme pour la récolte du jeu : orange jusqu'à 25 points
--                   au-dessus du niveau demandé, jaune jusqu'à 50, vert jusqu'à
--                   100, gris au-delà ; rouge (pas encore) en dessous
--   tes niveaux     Minage (ligne de compétence 186) et Herboristerie (182) :
--                   GetProfessions / GetProfessionInfo, sinon les lignes de
--                   compétences du jeu
-- Le calque Récolte (Layers/Gathering.lua) et le panneau Métiers de la carte
-- (UI/CraftPanel.lua) s'en servent.
local _, root = ...
local ns = root.Plus

local GA = {}
ns.Gathering = GA

GA.MINING, GA.HERBALISM = 186, 182

-- [nom anglais] = { métier, niveau demandé }
local NODES = {
    ["Copper Vein"] = { 186, 1 }, ["Tin Vein"] = { 186, 65 }, ["Incendicite Mineral Vein"] = { 186, 65 },
    ["Silver Vein"] = { 186, 75 }, ["Ooze Covered Silver Vein"] = { 186, 75 }, ["Lesser Bloodstone Deposit"] = { 186, 75 },
    ["Iron Deposit"] = { 186, 125 }, ["Indurium Mineral Vein"] = { 186, 150 }, ["Gold Vein"] = { 186, 155 },
    ["Ooze Covered Gold Vein"] = { 186, 155 }, ["Mithril Deposit"] = { 186, 175 }, ["Ooze Covered Mithril Deposit"] = { 186, 175 },
    ["Truesilver Deposit"] = { 186, 230 }, ["Ooze Covered Truesilver Deposit"] = { 186, 230 }, ["Dark Iron Deposit"] = { 186, 230 },
    ["Small Thorium Vein"] = { 186, 245 }, ["Ooze Covered Thorium Vein"] = { 186, 245 }, ["Rich Thorium Vein"] = { 186, 275 },
    ["Ooze Covered Rich Thorium Vein"] = { 186, 275 },
    ["Peacebloom"] = { 182, 1 }, ["Silverleaf"] = { 182, 1 }, ["Earthroot"] = { 182, 15 }, ["Mageroyal"] = { 182, 50 },
    ["Briarthorn"] = { 182, 70 }, ["Stranglekelp"] = { 182, 85 }, ["Bruiseweed"] = { 182, 100 }, ["Wild Steelbloom"] = { 182, 115 },
    ["Grave Moss"] = { 182, 120 }, ["Kingsblood"] = { 182, 125 }, ["Liferoot"] = { 182, 150 }, ["Fadeleaf"] = { 182, 160 },
    ["Goldthorn"] = { 182, 170 }, ["Khadgar's Whisker"] = { 182, 185 }, ["Wintersbite"] = { 182, 195 }, ["Firebloom"] = { 182, 205 },
    ["Purple Lotus"] = { 182, 210 }, ["Arthas' Tears"] = { 182, 220 }, ["Sungrass"] = { 182, 230 }, ["Blindweed"] = { 182, 235 },
    ["Ghost Mushroom"] = { 182, 245 }, ["Gromsblood"] = { 182, 250 }, ["Golden Sansam"] = { 182, 260 }, ["Dreamfoil"] = { 182, 270 },
    ["Mountain Silversage"] = { 182, 280 }, ["Plaguebloom"] = { 182, 285 }, ["Icecap"] = { 182, 290 }, ["Black Lotus"] = { 182, 300 },
}

-- Les métiers par leur ligne de compétence, et le sous-titre anglais de leur maître
local TRAINERS = { [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [182] = "Herbalism",
    [186] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting", [393] = "Skinning",
    [185] = "Cooking", [129] = "First Aid", [356] = "Fishing" }

local nodes                              -- { [objet] = { prof, req } }, une fois

local function Db() return ns.Quests and ns.Quests.Db end

-- Les nœuds de récolte de la base : { [objet] = { prof, req } }
function GA.Nodes()
    if nodes then return nodes end
    nodes = {}
    local db = Db()
    local data = ns.QuestData
    if not (db and data and data.objects) then return nodes end
    for id, r in pairs(data.objects) do
        local n = type(r) == "table" and NODES[r[1]]
        if n then nodes[id] = { prof = n[1], req = n[2] } end
    end
    return nodes
end

-- Tes niveaux de récolte : { [186] = niveau, [182] = niveau } (les métiers que tu as) ;
-- GA.lines[ligne] = { name, max } (leur nom dans ta langue, leur plafond)
GA.lines = {}
local skillsCache, skillsAt = nil, -10
function GA.Skills()
    local now = GetTime and GetTime() or 0
    if skillsCache and now - skillsAt < 5 then return skillsCache end
    local out = {}
    if GetProfessions and GetProfessionInfo then
        local list = { pcall(GetProfessions) }
        if list[1] then
            for i = 2, #list do
                local idx = list[i]
                if idx then
                    local ok, name, _, rank, max, _, _, line = pcall(GetProfessionInfo, idx)
                    if ok and line and type(rank) == "number" then
                        out[line] = rank
                        GA.lines[line] = { name = name, max = max }
                    end
                end
            end
        end
    end
    -- (sinon les lignes de compétences du jeu : les noms anglais, ou ceux que les métiers lus ont donnés)
    if not next(out) and GetNumSkillLines and GetSkillLineInfo then
        local names = { Mining = 186, Herbalism = 182 }
        for _, p in pairs(ns.char and ns.char.crafts or {}) do
            if p.name and p.line then names[p.name] = p.line end
        end
        for i = 1, GetNumSkillLines() or 0 do
            local ok, name, header, _, rank, _, _, max = pcall(GetSkillLineInfo, i)
            if ok and not header and names[name] and type(rank) == "number" then
                out[names[name]] = rank
                GA.lines[names[name]] = { name = name, max = max }
            end
        end
    end
    skillsCache, skillsAt = out, now
    return out
end

-- (2.3.4 : un point gagné, tes niveaux relus tout de suite)
function GA.Fresh() skillsCache = nil end

-- Les nœuds suivants (2.3.4, la bande « maintenant ») : la sorte la moins haute
-- qui te demande plus que ton niveau ; { name, req }, ou nil
function GA.Next(prof)
    local skill = GA.Skills()[prof]
    local db = Db()
    if not (skill and db) then return end
    local best
    for id, n in pairs(GA.Nodes()) do
        if n.prof == prof and n.req > skill and (not best or n.req < best.req) then best = { id = id, req = n.req } end
    end
    if best then best.name = db.Name(-best.id) end
    return best
end

-- Ta couleur sur un nœud : 0 orange, 1 jaune, 2 vert, 3 gris, -1 trop haut ; nil sans le métier
function GA.Color(prof, req)
    local skill = GA.Skills()[prof]
    if not skill then return end
    if skill < req then return -1 end
    if skill < req + 25 then return 0 end
    if skill < req + 50 then return 1 end
    if skill < req + 100 then return 2 end
    return 3
end

-- Les nœuds les plus proches de toi, pour tes métiers de récolte, à ta portée
-- (ceux qui donnent encore des points d'abord) : { { id, prof, req, color, point, dist, name } }
local near, nearAt, nearMax = nil, -10, 0
function GA.Nearby(max)
    -- (gardé 2 secondes : le panneau et le suivi le demandent souvent)
    local now = GetTime and GetTime() or 0
    max = max or 5
    if near and now - nearAt < 2 and nearMax >= max then
        local cut = {}
        for i = 1, math.min(max, #near) do cut[i] = near[i] end
        return cut
    end
    local res = GA.NearbyNow(max)
    near, nearAt, nearMax = res, now, max
    return res
end

function GA.NearbyNow(max)
    local Pl = ns.TravelPlanner
    local here = Pl and Pl.PlayerPoint()
    local db = Db()
    if not (here and db and Pl.UV) then return {} end
    local hu, hv = Pl.UV(here)
    if not hu then return {} end
    local out = {}
    for id, n in pairs(GA.Nodes()) do
        local color = GA.Color(n.prof, n.req)
        if color and color >= 0 and color < 3 then
            local best, bestD
            for _, p in ipairs(db.Places(-id)) do
                if not p.inside then
                    local d = (p[1] - hu) ^ 2 + (p[2] - hv) ^ 2
                    if not bestD or d < bestD then best, bestD = p, d end
                end
            end
            if best then out[#out + 1] = { id = id, prof = n.prof, req = n.req, color = color, u = best[1], v = best[2], d = bestD } end
        end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    local res = {}
    for i = 1, math.min(max or 5, #out) do
        local x = out[i]
        x.point = Pl.PointAtUV and Pl.PointAtUV(x.u, x.v)
        x.name = db.Name(-x.id)
        if x.point then x.point.name = x.name end
        res[#res + 1] = x
    end
    return res
end

-- Le maître de ce métier le plus proche (sa ligne de compétence) : un point
function GA.Trainer(line)
    local want = TRAINERS[line]
    local db = Db()
    local DN, D = ns.Dungeons, ns.DungeonPlan
    if not (want and db and db.Services and db.SubNameBase and DN and DN.GiverPoint) then return end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local side = faction == "Alliance" and 1 or faction == "Horde" and 2 or 0
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local best, bestSecs
    for _, id in ipairs(db.Services(db.TRAINER)) do
        local sub = db.SubNameBase(id)
        local react = db.React(id)
        if sub and sub:find(want, 1, true) and (react == side or react == 3) then
            local p = DN.GiverPoint({ giver = id })
            local secs = p and D and D.Secs and D.Secs(here, p) or math.huge
            if p and (not bestSecs or secs < bestSecs) then best, bestSecs = p, secs end
        end
    end
    return best, bestSecs
end
