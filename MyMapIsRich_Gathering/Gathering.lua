-- La récolte (2.2.1, objectif Métiers ; 2.8.0 : dépeçage et pêche, sur la carte
-- et la minimap quel que soit l'objectif) : les filons, les plantes, les bêtes à
-- dépecer et les bancs de poissons, le niveau de métier qu'ils demandent, ta
-- couleur sur chacun, les plus proches de toi ; et le maître de ton métier.
--   les sortes      ref < 0 : un objet du monde de la base (Data/Quests.lua,
--                   gardé par tools/quests/build_quests.py), filon, plante ou
--                   banc, reconnu par son nom anglais (NODES) ; ref > 0 : une
--                   bête à dépecer (MyMapIsRich_Gathering/Data/Skins.lua, tiré de forever-db par
--                   tools/skins/build_skins.py), ses niveaux dans la base
--   le niveau       des filons et des plantes : celui du jeu (NODES) ; d'une
--   demandé         bête : d'après son niveau le plus bas (1 jusqu'au niveau 10,
--                   puis (niveau - 10) x 10 jusqu'au 20, puis niveau x 5) ; d'un
--                   banc ou d'une zone de pêche : celui de la zone
--                   (Data/Map/Fishing.lua : chaque lancer prend dès base + 95)
--   ta couleur      comme pour la récolte du jeu : orange jusqu'à 25 points
--                   au-dessus du niveau demandé, jaune jusqu'à 50, vert jusqu'à
--                   100, gris au-delà ; rouge (pas encore) en dessous. À la
--                   pêche, chaque prise peut donner un point : orange où chaque
--                   lancer prend, jaune dès la moitié, rouge en dessous
--   tes niveaux     Minage (186), Herboristerie (182), Dépeçage (393), Pêche
--                   (356) : GetProfessions / GetProfessionInfo, sinon les lignes
--                   de compétences du jeu ; sans le métier, rien n'est montré
-- Le calque Récolte (MyMapIsRich_Gathering/GatherLayer.lua), la minimap (MyMapIsRich_Gathering/GatherMinimap.lua),
-- le panneau Métiers de la carte (MyMapIsRich_Crafts/CraftPanel.lua) et l'objectif Métiers
-- (MyMapIsRich_Crafts/Crafts.lua) s'en servent.
local _, root = ...
local ns = root.Plus

local GA = {}
ns.Gathering = GA

GA.MINING, GA.HERBALISM, GA.SKINNING, GA.FISHING = 186, 182, 393, 356
-- (les quatre, dans l'ordre du calque)
GA.PROFS = { 186, 182, 393, 356 }

-- [nom anglais] = { métier, niveau demandé } (un banc : le niveau est celui de sa zone)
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
    -- (3.2.0) Ceux de WoW Forever, au mont Hyjal : leurs composants servent à des recettes de Forever.
    -- Les tables du jeu ne relient pas un filon à son niveau : en attendant de le relever en jeu,
    -- le thorium lourd prend le seul verrou de Minage nouveau du client (300), les deux plantes 285
    ["Heavy Thorium Vein"] = { 186, 300 }, ["Demonsage"] = { 182, 285 }, ["Marefoil"] = { 182, 285 },
    -- (2.8.0 : les bancs de poissons ; la même liste que FISH_POOLS de tools/quests/build_quests.py)
    ["School of Fish"] = { 356 }, ["School of Tastyfish"] = { 356 }, ["School of Deviate Fish"] = { 356 },
    ["Sagefish School"] = { 356 }, ["Greater Sagefish School"] = { 356 }, ["Oily Blackmouth School"] = { 356 },
    ["Firefin Snapper School"] = { 356 }, ["Stonescale Eel Swarm"] = { 356 }, ["Floating Wreckage"] = { 356 },
    ["Floating Debris"] = { 356 }, ["Oil Spill"] = { 356 }, ["Patch of Elemental Water"] = { 356 },
    ["Shipwreck Debris"] = { 356 },
}

-- Les métiers par leur ligne de compétence, et le sous-titre anglais de leur maître
local TRAINERS = { [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [182] = "Herbalism",
    [186] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting", [393] = "Skinning",
    [185] = "Cooking", [129] = "First Aid", [356] = "Fishing" }

local RUINED_SCRAPS = 2934      -- (Débris de cuir abîmé : les toutes premières bêtes)
local NONE = {}

local nodes                     -- { [ref] = { prof, req, items } }, une fois

local function Db() return ns.Quests and ns.Quests.Db end

-- Le niveau de dépeçage d'une bête de ce niveau
local function SkinReq(level)
    if level <= 10 then return 1 end
    if level <= 20 then return (level - 10) * 10 end
    return level * 5
end
GA.SkinReq = SkinReq

-- Les sortes de récolte de la base : { [ref] = { prof, req, items } }
-- (ref < 0 un objet du monde ; ref > 0 une bête, items : ce qu'elle donne)
function GA.Nodes()
    if nodes then return nodes end
    local db = Db()
    local data = ns.QuestData
    if not (db and data and data.objects) then return {} end
    nodes = {}
    for id, r in pairs(data.objects) do
        local n = type(r) == "table" and NODES[r[1]]
        if n then nodes[-id] = { prof = n[1], req = n[2] } end
    end
    for item, list in pairs(ns.SkinData or NONE) do
        for s in list:gmatch("%d+") do
            local id = tonumber(s)
            local npc = db.Npc(id)
            if npc then
                local n = nodes[id]
                if not n then
                    local level = tonumber(npc.minLevel) or 0
                    -- (sans niveau : une bête des débris de cuir, sinon écartée)
                    if level > 0 or item == RUINED_SCRAPS then
                        n = { prof = GA.SKINNING, req = SkinReq(math.max(1, level)), items = {},
                            minLevel = npc.minLevel, maxLevel = npc.maxLevel }
                        nodes[id] = n
                    end
                end
                if n then n.items[#n.items + 1] = item end
            end
        end
    end
    for _, n in pairs(nodes) do
        if n.items then table.sort(n.items) end
    end
    return nodes
end

-- Tes niveaux de récolte : { [ligne] = niveau } (les métiers que tu as) ;
-- GA.lines[ligne] = { name, max } (leur nom dans ta langue, leur plafond)
-- GA.Gen() change quand un de tes niveaux change (la minimap relit ses points)
GA.lines = {}
local skillsCache, skillsAt = nil, -10
local skillsSig, gen = "", 0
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
    -- (sinon chaque métier par son numéro, dans toutes les langues, comme la pêche
    -- de Layers/ZoneInfo.lua)
    local byID = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID
    local localized = {}
    if not next(out) and byID then
        for _, line in ipairs(GA.PROFS) do
            local ok, info = pcall(byID, line)
            if ok and type(info) == "table" then
                if type(info.name) == "string" and info.name ~= "" then localized[info.name] = line end
                if type(info.rank) == "number" and info.rank > 0 then
                    out[line] = info.rank
                    GA.lines[line] = { name = info.name, max = info.maxRank or info.max }
                end
            end
        end
    end
    -- (sinon les lignes de compétences du jeu : les noms de ta langue, les
    -- anglais, ou ceux que les métiers lus ont donnés)
    if not next(out) and GetNumSkillLines and GetSkillLineInfo then
        local names = { Mining = 186, Herbalism = 182, Skinning = 393, Fishing = 356 }
        for name, line in pairs(localized) do names[name] = line end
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
    local sig = ""
    for _, line in ipairs(GA.PROFS) do sig = sig .. (out[line] or "-") .. "," end
    if sig ~= skillsSig then
        skillsSig, gen = sig, gen + 1
    end
    return out
end
function GA.Gen() return gen end

-- (2.3.4 : un point gagné, tes niveaux relus tout de suite)
function GA.Fresh() skillsCache = nil end

---------------------------------------------------------------------------
-- Le pistage du jeu (2.8.0) : Découverte de gisements, Découverte d'herbes,
-- Pistage des bêtes (et Découverte de poissons, si le jeu l'a). Actif, le jeu
-- montre sur la minimap ses petits points, là où il y a vraiment quelque chose ;
-- nos marqueurs de ce métier s'y effacent pour les laisser voir
-- (MyMapIsRich_Gathering/GatherMinimap.lua). Le jeu ne dit pas aux addons où sont ses points :
-- seulement quel pistage est actif. Trois façons de le savoir, selon ce que le
-- client a : l'icône du pistage (GetTrackingTexture), la liste des pistages
-- (C_Minimap), l'aura du pistage sur toi.
---------------------------------------------------------------------------
GA.TRACKING = { [186] = 2580, [182] = 2383, [393] = 1494, [356] = 43308 }

local function SpellTexture(spell)
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, spell)
        if ok and t then return t end
    end
    if GetSpellTexture then
        local ok, t = pcall(GetSpellTexture, spell)
        if ok and t then return t end
    end
end

-- Les pistages actifs dans la liste du jeu : { [texture] = vrai, [sort] = vrai }
local function ListedActive()
    local out = {}
    if not (C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo) then return out end
    local ok, n = pcall(C_Minimap.GetNumTrackingTypes)
    for i = 1, (ok and type(n) == "number") and n or 0 do
        local okI, a, b, c = pcall(C_Minimap.GetTrackingInfo, i)
        if okI and type(a) == "table" then
            if a.active then
                if a.texture then out[a.texture] = true end
                if a.spellID then out[a.spellID] = true end
            end
        elseif okI and c and b then
            out[b] = true          -- (nom, texture, actif)
        end
    end
    return out
end

local trackedCache, trackedAt, trackedSig = {}, -10, ""
-- Les métiers dont le pistage du jeu est actif : { [ligne] = vrai } ; et sa signature
function GA.Tracked()
    local now = GetTime and GetTime() or 0
    if now - trackedAt < 1 then return trackedCache, trackedSig end
    local out, sig = {}, ""
    local icon
    if GetTrackingTexture then
        local ok, t = pcall(GetTrackingTexture)
        if ok then icon = t end
    end
    local listed = ListedActive()
    for _, line in ipairs(GA.PROFS) do
        local spell = GA.TRACKING[line]
        local tex = spell and SpellTexture(spell)
        local on = tex ~= nil and (icon == tex or listed[tex]) or (spell and listed[spell])
        if not on and spell and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
            local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spell)
            on = ok and aura ~= nil
        end
        if on then out[line] = true end
        sig = sig .. (on and "1" or "0")
    end
    trackedCache, trackedAt, trackedSig = out, now, sig
    return out, sig
end

-- Le nom du pistage d'un métier, si tu le connais et qu'il n'est pas actif (l'info-bulle)
function GA.TrackHint(line)
    local spell = GA.TRACKING[line]
    if not spell or GA.Tracked()[line] then return end
    local known = (IsPlayerSpell and IsPlayerSpell(spell)) or (IsSpellKnown and IsSpellKnown(spell))
    if not known then return end
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, spell)
        if ok and name then return name end
    end
    if GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, spell)
        if ok and name then return name end
    end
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

---------------------------------------------------------------------------
-- La pêche : par zone
---------------------------------------------------------------------------
local function Fishing() return ns.Map.Data.Fishing and ns.Map.Data.Fishing() or NONE end

-- Le niveau où chaque lancer prend dans une zone de cette base
local function FishReq(base) return math.max(1, base + 95) end

-- Ta couleur dans une zone : 0 chaque lancer prend, 1 dès la moitié, -1 trop dur ; nil sans la pêche
function GA.FishColor(base)
    local skill = GA.Skills()[GA.FISHING]
    if not (skill and base) then return end
    if skill >= base + 95 then return 0 end
    if skill >= base + 45 then return 1 end
    return -1
end

-- La base de pêche de la zone sous un point du monde (la plus fine qui en a une) ; et sa carte
local function FishBaseAt(u, v)
    local data = Fishing()
    local chain = ns.Map.Coords.ChainAt(u, v)
    for i = #chain, 1, -1 do
        local base = data[chain[i]]
        if base then return base, chain[i] end
    end
end

-- (la même, gardée par point de la base : les bancs ne bougent pas, et
-- ChainAt demande jusqu'à huit fois au jeu)
local fishAt = setmetatable({}, { __mode = "k" })
local function FishBaseOf(p)
    local c = fishAt[p]
    if c == nil then
        local base, m = FishBaseAt(p[1], p[2])
        c = base and { base, m } or false
        fishAt[p] = c
    end
    if c then return c[1], c[2] end
end

local function ZoneName(mapID)
    if not (C_Map and C_Map.GetMapInfo) then return end
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    return ok and type(info) == "table" and info.name or nil
end

---------------------------------------------------------------------------
-- Les points de récolte
---------------------------------------------------------------------------
-- Chaque point à montrer, pour les métiers de want ({ [ligne] = vrai }) :
-- fn(ref, n, u, v, color, req, p). red : les points trop hauts aussi (rouges) ;
-- grey : ceux qui ne font plus monter le métier aussi (gris, couleur 3 ; le
-- calque Récolte, « Aussi plus bas » et « Tous »). Les points d'une bête ou
-- d'un nœud ne sont décodés qu'une fois (Db.Places les garde).
function GA.EachSpot(want, red, fn, grey)
    local db = Db()
    if not db then return end
    for ref, n in pairs(GA.Nodes()) do
        if want[n.prof] then
            local fixed
            if n.prof ~= GA.FISHING then fixed = GA.Color(n.prof, n.req) end
            local fish = n.prof == GA.FISHING and GA.Skills()[GA.FISHING] ~= nil
            if fish or (fixed and (fixed < 3 or grey) and (fixed >= 0 or red)) then
                for _, p in ipairs(db.Places(ref)) do
                    if not p.inside then
                        local color, req = fixed, n.req
                        if fish then
                            local base = FishBaseOf(p)
                            color = GA.FishColor(base)
                            req = base and FishReq(base)
                        end
                        if color and (color < 3 or grey) and (color >= 0 or red) then fn(ref, n, p[1], p[2], color, req, p) end
                    end
                end
            end
        end
    end
end

-- Le nom d'un nœud ou d'une bête (le nom du jeu, appris en jeu ou de la base)
function GA.Name(ref)
    local db = Db()
    return db and db.Name(ref)
end

-- Les sortes suivantes (2.3.4, la bande « maintenant ») : la moins haute qui te
-- demande plus que ton niveau ; { name, req }, ou nil
function GA.Next(prof)
    local skill = GA.Skills()[prof]
    if not skill then return end
    if prof == GA.FISHING then
        local best
        for mapID, base in pairs(Fishing()) do
            local req = FishReq(base)
            if req > skill and (not best or req < best.req) and ns.Map.Coords.Rect(mapID) then
                best = { map = mapID, req = req }
            end
        end
        if best then best.name = ZoneName(best.map) end
        return best
    end
    local best
    for ref, n in pairs(GA.Nodes()) do
        if n.prof == prof and n.req and n.req > skill and (not best or n.req < best.req) then best = { ref = ref, req = n.req } end
    end
    if best then best.name = GA.Name(best.ref) end
    return best
end

-- Les plus proches de toi, pour un métier (ou tous) :
-- { { key, ref, prof, req, color, point, d, name, fish } } ; d : le carré de la distance
-- (sur la carte du monde). key : la clé d'une étape (MyMapIsRich_Crafts/Crafts.lua)
local near = {}                 -- [métier ou 0] = { list, at, max }
function GA.Nearby(max, prof)
    -- (gardé 2 secondes : le panneau et le suivi le demandent souvent)
    local now = GetTime and GetTime() or 0
    max = max or 5
    local c = near[prof or 0]
    if c and now - c.at < 2 and c.max >= max then
        local cut = {}
        for i = 1, math.min(max, #c.list) do cut[i] = c.list[i] end
        return cut
    end
    local res = GA.NearbyNow(max, prof)
    near[prof or 0] = { list = res, at = now, max = max }
    return res
end

-- La pêche : les zones où tu prends à coup sûr (ou dès la moitié), les plus
-- proches d'abord ; le point où aller est le banc connu le plus proche de la
-- zone, sinon son milieu ; la tienne : là où tu es
local function FishZones(hu, hv, here, max)
    local K = ns.Map.Coords
    local out = {}
    local _, mine = FishBaseAt(hu, hv)
    for mapID, base in pairs(Fishing()) do
        local color = GA.FishColor(base)
        local l, r, t, b = K.Rect(mapID)
        if color and color >= 0 and l then
            local cu, cv = math.max(l, math.min(r, hu)), math.max(t, math.min(b, hv))
            out[#out + 1] = { key = "fish" .. mapID, map = mapID, prof = GA.FISHING, req = FishReq(base), color = color,
                u = (l + r) / 2, v = (t + b) / 2, d = (cu - hu) ^ 2 + (cv - hv) ^ 2, fish = true, mine = mapID == mine }
        end
    end
    table.sort(out, function(a, b)
        if a.mine ~= b.mine then return a.mine end
        return a.d < b.d
    end)
    for i = #out, max + 1, -1 do out[i] = nil end
    -- (le banc le plus proche de toi dans chaque zone gardée)
    local byMap, bestD = {}, {}
    for _, x in ipairs(out) do byMap[x.map] = x end
    GA.EachSpot({ [GA.FISHING] = true }, false, function(_, _, u, v, _, _, p)
        local _, m = FishBaseOf(p)
        local x = m and byMap[m]
        if x and not x.mine then
            local d = (u - hu) ^ 2 + (v - hv) ^ 2
            if not bestD[m] or d < bestD[m] then x.u, x.v, bestD[m] = u, v, d end
        end
    end)
    local Pl = ns.TravelPlanner
    for _, x in ipairs(out) do
        x.name = ZoneName(x.map)
        x.point = x.mine and here or (Pl.PointAtUV and Pl.PointAtUV(x.u, x.v))
        if x.point and x.point ~= here then x.point.name = x.name end
    end
    return out
end

function GA.NearbyNow(max, prof)
    local Pl = ns.TravelPlanner
    local here = Pl and Pl.PlayerPoint()
    local db = Db()
    if not (here and db and Pl.UV) then return {} end
    local hu, hv = Pl.UV(here)
    if not hu then return {} end
    max = max or 5
    if prof == GA.FISHING then return FishZones(hu, hv, here, max) end
    local want = {}
    for _, line in ipairs(GA.PROFS) do
        if line ~= GA.FISHING and (not prof or prof == line) then want[line] = true end
    end
    local best = {}               -- [ref] = { ... } : son point le plus proche
    GA.EachSpot(want, false, function(ref, n, u, v, color, req)
        local d = (u - hu) ^ 2 + (v - hv) ^ 2
        local x = best[ref]
        if not x then
            -- (la clé d'une bête ne se confond pas avec un objet passé : MyMapIsRich_Crafts/Crafts.lua, Skipped)
            best[ref] = { key = ref < 0 and ref or ("npc" .. ref), ref = ref, prof = n.prof, req = req, color = color, u = u, v = v, d = d }
        elseif d < x.d then
            x.u, x.v, x.d = u, v, d
        end
    end)
    local out = {}
    for _, x in pairs(best) do out[#out + 1] = x end
    table.sort(out, function(a, b) return a.d < b.d end)
    local res = {}
    for i = 1, math.min(max, #out) do
        local x = out[i]
        x.point = Pl.PointAtUV and Pl.PointAtUV(x.u, x.v)
        x.name = GA.Name(x.ref)
        if x.point then x.point.name = x.name end
        res[#res + 1] = x
    end
    return res
end

---------------------------------------------------------------------------
-- La liste de courses : où dépecer un cuir (MyMapIsRich_Crafts/Crafts.lua)
---------------------------------------------------------------------------
local byItem                    -- [cuir] = { bêtes }, une fois
function GA.SkinnersOf(item)
    if not byItem then
        byItem = {}
        for ref, n in pairs(GA.Nodes()) do
            for _, it in ipairs(n.items or NONE) do
                byItem[it] = byItem[it] or {}
                table.insert(byItem[it], ref)
            end
        end
    end
    return byItem[item] or NONE
end

-- La bête la plus proche de toi qui donne ce cuir : sa ref, son point (ou nil)
function GA.NearestSkinner(item)
    local list = GA.SkinnersOf(item)
    if #list == 0 then return end
    local Pl = ns.TravelPlanner
    local db = Db()
    local here = Pl and Pl.PlayerPoint()
    local hu, hv
    if here and Pl.UV then hu, hv = Pl.UV(here) end
    if not (db and hu) then return list[1] end
    local bestRef, bu, bv, bestD
    for _, ref in ipairs(list) do
        for _, p in ipairs(db.Places(ref)) do
            if not p.inside then
                local d = (p[1] - hu) ^ 2 + (p[2] - hv) ^ 2
                if not bestD or d < bestD then bestRef, bu, bv, bestD = ref, p[1], p[2], d end
            end
        end
    end
    if not bestRef then return list[1] end
    local point = Pl.PointAtUV and Pl.PointAtUV(bu, bv)
    if point then point.name = GA.Name(bestRef) end
    return bestRef, point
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
