-- La base des quêtes de My Map Is Rich (Data/Quests.lua, générée par
-- tools/quests/build_quests.py depuis la base Forever de QuestieDB, copiée
-- dans l'addon : rien d'autre à installer) : ce que le jeu ne dit pas, où
-- sont les donneurs, les monstres et les objets d'une quête.
--   Db.Quest(id)              la quête (ses champs nommés), ou nil
--   Db.Npc(id), Db.Object(id) le PNJ, l'objet du monde, ou nil
--   Db.Places(ref)            ses points sur la carte (u, v du monde) : ref > 0
--                             un PNJ, < 0 un objet ; un donjon : son entrée
--   Db.Explore(questID)       les lieux à explorer d'une quête (mêmes points)
--   Db.Sources(itemID)        qui lâche, où se ramasse, qui vend un objet
--   Db.Name(ref)              son nom dans la langue du joueur, si on l'a
--   Db.Title(questID)         le titre d'une quête (celui du jeu s'il le sait)
--   Db.XP(questID, level)     l'XP qu'elle rapporte à ce niveau (celui du joueur), ou nil
--   Db.DungeonQuests(mapID)   les quêtes d'un donjon (le mapID de son instance)
--   Db.Tag(id), Db.IsElite(id) son étiquette (1 élite, 81 donjon...), est-elle élite ?
--   Db.EliteTag(id)           le mot « Élite » en couleur, à écrire après son titre, ou nil
--   Db.Instance(id)           "raid", "dungeon" (une quête de donjon ou de raid) ou nil
--   Db.Services(kind, class)  les PNJ de service (aubergistes, réparateurs...)
--   Db.SubName(id)            le sous-titre d'un PNJ de service
--   Db.Rares(), Db.Mailboxes() les monstres rares, les boîtes aux lettres
-- Les points se décodent à la demande et sont gardés (sauf ceux demandés en
-- passant : Db.Places(ref, true), pour qui passe en revue des milliers de
-- monstres). Pas de cache faible : une vingtaine
-- d'endroits les demandent sans les garder, et chaque nettoyage de la mémoire
-- les faisait redécoder (la mémoire et le processeur montaient). Les
-- noms traduits : ceux de ta langue seulement, décodés au chargement (les
-- autres sont oubliés) ; ceux que le jeu montre quand tu croises un PNJ
-- passent devant (gardés par compte, dans MyMapIsRichPlusDB.questNames).
-- (1.7.0) Une quête est la ligne même de la base, lue par ses noms de champs
-- (une métatable commune) : plus de copie de chacune. Et la base ne garde que
-- ce qui sert à ta faction (Prune, à la connexion) : sans les quêtes de
-- l'autre faction, ni ses PNJ et objets qui ne servent à aucune des tiennes.
local _, root = ...
local ns = root.Plus

ns.Quests = ns.Quests or {}
local Db = {}
ns.Quests.Db = Db

local K = ns.Map.Coords
local NONE = {}

local data = type(ns.QuestData) == "table" and ns.QuestData or nil

-- (1.7.1) La place de chaque champ dans la ligne d'une quête : P[champ] (les
-- numéros de l'en-tête de Data/Quests.lua). Le fichier les range par ordre de
-- remplissage (data.order), pour ne pas écrire les champs vides de la fin
local P = {}
for f = 1, 31 do P[f] = f end
if data and type(data.order) == "table" then
    for pos, f in ipairs(data.order) do P[f] = pos end
end
local places, explore = {}, {}  -- (les points décodés)
local localNames = { n = {}, o = {}, s = {} } -- les noms (et sous-titres) de la base dans la langue du joueur

-- Les noms traduits de ta langue (« n<id>=nom », « o<id>=nom » ou « s<id>=sous-titre », en zlib puis base64)
if data and type(data.names) == "table" then
    local blob = data.names[GetLocale and GetLocale() or "enUS"]
    if type(blob) == "string" and C_EncodingUtil and C_EncodingUtil.DecodeBase64 and C_EncodingUtil.DecompressString
        and Enum and Enum.CompressionMethod and Enum.CompressionMethod.Zlib then
        local ok, text = pcall(function()
            return C_EncodingUtil.DecompressString(C_EncodingUtil.DecodeBase64(blob), Enum.CompressionMethod.Zlib)
        end)
        if ok and type(text) == "string" then
            for kind, id, name in text:gmatch("([nos])(%d+)=([^\n]+)") do localNames[kind][tonumber(id)] = name end
        end
    end
    data.names = nil
end

function Db.Has() return data ~= nil end

---------------------------------------------------------------------------
-- La base de ta faction (1.7.0) : une fois, à la connexion. Sont retirées les
-- quêtes que ta faction ne peut pas prendre (leurs races ne sont pas les
-- tiennes, ou tous leurs donneurs sont amicaux envers l'autre faction
-- seulement), puis les objets d'inventaire qui ne servent plus, puis les PNJ
-- et objets du monde amicaux envers l'autre faction seulement qui ne servent à
-- aucune quête gardée (ni donneur, ni preneur, ni cible, ni source d'un objet).
-- Les monstres, les PNJ des deux factions et les tiens restent tous.
---------------------------------------------------------------------------
local RACES = { [1] = 77, [2] = 178 }  -- les races de chaque faction (bits : 2^(raceID - 1))
local pruned = false

local function Prune()
    if pruned or not data then return pruned end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local side = faction == "Alliance" and 1 or faction == "Horde" and 2 or nil
    if not side then return false end
    pruned = true
    local other = 3 - side
    local band = bit.band
    -- (les races de ta faction, et la tienne si elle n'en est pas : une race de Forever)
    local _, _, raceID = UnitRace("player")
    local own = RACES[side]
    local mine = type(raceID) == "number" and raceID > 0 and 2 ^ (raceID - 1) or 0
    if band(own, mine) == 0 then own = own + mine end
    local npcs, objects, items = data.npcs, data.objects or {}, data.items or {}
    local function React(ref)
        if ref > 0 then
            local r = npcs[ref]
            return r and r[5] or 0
        end
        local r = objects[-ref]
        return r and r[2] or 3
    end
    -- les quêtes
    local RACES_AT, STARTS_AT, ENDS_AT, GOALS_AT, ITEMS_AT = P[5], P[8], P[9], P[10], P[11]
    for id, r in pairs(data.quests) do
        local races = r[RACES_AT] or 0
        local drop = races ~= 0 and band(races, own) == 0
        local starts = r[STARTS_AT]
        if not drop and starts and #starts > 0 then
            drop = true
            for _, ref in ipairs(starts) do
                if React(ref) ~= other then
                    drop = false
                    break
                end
            end
        end
        if drop then data.quests[id] = nil end
    end
    -- ce que les quêtes gardées utilisent
    local used, usedItems = {}, {}
    local function Use(list)
        for _, ref in ipairs(list or NONE) do used[ref] = true end
    end
    for _, r in pairs(data.quests) do
        Use(r[STARTS_AT])
        Use(r[ENDS_AT])
        for _, goal in ipairs(r[GOALS_AT] or NONE) do Use(goal) end
        for _, item in ipairs(r[ITEMS_AT] or NONE) do usedItems[item] = true end
    end
    for id, r in pairs(items) do
        if usedItems[id] then
            Use(r[1])
            Use(r[2])
        else
            items[id] = nil
        end
    end
    -- les PNJ et les objets du monde de l'autre faction seulement, qui ne servent à rien
    for id, r in pairs(npcs) do
        if r[5] == other and not used[id] then
            npcs[id] = nil
            localNames.n[id], localNames.s[id] = nil, nil
        end
    end
    for id, r in pairs(objects) do
        if r[2] == other and not used[-id] then
            objects[id] = nil
            localNames.o[id] = nil
        end
    end
    for id in pairs(data.services or NONE) do
        if not npcs[id] then data.services[id] = nil end
    end
    for _, key in ipairs({ "rares", "mailboxes" }) do
        local list, kept = data[key], {}
        local from = key == "rares" and npcs or objects
        for _, id in ipairs(list or NONE) do
            if from[id] then kept[#kept + 1] = id end
        end
        if list then data[key] = kept end
    end
    return true
end
Db.Prune = Prune

-- (ta faction se lit dès le chargement sur le client ; sinon à la connexion)
if not Prune() then
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        Prune()
    end)
end
function Db.Build() return data and data.build end

-- /mmir sonde memoire : combien de quêtes dans la base (ta faction), et de
-- PNJ et objets aux points décodés en ce moment
function Db.Stats()
    local nq, np = 0, 0
    for _ in pairs(data and data.quests or NONE) do nq = nq + 1 end
    for _ in pairs(places) do np = np + 1 end
    for _ in pairs(explore) do np = np + 1 end
    return nq, np
end

---------------------------------------------------------------------------
-- Les quêtes
---------------------------------------------------------------------------
-- (les champs d'une ligne de la base, par leur nom ; voir Data/Quests.lua)
-- (le nom d'un champ -> sa place dans la ligne, P)
local function Places(t)
    for k, f in pairs(t) do t[k] = P[f] end
    return t
end
local LISTS = Places({ starts = 8, ends = 9, goals = 10, items = 11, preAll = 12, exclusive = 13, preAny = 23, breadcrumbs = 25 })
local NUMBERS = Places({ level = 2, minLevel = 3, maxLevel = 4, races = 5, classes = 6, zone = 7 })
local FLAGS = Places({ hidden = 17, repeatable = 28 })
local OTHERS = Places({ title = 1, breadcrumb = 14, skill = 15, rep = 16, explore = 18, parent = 19, spell = 20,
    untilDone = 21, startWith = 22, nextInChain = 24, disabledBy = 26, maxRep = 27, tag = 29, xp = 30 })
local XP_LEVEL_AT, LEVEL_AT = P[31], P[2]
local QuestFields = { __index = function(r, k)
    local i = LISTS[k]
    if i then return r[i] or NONE end
    i = NUMBERS[k]
    if i then return r[i] or 0 end
    i = FLAGS[k]
    if i then return r[i] and true or false end
    if k == "xpLevel" then return r[XP_LEVEL_AT] or r[LEVEL_AT] or 0 end
    i = OTHERS[k]
    if i then return r[i] or nil end
end }

function Db.Quest(id)
    local r = data and id and data.quests[id]
    if not r then return end
    if not r.id then
        setmetatable(r, QuestFields)
        rawset(r, "id", id)
    end
    return r
end

-- Toutes les quêtes de la base : fn(id) pour chacune
function Db.EachQuest(fn)
    if not data then return end
    for id in pairs(data.quests) do fn(id) end
end

-- Le titre d'une quête dans ta langue, si le jeu le sait déjà (il ne connaît
-- que celles qu'il a vues), sinon celui de la base (en anglais)
function Db.Title(id)
    if not id then return "?" end
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
        if ok and not (issecretvalue and issecretvalue(t)) and type(t) == "string" and t ~= "" then return t end
    end
    local q = Db.Quest(id)
    local learned = not q and ns.Quests.Learn and ns.Quests.Learn.Title(id)
    return q and q.title or learned or ("#" .. id)
end

-- L'XP qu'une quête rapporte à un personnage de ce niveau (rien : celui du
-- joueur), ou nil si la base ne la connaît pas. La base a l'XP de Forever pour
-- une quête faite à son niveau (QuestieDB : mesurée en jeu, sinon celle du
-- jeu) ; plus haut, la règle du jeu la baisse : 80 % à 6 niveaux au-dessus de
-- la quête, 60 % à 7, 40 % à 8, 20 % à 9, 10 % au-delà ; au niveau 60, plus
-- d'XP (de l'argent à la place). Arrondie à 5.
local XP_CUT = { [6] = 0.8, [7] = 0.6, [8] = 0.4, [9] = 0.2 }
local MAX_LEVEL = 60
function Db.XP(id, level)
    local q = Db.Quest(id)
    if not (q and q.xp) then return end
    level = level or UnitLevel("player") or 1
    if level >= MAX_LEVEL then return 0 end
    local over = level - (q.xpLevel or q.level or level)
    local k = 1
    if over > 9 then k = 0.1 elseif over >= 6 then k = XP_CUT[over] end
    return math.floor(q.xp * k / 5 + 0.5) * 5
end

-- Une quête de donjon (sa zone est celle d'un donjon)
local dungeonZones
function Db.IsDungeonQuest(id)
    local q = Db.Quest(id)
    if not (q and data) then return false end
    if not dungeonZones then
        dungeonZones = {}
        -- (sans les champs de bataille : la vallée d'Alterac, le goulet des Chanteguerres, le bassin d'Arathi)
        local battlegrounds = { [30] = true, [489] = true, [529] = true }
        for mapID, area in pairs(data.instances or NONE) do
            if not battlegrounds[mapID] then dungeonZones[area] = true end
        end
        -- (une autre zone d'un donjon : Kraal de Tranchebauge sous 1717, Uldaman sous 1517...)
        for other, area in pairs(data.dungeonAreas or NONE) do
            if dungeonZones[area] then dungeonZones[other] = true end
        end
    end

    return dungeonZones[q.zone] or false
end

-- Son étiquette (1 élite, 41 JcJ, 62 raid, 81 donjon...) : celle de la base là
-- où Questie corrige le jeu, sinon celle du jeu. Le jeu ne la connaît qu'une
-- fois la quête chargée (le demander la charge) : une réponse vide n'est pas
-- gardée, la suivante peut la donner.
local ELITE = 1
local gameTag = {}              -- questID -> l'étiquette que le jeu a donnée

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function GameTag(id)
    if gameTag[id] then return gameTag[id] end
    local tag
    if C_QuestLog and C_QuestLog.GetQuestTagInfo then
        local ok, info = pcall(C_QuestLog.GetQuestTagInfo, id)
        if ok and type(info) == "table" then
            tag = Plain(info.tagID)
            if type(tag) ~= "number" and Plain(info.isElite) then tag = ELITE end
        end
    elseif _G.GetQuestTagInfo then
        local ok, t = pcall(_G.GetQuestTagInfo, id)
        if ok then tag = Plain(t) end
    end
    if type(tag) ~= "number" or tag <= 0 then return end
    gameTag[id] = tag
    return tag
end
Db.GameTag = GameTag            -- (/mmir focus : ce que le jeu en dit)

function Db.Tag(id)
    if not id then return end
    local q = Db.Quest(id)
    if q and q.tag then return q.tag end
    return GameTag(id)
end

-- Une quête élite : à faire en groupe (pas celles de donjon ni de raid, qui ont leur étiquette)
function Db.IsElite(id) return Db.Tag(id) == ELITE end

-- Le mot « Élite » à écrire après le titre, dans toutes les listes de quêtes,
-- ou nil. Sa couleur, rose vif (#ff5ac8 ; 1, 0.35, 0.78), a un sens : aucune
-- difficulté ni qualité d'objet du jeu ne la prend (les titres sont colorés
-- par leur niveau)
function Db.EliteTag(id)
    if Db.IsElite(id) then return "|cffff5ac8" .. ns.L.QUESTS_ELITE .. "|r" end
end

-- Une quête de raid ou de donjon : "raid", "dungeon", ou nil. Par la base
-- seule (l'étiquette corrigée par Questie, la zone de la quête), sans
-- demander au jeu : elle sert aux « ! » de centaines de quêtes, et le jeu
-- chargerait chacune. Les raids, par leur étiquette : la zone d'une quête ne
-- dit pas si son instance est un raid (pas de liste à tenir à la main)
local RAID, DUNGEON = 62, 81
local instanceOf = {}           -- questID -> "raid" | "dungeon" | false
function Db.Instance(id)
    if not id then return end
    local known = instanceOf[id]
    if known ~= nil then return known or nil end
    local q = Db.Quest(id)
    if not q then return end
    local kind = false
    if q.tag == RAID then
        kind = "raid"
    elseif q.tag == DUNGEON or Db.IsDungeonQuest(id) then
        kind = "dungeon"
    end
    instanceOf[id] = kind
    return kind or nil
end

-- Sa chaîne : { questID, ... } dans l'ordre (elle seule : { id }), et sa place
-- dedans. En arrière par son prérequis s'il n'en a qu'un, en avant par sa
-- quête suivante
function Db.Chain(id)
    local seen = { [id] = true }
    local before, q = {}, Db.Quest(id)
    while q and #before < 30 do
        local prev = (#q.preAny == 1 and q.preAny[1]) or (#q.preAny == 0 and #q.preAll == 1 and math.abs(q.preAll[1])) or nil
        if not prev or seen[prev] or not Db.Quest(prev) then break end
        seen[prev] = true
        table.insert(before, 1, prev)
        q = Db.Quest(prev)
    end
    local chain = before
    chain[#chain + 1] = id
    local at = #chain
    q = Db.Quest(id)
    while q and q.nextInChain and #chain < 60 and not seen[q.nextInChain] and Db.Quest(q.nextInChain) do
        seen[q.nextInChain] = true
        chain[#chain + 1] = q.nextInChain
        q = Db.Quest(q.nextInChain)
    end
    return chain, at
end

-- Sa place dans sa chaîne : l'étape, et le nombre d'étapes (1, 1 : seule)
function Db.ChainPlace(id)
    local chain, at = Db.Chain(id)
    return at, #chain
end

-- Les PNJ de service qui ont cette fonction (1 aubergiste, 2 réparation, 4
-- banquier, 8 maître de classe : de cette classe, 16 maître des écuries, 32
-- commissaire-priseur, 64 marchand, 128 autre maître : métier, armes...,
-- 256 esprit soigneur) : { npcID, ... }
Db.INN, Db.REPAIR, Db.BANKER, Db.CLASS_TRAINER, Db.STABLE, Db.AUCTION = 1, 2, 4, 8, 16, 32
Db.VENDOR, Db.TRAINER, Db.SPIRIT = 64, 128, 256
function Db.Services(kind, class)
    local out = {}
    for id, s in pairs(data and data.services or NONE) do
        if bit.band(s[1] or 0, kind) ~= 0 and (kind ~= Db.CLASS_TRAINER or s[2] == class) then out[#out + 1] = id end
    end
    return out
end

-- Le sous-titre d'un PNJ de service (« Nourriture & boissons ») : dans ta langue si on l'a
function Db.SubName(id)
    local s = data and data.services and data.services[id]
    if not s then return end
    return localNames.s[id] or s[3] or nil
end

-- Son sous-titre anglais, celui de la base (« Tailoring Trainer » : le maître
-- d'un métier, MyMapIsRich_Gathering/Gathering.lua, quelle que soit la langue du jeu)
function Db.SubNameBase(id)
    local s = data and data.services and data.services[id]
    return s and s[3] or nil
end

-- Les monstres rares (élite rare, rare) : { npcID, ... } ; les boîtes aux lettres : { objectID, ... }
function Db.Rares() return data and data.rares or NONE end
function Db.Mailboxes() return data and data.mailboxes or NONE end

-- Les quêtes d'un donjon, par le mapID de son instance (la zone de la quête
-- est celle du donjon, ou une autre de ses zones : Kraal de Tranchebauge,
-- Uldaman... ; comme Questie) : { questID, ... }
local byInstance
function Db.DungeonQuests(instanceID)
    if not (data and instanceID) then return NONE end
    if not byInstance then
        byInstance = {}
        local areaOf = data.instances or NONE        -- (mapID d'instance -> zone)
        local alt = data.dungeonAreas or NONE        -- (une autre zone d'un donjon -> la sienne)
        local inst = {}                              -- (zone -> ses instances : un donjon en ailes en a plusieurs)
        for mapID, area in pairs(areaOf) do
            inst[area] = inst[area] or {}
            table.insert(inst[area], mapID)
        end
        local ZONE_AT = P[7]
        for id, r in pairs(data.quests) do
            local zone = r[ZONE_AT] and (alt[r[ZONE_AT]] or r[ZONE_AT])
            for _, mapID in ipairs(zone and inst[zone] or NONE) do
                byInstance[mapID] = byInstance[mapID] or {}
                table.insert(byInstance[mapID], id)
            end
        end
    end
    return byInstance[instanceID] or NONE
end

---------------------------------------------------------------------------
-- Les PNJ, les objets, leurs points
---------------------------------------------------------------------------
function Db.Npc(id)
    local r = data and data.npcs[id]
    if not r then return end
    return { id = id, name = r[1], minLevel = r[2], maxLevel = r[3], rank = r[4], react = r[5] or 0, inst = r[7] }
end

function Db.Object(id)
    local r = data and data.objects[id]
    if not r then return end
    return { id = -id, name = r[1], react = r[2] or 3, inst = r[4] }
end

-- La réaction d'un donneur : 1 amical envers l'Alliance, 2 envers la Horde
function Db.React(ref)
    if not data then return 3 end
    if ref > 0 then
        local r = data.npcs[ref]
        return r and r[5] or 0
    end
    local r = data.objects[-ref]
    return r and r[2] or 3
end

-- trois caractères (six bits chacun, le plus fort d'abord) : x ou y en % * 100 + 32768
local B64 = {}
do
    local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, #abc do B64[abc:byte(i)] = i - 1 end
end

-- Les points d'une carte -> les points du monde, dans out
local function DecodeMap(mapID, s, out)
    if not (type(s) == "string" and K.Rect(mapID)) then return end
    local byte = string.byte
    local cities = ns.Map.Data.CityZones()
    local city = cities and cities[mapID] and mapID or nil
    for i = 1, #s - 5, 6 do
        local a, b, c, d, e, f = byte(s, i, i + 5)
        local x = (B64[a] * 4096 + B64[b] * 64 + B64[c] - 32768) / 10000
        local y = (B64[d] * 4096 + B64[e] * 64 + B64[f] - 32768) / 10000
        local u, v = K.ToWorld(mapID, x, y)
        if u then out[#out + 1] = { u, v, city = city } end
    end
end

-- { [carte] = points } (les lieux à explorer d'une quête), ou « carte=points;... »
-- (1.7.1 : ceux d'un PNJ ou d'un objet) -> les points du monde, dans out
local function Decode(maps, out)
    if type(maps) == "string" then
        for mapID, s in maps:gmatch("(%d+)=([^;]+)") do DecodeMap(tonumber(mapID), s, out) end
    elseif type(maps) == "table" then
        for mapID, s in pairs(maps) do DecodeMap(mapID, s, out) end
    end
end

-- L'entrée d'un donjon (son mapID d'instance) et son niveau mini, d'après les lieux de la carte
local entrances
local function Entrance(mapID)
    if not entrances then
        entrances = {}
        local P = ns.Map.Data.Places and ns.Map.Data.Places()
        for _, g in ipairs(P and P.instances or NONE) do
            for _, inst in ipairs(g[4] or NONE) do
                if inst[1] and not entrances[inst[1]] then
                    local u, v = K.EntranceAt(g)
                    if u then entrances[inst[1]] = { u, v, inst[4] } end
                end
            end
        end
    end
    return entrances[mapID]
end

-- Les points d'un PNJ (ref > 0) ou d'un objet (ref < 0) : { { u, v } } ; dans une
-- ville : city (sa carte ; près de son bord, le point seul donne la zone autour) ; à
-- l'entrée d'un donjon : inside (son mapID d'instance) et minLevel (son niveau mini)
-- passing : décodés sans être gardés (une revue de milliers de PNJ)
function Db.Places(ref, passing)
    local p = places[ref]
    if p then return p end
    p = {}
    local r = data and (ref > 0 and data.npcs[ref] or data.objects[-ref])
    if r then
        local maps, inst
        if ref > 0 then maps, inst = r[6], r[7] else maps, inst = r[3], r[4] end
        Decode(maps, p)
        for _, mapID in ipairs(inst or NONE) do
            local e = Entrance(mapID)
            if e then p[#p + 1] = { e[1], e[2], inside = mapID, minLevel = e[3] } end
        end
    end
    -- (seulement une fois la carte connue : les rectangles des cartes viennent du jeu)
    if not passing and (#p > 0 or not r) then places[ref] = p end
    return p
end

-- Les lieux à explorer d'une quête (un objectif « event » du jeu)
function Db.Explore(questID)
    local p = explore[questID]
    if p then return p end
    p = {}
    local q = Db.Quest(questID)
    if q and q.explore then Decode(q.explore, p) end
    if #p > 0 or not (q and q.explore) then explore[questID] = p end
    return p
end

-- Les sources d'un objet : { { ref, vendor = vrai : un marchand }, ... }
function Db.Sources(itemID)
    local r = data and data.items[itemID]
    local out = {}
    if r then
        for _, ref in ipairs(r[1] or NONE) do out[#out + 1] = { ref } end
        for _, ref in ipairs(r[2] or NONE) do out[#out + 1] = { ref, vendor = true } end
    end
    return out
end

---------------------------------------------------------------------------
-- Les noms
---------------------------------------------------------------------------
local function Learned()
    local db = ns.db
    if not db then return end
    db.questNames = db.questNames or {}
    local loc = GetLocale and GetLocale() or "enUS"
    db.questNames[loc] = db.questNames[loc] or {}
    return db.questNames[loc]
end

function Db.Name(ref)
    if not data or not ref then return end
    if ref > 0 then
        local seen = Learned()
        if seen and seen[ref] then return seen[ref] end
        local n = localNames.n[ref]
        if n then return n end
        local r = data.npcs[ref]
        return r and r[1]
    end
    local n = localNames.o[-ref]
    if n then return n end
    local r = data.objects[-ref]
    return r and r[1]
end

-- Le nom d'un PNJ croisé (survolé, ciblé, sa barre de nom) : retenu s'il est dans la base
-- (Plain : plus haut, avec les étiquettes)

local function Learn(unit)
    if not data or not UnitExists(unit) or UnitIsPlayer(unit) then return end
    local guid = Plain(UnitGUID(unit))
    if type(guid) ~= "string" then return end
    -- (seuls le genre et le numéro sont lus : le reste peut ne plus être un nombre, annoncé sur Forever)
    local kind, id = guid:match("^(%a+)%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)")
    if kind ~= "Creature" or not id then return end
    id = tonumber(id)
    if not data.npcs[id] then return end
    local name = Plain(UnitName(unit))
    local seen = Learned()
    if seen and type(name) == "string" and name ~= "" and name ~= _G.UNKNOWNOBJECT then
        -- (1.7.0 : seulement s'il diffère de celui de la base ; le même n'a pas à être gardé)
        local known = localNames.n[id] or data.npcs[id][1]
        if name == known then seen[id] = nil else seen[id] = name end
    end
end

-- (1.7.0) À la connexion, les noms gardés qui sont ceux de la base (ou d'un PNJ
-- qu'elle n'a plus : l'autre faction) sont retirés des sauvegardes
local function TidyNames()
    local seen = Learned()
    if not (seen and data) then return end
    for id, name in pairs(seen) do
        local r = data.npcs[id]
        if not r or name == (localNames.n[id] or r[1]) then seen[id] = nil end
    end
end

local learner = CreateFrame("Frame")
learner:SetScript("OnEvent", function(_, event, unit)
    if ns.Conflict and ns.Conflict() then return end
    if event == "UPDATE_MOUSEOVER_UNIT" then Learn("mouseover")
    elseif event == "PLAYER_TARGET_CHANGED" then Learn("target")
    elseif unit then Learn(unit) end
end)
for _, e in ipairs({ "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED" }) do
    pcall(learner.RegisterEvent, learner, e)
end
local tidy = CreateFrame("Frame")
tidy:RegisterEvent("PLAYER_LOGIN")
tidy:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    -- (après la base de ta faction : Prune)
    C_Timer.After(1, function() pcall(TidyNames) end)
end)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(learner, "OnEvent", "Quests/Db")
