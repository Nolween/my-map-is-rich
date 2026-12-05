-- Le plan de montée d'un métier (2.3.2, maquette « Metiers » : « 245 › 260 ·
-- Rouleau d'étoffe runique × 18 »). Demande du joueur (5 décembre 2026) : « un
-- guide réel qui n'est pas basé que sur ce que j'ai ». Le plan prend toutes les
-- recettes du métier, pas seulement celles que tu connais :
--   les recettes       Data/Recipes.lua (tools/crafts/build_recipes.py) : les
--                      tables du jeu (leurs paliers orange, jaune, vert, gris ;
--                      leurs composants ; l'objet de recette qui les apprend) et
--                      les maîtres de cMaNGOS classic-db (le niveau où ils les
--                      enseignent, leur prix, les maîtres d'artisan)
--   point par point    de ton niveau à ton but, la recette qui coûte le moins
--                      par point : ses composants (ce que tu as ne coûte rien ;
--                      le prix relevé à l'hôtel des ventes, celui du marchand,
--                      ou une estimation), divisés par sa chance de donner un
--                      point (1 en orange ; en jaune et en vert, de moins en
--                      moins jusqu'au gris, comme le jeu), plus ce qu'il faut
--                      pour l'apprendre (le maître, la recette à acheter)
--   les tranches       les points de suite faits avec la même recette :
--                      « de, à, combien de fois, sa couleur au départ »
--   les rangs          au plafond de ton rang (75, 150, 225), une ligne « le
--                      rang suivant chez le maître », avec le niveau qu'il faut
-- Une recette qu'on n'apprend que sur un monstre n'est proposée que si tu la
-- connais déjà ou l'as dans tes sacs. Le plan se refait quand tu gagnes un
-- point, que tes sacs ou les prix changent.
local _, root = ...
local ns = root.Plus

local CP = {}
ns.CraftPlan = CP

local RANKS = {                          -- le plafond, le niveau de métier et de personnage qu'il faut
    { cap = 75, skill = 1, level = 5 },
    { cap = 150, skill = 50, level = 10 },
    { cap = 225, skill = 125, level = 20 },
    { cap = 300, skill = 200, level = 35 },
}
-- (Secourisme et Cuisine : le rang Expert s'apprend dans un livre vendu)
local RANK_BOOK = { [129] = { [225] = 16084 }, [185] = { [225] = 16072 } }
local GUESS = 4                          -- un composant sans prix : son prix de revente × 4
local GUESS_NONE = 500                   -- sans rien : 5 pièces d'argent
local KEEP = 1.15                        -- on garde la recette en cours tant qu'elle coûte moins de 15 % de plus

---------------------------------------------------------------------------
-- Les recettes d'un métier (lues une fois)
---------------------------------------------------------------------------
local parsed = {}

local function Nums(s)
    local t = {}
    for n in (s or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
    return t
end

local function Parse(line)
    if parsed[line] then return parsed[line] end
    local data = ns.RecipeData and ns.RecipeData[line]
    if not data then return end
    local list = {}
    for spell, s in pairs(data) do
        local colors, made, reagents, how, tools = s:match("^([^;]*);([^;]*);([^;]*);([^;]*);([^;]*)$")
        local c = Nums(colors)
        local m = Nums(made)
        if c[4] then
            local r = { spell = spell, o = c[1], y = c[2], g = c[3], gr = c[4], made = m[1] or 0, q = m[2] or 1,
                reagents = {}, tools = Nums(tools) }
            for it, n in (reagents or ""):gmatch("(%d+):(%d+)") do
                r.reagents[#r.reagents + 1] = { tonumber(it), tonumber(n) }
            end
            if how == "a" then
                r.how = "auto"
            elseif how:sub(1, 1) == "t" then
                r.how = "trainer"
                local cost, npcs = how:match("^t(%d+):?(.*)$")
                r.cost = tonumber(cost) or 0
                r.trainers = Nums(npcs)
            else
                r.how = "item"
                r.item = tonumber(how)
            end
            list[#list + 1] = r
        end
    end
    table.sort(list, function(a, b)
        if a.o ~= b.o then return a.o < b.o end
        return a.spell < b.spell
    end)
    parsed[line] = list
    return list
end
CP.Parse = Parse

-- La ligne de compétence d'un métier lu (le numéro que le jeu donne est d'ordinaire
-- celui-là ; sinon, celle qui a le plus de tes recettes)
local lineOf = {}
function CP.Line(id, p)
    if not ns.RecipeData then return end
    if ns.RecipeData[id] then return id end
    if lineOf[id] ~= nil then return lineOf[id] or nil end
    local best, bestN = false, 0
    for line, data in pairs(ns.RecipeData) do
        local n = 0
        for rid in pairs(p and p.recipes or {}) do if data[rid] then n = n + 1 end end
        if n > bestN then best, bestN = line, n end
    end
    lineOf[id] = best
    return best or nil
end

---------------------------------------------------------------------------
-- Les prix
---------------------------------------------------------------------------
local function Vendor(item)
    local s = ns.CraftData and ns.CraftData[item]
    local vendors = s and s:match("^[^;]*;[^;]*;([^;]*)$")
    return vendors ~= nil and vendors ~= "" and ns.RecipeBuy and ns.RecipeBuy[item] or nil
end

-- Le prix d'un objet, à l'unité : { prix, sûr }. L'hôtel des ventes (relevé), le
-- marchand ; sinon une estimation (son prix de revente, connu du jeu)
local function Price(item, memo)
    local m = memo[item]
    if m then return m[1], m[2] end
    local P = ns.Prices
    local ah = P and P.Get(item)
    local vendor = Vendor(item)
    local price, sure
    if ah and vendor then price, sure = math.min(ah, vendor), true
    elseif ah or vendor then price, sure = ah or vendor, true
    else
        local sell = select(11, GetItemInfo(item))
        price, sure = (type(sell) == "number" and sell > 0) and sell * GUESS or GUESS_NONE, false
    end
    memo[item] = { price, sure }
    return price, sure
end

---------------------------------------------------------------------------
-- Le plan
---------------------------------------------------------------------------
local function Chance(r, s)
    if s < r.y then return 1 end
    if s >= r.gr then return 0 end
    return (r.gr - s) / math.max(1, r.gr - r.y)
end

local function ColorAt(r, s)
    if s < r.y then return 0 end
    if s < r.g then return 1 end
    return 2
end

local function Have(item)
    return GetItemCount and GetItemCount(item, true) or 0
end

-- Peut-on l'apprendre, et que coûte-t-il de l'avoir : nil si on ne peut pas.
-- « loose » : une recette qu'on trouve seulement sur un monstre ou dans un coffre
-- compte aussi, chère (quand rien d'autre ne donne de points)
local LOOSE = 100000                     -- 10 pièces d'or : une recette à chercher
local function Acquire(r, known, loose)
    if known[r.spell] or r.how == "auto" then return 0 end
    if r.how == "trainer" then return r.cost or 0 end
    if r.item then
        if Have(r.item) > 0 then return 0 end
        local P = ns.Prices
        local ah = P and P.Get(r.item)
        local vendor = Vendor(r.item)
        if ah or vendor then return math.min(ah or math.huge, vendor or math.huge) end
        if loose and ns.CraftData and ns.CraftData[r.item] then return LOOSE end
    end
    -- (une recette lâchée par un monstre, ni connue ni dans tes sacs : pas proposée d'abord)
end

-- Une fabrication : ce qui te manque coûte, ce que tu as (encore) ne coûte rien
local function CraftCost(r, stock, memo)
    local copper = 0
    for _, x in ipairs(r.reagents) do
        local left = stock[x[1]]
        if left == nil then
            left = Have(x[1])
            stock[x[1]] = left
        end
        local missing = math.max(0, x[2] - math.max(0, left))
        if missing > 0 then copper = copper + missing * Price(x[1], memo) end
    end
    return copper
end

local function Consume(r, stock, times)
    for _, x in ipairs(r.reagents) do
        if stock[x[1]] == nil then stock[x[1]] = Have(x[1]) end
        stock[x[1]] = stock[x[1]] - x[2] * times
    end
end

local function RankAfter(cap)
    for _, k in ipairs(RANKS) do if k.cap > cap then return k end end
end

-- Le plan de ce métier, de ton niveau à ton but :
-- { { id (sort), rec = { n, i, o, q, r }, recipe, color, from, to, crafts, cost,
--     unknown, learn (« trainer », « item », ou nil si tu la connais), learnCost } ;
--   ou { rank = plafond suivant, from, level (qu'il faut), book, blocked } }
function CP.Build(id, p, target)
    local out = {}
    local line = CP.Line(id, p)
    local list = line and Parse(line)
    if not list then return out, false end
    local skill = p.skill or 0
    local cap = p.max or 300
    if cap <= 0 then cap = 300 end
    target = math.min(target or cap, 300)
    local known = {}
    for rid, rec in pairs(p.recipes or {}) do if rec.l then known[rid] = true end end
    local memo, stock, got = {}, {}, {}
    local level = UnitLevel and UnitLevel("player") or 60
    local cur, seg
    local s = skill
    local function Close()
        if not seg then return end
        seg.crafts = math.max(1, math.ceil(seg.crafts - 0.001))
        -- (le coût de la tranche : ce qui manque, à ce moment du plan)
        out[#out + 1] = seg
        seg = nil
    end
    while s < target do
        if s >= cap then
            Close()
            cur = nil
            local k = RankAfter(cap)
            if not k then break end
            local book = RANK_BOOK[line] and RANK_BOOK[line][k.cap]
            local row = { rank = k.cap, from = s, level = k.level, book = book, blocked = level < k.level }
            out[#out + 1] = row
            if row.blocked then break end
            cap = k.cap
        else
            -- (la meilleure recette pour ce point)
            local best, bestCost
            local function Score(r, loose)
                local ch = Chance(r, s)
                if ch <= 0 or r.o > s then return end
                local acq = got[r.spell] and 0 or Acquire(r, known, loose)
                if not acq then return end
                local craft = CraftCost(r, stock, memo)
                local span = math.max(1, math.min(r.gr, target) - s)
                return craft / ch + acq / span
            end
            for pass = 1, 2 do
                for _, r in ipairs(list) do
                    if r.o > s then break end
                    local c = Score(r, pass == 2)
                    if c and (not bestCost or c < bestCost) then best, bestCost = r, c end
                end
                if best then break end
            end
            if cur and best and best ~= cur then
                local c = Score(cur, true)
                if c and c <= bestCost * KEEP then best = cur end
            end
            if not best then
                -- (aucune recette ici : le plan s'arrête, le maître le dira)
                Close()
                out[#out + 1] = { gap = true, from = s }
                break
            end
            if best ~= cur then
                Close()
                cur = best
                -- (à apprendre : la première fois qu'elle sert dans le plan)
                local learn, learnCost
                if not (got[best.spell] or known[best.spell] or best.how == "auto") then
                    learn, learnCost = best.how, Acquire(best, known, true) or 0
                end
                got[best.spell] = true
                local name, icon = CP.Name(best, p)
                seg = { id = best.spell, recipe = best, from = s, to = s, crafts = 0, cost = 0, unknown = 0,
                    color = ColorAt(best, s), learn = learn, learnCost = learnCost or 0,
                    rec = { n = name, i = icon, o = best.made, q = best.q, r = best.reagents } }
            end
            local times = 1 / Chance(best, s)
            -- (le prix de ces fabrications, avant de prendre dans le stock)
            local before = CraftCost(best, stock, memo)
            for _, x in ipairs(best.reagents) do
                local _, sure = Price(x[1], memo)
                if not sure and (stock[x[1]] or 0) < x[2] * times then
                    seg.unknownItems = seg.unknownItems or {}
                    seg.unknownItems[x[1]] = true
                end
            end
            seg.cost = seg.cost + before * times
            Consume(best, stock, times)
            seg.crafts = seg.crafts + times
            s = s + 1
            seg.to = s
        end
    end
    Close()
    for _, row in ipairs(out) do
        if row.unknownItems then
            local n = 0
            for _ in pairs(row.unknownItems) do n = n + 1 end
            row.unknown = n
            row.unknownItems = nil
        end
        if row.cost then row.cost = math.floor(row.cost + 0.5) end
    end
    return out, true
end

-- Le nom et l'icône d'une recette : le jeu (le sort, sinon l'objet fait)
function CP.Name(r, p)
    local mine = p and p.recipes and p.recipes[r.spell]
    if mine and mine.n then return mine.n, mine.i end
    local name, icon
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, r.spell)
        if ok and type(info) == "table" then name, icon = info.name, info.iconID end
    end
    if not name and GetSpellInfo then
        local ok, n, _, i = pcall(GetSpellInfo, r.spell)
        if ok then name, icon = n, i end
    end
    if r.made and r.made > 0 then
        local iname, _, _, _, _, _, _, _, _, iicon = GetItemInfo(r.made)
        name = name or iname
        icon = iicon or icon
    end
    return name, icon
end

-- Combien de recettes connaît la base pour ce métier (la sonde)
function CP.Count(id, p)
    local line = CP.Line(id, p)
    local list = line and Parse(line)
    return list and #list or 0, line
end

-- Le maître le plus proche qui enseigne cette recette (ses maîtres, s'ils sont
-- peu ; sinon tout maître de ce métier) : un point
function CP.Trainer(line, r)
    local DN, D = ns.Dungeons, ns.DungeonPlan
    local Db = ns.Quests and ns.Quests.Db
    if r and r.trainers and #r.trainers > 0 and DN and DN.GiverPoint and Db then
        local faction = UnitFactionGroup and UnitFactionGroup("player")
        local side = faction == "Alliance" and 1 or faction == "Horde" and 2 or 0
        local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
        local best, bestSecs
        for _, npc in ipairs(r.trainers) do
            local react = Db.Npc(npc) and Db.React(npc)
            if react == 0 or react == 3 or react == side then
                local pt = DN.GiverPoint({ giver = npc })
                local secs = pt and D and D.Secs and D.Secs(here, pt) or math.huge
                if pt and (not bestSecs or secs < bestSecs) then best, bestSecs = pt, secs end
            end
        end
        if best then return best, bestSecs end
    end
    return ns.Gathering and ns.Gathering.Trainer(line)
end
