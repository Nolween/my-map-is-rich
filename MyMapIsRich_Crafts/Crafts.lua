-- L'objectif Métiers (2.2.0, maquette « Metiers ») : monter un métier.
-- Décisions du joueur (5 décembre 2026) : Métiers avant Raid ; d'abord un plan pas
-- à pas d'après le jeu, puis (2.3.2) « un guide réel qui n'est pas basé que sur ce
-- que j'ai » : le plan prend toutes les recettes du métier (MyMapIsRich_Crafts/CraftPlan.lua).
--   tes métiers        lus à l'ouverture de leur fenêtre (C_TradeSkillUI, comme
--                      My Auction House Is Rich sur Forever) : ns.char.crafts[métier]
--                      = { name, skill, max, t, recipes = { [recette] = { n, i, o, q,
--                      r = { { objet, quantité } }, d (couleur : 0 orange, 1 jaune,
--                      2 vert, 3 gris), tr (le niveau où elle devient grise, si le
--                      jeu le dit), l (apprise) } } } ; le niveau se relit aussi par
--                      les lignes de compétences du jeu (GetSkillLineInfo)
--   le plan (2.3.2)    MyMapIsRich_Crafts/CraftPlan.lua : de ton niveau à ton but, en tranches
--                      « 245 › 260 · recette × 18 », avec toutes les recettes du
--                      métier (MyMapIsRich_Crafts/Data/Recipes.lua), celles à apprendre et les rangs du
--                      maître ; sans ces données, l'ancien plan pas à pas (tes
--                      recettes apprises qui donnent des points maintenant)
--   ce qu'il faut      les composants de la première tranche : ce que tu as (sacs
--   réunir             et banque), ce qui manque
--   où l'avoir         MyMapIsRich_Crafts/Data/Crafts.lua (QuestieDB) : ramasser (filons, plantes,
--                      coffres), acheter (marchands, hôtel des ventes), tuer
--                      (un monstre), le butin du monde
--   la récolte (2.2.1) Minage et Herboristerie se montent en récoltant : leurs
--                      étapes sont les nœuds les plus proches qui donnent encore
--                      des points (MyMapIsRich_Gathering/Gathering.lua) ; ils sont dans tes
--                      métiers même sans fenêtre lue
--   le maître (2.2.1)  aucune recette apprise ne donne plus de points : l'étape
--                      est le maître de ton métier le plus proche ; depuis la
--                      2.3.2, aussi le rang suivant et la recette à apprendre (le
--                      maître qui l'enseigne, ou la recette à acheter)
--   maintenant (2.3.4) le joueur : « une véritable aide pour monter ce métier ».
--                      Ce que fait quelqu'un qui monte un métier, dans l'ordre :
--                      apprendre (le rang, la recette), réunir (une tournée),
--                      fabriquer ; CG.Now dit laquelle, et suit le jeu en direct
--                      (un point gagné, une recette apprise)
--   la tournée (2.3.4) ce qu'il faut réunir jusqu'au prochain passage obligé
--                      chez le maître (décision du joueur), rangé par arrêt : un
--                      marchand, l'hôtel des ventes, à récolter, sur un monstre ;
--                      un composant que tu sais faire se fabrique (ses composants
--                      s'ajoutent) ; ce qu'une tranche fait sert aux suivantes
-- Les étapes de l'objectif : apprendre d'abord (le maître, la recette), puis les
-- arrêts de la tournée, du plus proche au plus loin.
-- Le choix : ns.char.craftGoal = { prof, target }.
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local GetItemCount = ns.Item.Count
local GetItemIcon = ns.Item.Icon
local L = ns.L

local CG = {}
ns.CraftGoal = CG

local COLOR = { 0.36, 0.83, 0.36 }       -- #5bd35b, la couleur de l'objectif dans les maquettes
local BLOCK = 10                         -- points visés d'un coup
local MAX_STEPS = 12
local CHANCE = { [0] = 1, [1] = 0.75, [2] = 0.25 }   -- (un point par fabrication, en moyenne)

local function Char()
    if not ns.char then return end
    ns.char.crafts = ns.char.crafts or {}
    return ns.char.crafts
end

local function Choice()
    if not ns.char then return {} end
    ns.char.craftGoal = ns.char.craftGoal or {}
    return ns.char.craftGoal
end

-- (3.1.0) Ta façon de réunir les composants, par personnage (ton or l'est) :
-- « buy » (J'achète : tout au prix, ton temps compte plus que ton or) ou
-- « gather » (Je récolte : ce que tu peux avoir toi-même ne coûte que du temps).
-- Décision du joueur (12 décembre 2026) : le choix est sur l'écran Métiers,
-- demandé tant qu'il n'est pas fait ; « buy » pour le calcul en attendant
function CG.Wallet()
    local w = ns.char and ns.char.craftWallet
    return w == "gather" and "gather" or "buy"
end

function CG.WalletChosen()
    local w = ns.char and ns.char.craftWallet
    return w == "buy" or w == "gather"
end

---------------------------------------------------------------------------
-- La lecture d'un métier ouvert
---------------------------------------------------------------------------
local function OpenOwn()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetBaseProfessionInfo and T.GetRecipeInfo) then return end
    for _, check in ipairs({ T.IsTradeSkillLinked, T.IsTradeSkillGuild, T.IsNPCCrafting }) do
        if check then
            local ok, yes = pcall(check)
            if ok and yes then return end
        end
    end
    local ok, info = pcall(T.GetBaseProfessionInfo)
    if not ok or type(info) ~= "table" then return end
    local id = info.parentProfessionID or info.professionID
    if not id or id == 0 then return end
    return id, info.parentProfessionName or info.professionName, info.skillLevel, info.maxSkillLevel
end

-- La couleur d'une recette : 0 orange, 1 jaune, 2 vert, 3 gris
local DIFF = { optimal = 0, medium = 1, easy = 2, trivial = 3, difficult = -1 }
local function Difficulty(info)
    if type(info.relativeDifficulty) == "number" then return info.relativeDifficulty end
    for _, k in ipairs({ "difficulty", "skillType" }) do
        local v = info[k]
        if type(v) == "string" then return DIFF[v:lower()] end
        if type(v) == "number" then return v end
    end
end

local function Read()
    local T = C_TradeSkillUI
    -- (le jeu n'a pas encore les recettes du métier ouvert : on réessaiera)
    if T and T.IsTradeSkillReady then
        local okReady, ready = pcall(T.IsTradeSkillReady)
        if okReady and ready == false then return false end
    end
    local id, name, skill, max = OpenOwn()
    local all = Char()
    if not (id and all) then return false end
    local ok, ids = pcall(T.GetAllRecipeIDs)
    if not ok or type(ids) ~= "table" or #ids == 0 then return false end
    -- (2.3.4 : on ne garde plus seulement la sorte « de base » : sur Forever, les
    -- composants n'en étaient pas, et le joueur n'en voyait aucun ; on écarte
    -- seulement les facultatifs, quand le jeu les nomme)
    local RT = Enum and Enum.CraftingReagentType
    local skip = {}
    for _, k in ipairs({ "Optional", "Finishing", "Modifying", "Automatic" }) do
        if RT and RT[k] ~= nil and RT[k] ~= RT.Basic then skip[RT[k]] = true end
    end
    local CP = ns.CraftPlan
    local p = all[id] or { recipes = {} }
    p.name = (type(name) == "string" and name ~= "") and name or p.name
    p.skill, p.max, p.t = skill or p.skill, max or p.max, time()
    local recipes = {}
    for _, rid in ipairs(ids) do
        local okInfo, info = pcall(T.GetRecipeInfo, rid)
        if okInfo and type(info) == "table" then
            local okS, s = pcall(T.GetRecipeSchematic, rid, false)
            if okS and type(s) == "table" then
                local reagents = {}
                for _, slot in ipairs(s.reagentSlotSchematics or {}) do
                    local r = slot.reagents and slot.reagents[1]
                    if r and r.itemID and not skip[slot.reagentType] then
                        reagents[#reagents + 1] = { r.itemID, slot.quantityRequired or 1 }
                    end
                end
                -- (2.3.4 : gardée sous le numéro du sort de la base, retrouvé par son nom
                -- si Forever numérote ses recettes autrement ; rid sert à la fabriquer)
                local spell = CP and CP.Spell and CP.Spell(rid, info.name) or rid
                if #reagents == 0 and CP and CP.Reagents then reagents = CP.Reagents(spell) or reagents end
                recipes[spell] = { n = info.name, i = info.icon, o = s.outputItemID, q = math.max(1, s.quantityMin or 1),
                    r = reagents, d = Difficulty(info), tr = info.maxTrivialLevel, l = info.learned ~= false, rid = rid }
                -- (/mmir sonde metiers : ce que le jeu donne d'une recette, la première fois)
                if not p.sample then
                    local keys = {}
                    for k, v in pairs(info) do
                        if type(v) ~= "table" and type(v) ~= "function" then keys[#keys + 1] = k .. "=" .. tostring(v) end
                    end
                    table.sort(keys)
                    p.sample = table.concat(keys, " ")
                end
            end
        end
    end
    if next(recipes) then p.recipes = recipes end
    -- (2.3.3 : le jeu donne aussi les recettes pas apprises ? Alors il dit lesquelles
    -- existent sur Forever, et le plan s'y tient : MyMapIsRich_Crafts/CraftPlan.lua)
    local unlearned = 0
    for _, rec in pairs(recipes) do if not rec.l then unlearned = unlearned + 1 end end
    p.all = unlearned > 0
    all[id] = p
    -- (le premier métier lu devient celui que tu vises)
    local c = Choice()
    if not c.prof then c.prof = id end
    CG.Changed()
    return true
end
CG.Read = Read
-- (2.3.4 : le métier dont la fenêtre est ouverte, l'Atelier, MyMapIsRich_Crafts/Workbench.lua)
CG.OpenProfession = OpenOwn

-- Un métier de récolte (il se monte en récoltant, pas en fabriquant)
local function Gathering(id)
    local GA = ns.Gathering
    return GA ~= nil and (id == GA.MINING or id == GA.HERBALISM or id == GA.SKINNING or id == GA.FISHING)
end
CG.Gathering = Gathering

-- Les niveaux d'après les lignes de compétences du jeu (le métier n'a pas besoin d'être ouvert)
local function Levels()
    local all = Char()
    if not all then return end
    -- (la récolte : Minage et Herboristerie, même jamais ouverts)
    local GA = ns.Gathering
    if GA then
        for line, rank in pairs(GA.Skills()) do
            local info = GA.lines[line] or {}
            local p = all[line] or { recipes = {} }
            p.name = p.name or info.name
            p.skill = rank
            if type(info.max) == "number" and info.max > 0 then p.max = info.max end
            all[line] = p
        end
    end
    if not (GetNumSkillLines and GetSkillLineInfo) then return end
    local byName = {}
    for _, p in pairs(all) do if p.name then byName[p.name] = p end end
    for i = 1, GetNumSkillLines() or 0 do
        local ok, name, header, _, rank, _, _, max = pcall(GetSkillLineInfo, i)
        if ok and not header and byName[name] and type(rank) == "number" then
            byName[name].skill = rank
            if type(max) == "number" and max > 0 then byName[name].max = max end
        end
    end
end

---------------------------------------------------------------------------
-- Tes métiers, celui que tu vises
---------------------------------------------------------------------------
-- { { id, name, skill, max, n (recettes) } }, par nom
function CG.Professions()
    Levels()
    local out = {}
    for id, p in pairs(Char() or {}) do
        local n = 0
        for _ in pairs(p.recipes or {}) do n = n + 1 end
        out[#out + 1] = { id = id, name = p.name or ("#" .. id), skill = p.skill or 0, max = p.max or 300, n = n }
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local levelsAt = -10
-- (2.3.4 : un point gagné, les niveaux relus tout de suite)
function CG.Fresh()
    levelsAt = -10
    if ns.Gathering and ns.Gathering.Fresh then ns.Gathering.Fresh() end
end

function CG.Chosen()
    local now = GetTime and GetTime() or 0
    if now - levelsAt > 5 then
        levelsAt = now
        Levels()
    end
    local c = Choice()
    local all = Char()
    -- (aucun choisi : le premier lu, ou un métier de récolte que tu as)
    if not (c.prof and all and all[c.prof]) and all then
        local first
        for id in pairs(all) do if not first or id < first then first = id end end
        c.prof = first
    end
    local p = c.prof and all and all[c.prof]
    if not p then return end
    return c.prof, p
end

function CG.Choose(id)
    Choice().prof = id
    Choice().target = nil
    CG.Changed()
end

-- Ton but : le niveau visé (par défaut 300, maquette « Monter jusqu'à 300 » ;
-- 2.3.4 : avant, le plafond de ton rang, et le plan s'arrêtait là sans
-- proposer le rang suivant chez le maître)
local CEILING = 300
function CG.Target()
    local _, p = CG.Chosen()
    if not p then return end
    local t = Choice().target
    if type(t) ~= "number" or t <= (p.skill or 0) or t > CEILING then t = CEILING end
    return t
end

-- (2.3.4) Ton but est-il atteint : le niveau que tu as choisi (Target repasse
-- alors à 300, pour que le plan continue si tu le veux), sinon 300
function CG.Reached()
    local _, p = CG.Chosen()
    if not p then return false end
    local t = Choice().target
    local skill = p.skill or 0
    if type(t) == "number" and t <= CEILING then return skill >= t end
    return skill >= CEILING
end

function CG.SetTarget(t)
    local _, p = CG.Chosen()
    if not p then return end
    Choice().target = math.max((p.skill or 0) + 1, math.min(CEILING, t))
    CG.Changed()
end

---------------------------------------------------------------------------
-- Le prix d'un composant (ce que tu as ne coûte rien ; l'hôtel des ventes, si relevé)
---------------------------------------------------------------------------
local function Have(item) return GetItemCount and GetItemCount(item, true) or 0 end
CG.Have = Have

local function Unit(item)
    local P = ns.Prices
    local price = P and P.Get(item)
    return price
end

-- Ce que coûte une fabrication : le cuivre connu, et combien de composants
-- n'ont pas de prix (et te manquent)
local function Cost(rec, times)
    local copper, unknown = 0, 0
    for _, r in ipairs(rec.r or {}) do
        local need = r[2] * times
        local missing = math.max(0, need - Have(r[1]))
        if missing > 0 then
            local u = Unit(r[1])
            if u then copper = copper + u * missing else unknown = unknown + 1 end
        end
    end
    return copper, unknown
end

---------------------------------------------------------------------------
-- Le plan : pas à pas
---------------------------------------------------------------------------
local plan                               -- gardé jusqu'au prochain changement

-- { { id, rec, color, crafts (à faire), cost, unknown, from, to, learn } }, et les
-- lignes de rang { rank, from, level, blocked } : MyMapIsRich_Crafts/CraftPlan.lua ; sans ses
-- données, les recettes apprises qui donnent encore des points, la meilleure d'abord
function CG.Plan()
    if plan then return plan end
    plan = {}
    local id, p = CG.Chosen()
    if not p or Gathering(id) then return plan end
    local CP = ns.CraftPlan
    if CP and CP.Line(id, p) then
        local ok, rows = pcall(CP.Build, id, p, CG.Target())
        if ok and type(rows) == "table" then
            CG.planWhy = nil
            plan = rows
            return plan
        end
        -- (2.3.4 : l'erreur n'est plus avalée : montrée une fois, et /mmir sonde metiers la redit)
        if CG.planWhy ~= tostring(rows) and geterrorhandler then geterrorhandler()(rows) end
        CG.planWhy = tostring(rows)
    else
        CG.planWhy = "no line"
    end
    local target = CG.Target() or 0
    local left = math.max(0, target - (p.skill or 0))
    if left == 0 then return plan end
    local block = math.min(BLOCK, left)
    for id, rec in pairs(p.recipes or {}) do
        local color = rec.d
        if rec.l and color and color < 3 and CHANCE[color] then
            local crafts = math.ceil(block / CHANCE[color])
            -- (le niveau où elle devient grise, si le jeu le dit : pas plus de fabrications que de points jusque-là)
            if type(rec.tr) == "number" and rec.tr > (p.skill or 0) then
                crafts = math.min(crafts, math.ceil((rec.tr - p.skill) / CHANCE[color]))
            end
            local cost, unknown = Cost(rec, crafts)
            plan[#plan + 1] = { id = id, rec = rec, color = color, crafts = crafts, cost = cost, unknown = unknown }
        end
    end
    table.sort(plan, function(a, b)
        if a.color ~= b.color then return a.color < b.color end
        if a.unknown ~= b.unknown then return a.unknown < b.unknown end
        if a.cost ~= b.cost then return a.cost < b.cost end
        return (a.rec.n or "") < (b.rec.n or "")
    end)
    return plan
end

-- Le texte d'une ligne du plan, et sa droite (« × 18 », « à apprendre · × 18 ») :
-- une tranche, le rang suivant, un niveau qui manque, plus aucune recette
function CG.RowText(x)
    if x.rec then
        return x.rec.n or "?", x.learn and L.CRAFT_TIMES_LEARN:format(x.crafts) or L.CRAFT_TIMES:format(x.crafts)
    end
    if x.rank and x.blocked then return L.CRAFT_RANK_LEVEL:format(x.level or 0), "" end
    if x.rank then return L.CRAFT_RANK:format(x.rank), "" end
    return L.CRAFT_GAP, ""
end

-- La première tranche du plan qui fabrique (pas une ligne de rang)
function CG.FirstMake()
    for _, x in ipairs(CG.Plan()) do
        if x.rec then return x end
        if x.blocked or x.gap then return end
    end
end

-- Ce qu'il faut réunir pour la première tranche du plan : { { item, need, have } }
function CG.Needs()
    local first = CG.FirstMake()
    local out = {}
    if not first then return out end
    for _, r in ipairs(first.rec.r or {}) do
        out[#out + 1] = { item = r[1], need = r[2] * first.crafts, have = Have(r[1]) }
    end
    return out
end

-- Un composant du plan (les prix de l'hôtel des ventes se relèvent pour lui ;
-- 2.3.4 : pour toute la tournée ; 3.0.5 : et pour les recettes que le plan a
-- comparées, pour qu'il les juge sur de vrais prix)
function CG.Watched(item)
    for _, n in ipairs(CG.Needs()) do if n.item == item then return true end end
    for _, n in ipairs(CG.Courses().items) do if n.item == item then return true end end
    local CP = ns.CraftPlan
    if CP and CP.Considered and CP.Considered[item] then return true end
    return false
end

-- (3.1.0) Ce que garde le relevé complet de l'hôtel des ventes (Plus/Goals/Prices.lua,
-- PR.Scan) : les composants de toutes les recettes de tes métiers, ceux de la
-- tournée, les recettes à acheter. { [objet] = true }
function CG.ScanItems()
    local out = {}
    local CP = ns.CraftPlan
    for id, p in pairs(Char() or {}) do
        local line = CP and CP.Line(id, p)
        for _, r in ipairs(line and CP.Parse(line) or {}) do
            for _, x in ipairs(r.reagents) do out[x[1]] = true end
            if r.item then out[r.item] = true end
        end
    end
    for _, n in ipairs(CG.Courses().items) do out[n.item] = true end
    return out
end

-- Le coût de ce qui manque, au prix relevé : cuivre, et combien sans prix
function CG.Shopping()
    local copper, unknown = 0, 0
    for _, n in ipairs(CG.Needs()) do
        local missing = math.max(0, n.need - n.have)
        if missing > 0 then
            local u = Unit(n.item)
            if u then copper = copper + u * missing else unknown = unknown + 1 end
        end
    end
    return copper, unknown
end

---------------------------------------------------------------------------
-- Où avoir un composant
---------------------------------------------------------------------------
-- (2.8.0 : skin, une bête à dépecer, MyMapIsRich_Gathering/Gathering.lua)
local ORDER = { object = 1, skin = 2, vendor = 3, ah = 4, drop = 5, world = 6 }

local function Nums(s)
    local t = {}
    for n in (s or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
    return t
end

local function Point(ref)
    local DN = ns.Dungeons
    return DN and DN.GiverPoint and DN.GiverPoint({ giver = ref }) or nil
end

-- { { kind, ref, name, where, point, secs, price, age, count } }, la meilleure d'abord
function CG.Sources(item)
    local out = {}
    local s = ns.CraftData and ns.CraftData[item]
    local Db = ns.Quests and ns.Quests.Db
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local side = faction == "Alliance" and 1 or faction == "Horde" and 2 or 0
    if s and Db then
        local drops, objs, vendors = s:match("^([^;]*);([^;]*);([^;]*)$")
        for _, o in ipairs(Nums(objs)) do
            if Db.Object(o) then
                out[#out + 1] = { kind = "object", ref = -o, name = Db.Name(-o), where = Db.Name(-o), point = Point(-o) }
            end
        end
        for _, v in ipairs(Nums(vendors)) do
            local react = Db.React(v)
            if react == 0 or react == 3 or react == side then
                out[#out + 1] = { kind = "vendor", ref = v, name = Db.Name(v), where = Db.Name(v), point = Point(v) }
            end
        end
        local world = drops and drops:match("^%*(%d+)$")
        if world then
            out[#out + 1] = { kind = "world", count = tonumber(world) }
        else
            for _, n in ipairs(Nums(drops)) do
                if Db.Npc(n) then
                    out[#out + 1] = { kind = "drop", ref = n, name = Db.Name(n), where = Db.Name(n), point = Point(n) }
                end
            end
        end
    end
    -- (2.8.0 : un cuir, une peau : la bête la plus proche qui le donne, MyMapIsRich_Gathering/Data/Skins.lua)
    local GA = ns.Gathering
    if Db and GA and GA.NearestSkinner then
        local ref, point = GA.NearestSkinner(item)
        if ref then
            out[#out + 1] = { kind = "skin", ref = ref, name = Db.Name(ref), where = Db.Name(ref), point = point }
        end
    end
    local P = ns.Prices
    local price, age
    if P then price, age = P.Get(item) end
    -- (3.1.0 : l'hôtel des ventes pour tout ce qui ne se lie pas, même sans prix
    -- relevé : en « J'achète », c'est là qu'on va, et le relevé y dira le prix)
    local bind = select(14, GetItemInfo(item))
    if P and (price or bind ~= 1) then
        out[#out + 1] = { kind = "ah", name = L.GEAR_KIND_AH, where = L.GEAR_KIND_AH, price = price, age = age,
            point = P.Auctioneer() }
    end
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local D = ns.DungeonPlan
    for _, x in ipairs(out) do
        x.secs = x.point and D and D.Secs and D.Secs(here, x.point) or math.huge
    end
    table.sort(out, function(a, b)
        -- (le plus proche d'abord ; à égalité de distance, la sorte la plus sûre)
        if (a.secs or math.huge) ~= (b.secs or math.huge) then return (a.secs or math.huge) < (b.secs or math.huge) end
        return ORDER[a.kind] < ORDER[b.kind]
    end)
    return out
end

-- Le chemin vers le plus proche endroit où avoir un composant (un clic dans
-- le suivi, 2.3.3, demandé par le joueur) : à ramasser (un filon, une plante,
-- un coffre) ou à dépecer (2.8.0), le plus proche ; sinon la source la plus
-- proche (un marchand, un monstre, l'hôtel des ventes). Vrai si le trajet est lancé
function CG.GoGet(item)
    if not (item and ns.Travel) then return false end
    local best
    for _, s in ipairs(CG.Sources(item)) do
        if s.point then
            if s.kind == "object" or s.kind == "skin" then
                best = s
                break
            end
            best = best or s
        end
    end
    if not best then
        ns.Print(L.CRAFT_NO_SOURCE)
        return false
    end
    local g = ns.Travel.Copy(best.point)
    g.name = GetItemInfo(item) or best.where or g.name
    return ns.Travel.Go(g)
end

-- (2.3.4) Le chemin vers un arrêt de la tournée (un clic dans le suivi)
function CG.GoStop(s)
    if not (s and s.point and ns.Travel) then return false end
    local g = ns.Travel.Copy(s.point)
    g.name = s.where or g.name
    return ns.Travel.Go(g)
end

---------------------------------------------------------------------------
-- Les étapes et le fournisseur
---------------------------------------------------------------------------
local cache, courses
local selfKinds = {}                     -- (3.1.0 : CG.SelfKind, gardé jusqu'au prochain changement)
local function Forget() cache, plan, courses, selfKinds = nil, nil, nil, {} end

function CG.Changed()
    Forget()
    ns.Fire("CRAFTS")
    if ns.Goals and ns.Goals.Active() == "craft" then ns.Goals.Changed() end
end

-- (3.1.0) Changer de façon : le plan et la tournée se refont
function CG.SetWallet(w)
    if not ns.char or (w ~= "buy" and w ~= "gather") then return end
    ns.char.craftWallet = w
    CG.Changed()
end

-- (3.1.0) Peux-tu avoir ce composant toi-même : « gather » (un filon ou une
-- plante dont tu as le métier, le niveau n'est pas exigé : on monte en
-- récoltant ; un autre objet du monde, un coffre), « skin » (une bête, avec
-- Dépeçage), « drop » (sur un monstre, un butin du monde), ou false.
-- Sans le module Récolte, filons et plantes ne comptent pas
function CG.SelfKind(item)
    local k = selfKinds[item]
    if k ~= nil then return k end
    k = false
    local GA = ns.Gathering
    local skills = GA and GA.Skills() or {}
    local nodes = GA and GA.Nodes() or {}
    local s = ns.CraftData and ns.CraftData[item]
    if s then
        local drops, objs = s:match("^([^;]*);([^;]*);[^;]*$")
        for o in (objs or ""):gmatch("%d+") do
            local n = nodes[-tonumber(o)]
            if (n and skills[n.prof]) or (not n and GA ~= nil) then
                k = "gather"
                break
            end
        end
        if not k and drops and drops ~= "" then k = "drop" end
    end
    if not k and GA and skills[GA.SKINNING] and GA.SkinnersOf then
        local list = GA.SkinnersOf(item)
        if list and #list > 0 then k = "skin" end
    end
    selfKinds[item] = k
    return k
end

local function Skipped(item) return ns.char and ns.char.craftSkip and ns.char.craftSkip[item] end
function CG.SkipKey(item)
    if not ns.char then return end
    ns.char.craftSkip = ns.char.craftSkip or {}
    ns.char.craftSkip[item] = true
    CG.Changed()
end

---------------------------------------------------------------------------
-- La tournée (2.3.4) : jusqu'au prochain maître, rangée par arrêt
---------------------------------------------------------------------------
local GROUP = 120                        -- s : un marchand qui vend plusieurs composants de la tournée passe devant le plus proche, à 2 min près

-- Ce que tu portes (la banque ne compte pas : on fabrique avec ses sacs)
local function Bags(item) return GetItemCount and GetItemCount(item, false) or 0 end

-- Combien de fois tu peux faire une recette avec ce que tu portes
function CG.CanMake(rec)
    local n
    for _, r in ipairs(rec and rec.r or {}) do
        local k = math.floor(Bags(r[1]) / math.max(1, r[2]))
        n = n and math.min(n, k) or k
    end
    return n or 0
end

-- Les tranches jusqu'au prochain passage obligé chez le maître : depuis la
-- tranche en cours, jusqu'au rang suivant ou à la prochaine recette qu'il
-- enseigne (non comprise). Un passage qui est maintenant (le rang, la recette
-- de la tranche en cours) ne coupe pas : c'est l'étape « apprendre »
function CG.Segment()
    local out = {}
    for _, x in ipairs(CG.Plan()) do
        if x.rec then
            if #out > 0 and x.learn == "trainer" then break end
            out[#out + 1] = x
        elseif x.blocked or x.gap or #out > 0 then
            break
        end
    end
    return out
end

-- Le prix d'un composant à un arrêt : celui de l'hôtel des ventes relevé, celui du marchand
local function StopPrice(s, item)
    if not s then return end
    if s.kind == "ah" then return s.price end
    if s.kind == "vendor" then return ns.RecipeBuy and ns.RecipeBuy[item] end
end

-- { items = { { item, need, have, missing } } (toute la tournée),
--   make = { { item, need, times, spell } } (à fabriquer toi-même),
--   stops = { { key, kind, where, point, secs, source, items = { { item, missing } }, cost, unknown } } },
-- les arrêts du plus proche au plus loin, ceux sans source connue à la fin
function CG.Courses()
    if courses then return courses end
    local out = { items = {}, make = {}, stops = {} }
    courses = out
    local id, p = CG.Chosen()
    if not p or Gathering(id) then return out end
    local CP = ns.CraftPlan
    local line = CP and CP.Line(id, p)
    local need, order, made = {}, {}, {}
    local function Add(item, n)
        if not item or n <= 0 then return end
        if not need[item] then
            need[item] = 0
            order[#order + 1] = item
        end
        need[item] = need[item] + n
    end
    for i, x in ipairs(CG.Segment()) do
        for _, r in ipairs(x.rec.r or {}) do Add(r[1], r[2] * x.crafts) end
        -- (ce qu'une tranche fait sert aux suivantes : des rouleaux d'étoffe, des barres)
        if x.rec.o and x.rec.o > 0 then made[x.rec.o] = (made[x.rec.o] or 0) + x.crafts * (x.rec.q or 1) end
        -- (une recette à avoir plus loin dans la tournée ; celle de la première tranche est l'étape « apprendre »)
        if i > 1 and x.learn == "item" and x.recipe and x.recipe.item and Have(x.recipe.item) == 0 then
            Add(x.recipe.item, 1)
        end
    end
    -- (à fabriquer toi-même : un composant qui sort d'une recette de ce métier que
    -- tu connais ; ses composants s'ajoutent à la tournée, sur un niveau)
    local known = {}
    for rid, rec in pairs(p.recipes or {}) do if rec.l then known[rid] = true end end
    local direct = #order
    for k = 1, direct do
        local item = order[k]
        local m = need[item] - Have(item) - (made[item] or 0)
        local r = m > 0 and line and CP.MadeBy and CP.MadeBy(line, item)
        if r and (known[r.spell] or r.how == "auto") then
            local times = math.ceil(m / math.max(1, r.q or 1))
            out.make[#out.make + 1] = { item = item, need = m, times = times, spell = r.spell }
            made[item] = (made[item] or 0) + times * (r.q or 1)
            for _, x in ipairs(r.reagents) do Add(x[1], x[2] * times) end
        end
    end
    local missing = {}
    for _, item in ipairs(order) do
        local have = Have(item) + (made[item] or 0)
        local m = math.max(0, need[item] - have)
        out.items[#out.items + 1] = { item = item, need = need[item], have = math.min(have, need[item]), missing = m }
        if m > 0 and not Skipped(item) then missing[#missing + 1] = { item = item, missing = m } end
    end
    -- (les arrêts : la source la plus proche ; un marchand qui vend aussi d'autres
    -- composants de la tournée, s'il n'est pas beaucoup plus loin ; l'hôtel des
    -- ventes est un seul arrêt)
    local sources, serves = {}, {}
    for _, x in ipairs(missing) do
        local list = CG.Sources(x.item)
        sources[x.item] = list
        for _, s in ipairs(list) do
            if s.kind == "vendor" and s.point then serves[s.ref] = (serves[s.ref] or 0) + 1 end
        end
    end
    -- (3.1.0 : l'arrêt suit ta façon. Le marchand d'abord s'il le vend (des
    -- fournitures presque gratuites, comme le plan les compte). Puis, Je récolte :
    -- ce que tu peux avoir toi-même, le plus proche ; sinon l'hôtel des ventes.
    -- J'achète : l'hôtel des ventes ; sinon toi-même. La liste est déjà rangée
    -- du plus proche au plus loin)
    local GA = ns.Gathering
    local skills = GA and GA.Skills() or {}
    local nodes = GA and GA.Nodes() or {}
    local function Mine(s)
        if s.kind == "object" then
            local n = nodes[s.ref]
            return (n and skills[n.prof] ~= nil) or (not n and GA ~= nil)
        end
        if s.kind == "skin" then return GA ~= nil and skills[GA.SKINNING] ~= nil end
        return s.kind == "drop"
    end
    local RANK = CG.Wallet() == "gather" and { vendor = 1, mine = 2, ah = 3 } or { vendor = 1, ah = 2, mine = 3 }
    local function Rank(s)
        if s.kind == "vendor" or s.kind == "ah" then return RANK[s.kind] end
        return Mine(s) and RANK.mine or 9
    end
    local byKey = {}
    for _, x in ipairs(missing) do
        local list = sources[x.item]
        local best
        for _, s in ipairs(list) do
            if s.point and (not best or Rank(s) < Rank(best)) then best = s end
        end
        for _, s in ipairs(list) do
            if best and s.kind == "vendor" and s.point and (serves[s.ref] or 0) > 1 and Rank(s) <= Rank(best)
                and (s.secs or math.huge) <= (best.secs or math.huge) + GROUP then
                best = s
                break
            end
        end
        local key = not best and "none" or best.kind == "ah" and "ah" or best.kind == "vendor" and ("v" .. best.ref) or x.item
        local stop = byKey[key]
        if not stop then
            stop = { key = key, kind = best and best.kind or "none", where = best and best.where, point = best and best.point,
                secs = best and best.secs or math.huge, source = best, items = {}, cost = 0, unknown = 0 }
            byKey[key] = stop
            out.stops[#out.stops + 1] = stop
        end
        stop.items[#stop.items + 1] = x
        local price = StopPrice(best, x.item)
        if price then
            stop.cost = stop.cost + price * x.missing
        elseif best and (best.kind == "ah" or best.kind == "vendor") then
            stop.unknown = stop.unknown + 1
        end
    end
    table.sort(out.stops, function(a, b)
        if (a.kind == "none") ~= (b.kind == "none") then return b.kind == "none" end
        return (a.secs or math.huge) < (b.secs or math.huge)
    end)
    return out
end

-- Le libellé d'un arrêt : « Fil runique × 40 », « Chez Fournisseuse : 3 composants »,
-- « Hôtel des ventes : 3 composants »
function CG.StopText(s)
    if #s.items == 1 then
        local x = s.items[1]
        return L.CRAFT_STEP:format(GetItemInfo(x.item) or ("#" .. x.item), x.missing)
    end
    if s.kind == "ah" then return L.CRAFT_STOP_AH:format(#s.items) end
    if s.kind == "none" then return L.CRAFT_STOP_NONE:format(#s.items) end
    return L.CRAFT_STOP_AT:format(s.where or "?", #s.items)
end

-- Les étapes : apprendre (le rang, la recette), puis les arrêts de la tournée ;
-- en récolte, les nœuds les plus proches (et le rang suivant, au plafond du
-- tien) ; sans recette qui donne des points, le maître
function CG.Steps()
    if cache then return cache end
    local out = {}
    local id, p = CG.Chosen()
    local left = p and (CG.Target() or 0) > (p.skill or 0) and not CG.Reached()
    if p and left and Gathering(id) and ns.Gathering then
        -- (2.3.4 : au plafond de ton rang, la récolte ne donne plus rien : le maître)
        local max = p.max or 300
        if (p.skill or 0) >= max and max < 300 and not Skipped("rank") then
            local point, secs = ns.Gathering.Trainer(id)
            if point then
                out[#out + 1] = { kind = "go", label = L.CRAFT_STEP_RANK:format(p.name or "?"), point = point, key = "rank",
                    trainer = true, where = point.name, secs = secs, learn = "rank" }
            end
        end
        -- (2.8.0 : la pêche, les zones où chaque lancer prend ; key : la ref, ou « fish » et la carte)
        local fish = id == ns.Gathering.FISHING
        for _, x in ipairs(ns.Gathering.Nearby(5, id)) do
            if x.point and not Skipped(x.key) then
                out[#out + 1] = { kind = "go", label = (fish and L.CRAFT_STEP_FISH or L.CRAFT_STEP_GATHER):format(x.name or "?"),
                    point = x.point, key = x.key, node = x, where = x.name, secs = x.d }
            end
        end
    elseif p and left and #CG.Plan() == 0 and ns.Gathering then
        local point = ns.Gathering.Trainer(id)
        if point and not Skipped("trainer") then
            out[#out + 1] = { kind = "go", label = L.CRAFT_STEP_TRAINER:format(p.name or "?"), point = point, key = "trainer",
                trainer = true, where = point.name }
        end
    elseif p and left then
        -- (2.3.2 : le rang suivant, puis la recette de la première tranche à apprendre)
        local learn = CG.LearnStep(id, p)
        if learn then out[#out + 1] = learn end
    end
    -- (2.3.4 : un arrêt par étape, et non plus un composant)
    for _, s in ipairs(CG.Courses().stops) do
        if s.point and not Skipped(s.key) then
            out[#out + 1] = { kind = "go", label = CG.StopText(s), point = s.point, key = s.key,
                item = #s.items == 1 and s.items[1].item or nil, where = s.where, secs = s.secs, from = s.source, stop = s }
        end
    end
    table.sort(out, function(a, b)
        -- (apprendre d'abord, puis le plus proche)
        if (a.learn or false) ~= (b.learn or false) then return a.learn ~= nil end
        return (a.secs or math.huge) < (b.secs or math.huge)
    end)
    for i, st in ipairs(out) do
        if i > MAX_STEPS then out[i] = nil else st.index, st.current = i, i == 1 end
    end
    cache = out
    return out
end

-- Ce qu'il faut apprendre avant la première tranche : le rang suivant (chez le
-- maître, ou son livre), la recette (le maître qui l'enseigne, ou la recette à
-- avoir) ; une étape, ou nil
function CG.LearnStep(id, p)
    local CP = ns.CraftPlan
    local line = CP and CP.Line(id, p)
    if not line then return end
    for _, x in ipairs(CG.Plan()) do
        if x.rank then
            if x.blocked then return end
            if x.book then
                local s = CG.Sources(x.book)[1]
                if s and s.point and not Skipped(x.book) and Have(x.book) == 0 then
                    local name = GetItemInfo(x.book) or ("#" .. x.book)
                    return { kind = "go", label = L.CRAFT_STEP_RECIPE:format(name), point = s.point, key = x.book,
                        item = x.book, where = s.where, secs = s.secs, source = s, learn = "rank" }
                end
            end
            local point, secs = CP.Trainer(line)
            if point and not Skipped("rank") then
                return { kind = "go", label = L.CRAFT_STEP_RANK:format(p.name or "?"), point = point, key = "rank",
                    trainer = true, where = point.name, secs = secs, learn = "rank" }
            end
            return
        end
        if x.rec then
            if x.learn == "trainer" then
                local point, secs = CP.Trainer(line, x.recipe)
                if point and not Skipped("learn" .. x.id) then
                    return { kind = "go", label = L.CRAFT_STEP_LEARN:format(x.rec.n or "?"), point = point, key = "learn" .. x.id,
                        trainer = true, where = point.name, secs = secs, learn = "trainer" }
                end
            elseif x.learn == "item" and x.recipe.item and Have(x.recipe.item) == 0 then
                local s = CG.Sources(x.recipe.item)[1]
                if s and s.point and not Skipped(x.recipe.item) then
                    local name = GetItemInfo(x.recipe.item) or x.rec.n or ("#" .. x.recipe.item)
                    return { kind = "go", label = L.CRAFT_STEP_RECIPE:format(name), point = s.point, key = x.recipe.item,
                        item = x.recipe.item, where = s.where, secs = s.secs, source = s, learn = "item" }
                end
            end
            return
        end
    end
end

---------------------------------------------------------------------------
-- Ce qu'il faut faire maintenant (2.3.4, maquette « Suivi » : la bande
-- « maintenant » du mode Métiers)
---------------------------------------------------------------------------
-- { kind = "learn", step }        apprendre : le maître, la recette à avoir
-- { kind = "use", item, x }       la recette est dans tes sacs : l'apprendre
-- { kind = "make", x, n, can, to, after }
--                                 fabriquer : la tranche en cours, n fois (ce que
--                                 tu peux faire, au plus ce qu'il reste), jusqu'à
--                                 « to » ; after, la tranche suivante
-- { kind = "get", step, x }       réunir : le premier arrêt de la tournée
-- { kind = "gather", step, next } la récolte : le nœud le plus proche ; next =
--                                 { name, req }, les nœuds suivants
-- { kind = "trainer", step }      plus rien ne donne de points : le maître
-- { kind = "wait", x }            il manque des composants sans source connue
-- { kind = "done", skill }        ton but est atteint
-- nil                             aucun métier
function CG.Now()
    local id, p = CG.Chosen()
    if not p then return end
    if CG.Reached() then return { kind = "done", skill = p.skill or 0 } end
    local steps = CG.Steps()
    local first = steps[1]
    if first and first.learn then return { kind = "learn", step = first } end
    if Gathering(id) then
        return { kind = "gather", step = first, next = ns.Gathering and ns.Gathering.Next and ns.Gathering.Next(id) }
    end
    local x, after
    for _, row in ipairs(CG.Plan()) do
        if row.rec then
            if x then
                after = row
                break
            end
            x = row
        elseif x or row.blocked or row.gap then
            break
        end
    end
    if x and x.learn == "item" and x.recipe and x.recipe.item and Bags(x.recipe.item) > 0 then
        return { kind = "use", item = x.recipe.item, x = x }
    end
    if x and not x.learn then
        local can = CG.CanMake(x.rec)
        if can > 0 then
            return { kind = "make", x = x, n = math.min(can, x.crafts), can = can, to = x.to, after = after }
        end
    end
    if first and first.trainer then return { kind = "trainer", step = first } end
    if first then return { kind = "get", step = first, x = x } end
    if x then return { kind = "wait", x = x } end
end

-- Ses textes : la ligne, la sous-ligne, et « Ensuite : … » (ou nil)
function CG.NowText(now)
    now = now or CG.Now()
    if not now then return end
    local _, p = CG.Chosen()
    local k = now.kind
    if k == "make" then
        local x = now.x
        return L.CRAFT_NOW_MAKE:format(now.n, x.rec.n or "?"), L.CRAFT_NOW_CAN:format(now.can, now.to or 0),
            now.after and L.CRAFT_NOW_THEN:format(now.after.rec.n or "?", now.after.to or 0) or nil
    elseif k == "use" then
        return L.CRAFT_NOW_USE:format(GetItemInfo(now.item) or now.x.rec.n or "?"), L.CRAFT_NOW_USE_SUB, nil
    elseif k == "done" then
        return L.CRAFT_NOW_DONE:format(p and p.name or "?", now.skill), L.CRAFT_NOW_DONE_SUB, nil
    elseif k == "wait" then
        return L.CRAFT_NOW_WAIT:format(now.x.rec.n or "?"), L.CRAFT_NOW_WAIT_SUB, nil
    elseif k == "gather" then
        local nx = now.next and L.CRAFT_NOW_GATHER_NEXT:format(now.next.name or "?", now.next.req or 0) or nil
        return now.step and now.step.label or L.CRAFT_NOW_GATHER, now.step and now.step.where or "", nx
    end
    local st = now.step
    local then_
    if k == "get" and now.x and now.x.rec then
        then_ = L.CRAFT_NOW_THEN_MAKE:format(now.x.crafts or 0, now.x.rec.n or "?")
    end
    return st and st.label or "", st and st.where or "", then_
end

-- Une recette apprise (chez le maître, par une recette lue) : comptée sans
-- rouvrir la fenêtre du métier
function CG.MarkLearned(spell)
    local all = Char()
    if not (all and spell) then return end
    -- (le numéro de la recette du jeu : celui du sort de la base, 2.3.4)
    local CP = ns.CraftPlan
    local name = GetSpellInfo and GetSpellInfo(spell)
    spell = CP and CP.Spell and CP.Spell(spell, name) or spell
    local hit = false
    for _, p in pairs(all) do
        local rec = p.recipes and p.recipes[spell]
        if rec and not rec.l then
            rec.l = true
            hit = true
        end
    end
    if not hit then
        -- (une recette que la fenêtre du métier ne t'a pas encore montrée : gardée
        -- dans le métier qui la connaît, MyMapIsRich_Crafts/Data/Recipes.lua)
        for line, data in pairs(ns.RecipeData or {}) do
            if data[spell] then
                for id, p in pairs(all) do
                    local CP = ns.CraftPlan
                    if (CP and CP.Line(id, p)) == line then
                        p.recipes = p.recipes or {}
                        p.recipes[spell] = p.recipes[spell] or { r = {} }
                        p.recipes[spell].l = true
                        hit = true
                    end
                end
            end
        end
    end
    if hit then CG.Changed() end
end

-- Ce métier devient ton objectif
function CG.MakeGoal()
    if ns.char and ns.char.craftSkip then wipe(ns.char.craftSkip) end
    Forget()
    if ns.Goals then ns.Goals.Set("craft") end
end

local Provider = {
    label = "GOAL_CRAFT",
    color = COLOR,
    glyph = "+",
    Available = function() return ns.CraftData ~= nil end,
    Steps = function() return CG.Steps() end,
    Current = function() return CG.Steps()[1] end,
    Skip = function()
        local st = CG.Steps()[1]
        if st then CG.SkipKey(st.key) end
    end,
    Place = function()
        local n = #CG.Steps()
        if n > 0 then return 1, n end
    end,
    Title = function()
        local _, p = CG.Chosen()
        return p and L.CRAFT_TITLE:format(p.name or "?") or L.GOAL_CRAFT
    end,
    -- (2.3.5 : fini quand le but est atteint ; la Boussole le dit déjà par Here)
    Done = function()
        local now = CG.Now()
        return now ~= nil and now.kind == "done"
    end,
    Status = function()
        local _, p = CG.Chosen()
        if not p then return L.CRAFT_ST_NONE end
        return L.CRAFT_ST:format(p.name or "?", p.skill or 0, CG.Target() or 0)
    end,
    OpenSettings = function()
        if ns.CraftScreen then ns.CraftScreen.Open() else error("no screen") end
    end,
    -- (2.3.4 : la Boussole, UI/Compass.lua ; ce qui se fait sur place, sans aller
    -- nulle part : { line, sub, after, icon }, ou nil quand il faut aller quelque part)
    Here = function()
        local now = CG.Now()
        if not now or not (now.kind == "make" or now.kind == "use" or now.kind == "done" or now.kind == "wait") then return end
        local line, sub, after = CG.NowText(now)
        local icon = now.x and now.x.rec and now.x.rec.i
        if now.kind == "use" then icon = GetItemIcon and GetItemIcon(now.item) or icon end
        return { line = line, sub = sub, after = after, icon = icon, done = now.kind == "done" }
    end,
}
ns.Goals.Register("craft", Provider)

---------------------------------------------------------------------------
-- Ce qui change : un métier ouvert, un point gagné, tes sacs, un prix relevé
---------------------------------------------------------------------------
local soon = false
local function Soon()
    if soon then return end
    soon = true
    C_Timer.After(0.5, function()
        soon = false
        CG.Changed()
    end)
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "SKILL_LINES_CHANGED",
    "BAG_UPDATE_DELAYED", "CHAT_MSG_SKILL", "NEW_RECIPE_LEARNED", "LEARNED_SPELL_IN_TAB" }) do
    pcall(events.RegisterEvent, events, e)
end
local readAt, reading, tries = -60, false, 0
local function TryRead()
    reading = false
    if Read() then
        readAt, tries = GetTime and GetTime() or 0, 0
    elseif tries < 6 then
        tries = tries + 1
        reading = true
        C_Timer.After(1, TryRead)
    end
end
events:SetScript("OnEvent", function(_, event, arg1)
    if not ns.db or ns.Conflict() then return end
    -- (2.3.4 : un point gagné compte tout de suite ; une recette apprise aussi,
    -- sans rouvrir le métier)
    if event == "CHAT_MSG_SKILL" or event == "SKILL_LINES_CHANGED" then
        CG.Fresh()
        Soon()
        return
    end
    if event == "NEW_RECIPE_LEARNED" or event == "LEARNED_SPELL_IN_TAB" then
        if type(arg1) == "number" then CG.MarkLearned(arg1) end
        return
    end
    if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        -- (une rafale d'avis : une seule lecture, à sa fin ; pendant que tu
        -- fabriques, le jeu en envoie à chaque objet : une lecture toutes les
        -- 15 secondes au plus, sauf à l'ouverture)
        local now = GetTime and GetTime() or 0
        if reading then return end
        if event == "TRADE_SKILL_LIST_UPDATE" and now - readAt < 15 then return end
        reading, tries = true, 0
        C_Timer.After(0.5, TryRead)
        return
    end
    if event == "BAG_UPDATE_DELAYED" and not CG.Chosen() then return end
    Soon()
end)
-- (3.1.0 : sans objet, un relevé complet de l'hôtel des ventes : tout se refait)
ns.On("PRICES", function(id) if id == nil or CG.Watched(id) then Soon() end end)

-- /mmir sonde metiers : tes métiers lus, leurs recettes, leurs couleurs, et ce
-- que le jeu donne d'une recette (le plan en dépend)
function CG.Probe()
    for id, p in pairs(Char() or {}) do
        local n, learned, colors = 0, 0, { [-1] = 0, [0] = 0, [1] = 0, [2] = 0, [3] = 0, none = 0 }
        for _, rec in pairs(p.recipes or {}) do
            n = n + 1
            if rec.l then learned = learned + 1 end
            local c = rec.d
            if colors[c] then colors[c] = colors[c] + 1 else colors.none = colors.none + 1 end
        end
        ns.Print(L.CRAFT_PROBE:format(p.name or "?", id, tostring(p.skill), tostring(p.max), n, learned, colors[0], colors[1],
            colors[2], colors[3], colors.none))
        local CP = ns.CraftPlan
        if CP then
            local all, line = CP.Count(id, p)
            ns.Print(L.CRAFT_PROBE_BASE:format(all, tostring(line or "-")))
            -- (2.3.4 : le plan de ce métier, ou pourquoi il manque)
            local mine = 0
            for spell in pairs(p.recipes or {}) do
                if line and ns.RecipeData[line] and ns.RecipeData[line][spell] then mine = mine + 1 end
            end
            local ok, rows = true, nil
            if line then ok, rows = pcall(CP.Build, id, p, CG.Target()) end
            ns.Print(L.CRAFT_PROBE_PLAN:format(mine, n,
                not line and "-" or ok and tostring(#rows) or tostring(rows)))
        end
        if p.sample then ns.Print("  %s", p.sample) end
    end
end
