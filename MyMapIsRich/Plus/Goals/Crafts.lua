-- L'objectif Métiers (2.2.0, maquette « Metiers ») : monter un métier.
-- Décisions du joueur (5 décembre 2026) : Métiers avant Raid ; d'abord un plan pas
-- à pas d'après le jeu, puis (2.3.2) « un guide réel qui n'est pas basé que sur ce
-- que j'ai » : le plan prend toutes les recettes du métier (Goals/CraftPlan.lua).
--   tes métiers        lus à l'ouverture de leur fenêtre (C_TradeSkillUI, comme
--                      My Auction House Is Rich sur Forever) : ns.char.crafts[métier]
--                      = { name, skill, max, t, recipes = { [recette] = { n, i, o, q,
--                      r = { { objet, quantité } }, d (couleur : 0 orange, 1 jaune,
--                      2 vert, 3 gris), tr (le niveau où elle devient grise, si le
--                      jeu le dit), l (apprise) } } } ; le niveau se relit aussi par
--                      les lignes de compétences du jeu (GetSkillLineInfo)
--   le plan (2.3.2)    Goals/CraftPlan.lua : de ton niveau à ton but, en tranches
--                      « 245 › 260 · recette × 18 », avec toutes les recettes du
--                      métier (Data/Recipes.lua), celles à apprendre et les rangs du
--                      maître ; sans ces données, l'ancien plan pas à pas (tes
--                      recettes apprises qui donnent des points maintenant)
--   ce qu'il faut      les composants de la première tranche : ce que tu as (sacs
--   réunir             et banque), ce qui manque
--   où l'avoir         Data/Crafts.lua (QuestieDB) : ramasser (filons, plantes,
--                      coffres), acheter (marchands, hôtel des ventes), tuer
--                      (un monstre), le butin du monde
--   la récolte (2.2.1) Minage et Herboristerie se montent en récoltant : leurs
--                      étapes sont les nœuds les plus proches qui donnent encore
--                      des points (Goals/Gathering.lua) ; ils sont dans tes
--                      métiers même sans fenêtre lue
--   le maître (2.2.1)  aucune recette apprise ne donne plus de points : l'étape
--                      est le maître de ton métier le plus proche ; depuis la
--                      2.3.2, aussi le rang suivant et la recette à apprendre (le
--                      maître qui l'enseigne, ou la recette à acheter)
-- Les étapes de l'objectif : apprendre d'abord (le maître, la recette), puis les
-- sources des composants qui manquent, de la plus proche à la plus loin.
-- Le choix : ns.char.craftGoal = { prof, target }.
local _, root = ...
local ns = root.Plus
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
    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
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
                    if r and r.itemID and (basic == nil or slot.reagentType == basic) then
                        reagents[#reagents + 1] = { r.itemID, slot.quantityRequired or 1 }
                    end
                end
                recipes[rid] = { n = info.name, i = info.icon, o = s.outputItemID, q = math.max(1, s.quantityMin or 1),
                    r = reagents, d = Difficulty(info), tr = info.maxTrivialLevel, l = info.learned ~= false }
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
    all[id] = p
    -- (le premier métier lu devient celui que tu vises)
    local c = Choice()
    if not c.prof then c.prof = id end
    CG.Changed()
    return true
end
CG.Read = Read

-- Un métier de récolte (il se monte en récoltant, pas en fabriquant)
local function Gathering(id)
    local GA = ns.Gathering
    return GA ~= nil and (id == GA.MINING or id == GA.HERBALISM)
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

-- Ton but : le niveau visé (par défaut, le plafond du métier)
function CG.Target()
    local _, p = CG.Chosen()
    if not p then return end
    local t = Choice().target
    local max = p.max or 300
    if type(t) ~= "number" or t <= (p.skill or 0) or t > max then t = max end
    return t
end

function CG.SetTarget(t)
    local _, p = CG.Chosen()
    if not p then return end
    Choice().target = math.max((p.skill or 0) + 1, math.min(p.max or 300, t))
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
-- lignes de rang { rank, from, level, blocked } : Goals/CraftPlan.lua ; sans ses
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
            plan = rows
            return plan
        end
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

-- Un composant du plan (les prix de l'hôtel des ventes se relèvent pour lui)
function CG.Watched(item)
    for _, n in ipairs(CG.Needs()) do if n.item == item then return true end end
    return false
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
local ORDER = { object = 1, vendor = 2, ah = 3, drop = 4, world = 5 }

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
    local P = ns.Prices
    local price, age = P and P.Get(item)
    if price then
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

---------------------------------------------------------------------------
-- Les étapes et le fournisseur
---------------------------------------------------------------------------
local cache
local function Forget() cache, plan = nil, nil end

function CG.Changed()
    Forget()
    ns.Fire("CRAFTS")
    if ns.Goals and ns.Goals.Active() == "craft" then ns.Goals.Changed() end
end

local function Skipped(item) return ns.char and ns.char.craftSkip and ns.char.craftSkip[item] end
function CG.SkipKey(item)
    if not ns.char then return end
    ns.char.craftSkip = ns.char.craftSkip or {}
    ns.char.craftSkip[item] = true
    CG.Changed()
end

-- Les étapes : la source la plus proche de chaque composant qui manque ; en
-- récolte, les nœuds les plus proches ; sans recette qui donne des points, le maître
function CG.Steps()
    if cache then return cache end
    local out = {}
    local id, p = CG.Chosen()
    local left = p and (CG.Target() or 0) > (p.skill or 0)
    if p and left and Gathering(id) and ns.Gathering then
        for _, x in ipairs(ns.Gathering.Nearby(5)) do
            if x.prof == id and x.point and not Skipped(-x.id) then
                out[#out + 1] = { kind = "go", label = L.CRAFT_STEP_GATHER:format(x.name or "?"), point = x.point, key = -x.id,
                    node = x, where = x.name, secs = x.d }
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
    for _, n in ipairs(CG.Needs()) do
        local missing = n.need - n.have
        if missing > 0 and not Skipped(n.item) then
            local s = CG.Sources(n.item)[1]
            if s and s.point then
                local name = GetItemInfo(n.item) or ("#" .. n.item)
                out[#out + 1] = { kind = "go", label = L.CRAFT_STEP:format(name, missing), point = s.point, key = n.item,
                    item = n.item, where = s.where, secs = s.secs, source = s }
            end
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
    Status = function()
        local _, p = CG.Chosen()
        if not p then return L.CRAFT_ST_NONE end
        return L.CRAFT_ST:format(p.name or "?", p.skill or 0, CG.Target() or 0)
    end,
    OpenSettings = function()
        if ns.CraftScreen then ns.CraftScreen.Open() else error("no screen") end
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
    "BAG_UPDATE_DELAYED" }) do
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
events:SetScript("OnEvent", function(_, event)
    if not ns.db or ns.Conflict() then return end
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
ns.On("PRICES", function(id) if CG.Watched(id) then Soon() end end)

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
        end
        if p.sample then ns.Print("  %s", p.sample) end
    end
end
