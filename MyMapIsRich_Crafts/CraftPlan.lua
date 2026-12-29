-- Le plan de montée d'un métier (2.3.2, maquette « Metiers » : « 245 › 260 ·
-- Rouleau d'étoffe runique × 18 »). Demande du joueur (5 décembre 2026) : « un
-- guide réel qui n'est pas basé que sur ce que j'ai ». Le plan prend toutes les
-- recettes du métier, pas seulement celles que tu connais :
--   les recettes       MyMapIsRich_Crafts/Data/Recipes.lua (tools/crafts/build_recipes.py) : les
--                      tables du client de WoW Forever (2.3.3 ; leurs paliers
--                      jaune, vert, gris ; leurs composants ; l'objet de recette
--                      qui les apprend et le niveau qu'il demande)
--   les maîtres        ce qu'un maître enseigne n'est dans aucun fichier du jeu :
--   (2.3.3)            décision du joueur, seulement ce que le jeu montre. La
--                      fenêtre d'un maître de métier (TRAINER_SHOW) donne, pour
--                      chaque recette, le niveau requis, le prix et ce maître :
--                      gardé pour le compte, ns.db.craftTrainers[sort] = { r, c,
--                      n = { maîtres } } ; ns.db.craftTrainerSeen[métier] = { les
--                      sorts vus }. Avant, une recette « chez le maître » est
--                      orange dès son jaune ; un maître vu qui ne l'enseigne pas
--                      l'écarte. La fenêtre du métier, si le jeu y donne aussi les
--                      recettes pas apprises, dit lesquelles existent sur Forever
--   point par point    de ton niveau à ton but, la recette qui coûte le moins
--                      par point : ses composants (3.0.5 : tous à leur prix,
--                      ceux de tes sacs aussi ; le prix relevé à l'hôtel des
--                      ventes, celui du marchand, ou une estimation) et le temps
--                      d'une fabrication (TIME), divisés par sa chance de donner
--                      un point (1 en orange ; en jaune et en vert, de moins en
--                      moins jusqu'au gris, comme le jeu), plus ce qu'il faut
--                      pour l'apprendre (le maître, la recette à acheter).
--                      Demande du joueur (12 décembre 2026) : le plan faisait
--                      trop de vert, tes composants ne coûtant rien.
--                      3.1.0 : ta façon (J'achète, Je récolte) change ces prix
--                      (voir « wallet » plus bas)
--   les tranches       les points de suite faits avec la même recette :
--                      « de, à, combien de fois, sa couleur au départ »
--   les rangs          au plafond de ton rang (75, 150, 225), une ligne « le
--                      rang suivant chez le maître », avec le niveau qu'il faut
-- Une recette qu'on n'apprend que sur un monstre n'est proposée que si tu la
-- connais déjà ou l'as dans tes sacs. Le plan se refait quand tu gagnes un
-- point, que tes sacs ou les prix changent.
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local GetItemCount = ns.Item.Count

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
local KEEP = 1.05                        -- on garde la recette en cours tant qu'elle coûte moins de 5 % de plus
-- (3.0.5) Ce que vaut une fabrication en temps, en cuivre, selon le rang du
-- point : à peu près un composant bon marché de ce rang. Une verte à 25 % qui
-- coûte un peu moins qu'une jaune perd : il faut la refaire 4 fois par point
local TIME = { { cap = 75, c = 10 }, { cap = 150, c = 50 }, { cap = 225, c = 150 }, { cap = 300, c = 400 } }
-- (2.3.4) Les recettes à temps de recharge (une par jour, ou plus) ne montent
-- pas un métier : les transmutations, l'étoffe lunaire. Le joueur a vu « Fer
-- en Or × 47 »
local COOLDOWN = { [11479] = true, [11480] = true, [17187] = true, [17559] = true, [17560] = true, [17561] = true,
    [17562] = true, [17563] = true, [17564] = true, [17565] = true, [17566] = true, [25146] = true, [18560] = true }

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
        local colors, made, reagents, how, tools, flag = s:match("^([^;]*);([^;]*);([^;]*);([^;]*);([^;]*);?(.*)$")
        local c = Nums(colors)
        local m = Nums(made)
        if c[4] and not COOLDOWN[spell] then
            local r = { spell = spell, o = c[1], y = c[2], g = c[3], gr = c[4], made = m[1] or 0, q = m[2] or 1,
                reagents = {}, tools = Nums(tools), sod = flag == "s" }
            for it, n in (reagents or ""):gmatch("(%d+):(%d+)") do
                r.reagents[#r.reagents + 1] = { tonumber(it), tonumber(n) }
            end
            if how == "a" then
                r.how = "auto"
            elseif how == "t" then
                -- (chez le maître : ce que le jeu a montré de lui, s'il l'a montré)
                r.how = "trainer"
                local seen = ns.db and ns.db.craftTrainers and ns.db.craftTrainers[spell]
                if seen then
                    r.o = math.max(1, math.min(r.y, seen.r or r.o))
                    r.cost, r.seen = seen.c or 0, true
                    r.trainers = seen.n
                end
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

-- (2.3.4) La recette de ce métier qui fait cet objet (la moins haute), ou nil :
-- un composant que tu peux fabriquer toi-même (MyMapIsRich_Crafts/Crafts.lua, la tournée)
local madeBy = {}
function CP.MadeBy(line, item)
    local idx = madeBy[line]
    if not idx then
        idx = {}
        for _, r in ipairs(Parse(line) or {}) do
            if r.made and r.made > 0 and not r.sod and not idx[r.made] then idx[r.made] = r end
        end
        madeBy[line] = idx
    end
    return idx[item]
end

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
    -- (2.3.4 : rien trouvé : on cherchera de nouveau, les recettes relues par
    -- leur nom peuvent alors le dire)
    if not best then return end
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

-- La recette existe-t-elle sur Forever, d'après ce que le jeu a montré : la fenêtre du
-- métier (si elle donne aussi les recettes pas apprises, p.all), un maître vu
local function Exists(r, p, line)
    if p.all then
        if not (p.recipes and p.recipes[r.spell]) then return false end
    elseif r.sod then
        -- (Season of Discovery, restée dans les fichiers : seulement si le jeu la liste)
        return false
    end
    if r.how == "trainer" and not r.seen then
        local seen = ns.db and ns.db.craftTrainerSeen and ns.db.craftTrainerSeen[line]
        -- (un maître de ce métier vu, ses recettes trop hautes comprises, sans celle-ci)
        if seen and seen.full and r.y <= (seen.top or 0) then return false end
    end
    return true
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

-- Le temps d'une fabrication au point s (TIME)
local function TimeAt(s)
    for _, t in ipairs(TIME) do if s < t.cap then return t.c end end
    return TIME[#TIME].c
end

-- (3.1.0) Ta façon, lue au début de chaque plan (MyMapIsRich_Crafts/Crafts.lua, CG.Wallet) :
-- « buy », J'achète : tout au prix, le temps d'une fabrication compte double
-- (ton or compte moins que ton temps) ; « gather », Je récolte : ce que tu peux
-- avoir toi-même (CG.SelfKind) ne coûte que du temps, TimeAt par unité récoltée
-- ou dépecée, le triple sur un monstre (le butin est incertain), jamais plus
-- que son prix d'achat connu ; ce que vend un marchand garde son prix
local wallet, selfKind = "buy", nil
local TIME_WEIGHT = { buy = 2, gather = 1 }
local DROP_TIME = 3

-- Une fabrication : tous ses composants à leur prix, ceux de tes sacs aussi
-- (3.0.5 : ils valent ce qu'ils se vendent ; gratuits, une recette verte faite
-- avec eux passait devant tout, et en brûlait 4 ou 5 lots pour un point).
-- Rend sa valeur pour le choix (cuivre, le temps de récolte compris), l'or
-- qu'elle coûte vraiment, vrai si un prix n'est qu'estimé, vrai si un
-- composant se récolte (3.1.0)
local function CraftCost(r, memo, s)
    local value, gold, guess, mine = 0, 0, false, false
    for _, x in ipairs(r.reagents) do
        local price, sure = Price(x[1], memo)
        local k = wallet == "gather" and selfKind and not Vendor(x[1]) and selfKind(x[1])
        local t = k and TimeAt(s or 0) * (k == "drop" and DROP_TIME or 1)
        if t and not (sure and price < t) then
            value = value + x[2] * t
            mine = true
        else
            value = value + x[2] * price
            gold = gold + x[2] * price
            if not sure then guess = true end
        end
    end
    return value, gold, guess, mine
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
--     unknown, learn (« trainer », « item », ou nil si tu la connais), learnCost,
--     chFrom, chTo (la chance au premier et au dernier point, en %), perPoint
--     (cuivre par point, sans le temps), guess (un prix n'est qu'estimé), self
--     (3.1.0 : un composant au moins se récolte, en « Je récolte ») } ;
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
    local CG = ns.CraftGoal
    wallet = CG and CG.Wallet and CG.Wallet() or "buy"
    selfKind = CG and CG.SelfKind
    local timeWeight = TIME_WEIGHT[wallet] or 1
    local cur, seg
    local s = skill
    -- (3.0.5 : les composants des recettes comparées au premier point ; leurs
    -- prix se relèvent aussi à l'hôtel des ventes, CG.Watched)
    local considered = {}
    CP.Considered = considered
    local first = true
    local function Close()
        if not seg then return end
        seg.crafts = math.max(1, math.ceil(seg.crafts - 0.001))
        -- (le coût de la tranche, tes composants compris, et par point)
        seg.perPoint = seg.cost / math.max(1, seg.to - seg.from)
        seg.chFrom = math.floor(seg.chFrom * 100 + 0.5)
        seg.chTo = math.floor(seg.chTo * 100 + 0.5)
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
                if ch <= 0 or r.o > s or not Exists(r, p, line) then return end
                local acq = got[r.spell] and 0 or Acquire(r, known, loose)
                if not acq then return end
                if first then
                    for _, x in ipairs(r.reagents) do considered[x[1]] = true end
                end
                local craft = CraftCost(r, memo, s)
                local span = math.max(1, math.min(r.gr, target) - s)
                return (craft + TimeAt(s) * timeWeight) / ch + acq / span
            end
            for pass = 1, 2 do
                for _, r in ipairs(list) do
                    if r.o > s then break end
                    local c = Score(r, pass == 2)
                    if c and (not bestCost or c < bestCost) then best, bestCost = r, c end
                end
                if best then break end
            end
            first = false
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
                    chFrom = Chance(best, s), chTo = Chance(best, s), guess = false,
                    rec = { n = name, i = icon, o = best.made, q = best.q, r = best.reagents } }
            end
            local ch = Chance(best, s)
            local times = 1 / ch
            seg.chTo = ch
            -- (le prix de ces fabrications ; « sans prix relevé » : ce qui te manque
            -- encore, avant de prendre dans le stock)
            -- (le coût d'une tranche : l'or seulement ; ce qui se récolte, 3.1.0, n'en coûte pas)
            local _, each, guess, mine = CraftCost(best, memo, s)
            if guess then seg.guess = true end
            if mine then seg.self = true end
            for _, x in ipairs(best.reagents) do
                local _, sure = Price(x[1], memo)
                if stock[x[1]] == nil then stock[x[1]] = Have(x[1]) end
                if not sure and stock[x[1]] < x[2] * times then
                    seg.unknownItems = seg.unknownItems or {}
                    seg.unknownItems[x[1]] = true
                end
            end
            seg.cost = seg.cost + each * times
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

---------------------------------------------------------------------------
-- La fenêtre d'un maître (2.3.3) : ce qu'il enseigne, lu dans le jeu
---------------------------------------------------------------------------
-- { nom de la recette dans ta langue = { sort, métier } } (les recettes « chez le maître »)
local byName
local function Names()
    if byName then return byName end
    byName = {}
    for line, data in pairs(ns.RecipeData or {}) do
        for spell in pairs(data) do
            local name = CP.Name({ spell = spell })
            if name then byName[name] = { spell, line } end
        end
    end
    return byName
end

-- (2.3.4) Le sort de la base pour une recette lue dans la fenêtre du métier :
-- son numéro s'il est dans la base, sinon par son nom (Forever peut numéroter
-- ses recettes autrement que ses sorts) ; rend sort, ligne, ou nil
function CP.Spell(rid, name)
    for line, data in pairs(ns.RecipeData or {}) do
        if data[rid] then return rid, line end
    end
    local hit = type(name) == "string" and Names()[name]
    if hit then return hit[1], hit[2] end
end

-- (2.3.4) Les composants d'une recette d'après la base : { { objet, n } }, ou nil
function CP.Reagents(spell)
    for line in pairs(ns.RecipeData or {}) do
        for _, r in ipairs(Parse(line) or {}) do
            if r.spell == spell then return r.reagents end
        end
    end
end

local function NpcId()
    local guid = UnitGUID and UnitGUID("npc")
    local id = guid and guid:match("^Creature%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)")
    return tonumber(id)
end

function CP.ReadTrainer()
    if not (ns.db and GetNumTrainerServices and GetTrainerServiceInfo) then return end
    local ok, n = pcall(GetNumTrainerServices)
    if not ok or type(n) ~= "number" or n == 0 then return end
    local names = Names()
    local npc = NpcId()
    ns.db.craftTrainers = ns.db.craftTrainers or {}
    ns.db.craftTrainerSeen = ns.db.craftTrainerSeen or {}
    local lines, changed, learned = {}, false, {}
    for i = 1, n do
        local okI, name, _, kind = pcall(GetTrainerServiceInfo, i)
        local hit = okI and name and kind ~= "header" and names[name]
        if hit then
            local spell, line = hit[1], hit[2]
            local req, cost
            if GetTrainerServiceSkillReq then
                local okR, _, rank = pcall(GetTrainerServiceSkillReq, i)
                if okR and type(rank) == "number" then req = rank end
            end
            if GetTrainerServiceCost then
                local okC, c = pcall(GetTrainerServiceCost, i)
                if okC and type(c) == "number" then cost = c end
            end
            local old = ns.db.craftTrainers[spell] or {}
            local npcs = old.n or {}
            local has = false
            for _, x in ipairs(npcs) do if x == npc then has = true end end
            if npc and not has then npcs[#npcs + 1] = npc end
            ns.db.craftTrainers[spell] = { r = req or old.r, c = cost or old.c, n = npcs }
            local seen = lines[line] or { top = 0 }
            seen.top = math.max(seen.top, (ns.RecipeData[line] and tonumber((ns.RecipeData[line][spell] or ""):match("^%d+,(%d+)"))) or 0)
            -- (des recettes trop hautes pour toi sont montrées : la liste est entière)
            if kind == "unavailable" then seen.full = true end
            -- (2.3.4 : déjà apprise, achetée à l'instant : comptée sans rouvrir le métier)
            if kind == "used" then learned[#learned + 1] = spell end
            lines[line] = seen
            changed = true
        end
    end
    for line, seen in pairs(lines) do
        local old = ns.db.craftTrainerSeen[line] or {}
        ns.db.craftTrainerSeen[line] = { top = math.max(seen.top, old.top or 0), full = seen.full or old.full }
    end
    if changed then
        wipe(parsed)
        wipe(madeBy)
        local CG = ns.CraftGoal
        for _, spell in ipairs(learned) do
            local p = CG and ns.char and ns.char.crafts
            for _, prof in pairs(p or {}) do
                local rec = prof.recipes and prof.recipes[spell]
                if rec then rec.l = true end
            end
        end
        if CG then CG.Changed() end
    end
end

local trainer = CreateFrame("Frame")
for _, e in ipairs({ "TRAINER_SHOW", "TRAINER_UPDATE" }) do pcall(trainer.RegisterEvent, trainer, e) end
local trainerSoon = false
trainer:SetScript("OnEvent", function()
    if not ns.db or ns.Conflict() or trainerSoon then return end
    trainerSoon = true
    C_Timer.After(0.3, function()
        trainerSoon = false
        pcall(CP.ReadTrainer)
    end)
end)
