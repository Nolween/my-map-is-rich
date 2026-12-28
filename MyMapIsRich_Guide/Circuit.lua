-- Le Guide de My Map Is Rich (module MyMapIsRich_Guide) : le circuit d'une
-- proposition. Un clic sur une proposition de « Que faire ? » en fait la suite
-- d'étapes la plus courte pour tout enchaîner :
--   Prendre    chez chaque donneur, ses quêtes à prendre (une étape par donneur)
--   Tuer, Ramasser, Utiliser, Explorer
--              chaque objectif, là où il est le plus proche (une étape par
--              monstre ou objet : deux quêtes qui demandent le même n'en font qu'une)
--   Rendre     chez chaque preneur, ses quêtes à rendre
--   Aller      l'entrée d'un donjon
-- L'ordre : le plus proche d'abord, depuis toi, en prenant une quête avant d'en
-- faire les objectifs, et en les faisant avant de la rendre ; puis chaque étape
-- est essayée ailleurs dans la suite, tant que le circuit raccourcit et que cet
-- ordre tient. Les quêtes de ton journal y sont, là où il reste à faire.
-- (2.6.5) Le circuit d'une zone se range par gestes, au plus court, prévoit
-- les suites de chaîne et se refait à chaque quête qui bouge : « Le circuit
-- d'une zone au plus court », plus bas (BuildZone, C.Reoptimize).
-- Le trajet va à l'étape en cours (Travel/Guide.lua : T.Go) ; le circuit passe à
-- la suivante quand elle est faite, pas quand on y arrive : la quête prise, son
-- objectif rempli (le journal du jeu, relié à la base : Quests/Log.lua,
-- Log.Goals), la quête rendue ; l'entrée du donjon, une fois atteinte. Une étape
-- déjà faite, ou devenue inutile (la quête prise ailleurs, abandonnée), est
-- passée. Il est gardé par personnage (ns.char.guideCircuit) : il reprend après
-- un /reload.
--   C.Build(card)  le circuit d'une proposition (Suggest.lua), sans le lancer
--   C.BuildRoad(road, title)  celui d'une feuille de route (l'onglet Donjons)
--   C.Start(c)     le lancer : la file du trajet est remplacée par lui
--   C.Active()     le circuit en cours, ou nil ; c.at : l'étape en cours
--   C.Skip(), C.Jump(i), C.Stop()
--   C.Remaining()  le temps qu'il reste (s), depuis l'étape en cours
--   C.Progress(s)  où on en est dans une étape (le texte des objectifs du jeu)
--   C.Who(s), C.Why(c, i), C.LevelAt(c)  (2.6.1) qui l'on va voir, pourquoi
--                  l'étape, le niveau suivant et l'étape où il vient
--   C.TakeNew(c, here)  (2.6.4) une quête prise en route (la suite d'une
--                  chaîne, une quête prise de toi-même, de la zone) : ses
--                  objectifs et la rendre entrent dans ce qui reste du circuit
-- Tout s'enchaîne : une étape réussie sonne et vibre (le signal d'une étape du
-- trajet), et le trajet part vers la suivante ; après un /reload, le circuit
-- repart vers l'étape en cours si le trajet ne l'a pas gardé.
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not ns then return end
local L = ns.L

local C = {}
mod.Circuit = C

local Db, Log, Offers = ns.Quests.Db, ns.Quests.Log, ns.Quests.Offers

local MAX_STOPS = 40
local TAKE_SECS, TURNIN_SECS = 15, 15   -- s : parler à un donneur, à un preneur
local GOAL_SECS = 150        -- s : un objectif (le combat, la récolte)
local FAR_SECS = 600         -- s : une étape sur un autre continent
local DETOUR = 1.3           -- la marche réelle par rapport à la ligne droite
local RELOCATE_PASSES = 4
local NEXT_DELAY = 0.8       -- s : une étape faite, le trajet part vers la suivante

local function Pl() return ns.TravelPlanner end
local function T() return ns.Travel end

-- (3.3.1) Le donneur ref t'a parlé sans proposer la quête id (Quests/Learn.lua) :
-- elle n'est plus à prendre chez lui, jusqu'à ton prochain niveau
local function Denied(id, ref)
    local Learn = ns.Quests.Learn
    return ref ~= nil and Learn ~= nil and Learn.NotOffered ~= nil and Learn.NotOffered(id, ref) or false
end
C.Denied = Denied

-- (« 12 min » : la durée comme l'addon l'écrit, ns.RouteHud.Duration)
local function Duration(secs)
    local H = ns.RouteHud
    if H and H.Duration then return H.Duration(secs) end
    return ("%d min"):format(math.max(1, math.floor((secs or 0) / 60 + 0.5)))
end
C.Duration = Duration

local active                 -- le circuit en cours (ns.char.guideCircuit)
local restored = false

---------------------------------------------------------------------------
-- Les étapes
---------------------------------------------------------------------------
-- Le point d'un PNJ ou d'un objet (ref) le plus proche de (u, v) : son point
-- { u, v } ; around nil : le premier
local function Nearest(ref, u, v)
    local best, bestD
    for _, p in ipairs(Db.Places(ref)) do
        local d = u and (p[1] - u) ^ 2 + (p[2] - v) ^ 2 or 0
        if not bestD or d < bestD then best, bestD = p, d end
    end
    return best, bestD
end

-- Le plus proche de plusieurs refs : ref, point
local function NearestOf(refs, u, v)
    local bestRef, bestP, bestD
    for _, ref in ipairs(refs or {}) do
        local p, d = Nearest(ref, u, v)
        if p and (not bestD or d < bestD) then bestRef, bestP, bestD = ref, p, d end
    end
    return bestRef, bestP
end

-- Ce que demande un objectif : « kill » (un monstre), « use » (un PNJ à qui
-- parler, un objet du monde), « loot » (un objet à trouver), « explore »
local function GoalKind(ref)
    if ref and ref > 0 and Db.React(ref) == 0 then return "kill" end
    return "use"
end

-- Les objectifs d'une quête, chacun avec où le faire et ce qui dit qu'il est
-- fait : { { kind, ref, spot, check = { quest, refs | item | explore } } }.
-- Une quête du journal : seulement ceux qui restent (le jeu le dit) ; sinon,
-- ceux de la base. around : là où on la prend (les plus proches de là)
local function Objectives(id, u, v)
    local out = {}
    local q = Db.Quest(id)
    local inLog = Log.Quests()[id]
    local function Add(kind, ref, spot, check)
        if spot then out[#out + 1] = { kind = kind, ref = ref, spot = spot, check = check } end
    end
    local function Item(item)
        local refs, vendors = {}, {}
        for _, s in ipairs(Db.Sources(item)) do
            if s.vendor then vendors[#vendors + 1] = s[1] else refs[#refs + 1] = s[1] end
        end
        local ref, spot = NearestOf(#refs > 0 and refs or vendors, u, v)
        Add(#refs > 0 and "loot" or "use", ref, spot, { quest = id, item = item })
    end
    local function Explore()
        local best, bestD
        for _, p in ipairs(Db.Explore(id)) do
            local d = u and (p[1] - u) ^ 2 + (p[2] - v) ^ 2 or 0
            if not bestD or d < bestD then best, bestD = p, d end
        end
        Add("explore", nil, best, { quest = id, explore = true })
    end
    if inLog then
        if inLog.complete then return out end
        for _, o in ipairs(Log.Goals(id)) do
            if not o.finished then
                if o.refs then
                    local ref, spot = NearestOf(o.refs, u, v)
                    Add(GoalKind(ref), ref, spot, { quest = id, refs = o.refs })
                elseif o.item then
                    Item(o.item)
                elseif o.explore then
                    Explore()
                end
            end
        end
        return out
    end
    for _, group in ipairs(q and q.goals or {}) do
        local ref, spot = NearestOf(group, u, v)
        Add(GoalKind(ref), ref, spot, { quest = id, refs = group })
    end
    for _, item in ipairs(q and q.items or {}) do Item(item) end
    if q and q.explore then Explore() end
    return out
end

-- Le preneur d'une quête le plus proche de (u, v) : ref, point
local function Taker(id, u, v)
    local q = Db.Quest(id)
    return NearestOf(q and q.ends or {}, u, v)
end

---------------------------------------------------------------------------
-- Ce qui dit qu'une étape est faite
---------------------------------------------------------------------------
local function Overlap(a, b)
    for _, x in ipairs(a or {}) do
        for _, y in ipairs(b or {}) do
            if x == y then return true end
        end
    end
    return false
end

-- L'objectif du journal qu'une étape vise (le texte du jeu, « Gnoll tués : 4/10 »,
-- et s'il est rempli), ou nil
local function Objective(chk)
    for _, o in ipairs(Log.Goals(chk.quest)) do
        if (chk.item and o.item == chk.item) or (chk.explore and o.explore)
            or (chk.refs and o.refs and Overlap(o.refs, chk.refs)) then
            return o
        end
    end
end

-- (le joueur, 28 décembre 2026 : « je n'ai pas les 4 pommes ») Une quête
-- répétable qui se rend là où elle se prend, contre des objets seulement
-- (Applejack Still : 4 Shiny Red Apples) : le jeu ne la donne que si tu les as
-- déjà. Le Guide les fait avoir d'abord (ItemsFirst, plus bas) : une étape
-- marquée chk.have, faite quand tes sacs en ont assez. Combien : appris à la
-- page de la quête (Quests/Learn.lua, Learn.Need), sinon 1
local function ItemTitle(item)
    local name = item and ns.Item and ns.Item.Info and ns.Item.Info(item)
    if type(name) == "string" and name ~= "" then return name end
end

local function Need(chk)
    local Learn = ns.Quests.Learn
    return (Learn and Learn.Need and Learn.Need(chk.quest, chk.item)) or 1
end

local function Have(chk)
    local get = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not get then return 0 end
    local ok, n = pcall(get, chk.item)
    return ok and type(n) == "number" and n or 0
end

local function HaveDone(chk)
    return Log.Done(chk.quest) or Log.Quests()[chk.quest] ~= nil or Have(chk) >= Need(chk)
end

local function GoalDone(chk)
    if chk.have then return HaveDone(chk) end
    local inLog = Log.Quests()[chk.quest]
    -- (plus dans le journal : rendue, abandonnée, ou jamais prise ; l'objectif ne sert plus)
    if not inLog or inLog.complete then return true end
    local o = Objective(chk)
    return o and o.finished and true or false
end

-- Où on en est dans une étape, ligne par ligne : { { text, done } } ; Prendre et
-- Rendre : chaque quête ; un objectif : le texte du jeu (« Gnoll tués : 4/10 »)
function C.Progress(s)
    local out = {}
    if not s then return out end
    local inLog = Log.Quests()
    if s.kind == "take" then
        for _, id in ipairs(s.quests) do
            out[#out + 1] = { text = L.GUIDE_PROGRESS_TAKE:format(Db.Title(id)),
                done = (inLog[id] or Log.Done(id) or Denied(id, s.ref)) and true or false }
        end
    elseif s.kind == "turnin" then
        for _, id in ipairs(s.quests) do
            local q = inLog[id]
            out[#out + 1] = { text = L.GUIDE_PROGRESS_TURNIN:format(Db.Title(id)), done = not q, ready = q and q.complete }
        end
    elseif s.kind ~= "go" then
        for _, chk in ipairs(s.checks) do
            local q = inLog[chk.quest]
            local o = q and not q.complete and Objective(chk)
            if chk.have and not q then
                local need = Need(chk)
                out[#out + 1] = { text = L.GUIDE_HAVE:format(ItemTitle(chk.item) or "?", math.min(Have(chk), need), need),
                    done = HaveDone(chk) and true or false }
            elseif o then
                out[#out + 1] = { text = o.text, done = o.finished and true or false }
            elseif q and q.complete then
                out[#out + 1] = { text = Db.Title(chk.quest), done = true }
            end
        end
    end
    return out
end

local function StopDone(s)
    local inLog = Log.Quests()
    if s.kind == "take" then
        for _, id in ipairs(s.quests) do
            -- (prise, faite, ou plus proposée : rien à prendre ici ; 2.6.3 : une
            -- élite que le joueur a écartée en route n'est plus à prendre)
            -- (2.6.5 : une suite de chaîne prévue n'est pas encore proposée tant que la
            -- quête d'avant n'est pas comptée rendue : elle attend, pas passée)
            local before = active and active.pred and active.pred[id]
            local waits = before ~= nil and not Log.Done(before)
            -- (3.3.1 : démentie par son donneur, Denied : il ne la propose pas)
            if not (inLog[id] or Log.Done(id) or (Offers.Check(id) ~= nil and not waits)
                or (Offers.EliteOut and Offers.EliteOut(id)) or Denied(id, s.ref)) then return false end
        end
        return true
    elseif s.kind == "turnin" then
        for _, id in ipairs(s.quests) do
            if inLog[id] then return false end
        end
        return true
    elseif s.kind == "go" then
        local inside = IsInInstance and IsInInstance()
        return s.arrived or inside or false
    end
    for _, chk in ipairs(s.checks) do
        if not GoalDone(chk) then return false end
    end
    return true
end
C.StopDone = StopDone

-- Une étape vraiment faite (sa coche dans la liste) : StopDone dit aussi
-- « plus rien à faire ici » pour une quête pas encore prise ; pas celle-ci
function C.StopFinished(s)
    local inLog = Log.Quests()
    if s.kind == "go" then return s.arrived or false end
    if s.kind == "take" then
        for _, id in ipairs(s.quests) do
            if not (inLog[id] or Log.Done(id)) then return false end
        end
        return true
    end
    if s.kind == "turnin" then
        for _, id in ipairs(s.quests) do
            if not Log.Done(id) then return false end
        end
        return true
    end
    for _, chk in ipairs(s.checks) do
        local q = inLog[chk.quest]
        local o = q and not q.complete and Objective(chk)
        if chk.have then
            if not HaveDone(chk) then return false end
        elseif not (Log.Done(chk.quest) or (q and (q.complete or (o and o.finished)))) then
            return false
        end
    end
    return true
end

---------------------------------------------------------------------------
-- L'ordre
---------------------------------------------------------------------------
local function Dist(a, b)
    return math.sqrt((a.u - b.u) ^ 2 + (a.v - b.v) ^ 2)
end

-- (l'ordre tient : chaque étape après celles qu'elle demande)
local function Valid(order)
    local seen = {}
    for _, s in ipairs(order) do
        for need in pairs(s.needs) do
            if not seen[need] then return false end
        end
        seen[s] = true
    end
    return true
end

local function Length(start, order)
    local n, at = 0, start
    for _, s in ipairs(order) do
        n = n + Dist(at, s)
        at = s
    end
    return n
end

local function Order(start, stops)
    -- (le plus proche d'abord, parmi les étapes dont tout ce qu'elles demandent est fait)
    local left, order, placed, at = {}, {}, {}, start
    for _, s in ipairs(stops) do left[#left + 1] = s end
    while #left > 0 do
        local best, bestD
        for i, s in ipairs(left) do
            local ready = true
            for need in pairs(s.needs) do
                if not placed[need] then
                    ready = false
                    break
                end
            end
            if ready then
                local d = Dist(at, s)
                if not bestD or d < bestD then best, bestD = i, d end
            end
        end
        if not best then break end      -- (ne devrait pas arriver : rien ne se demande en boucle)
        at = table.remove(left, best)
        placed[at] = true
        order[#order + 1] = at
    end
    -- (puis chaque étape essayée à une autre place, tant que le circuit raccourcit)
    local length = Length(start, order)
    for _ = 1, RELOCATE_PASSES do
        local better = false
        for i = 1, #order do
            local s = table.remove(order, i)
            local bestJ, bestLen = i, nil
            for j = 1, #order + 1 do
                table.insert(order, j, s)
                if Valid(order) then
                    local len = Length(start, order)
                    if len < (bestLen or math.huge) then bestJ, bestLen = j, len end
                end
                table.remove(order, j)
            end
            table.insert(order, bestJ, s)
            if bestLen and bestLen < length - 1e-9 then
                length = bestLen
                better = true
            end
        end
        if not better then break end
    end
    return order
end

---------------------------------------------------------------------------
-- Le circuit d'une proposition
---------------------------------------------------------------------------
-- (2.6.1 : une étape se dit en phrase, celle de la maquette « Suivi » : la
-- quête à prendre ou à rendre plutôt que le nom du PNJ, qui ne disait rien ;
-- « Rendre 3 quêtes à Saule » ; l'objet à ramasser plutôt que le monstre)
local function ItemName(item)
    local name = item and ns.Item and ns.Item.Info and ns.Item.Info(item)
    if type(name) == "string" and name ~= "" then return name end
end

local function Label(s)
    local name = s.name or (s.ref and Db.Name(s.ref)) or ""
    local quests = s.quests or {}
    -- (ItemsFirst : « Acheter Shiny Red Apple (4) », « Ramasser · … (4) »)
    local first = s.checks and s.checks[1]
    if first and first.have and s.kind ~= "take" and s.kind ~= "turnin" then
        local item = ItemName(first.item)
        if item then
            local need = Need(first)
            local text = s.kind == "use" and L.GUIDE_DO_BUY:format(item) or (L.GUIDE_STEP_LOOT .. ns.SEP .. item)
            return need > 1 and ("%s (%d)"):format(text, need) or text
        end
    end
    if s.kind == "take" or s.kind == "turnin" then
        local up = s.kind:upper()
        if #quests == 1 and Db.Title(quests[1]) then return L["GUIDE_DO_" .. up .. "_ONE"]:format(Db.Title(quests[1])) end
        if #quests > 1 and name ~= "" then return L["GUIDE_DO_" .. up .. "_N"]:format(#quests, name) end
    elseif s.kind == "loot" then
        local chk = s.checks and s.checks[1]
        local item = chk and ItemName(chk.item)
        if item then return L.GUIDE_STEP_LOOT .. ns.SEP .. item end
    end
    local kind = L["GUIDE_STEP_" .. s.kind:upper()] or s.kind
    return name ~= "" and (kind .. ns.SEP .. name) or kind
end
C.Label = Label

-- Qui l'on va voir, quand la phrase ne le dit pas (une seule quête à prendre
-- ou à rendre, un objet à ramasser) : le nom du PNJ ou du monstre, ou nil
function C.Who(s)
    if not (s and s.ref) then return end
    local n = #(s.quests or {})
    local chk = s.checks and s.checks[1]
    if ((s.kind == "take" or s.kind == "turnin") and n == 1) or (s.kind == "loot" and chk and ItemName(chk.item))
        or (chk and chk.have) then
        local who = Db.Name(s.ref)
        if who and who ~= "" then return who end
    end
end

-- L'XP des quêtes d'une étape, à ton niveau
local function StepXP(s)
    local level = UnitLevel and UnitLevel("player") or 1
    local sum = 0
    for _, id in ipairs(s.quests or {}) do sum = sum + (Db.XP(id, level) or 0) end
    return sum
end

-- Le niveau suivant, et l'étape où il vient (l'XP des quêtes rendues d'ici là)
function C.LevelAt(c)
    if not (c and UnitXP and UnitXPMax) then return end
    local need = (UnitXPMax("player") or 0) - (UnitXP("player") or 0)
    if need <= 0 then return end
    local level = UnitLevel and UnitLevel("player") or 1
    local sum = 0
    for i = c.at, #c.stops do
        local s = c.stops[i]
        if s.kind == "turnin" then
            sum = sum + StepXP(s)
            if sum >= need then return level + 1, i end
        end
    end
end

-- (2.6.1) Pourquoi l'étape i : une phrase, sous la Boussole (maquette « Suivi »,
-- la ligne « pourquoi ») ; nil si rien à dire
function C.Why(c, i)
    local s = c and c.stops[i]
    if not s then return end
    local quests = s.quests or {}
    local function XP()
        local xp = StepXP(s)
        if xp > 0 then
            local n = _G.BreakUpLargeNumbers and _G.BreakUpLargeNumbers(xp) or tostring(xp)
            return L.GUIDE_WHY_STEP_XP:format(L.QUESTS_XP_SHORT:format(n))
        end
    end
    if s.kind == "go" then return L.GUIDE_WHY_STEP_GO end
    if s.kind == "turnin" then
        local lvl, at = C.LevelAt(c)
        if at == i then return L.PATH_WHY_LEVEL:format(lvl) end
        if #quests > 1 then return L.PATH_WHY_TURNIN:format(#quests) end
        return XP()
    end
    if s.kind == "take" then
        if c.kind == "dungeon" and c.title then return L.GUIDE_WHY_STEP_DUNGEON:format(c.title) end
        if #quests > 1 then return L.PATH_WHY_TAKE:format(#quests) end
        return XP()
    end
    if #quests > 1 then return L.PATH_WHY_SAME:format(#quests) end
    if quests[1] and Db.Title(quests[1]) then return L.GUIDE_WHY_STEP_FOR:format(Db.Title(quests[1])) end
end

---------------------------------------------------------------------------
-- (2.6.5, demandé par le joueur) Le circuit d'une zone au plus court, refait en route
---------------------------------------------------------------------------
-- Le circuit d'une zone se range par gestes : prendre une quête chez son
-- donneur, chacun de ses objectifs (un monstre, un objet, un lieu), la rendre
-- chez son preneur. Chaque geste vient après ce qu'il demande : la quête prise
-- avant ses objectifs, ses objectifs avant de la rendre, la quête d'avant
-- (ses prérequis, le maillon d'avant d'une chaîne) rendue avant de prendre la
-- suivante. L'ordre : le plus proche d'abord, puis des morceaux retournés et
-- des tronçons de 1 à SEG_MAX gestes déplacés, tant que le trajet raccourcit ;
-- un monstre, un objet, un PNJ qui est à plusieurs endroits : l'endroit le plus
-- sur le chemin. Puis les gestes qui se suivent chez le même PNJ, ou pour le
-- même monstre, font une étape (« Rendre 2 quêtes à… »). Une quête se rend
-- donc au passage, pas forcément avec toutes celles du même PNJ : sa suite se
-- prend tout de suite.
-- Le circuit est refait (C.Reoptimize) depuis là où tu es chaque fois qu'une
-- quête bouge (Log.Sig : prise, un objectif rempli, finie, rendue, abandonnée,
-- un niveau) ; l'étape en cours ne change que si le nouvel ordre fait gagner
-- au moins SWITCH_SECS, ou qu'elle est faite.
-- Les suites de chaîne de la zone sont prévues (c.pred : la suite -> la quête
-- d'avant), si leur niveau sera le tien ; une suite qui ne vient pas, ses
-- gestes sont laissés au prochain calcul.
-- Au rythme le plus rapide, une quête de la zone laissée parce qu'elle
-- rapporte peu entre si elle allonge le trajet de moins de ONWAY_SECS.
-- (2.6.6) Une quête de la zone qui s'ouvre en route (un niveau pris, une quête
-- rendue qui la débloque) entre aussi, quand le Guide refait ses propositions
-- (Grow, « GUIDE_SUGGEST »).
-- (3.1.0, demandé par le joueur) Une quête finie dont le preneur est tout près
-- (moins de NEAR_SECS de détour) se rend tout de suite, même si le trajet total
-- s'allonge un peu : l'XP vient plus tôt, le circuit ne la garde plus pour le
-- retour (TurninsFirst). Une quête finie d'une autre zone (la voisine, une
-- capitale) entre aussi dans le circuit si son détour est aussi court (Neighbors).
local SWITCH_SECS = 60       -- s : l'étape en cours ne change que pour en gagner autant
local ONWAY_SECS = 60        -- s : une quête laissée par le rythme entre si son détour est plus court
local NEAR_SECS = 60         -- s : une quête finie se rend tout de suite si son détour est plus court
local OPT_PASSES = 8
local SEG_MAX = 3
local MOVES_MAX = 400        -- (les déplacements d'un calcul, au plus : une sûreté)
local CANDS_MAX = 24         -- les endroits d'un monstre ou d'un PNJ essayés, au plus
local PREDICT_DEPTH = 3      -- maillons d'une chaîne prévus d'avance
local EPS = 1e-9

local function Insertable(c) return c and (c.kind == "here" or c.kind == "zone") end

-- (2.6.4) Les quêtes que le circuit a déjà vues (C.TakeNew)
local function Known(c)
    if c.known then return c.known end
    c.known = {}
    for id in pairs(Log.Quests()) do c.known[id] = true end
    for _, s in ipairs(c.stops or {}) do
        for _, id in ipairs(s.quests or {}) do c.known[id] = true end
    end
    return c.known
end
C.Known = Known

local function Join(s, id, check)
    local has = false
    for _, q in ipairs(s.quests) do if q == id then has = true end end
    if not has then s.quests[#s.quests + 1] = id end
    if check then
        s.checks = s.checks or {}
        s.checks[#s.checks + 1] = check
    end
end

-- (la quête est-elle de la zone du circuit : l'un de ces points y est)
local function InZone(c, spots)
    local Plan, K = mod.Plan, ns.Map.Coords
    if not (c.zone and Plan and K and K.ZoneAt) then return true end
    for _, p in ipairs(spots) do
        if not p.inside and Plan.ZoneOf((K.ZoneAt(p[1], p[2]))) == c.zone then return true end
    end
    return false
end

-- (un PNJ qui t'est amical : un donneur, un marchand)
local function Friendly(ref)
    local side = UnitFactionGroup("player") == "Horde" and 2 or 1
    return bit.band(Db.React(ref), side) ~= 0
end

-- Les donneurs d'une quête qui te sont amicaux
local function Givers(id)
    local q = Db.Quest(id)
    local side = UnitFactionGroup("player") == "Horde" and 2 or 1
    local out = {}
    for _, ref in ipairs(q and q.starts or {}) do
        if bit.band(Db.React(ref), side) ~= 0 then out[#out + 1] = ref end
    end
    return out
end

-- (une distance du monde en secondes de marche ; nil si le jeu ne dit pas l'échelle)
local unitsPerYard = {}
local function Secs(d, here)
    local cont = here and here.cont or 0
    local upy = unitsPerYard[cont]
    if upy == nil then
        upy = false
        local K = ns.Map.Coords
        if K and K.FromYards then
            local x0, y0 = K.FromYards(cont, 0, 0)
            local x1, y1 = K.FromYards(cont, 1000, 0)
            if x0 and x1 then
                local per = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) / 1000
                if per > 0 then upy = per end
            end
        end
        unitsPerYard[cont] = upy
    end
    if not upy then return end
    local speed = Pl() and Pl().Speed() or 7
    return d / upy * DETOUR / speed
end

local function D(a, b)
    if not (a and b) then return 0 end
    return Dist(a, b)
end

local function Atom(kind, ref, spot, id, check)
    local a = { kind = kind, ref = ref, u = spot[1], v = spot[2], quests = {}, checks = {} }
    Join(a, id, check)
    return a
end

-- Les gestes d'une quête, ajoutés à atoms : la prendre (giver, gspot : chez
-- qui, où ; nil si elle est au journal), ses objectifs, la rendre
-- (ItemsFirst, voir Need plus haut) Une répétable qui se rend là où elle se
-- prend, contre des objets seulement, pas encore au journal
local function ItemsFirst(id)
    local q = Db.Quest(id)
    if not (q and q.repeatable and q.items and #q.items > 0) then return false end
    if (q.goals and #q.goals > 0) or q.explore or Log.Quests()[id] then return false end
    for _, s in ipairs(q.starts or {}) do
        for _, e in ipairs(q.ends or {}) do
            if s == e then return true end
        end
    end
    return false
end

-- Ses objets à avoir avant de la prendre, ajoutés à atoms : chez le marchand
-- ami le plus proche de (u, v), sinon sur ce qui les laisse tomber ; pas ceux
-- que tes sacs ont déjà
local function FirstAtoms(atoms, id, u, v)
    local q = Db.Quest(id)
    for _, item in ipairs(q and q.items or {}) do
        local chk = { quest = id, item = item, have = true }
        if not HaveDone(chk) then
            local vendors, drops = {}, {}
            for _, s in ipairs(Db.Sources(item)) do
                if not s.vendor then
                    drops[#drops + 1] = s[1]
                elseif Friendly(s[1]) then
                    vendors[#vendors + 1] = s[1]
                end
            end
            local ref, spot = NearestOf(#vendors > 0 and vendors or drops, u, v)
            if spot then atoms[#atoms + 1] = Atom(#vendors > 0 and "use" or "loot", ref, spot, id, chk) end
        end
    end
end

-- (une étape qui sert à avoir les objets de la quête id avant de la prendre)
local function HaveFor(a, id)
    for _, chk in ipairs(a.checks or {}) do
        if chk.quest == id and chk.have then return true end
    end
    return false
end

local function QuestAtoms(atoms, id, giver, gspot, u, v)
    -- (ItemsFirst : les objets d'abord, puis la prendre et la rendre au même endroit)
    local first = giver and gspot and ItemsFirst(id)
    if first then FirstAtoms(atoms, id, gspot[1], gspot[2]) end
    if giver and gspot then
        atoms[#atoms + 1] = Atom("take", giver, gspot, id)
        u, v = gspot[1], gspot[2]
    end
    if not first then
        for _, o in ipairs(Objectives(id, u, v)) do atoms[#atoms + 1] = Atom(o.kind, o.ref, o.spot, id, o.check) end
    end
    local ref, spot = Taker(id, u, v)
    if ref then atoms[#atoms + 1] = Atom("turnin", ref, spot, id) end
end

-- Ce que chaque geste demande (a.needs : les gestes d'avant), refait à chaque
-- calcul (rien n'est gardé : les étapes sauvées n'ont pas de liens entre elles)
local function Link(atoms, pred)
    local takeOf, turnOf, goalsOf, firstOf = {}, {}, {}, {}
    for _, a in ipairs(atoms) do
        a.needs = {}
        for _, id in ipairs(a.quests) do
            if a.kind == "take" then
                takeOf[id] = a
            elseif a.kind == "turnin" then
                turnOf[id] = a
            else
                goalsOf[id] = goalsOf[id] or {}
                goalsOf[id][#goalsOf[id] + 1] = a
                if HaveFor(a, id) then
                    firstOf[id] = firstOf[id] or {}
                    firstOf[id][#firstOf[id] + 1] = a
                end
            end
        end
    end
    for _, a in ipairs(atoms) do
        for _, id in ipairs(a.quests) do
            if a.kind == "take" then
                local q = Db.Quest(id)
                for _, p in ipairs(q and q.preAll or {}) do
                    local t = turnOf[math.abs(p)]
                    if t then a.needs[t] = true end
                end
                local before = pred and pred[id]
                if before and turnOf[before] then a.needs[turnOf[before]] = true end
                -- (ItemsFirst : ses objets avant)
                for _, f in ipairs(firstOf[id] or {}) do a.needs[f] = true end
            else
                if takeOf[id] and not HaveFor(a, id) then a.needs[takeOf[id]] = true end
                if a.kind == "turnin" then
                    for _, g in ipairs(goalsOf[id] or {}) do a.needs[g] = true end
                end
            end
        end
        a.needs[a] = nil
    end
end

-- Le plus proche d'abord, parmi les gestes dont tout ce qu'ils demandent est
-- fait ; les pinned premiers restent en tête
local function Greedy(start, atoms, pinned)
    local order, placed, at = {}, {}, start
    for i = 1, pinned do
        order[i] = atoms[i]
        placed[atoms[i]] = true
        at = atoms[i]
    end
    local left = {}
    for i = pinned + 1, #atoms do left[#left + 1] = atoms[i] end
    while #left > 0 do
        local best, bestD
        for i, a in ipairs(left) do
            local ready = true
            for need in pairs(a.needs) do
                if not placed[need] then
                    ready = false
                    break
                end
            end
            if ready then
                local d = Dist(at, a)
                if not bestD or d < bestD then best, bestD = i, d end
            end
        end
        if not best then
            -- (des demandes en boucle, une erreur des données : le reste dans l'ordre d'avant)
            for _, a in ipairs(left) do order[#order + 1] = a end
            break
        end
        at = table.remove(left, best)
        placed[at] = true
        order[#order + 1] = at
    end
    return order
end

local function Reverse(t, i, j)
    while i < j do
        t[i], t[j] = t[j], t[i]
        i, j = i + 1, j - 1
    end
end

-- Raccourcir : des morceaux retournés, des tronçons de 1 à SEG_MAX gestes
-- déplacés (à l'endroit ou à l'envers), tant que le trajet raccourcit et que
-- chaque geste reste après ce qu'il demande ; les pinned premiers ne bougent pas
local function Improve(start, order, pinned)
    local function P(i)
        if i <= 0 then return start end
        return order[i]
    end
    local moves = 0
    for _ = 1, OPT_PASSES do
        local better = false
        local n = #order
        for i = pinned + 1, n - 1 do
            for j = i + 1, n do
                local delta = D(P(i - 1), order[j]) + D(order[i], order[j + 1]) - D(P(i - 1), order[i]) - D(order[j], order[j + 1])
                if delta < -EPS then
                    Reverse(order, i, j)
                    if Valid(order) then better = true else Reverse(order, i, j) end
                end
            end
        end
        for L = 1, SEG_MAX do
            local i = pinned + 1
            while i + L - 1 <= #order and moves < MOVES_MAX do
                local prev, nxt = P(i - 1), order[i + L]
                local gain = D(prev, order[i]) + D(order[i + L - 1], nxt) - D(prev, nxt)
                local moved = false
                if gain > EPS then
                    local seg = {}
                    for k = 1, L do seg[k] = table.remove(order, i) end
                    local tries = {}
                    for j = pinned + 1, #order + 1 do
                        local p, q = P(j - 1), order[j]
                        local add = D(p, seg[1]) + D(seg[L], q) - D(p, q)
                        if add < gain - EPS then tries[#tries + 1] = { j, add, false } end
                        if L > 1 then
                            local addR = D(p, seg[L]) + D(seg[1], q) - D(p, q)
                            if addR < gain - EPS then tries[#tries + 1] = { j, addR, true } end
                        end
                    end
                    table.sort(tries, function(a, b) return a[2] < b[2] end)
                    for _, t in ipairs(tries) do
                        local j, rev = t[1], t[3]
                        for k = 1, L do table.insert(order, j + k - 1, rev and seg[L - k + 1] or seg[k]) end
                        if Valid(order) then
                            moved = true
                            break
                        end
                        for _ = 1, L do table.remove(order, j) end
                    end
                    if not moved then
                        for k = 1, L do table.insert(order, i + k - 1, seg[k]) end
                    end
                end
                if moved then
                    better = true
                    moves = moves + 1
                else
                    i = i + 1
                end
            end
        end
        if not better then break end
    end
end

-- Les endroits possibles d'un geste : tous ceux du PNJ, du monstre, de l'objet
-- (et des autres monstres qui remplissent le même objectif) ; les CANDS_MAX
-- plus proches de là où il est, pas dans une instance s'il y a mieux
local function Cands(a)
    if a.cands then return a.cands end
    local list = {}
    local function Add(ref)
        for _, p in ipairs(Db.Places(ref)) do list[#list + 1] = { u = p[1], v = p[2], ref = ref, inside = p.inside } end
    end
    local chk = a.checks[1]
    if a.kind == "turnin" then
        local q = Db.Quest(a.quests[1])
        for _, ref in ipairs(q and q.ends or {}) do Add(ref) end
    elseif a.kind == "explore" then
        for _, p in ipairs(chk and Db.Explore(chk.quest) or {}) do list[#list + 1] = { u = p[1], v = p[2] } end
    elseif a.kind ~= "take" and #a.checks == 1 and chk and chk.refs then
        for _, ref in ipairs(chk.refs) do Add(ref) end
    elseif a.kind == "loot" and #a.checks == 1 and chk and chk.item then
        for _, s in ipairs(Db.Sources(chk.item)) do
            if not s.vendor then Add(s[1]) end
        end
    elseif a.kind == "use" and #a.checks == 1 and chk and chk.item and chk.have then
        -- (ItemsFirst : le marchand ami le plus sur le chemin)
        for _, s in ipairs(Db.Sources(chk.item)) do
            if s.vendor and Friendly(s[1]) then Add(s[1]) end
        end
    elseif a.ref then
        Add(a.ref)
    end
    local outside = {}
    for _, p in ipairs(list) do
        if not p.inside then outside[#outside + 1] = p end
    end
    if #outside > 0 then list = outside end
    for _, p in ipairs(list) do p.d = Dist(a, p) end
    table.sort(list, function(x, y) return x.d < y.d end)
    while #list > CANDS_MAX do table.remove(list) end
    a.cands = list
    return list
end

-- Chaque geste à l'endroit le plus sur le chemin, entre le précédent et le suivant
local function Spots(start, order, pinned)
    for i = pinned + 1, #order do
        local a = order[i]
        local cands = Cands(a)
        if #cands > 1 then
            local prev, nxt = i > 1 and order[i - 1] or start, order[i + 1]
            local best, bestC
            for _, p in ipairs(cands) do
                local cost = D(prev, p) + D(p, nxt)
                if not bestC or cost < bestC then best, bestC = p, cost end
            end
            if best.u ~= a.u or best.v ~= a.v then
                a.u, a.v = best.u, best.v
                if best.ref then a.ref = best.ref end
            end
        end
    end
end

local function Polish(start, order, pinned, pred)
    Link(order, pred)
    Improve(start, order, pinned)
    Spots(start, order, pinned)
    Improve(start, order, pinned)
end

-- (3.1.0) Les remises prêtes (une quête finie : rien à faire avant) dont le
-- détour coûte moins de NEAR_SECS passent en tête, juste après les pinned
-- premiers, de la plus proche à la plus loin, même si le trajet total
-- s'allonge un peu. Le nouvel ordre, et combien sont en tête
local function TurninsFirst(start, order, pinned, here)
    local ready = {}
    for i = pinned + 1, #order do
        local a = order[i]
        if a.kind == "turnin" and next(a.needs or {}) == nil then ready[#ready + 1] = a end
    end
    if #ready == 0 then return order, 0 end
    table.sort(ready, function(x, y) return D(start, x) < D(start, y) end)
    local head, len = pinned, Length(start, order)
    for _, a in ipairs(ready) do
        local trial = {}
        for _, b in ipairs(order) do
            if b ~= a then trial[#trial + 1] = b end
        end
        table.insert(trial, head + 1, a)
        local newLen = Length(start, trial)
        local secs = Secs(newLen - len, here)
        if secs and secs <= NEAR_SECS then
            order, len, head = trial, newLen, head + 1
        end
    end
    return order, head - pinned
end

-- (3.1.0) Les quêtes finies de ton journal qu'aucun geste ne porte (celles
-- d'une autre zone : la voisine, une capitale) : un geste pour les rendre chez
-- leur preneur le plus proche. Pas celles que le circuit a déjà passées (une
-- étape passée exprès : C.Skip, C.Jump). Solve ne les garde que si leur
-- détour est court
local function Neighbors(atoms, start, c)
    local has, out = {}, {}
    for _, a in ipairs(atoms) do
        for _, id in ipairs(a.quests) do has[id] = true end
    end
    for i = 1, (c and c.at or 1) - 1 do
        for _, id in ipairs(c.stops[i].quests or {}) do has[id] = true end
    end
    local ids = {}
    for id, lq in pairs(Log.Quests()) do
        if lq.complete and not has[id] and not Db.Instance(id) then ids[#ids + 1] = id end
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local ref, spot = Taker(id, start.u, start.v)
        if ref and spot and not spot.inside then out[#out + 1] = Atom("turnin", ref, spot, id) end
    end
    return out
end

-- Le plus court, puis (3.1.0) les quêtes finies d'ailleurs (extra) à leur
-- place la moins chère si leur détour est court, et les remises proches en
-- tête. L'ordre, sa longueur, et combien de remises sont en tête
local function Solve(start, atoms, pinned, pred, here, extra)
    Link(atoms, pred)
    local order = Greedy(start, atoms, pinned)
    Polish(start, order, pinned, pred)
    for _, a in ipairs(extra or {}) do
        a.needs = {}
        local best, bestC
        for p = pinned + 1, #order + 1 do
            local prev = p > 1 and order[p - 1] or start
            local cost = D(prev, a) + D(a, order[p]) - D(prev, order[p])
            if not bestC or cost < bestC then best, bestC = p, cost end
        end
        local secs = best and Secs(bestC, here)
        if secs and secs <= NEAR_SECS then table.insert(order, best, a) end
    end
    local near
    order, near = TurninsFirst(start, order, pinned, here)
    if near > 0 then Polish(start, order, pinned + near, pred) end
    return order, Length(start, order), near
end

-- Les gestes en étapes : ceux qui se suivent chez le même PNJ, ou pour le
-- même monstre, n'en font qu'une ; leur point du monde, leur phrase
local function Merge(order)
    local out = {}
    for _, a in ipairs(order) do
        local last = out[#out]
        if last and last.ref ~= nil and last.kind == a.kind and last.ref == a.ref then
            for _, id in ipairs(a.quests) do Join(last, id) end
            for _, chk in ipairs(a.checks) do last.checks[#last.checks + 1] = chk end
        else
            local s = { kind = a.kind, ref = a.ref, u = a.u, v = a.v, quests = {}, checks = {} }
            for _, id in ipairs(a.quests) do Join(s, id) end
            for _, chk in ipairs(a.checks) do s.checks[#s.checks + 1] = chk end
            out[#out + 1] = s
        end
    end
    for _, s in ipairs(out) do
        s.point = Pl() and Pl().PointAtUV(s.u, s.v)
        s.label = Label(s)
        if s.point then
            s.point.name = s.label
            if s.ref then s.point.spawn = true end
        end
    end
    return out
end

-- (une suite prévue dont la quête d'avant n'est pas encore rendue : elle attend)
local function Waits(c, id)
    local before = c and c.pred and c.pred[id]
    return before ~= nil and not Log.Done(before)
end

-- Ce qui reste à faire, de l'étape en cours à la fin, en gestes, dans l'ordre
-- d'avant (a.from : l'étape d'où il vient ; a.u0, a.v0, a.ref0 : où elle était)
local function Atomize(c)
    local inLog = Log.Quests()
    local atoms, planned = {}, {}
    local function Keep(a, i)
        a.from, a.u0, a.v0, a.ref0 = i, a.u, a.v, a.ref
        atoms[#atoms + 1] = a
    end
    for i = c.at, #c.stops do
        local s = c.stops[i]
        if s.kind == "take" then
            for _, id in ipairs(s.quests) do
                local out = (Offers.EliteOut and Offers.EliteOut(id)) or Denied(id, s.ref)
                if not (inLog[id] or Log.Done(id) or planned[id] or out)
                    and (Offers.Check(id) == nil or Waits(c, id)) then
                    planned[id] = true
                    Keep(Atom("take", s.ref, { s.u, s.v }, id), i)
                end
            end
        elseif s.kind == "turnin" then
            for _, id in ipairs(s.quests) do
                if inLog[id] or planned[id] then Keep(Atom("turnin", s.ref, { s.u, s.v }, id), i) end
            end
        elseif s.kind ~= "go" then
            local byQuest, ids = {}, {}
            for _, chk in ipairs(s.checks or {}) do
                local lq = inLog[chk.quest]
                if (chk.have and not GoalDone(chk)) or (lq and not lq.complete and not GoalDone(chk))
                    or (not lq and planned[chk.quest]) then
                    if not byQuest[chk.quest] then
                        byQuest[chk.quest] = {}
                        ids[#ids + 1] = chk.quest
                    end
                    table.insert(byQuest[chk.quest], chk)
                end
            end
            for _, id in ipairs(ids) do
                Keep({ kind = s.kind, ref = s.ref, u = s.u, v = s.v, quests = { id }, checks = byQuest[id] }, i)
            end
        end
    end
    -- (ItemsFirst : un circuit fait avant, ou des objets à racheter : leurs étapes)
    local hasFirst = {}
    for _, a in ipairs(atoms) do
        for _, id in ipairs(a.quests) do
            if a.kind ~= "take" and HaveFor(a, id) then hasFirst[id] = true end
        end
    end
    for i = 1, #atoms do
        local a = atoms[i]
        local id = a.kind == "take" and a.quests[1]
        if id and not hasFirst[id] and ItemsFirst(id) then
            local n = #atoms
            FirstAtoms(atoms, id, a.u, a.v)
            for j = n + 1, #atoms do
                local f = atoms[j]
                f.u0, f.v0, f.ref0 = f.u, f.v, f.ref
            end
        end
    end
    return atoms
end

-- Les suites de chaîne de la zone, prévues : celle d'une quête du circuit
-- (Db : nextInChain), pour toi (Plan.Mine), à ton niveau (au plus un de plus),
-- son donneur ou son preneur dans la zone ; et la suite de la suite
local function Predict(c, atoms, me)
    local Plan = mod.Plan
    if not (Plan and Plan.Mine and me) then return end
    c.pred = c.pred or {}
    local inLog = Log.Quests()
    local has, turnAt = {}, {}
    for _, a in ipairs(atoms) do
        for _, id in ipairs(a.quests) do
            has[id] = true
            if a.kind == "turnin" then turnAt[id] = a end
        end
    end
    local frontier = {}
    for id in pairs(turnAt) do frontier[#frontier + 1] = id end
    table.sort(frontier)
    for _ = 1, PREDICT_DEPTH do
        local nextF = {}
        for _, id in ipairs(frontier) do
            local q = Db.Quest(id)
            local nxt = q and q.nextInChain
            local nq = nxt and Db.Quest(nxt)
            if nq and not has[nxt] and not inLog[nxt] and not Log.Done(nxt) and Plan.Mine(nxt, me) then
                local need = (nq.minLevel or 0) > 0 and nq.minLevel or (nq.level or 0)
                local at = turnAt[id]
                local gref, gspot = NearestOf(Givers(nxt), at.u, at.v)
                local _, tspot = Taker(nxt, at.u, at.v)
                if need <= me.level + 1 and gref and InZone(c, { gspot, tspot or gspot }) then
                    local mine = {}
                    QuestAtoms(mine, nxt, gref, gspot)
                    for _, a in ipairs(mine) do
                        atoms[#atoms + 1] = a
                        if a.kind == "turnin" then turnAt[nxt] = a end
                    end
                    has[nxt] = true
                    c.pred[nxt] = id
                    if c.known then c.known[nxt] = true end
                    if turnAt[nxt] then nextF[#nextF + 1] = nxt end
                end
            end
        end
        frontier = nextF
        if #frontier == 0 then break end
    end
end

-- Les quêtes de la zone que le rythme a laissées (elles rapportent peu) :
-- celles dont le détour (la prendre, ses objectifs, la rendre, chacun à sa
-- meilleure place) coûte moins de ONWAY_SECS entrent ; le nouvel ordre, et
-- combien sont entrées. (3.1.0) Rien ne passe avant les pinned premiers (les
-- remises proches, en tête)
local function OnWay(c, start, order, b, chosen, here, pinned)
    local added = 0
    for _, o in ipairs(b.offers or {}) do
        if not chosen[o.id] and o.ref and o.spot then
            local mine = {}
            QuestAtoms(mine, o.id, o.ref, o.spot)
            if #mine > 0 and mine[1].kind == "take" then
                local trial = {}
                for i, a in ipairs(order) do trial[i] = a end
                local function Put(a, from)
                    local best, bestC
                    for p = from, #trial + 1 do
                        local prev = p > 1 and trial[p - 1] or start
                        local cost = D(prev, a) + D(a, trial[p]) - D(prev, trial[p])
                        if not bestC or cost < bestC then best, bestC = p, cost end
                    end
                    table.insert(trial, best, a)
                    return best
                end
                local takeAt = Put(mine[1], (pinned or 0) + 1)
                local last = takeAt
                for k = 2, #mine do
                    local a = mine[k]
                    local p = Put(a, a.kind == "turnin" and last + 1 or takeAt + 1)
                    if a.kind ~= "turnin" then
                        if p <= last then last = last + 1 else last = p end
                    end
                end
                Link(trial, c.pred)
                local secs = Valid(trial) and Secs(Length(start, trial) - Length(start, order), here)
                if secs and secs <= ONWAY_SECS then
                    order = trial
                    added = added + 1
                end
            end
        end
    end
    return order, added
end

-- Le circuit d'une proposition de zone
local function BuildZone(card, here, hu, hv)
    local c = { title = card.title, kind = card.kind, zone = card.zone, pred = {} }
    local atoms, chosen = {}, {}
    local b = card.bucket or {}
    for _, o in ipairs(b.chosen or {}) do
        chosen[o.id] = true
        QuestAtoms(atoms, o.id, o.ref, o.spot, hu, hv)
    end
    for _, e in ipairs(b.log or {}) do QuestAtoms(atoms, e.id, nil, nil, hu, hv) end
    -- (2.6.6 : ce que le Guide proposait dans la zone au lancement ; Grow ne
    -- prend que ce qui s'ouvre après)
    c.offered = {}
    for _, o in ipairs(b.offers or {}) do c.offered[#c.offered + 1] = o.id end
    local Plan = mod.Plan
    Predict(c, atoms, Plan and Plan.Me and Plan.Me())
    local first = atoms[1]
    local start = { u = hu or (first and first.u) or 0, v = hv or (first and first.v) or 0 }
    local order, _, near = Solve(start, atoms, 0, c.pred, here, Neighbors(atoms, start))
    local more
    order, more = OnWay(c, start, order, b, chosen, here, near)
    if more > 0 then Polish(start, order, near, c.pred) end
    c.stops, c.at = Merge(order), 1
    c.sig = Log.Sig and Log.Sig()
    C.Times(c, here)
    return c
end

-- (2.6.6, demandé par le joueur) Les quêtes de la zone qui s'ouvrent en route :
-- un niveau pris, une quête rendue qui en débloque une autre. Le Guide refait
-- ses propositions (Suggest.lua, « GUIDE_SUGGEST ») ; celles de la zone du
-- circuit que le circuit n'a jamais vues (c.known) ni proposées à son
-- lancement (c.offered) entrent : celles que le rythme garde (b.chosen), et au
-- plus rapide les autres si elles sont sur le chemin (OnWay). Elles sont dans
-- ta difficulté, pas élites si tu les as écartées, pas de donjon : le Guide
-- les a déjà triées. Une quête regardée ne l'est qu'une fois. Ajoutées à
-- atoms ; leurs titres
local function Grow(c, atoms, start, here, r)
    local b = r and r.zones and c.zone and r.zones[c.zone]
    -- (la Complétion des quêtes : toutes les quêtes de la zone, à tous les
    -- niveaux, pas seulement celles du rythme ; Complete.lua)
    if c.goal == "complete" and c.zone and mod.Complete then b = mod.Complete.Bucket(c.zone) end
    if not b then return {}, atoms end
    local first = c.offered == nil
    c.offered = c.offered or {}
    local offered = {}
    for _, id in ipairs(c.offered) do offered[id] = true end
    local known, inLog = Known(c), Log.Quests()
    local chosen, cand = {}, {}
    for _, o in ipairs(b.chosen or {}) do chosen[o.id] = true end
    for _, o in ipairs(b.offers or {}) do
        if not offered[o.id] then
            c.offered[#c.offered + 1] = o.id
            if not (first or known[o.id] or inLog[o.id] or Log.Done(o.id)) and o.ref and o.spot then cand[#cand + 1] = o end
        end
    end
    -- (un circuit gardé d'avant la 2.6.6 : les propositions d'aujourd'hui servent de départ)
    if first then return {}, atoms end
    local grown, left = {}, {}
    for _, o in ipairs(cand) do
        if chosen[o.id] then
            QuestAtoms(atoms, o.id, o.ref, o.spot)
            known[o.id] = true
            grown[#grown + 1] = Db.Title(o.id) or tostring(o.id)
        else
            left[#left + 1] = o
        end
    end
    if #left > 0 then
        local before = {}
        for _, a in ipairs(atoms) do before[a] = true end
        Link(atoms, c.pred)
        local n
        atoms, n = OnWay(c, start, atoms, { offers = left }, {}, here)
        if n > 0 then
            for _, a in ipairs(atoms) do
                if not before[a] and a.kind == "take" then
                    known[a.quests[1]] = true
                    grown[#grown + 1] = Db.Title(a.quests[1]) or tostring(a.quests[1])
                end
            end
        end
    end
    return grown, atoms
end

-- Le circuit c refait depuis là où tu es (here), de l'étape en cours à la
-- fin. free : l'étape en cours est faite, la suivante se choisit librement ;
-- sinon elle ne change que pour gagner SWITCH_SECS. r (2.6.6) : les
-- propositions du Guide, pour y prendre les quêtes de la zone qui viennent de
-- s'ouvrir ; alors rien n'est refait s'il n'y en a pas. Vrai si l'étape en
-- cours a changé ; les titres des quêtes entrées ; et (3.1.0) le titre de la
-- quête à rendre tout près, si l'étape a changé pour elle
function C.Reoptimize(c, here, free, r)
    if not (Insertable(c) and c.stops[c.at] and here) then return false end
    local Planner = Pl()
    if not Planner then return false end
    local hu, hv = Planner.UV(here)
    if not hu then return false end
    local start = { u = hu, v = hv }
    local cur = c.stops[c.at]
    local atoms = Atomize(c)
    local grown = {}
    if r then
        grown, atoms = Grow(c, atoms, start, here, r)
        if #grown == 0 then return false, grown end
    end
    local Plan = mod.Plan
    Predict(c, atoms, Plan and Plan.Me and Plan.Me())
    if #atoms == 0 then return false, grown end
    local extra = Neighbors(atoms, start, c)
    Link(atoms, c.pred)
    local oldLen, oldValid = Length(start, atoms), Valid(atoms)
    local function Same(s) return s ~= nil and s.kind == cur.kind and s.ref == cur.ref end
    local order, len, near = Solve(start, atoms, 0, c.pred, here, extra)
    -- (3.1.0 : une remise tout près passe en tête sans avoir à faire gagner SWITCH_SECS)
    if not free and not Same(order[1]) and near == 0 then
        local gain = Secs(oldLen - len, here)
        local worth = not oldValid or (gain and gain >= SWITCH_SECS) or (not gain and len < oldLen * 0.9)
        if not worth then
            -- (l'étape en cours d'abord, là où elle était ; le reste au plus court)
            local all, rest = {}, {}
            for _, a in ipairs(atoms) do
                a.u, a.v, a.cands = a.u0 or a.u, a.v0 or a.v, nil
                if a.ref0 then a.ref = a.ref0 end
                if a.from == c.at then all[#all + 1] = a else rest[#rest + 1] = a end
            end
            local pinned = #all
            if pinned > 0 then
                for _, a in ipairs(rest) do all[#all + 1] = a end
                order = Solve(start, all, pinned, c.pred, here, extra)
            end
        end
    end
    local stops = Merge(order)
    if #stops == 0 then return false, grown end
    -- (la même étape en tête : elle garde l'endroit où le trajet va déjà, la
    -- flèche ne saute pas d'un endroit du même monstre à un autre)
    if Same(stops[1]) and cur.point then
        stops[1].u, stops[1].v, stops[1].point = cur.u, cur.v, cur.point
        cur.point.name = stops[1].label
    end
    for i = #c.stops, c.at, -1 do c.stops[i] = nil end
    for _, s in ipairs(stops) do c.stops[#c.stops + 1] = s end
    C.Times(c, here)
    local changed = not Same(stops[1])
    -- (3.1.0 : l'étape a changé pour une remise tout près : son titre, pour le dire)
    local first = stops[1]
    local nearTitle = changed and near > 0 and first.kind == "turnin" and first.quests[1]
        and (Db.Title(first.quests[1]) or tostring(first.quests[1])) or nil
    return changed, grown, nearTitle
end

function C.Build(card)
    if not card then return end
    local here = Pl() and Pl().PlayerPoint()
    local hu, hv
    if here then hu, hv = Pl().UV(here) end
    -- (2.6.5 : le circuit d'une zone, au plus court : BuildZone)
    if card.kind ~= "dungeon" then return BuildZone(card, here, hu, hv) end
    -- (un donjon : ses donneurs, puis l'entrée)
    local stops, takeOf = {}, {}
    local function Stop(kind, ref, spot)
        local s = { kind = kind, ref = ref, u = spot[1], v = spot[2], quests = {}, checks = {}, needs = {} }
        stops[#stops + 1] = s
        return s
    end
    for _, g in ipairs(card.givers or {}) do
        local spot = Nearest(g.ref, hu, hv)
        if spot and not spot.inside then
            local s = takeOf[g.ref] or Stop("take", g.ref, spot)
            takeOf[g.ref] = s
            Join(s, g.id)
        end
    end
    if card.eu then
        local s = Stop("go", nil, { card.eu, card.ev })
        s.name = card.title
        for _, t in pairs(takeOf) do s.needs[t] = true end
    end
    return C.Finish(stops, here, hu, hv, { title = card.title, kind = card.kind, zone = card.zone })
end

-- L'ordre des étapes, leurs points du monde et leur temps : le circuit c
-- (title, kind... déjà posés), prêt à lancer
function C.Finish(stops, here, hu, hv, c)
    local start = { u = hu or (stops[1] and stops[1].u) or 0, v = hv or (stops[1] and stops[1].v) or 0 }
    local order = Order(start, stops)
    while #order > MAX_STOPS do table.remove(order) end
    -- (les points du monde, pour le trajet, et le temps)
    for _, s in ipairs(order) do
        s.needs = nil                 -- (l'ordre est fait : rien de plus à garder, ni de boucle à sauver)
        s.point = Pl() and Pl().PointAtUV(s.u, s.v)
        s.label = Label(s)
        if s.point then s.point.name = s.label end
        -- (l'apparition d'un PNJ, d'un monstre, d'un objet, sans hauteur : visée dessous si elle est sur une grotte)
        if s.point and s.ref then s.point.spawn = true end
    end
    c.stops, c.at = order, 1
    C.Times(c, here)
    return c
end

-- Le circuit d'une feuille de route (l'onglet Donjons : Dungeons.lua, D.Road) :
-- ses quêtes, chacune prise après avoir rendu celles qu'elle demande, faite,
-- rendue ; puis la quête visée, à prendre (la dernière étape, s.target).
-- Une étape par geste et par quête : pas de fusion le long d'une chaîne, où
-- prendre la suivante chez le même PNJ demande d'avoir rendu la précédente.
-- nil : une quête de la route n'a ni donneur ni point
function C.BuildRoad(road, title)
    if not (road and road.id) then return end
    local here = Pl() and Pl().PlayerPoint()
    local hu, hv
    if here then hu, hv = Pl().UV(here) end
    local stops, turninOf = {}, {}
    local function Stop(kind, ref, spot, id)
        local s = { kind = kind, ref = ref, u = spot[1], v = spot[2], quests = { id }, checks = {}, needs = {} }
        stops[#stops + 1] = s
        return s
    end
    -- (ce qu'une quête demande d'avoir rendu, parmi celles de la route)
    local function Needs(s, id)
        local q = Db.Quest(id)
        if not q then return end
        for _, p in ipairs(q.preAll) do
            local t = turninOf[math.abs(p)]
            if t then s.needs[t] = true end
        end
        for _, p in ipairs(q.preAny) do
            if turninOf[p] then s.needs[turninOf[p]] = true end
        end
        if q.startWith and turninOf[q.startWith] then s.needs[turninOf[q.startWith]] = true end
    end
    for _, e in ipairs(road.quests or {}) do
        local id, take = e.id, nil
        local u, v = hu, hv
        -- (une quête que commence un objet à trouver : pas de circuit possible)
        if e.item then return end
        if not e.inLog then
            local ref, spot = NearestOf(Givers(id), hu, hv)
            if not ref then return end
            take = Stop("take", ref, spot, id)
            Needs(take, id)
            u, v = spot[1], spot[2]
        end
        local goals = {}
        for _, o in ipairs(Objectives(id, u, v)) do
            local s = Stop(o.kind, o.ref, o.spot, id)
            s.checks[1] = o.check
            if take then s.needs[take] = true end
            goals[#goals + 1] = s
        end
        local ref, spot = Taker(id, u, v)
        if ref then
            local s = Stop("turnin", ref, spot, id)
            if take then s.needs[take] = true end
            for _, g in ipairs(goals) do s.needs[g] = true end
            turninOf[id] = s
        end
    end
    local ref, spot = NearestOf(Givers(road.id), hu, hv)
    if not ref then return end
    local final = Stop("take", ref, spot, road.id)
    final.target = true
    Needs(final, road.id)
    -- (la quête visée en dernier : rien ne passe après elle)
    for _, s in ipairs(stops) do
        if s ~= final then final.needs[s] = true end
    end
    return C.Finish(stops, here, hu, hv, { title = title or Db.Title(road.id), kind = "road", target = road.id })
end

-- Le temps de chaque étape (s.secs : y aller depuis la précédente, puis la faire)
function C.Times(c, here)
    local speed = Pl() and Pl().Speed() or 7
    local prev = here
    for _, s in ipairs(c.stops) do
        local walk = FAR_SECS
        if prev and s.point and prev.cont == s.point.cont then
            walk = math.sqrt((prev.x - s.point.x) ^ 2 + (prev.y - s.point.y) ^ 2) * DETOUR / speed
        end
        local act = (s.kind == "take" and TAKE_SECS) or (s.kind == "turnin" and TURNIN_SECS)
            or (s.kind == "go" and 0) or GOAL_SECS
        s.secs = walk + act
        prev = s.point or prev
    end
end

---------------------------------------------------------------------------
-- (2.6.4, demandé par le joueur) Les quêtes prises en route
---------------------------------------------------------------------------
-- Une quête prise pendant le circuit (la suite d'une chaîne que te donne un
-- PNJ, une quête prise de toi-même) entre dans ce qui reste du circuit : ses
-- objectifs, puis l'étape pour la rendre, chacun là où il allonge le moins le
-- trajet, après l'étape en cours. Une étape à venir chez le même PNJ, ou pour
-- le même monstre ou objet, la prend en plus. Seulement le circuit d'une zone
-- (pas celui d'un donjon ni d'une feuille de route), une quête de cette zone
-- (son preneur ou l'un de ses objectifs y est) et pas une quête de donjon.
-- c.known : les quêtes que le circuit a déjà vues (les siennes, et celles de
-- ton journal à son lancement, qu'il a laissées exprès ; Known, Insertable, Join,
-- InZone : plus haut, avec l'ordre)

-- La place, de from à la fin, où s allonge le moins le trajet (from > c.at :
-- il y a toujours une étape avant)
local function BestSpot(c, s, from)
    local best, bestCost
    for p = from, #c.stops + 1 do
        local prev, nxt = c.stops[p - 1], c.stops[p]
        local cost = Dist(prev, s)
        if nxt then cost = cost + Dist(s, nxt) - Dist(prev, nxt) end
        if not bestCost or cost < bestCost then best, bestCost = p, cost end
    end
    return best
end

-- (une étape à venir, de from à la fin, de cette nature chez ce ref : son index)
local function Upcoming(c, from, kind, ref)
    if not ref then return end
    for i = from, #c.stops do
        local t = c.stops[i]
        if t.kind == kind and t.ref == ref then return i end
    end
end

-- Une quête du journal ajoutée au circuit : vrai si elle y est entrée
local function Insert(c, id)
    local cur = c.stops[c.at]
    if not cur or Db.Instance(id) then return false end
    local goals = Objectives(id, cur.u, cur.v)
    local ref, spot = Taker(id, cur.u, cur.v)
    local spots = {}
    for _, o in ipairs(goals) do spots[#spots + 1] = o.spot end
    if spot then spots[#spots + 1] = spot end
    if #spots == 0 or not InZone(c, spots) then return false end
    local from = c.at + 1
    local mine = {}                   -- (ses étapes d'objectif : la rendre vient après)
    for _, o in ipairs(goals) do
        local i = Upcoming(c, from, o.kind, o.ref)
        local s = i and c.stops[i]
        if s then
            Join(s, id, o.check)
        else
            s = { kind = o.kind, ref = o.ref, u = o.spot[1], v = o.spot[2], quests = {}, checks = {} }
            Join(s, id, o.check)
            table.insert(c.stops, BestSpot(c, s, from), s)
        end
        mine[s] = true
    end
    if ref then
        local after = c.at
        for i = from, #c.stops do
            if mine[c.stops[i]] then after = i end
        end
        local i = Upcoming(c, after + 1, "turnin", ref)
        if i then
            Join(c.stops[i], id)
        else
            local s = { kind = "turnin", ref = ref, u = spot[1], v = spot[2], quests = {}, checks = {} }
            Join(s, id)
            table.insert(c.stops, BestSpot(c, s, after + 1), s)
        end
    end
    return true
end

-- Les quêtes de ton journal que le circuit n'a pas encore vues, ajoutées
-- (here : ta position, pour les temps) ; leurs titres
function C.TakeNew(c, here)
    if not (Insertable(c) and c.stops[c.at]) then return {} end
    local first = c.known == nil
    local known = Known(c)
    if first then return {} end       -- (un circuit gardé d'avant la 2.6.4 : le journal d'aujourd'hui sert de départ)
    local ids = {}
    for id in pairs(Log.Quests()) do
        if not known[id] then ids[#ids + 1] = id end
    end
    table.sort(ids)
    local added = {}
    for _, id in ipairs(ids) do
        known[id] = true
        if Insert(c, id) then added[#added + 1] = Db.Title(id) or tostring(id) end
    end
    if #added > 0 then
        -- (les étapes nouvelles : leur point du monde ; toutes celles à venir : leur phrase)
        for i = c.at, #c.stops do
            local s = c.stops[i]
            if not s.point then
                s.point = Pl() and Pl().PointAtUV(s.u, s.v)
                if s.point and s.ref then s.point.spawn = true end
            end
            s.label = Label(s)
            if s.point then s.point.name = s.label end
        end
        C.Times(c, here)
    end
    return added
end

function C.Remaining()
    if not active then return 0 end
    local n = 0
    for i = active.at, #active.stops do n = n + (active.stops[i].secs or 0) end
    return n
end

---------------------------------------------------------------------------
-- Le circuit en cours
---------------------------------------------------------------------------
local function Save()
    if ns.char then ns.char.guideCircuit = active end
end

-- (le circuit a changé : son onglet, et le chemin du cœur, dont il est
-- l'objectif « Niveau · montée guidée » : Plus/Goals/Goals.lua)
local function Changed()
    ns.Fire("GUIDE_CIRCUIT")
    if ns.Goals then ns.Goals.Changed() end
end

function C.Active()
    if not restored and ns.char then
        restored = true
        local saved = ns.char.guideCircuit
        if type(saved) == "table" and type(saved.stops) == "table" and #saved.stops > 0 then
            -- (sa place dans le circuit, abîmée : il reprend au début)
            if type(saved.at) ~= "number" then saved.at = 1 end
            active = saved
            -- (2.6.1 : les phrases redites, un circuit gardé d'avant avait « Prendre · PNJ »)
            for _, s in ipairs(saved.stops) do
                if type(s) == "table" and s.kind then s.label = Label(s) end
            end
        end
    end
    return active
end

local function Done()
    local c = active
    -- (celui de la Complétion des quêtes, c.goal : Complete.lua dit ce qui reste)
    if not c.goal then ns.Print(L.GUIDE_CIRCUIT_DONE, c.title or "") end
    active = nil
    Save()
    Changed()
    -- (1.12.0 : l'objectif reste la montée guidée ; le Guide propose la suite.
    -- La Complétion des quêtes refait le circuit s'il reste à faire dans la zone)
    if c.goal and mod.Complete and mod.Complete.Ended then mod.Complete.Ended(c) end
end

-- L'étape en cours : passée si elle est faite ; sinon le trajet y va, par le
-- chemin du cœur (Plus/Path/Path.lua : tes étapes passent d'abord). force :
-- le circuit vient d'être lancé, il remplace un trajet lancé à la main
local function Advance(go, force)
    if not active then return end
    while active.stops[active.at] and StopDone(active.stops[active.at]) do active.at = active.at + 1 end
    local s = active.stops[active.at]
    if not s then
        Done()
        return
    end
    -- (le nom d'un objet arrive du jeu après coup : la phrase redite)
    s.label = Label(s)
    local point = s.point or (Pl() and Pl().PointAtUV(s.u, s.v))
    if point then
        point.name = s.label
        if s.ref then point.spawn = true end
        s.point = point
    end
    Save()
    Changed()
    if not go then return end
    if not (ns.db and ns.db.options.travel) then
        ns.Print(L.GUIDE_TRAVEL_OFF)
        return
    end
    if ns.Path then
        ns.Path.Drive(force)
    elseif point then
        T().Go(T().Copy(point), true)
    end
end

function C.Start(c)
    if not (c and #c.stops > 0) then
        ns.Print(L.GUIDE_CIRCUIT_EMPTY)
        return false
    end
    active = c
    restored = true
    -- (2.6.4 : ce que le circuit a vu ; une quête prise après y entrera, C.TakeNew)
    c.known = nil
    Known(c)
    -- (depuis la 1.9.0, tes étapes du chemin restent et passent d'abord ; le
    -- circuit devient ton objectif)
    ns.Print(L.GUIDE_CIRCUIT_STARTED, c.title or "", #c.stops, Duration(C.Remaining()))
    Advance(true, true)
    -- (c.goal : le circuit d'un autre objectif, la Complétion des quêtes)
    if active and ns.Goals then ns.Goals.Set(c.goal or "level") end
    return true
end

function C.Skip()
    if not active then return end
    active.at = active.at + 1
    -- (passée exprès : la suivante, même si elle n'est pas faite)
    local s = active.stops[active.at]
    if not s then
        Done()
        return
    end
    Advance(true)
end

function C.Jump(i)
    if not (active and active.stops[i]) then return end
    active.at = i
    Advance(true)
end

function C.Stop()
    if not active then return end
    -- (le trajet vers l'étape en cours s'arrête aussi)
    local s = active.stops[active.at]
    local goal = T() and T().Goal()
    if s and goal and s.point and goal.x == s.point.x and goal.y == s.point.y then T().Cancel(false) end
    active = nil
    Save()
    Changed()
    -- (1.12.0 : l'objectif reste la montée guidée ; le Guide propose la suite)
end

-- (une étape faite : la suivante, un peu après, le temps que le jeu ait tout dit)
local pending = false
ns.On("QUESTS_CHANGED", function()
    if pending or not C.Active() then return end
    pending = true
    C_Timer.After(NEXT_DELAY, function()
        pending = false
        if not active then return end
        -- (2.6.4 : une quête prise en route entre dans le circuit, avant de
        -- regarder si l'étape est faite : ses étapes viennent après celle-ci)
        local here = Pl() and Pl().PlayerPoint()
        local added = C.TakeNew(active, here)
        if #added > 0 then
            Save()
            for _, title in ipairs(added) do ns.Print(L.GUIDE_CIRCUIT_ADDED, title) end
        end
        -- (2.6.5 : une quête a bougé, Log.Sig : prise, un objectif rempli, finie,
        -- rendue, abandonnée ; le circuit est refait depuis là où tu es)
        local sig = Log.Sig and Log.Sig()
        local moved = #added > 0 or sig ~= active.sig
        active.sig = sig
        local s = active.stops[active.at]
        local done = s and StopDone(s)
        local changed, near = false, nil
        if not done and moved then
            local _
            changed, _, near = C.Reoptimize(active, here, false)
        end
        if done then
            -- (l'étape réussie : la suivante se choisit librement dans le circuit refait)
            while active.stops[active.at] and StopDone(active.stops[active.at]) do active.at = active.at + 1 end
            if active.stops[active.at] then C.Reoptimize(active, here, true) end
            -- (le signal du trajet, son et vibration ; la suivante part toute seule)
            -- (3.5.1 : pas une fois de plus là où l'arrivée vient d'être signalée)
            local told = ns.Path and ns.Path.Told and ns.Path.Told(s)
            if not told and T() and T().Feedback then T().Feedback("step") end
            Advance(true)
            local nxt = active and active.stops[active.at]
            if nxt and T() and T().Say then T().Say(L.GUIDE_CIRCUIT_STEP_DONE, nxt.label or "") end
        elseif changed then
            -- (un ordre bien plus court commence ailleurs, ou (3.1.0) une quête
            -- finie se rend tout près : on y va, et on le dit)
            local nxt = active.stops[active.at]
            if near then
                ns.Print(L.GUIDE_CIRCUIT_NEAR, near)
            else
                ns.Print(L.GUIDE_CIRCUIT_REORDER, nxt and nxt.label or "")
            end
            Advance(true)
        elseif moved then
            Save()
            Changed()
        elseif ns.Path and ns.Path.Follow then
            -- (3.6.3 : seul un compteur a bougé, le circuit est le même : ni la
            -- carte ni les panneaux ne se refont ; leurs textes suivent
            -- QUESTS_CHANGED. Le trajet repart, si tu t'es éloigné de l'étape)
            ns.Path.Follow()
        end
    end)
end)
-- (2.6.6 : le Guide a refait ses propositions, après un niveau, une quête
-- rendue : les quêtes de la zone qui viennent de s'ouvrir entrent dans le circuit)
ns.On("GUIDE_SUGGEST", function()
    if not (C.Active() and Insertable(active)) then return end
    local S = mod.Suggest
    local r = S and S.Ready and S.Ready()
    if not r then return end
    local changed, grown, near = C.Reoptimize(active, Pl() and Pl().PlayerPoint(), false, r)
    if not (grown and #grown > 0) then return end
    for _, title in ipairs(grown) do ns.Print(L.GUIDE_CIRCUIT_UNLOCKED, title) end
    if changed then
        local nxt = active.stops[active.at]
        if near then
            ns.Print(L.GUIDE_CIRCUIT_NEAR, near)
        else
            ns.Print(L.GUIDE_CIRCUIT_REORDER, nxt and nxt.label or "")
        end
        Advance(true)
    else
        Save()
        Changed()
    end
end)
-- (après un /reload ou une connexion : le circuit repris ; si le trajet ne l'a
-- pas gardé, il repart vers l'étape en cours, une fois le trajet lui-même repris)
local RESUME = 5             -- s après que la carte est prête (le trajet reprend à 3 s : Travel/Guide.lua)
ns.On("READY", function()
    C_Timer.After(RESUME, function()
        if not C.Active() then return end
        if T() and not T().Active() then Advance(true) else Changed() end
    end)
end)
-- (2.6.3 : les quêtes élites écartées ou reprises en route ; écartées, l'étape
-- qui ne servait qu'à en prendre est passée. Seulement ce réglage-là)
local function Elites() return not (ns.db and ns.db.options and ns.db.options.questElites == false) end
local elitesWas
ns.On("READY", function() elitesWas = Elites() end)
ns.On("OPTIONS", function()
    local on = Elites()
    local was = elitesWas
    elitesWas = on
    if was == nil or on == was or not C.Active() then return end
    local s = active.stops[active.at]
    if s and StopDone(s) then Advance(true) else Changed() end
end)
-- (3.3.1) Un donneur t'a parlé sans proposer une quête que la base lui prête
-- (Quests/Learn.lua) : elle sort du circuit. L'étape en cours qui ne servait
-- qu'à la prendre est passée, et on le dit ; elle revient au prochain niveau
local told = {}               -- (une fois par quête et par donneur, dans la session)
ns.On("QUESTS_LEARNED", function()
    if not C.Active() then return end
    local s = active.stops[active.at]
    if s and s.kind == "take" then
        local who = s.ref and Db.Name(s.ref)
        for _, id in ipairs(s.quests or {}) do
            local key = id .. ":" .. tostring(s.ref)
            if who and not told[key] and Denied(id, s.ref) then
                told[key] = true
                ns.Print(L.GUIDE_CIRCUIT_NOT_OFFERED, who, Db.Title(id))
            end
        end
    end
    if s and StopDone(s) then Advance(true) else Changed() end
end)
-- (ItemsFirst) Une quête à prendre dont les objets manquent, sans étape
-- pour les avoir avant elle (un circuit fait avant ; ou le compte appris à sa
-- page est plus grand que ce que tu as acheté)
local function MissingFirst(c)
    local seen = {}
    for i = c.at, #c.stops do
        local s = c.stops[i]
        for _, id in ipairs(s.quests or {}) do
            if s.kind ~= "take" and HaveFor(s, id) then
                seen[id] = true
            elseif s.kind == "take" and not seen[id] and ItemsFirst(id) then
                local q = Db.Quest(id)
                for _, item in ipairs(q and q.items or {}) do
                    if not HaveDone({ quest = id, item = item }) then return true end
                end
            end
        end
    end
    return false
end

local function Refirst()
    if not (C.Active() and Insertable(active) and MissingFirst(active)) then return end
    local here = Pl() and Pl().PlayerPoint()
    if here and C.Reoptimize(active, here, true) then Advance(true) else Save(); Changed() end
end
ns.On("READY", function() C_Timer.After(RESUME + 1, Refirst) end)
-- (le compte appris à la page de la quête : les titres « (4) », et l'étape d'achat
-- revient s'il en manque)
ns.On("QUEST_NEEDS", function()
    if not C.Active() then return end
    for i = active.at, #active.stops do
        local s = active.stops[i]
        if s.checks and s.checks[1] and s.checks[1].have then
            s.label = Label(s)
            if s.point then s.point.name = s.label end
        end
    end
    Refirst()
    local s = active and active.stops[active.at]
    if s and StopDone(s) then Advance(true) else Changed() end
end)
-- (tes sacs ont bougé : l'étape d'achat en cours est peut-être faite ; son compte suit)
local bags = CreateFrame("Frame")
local bagsPending = false
bags:SetScript("OnEvent", function()
    if bagsPending or not C.Active() then return end
    local s = active.stops[active.at]
    if not (s and s.checks and s.checks[1] and s.checks[1].have) then return end
    bagsPending = true
    C_Timer.After(NEXT_DELAY, function()
        bagsPending = false
        local cur = active and active.stops[active.at]
        if not (cur and cur.checks and cur.checks[1] and cur.checks[1].have) then return end
        if StopDone(cur) then
            while active.stops[active.at] and StopDone(active.stops[active.at]) do active.at = active.at + 1 end
            if T() and T().Feedback then T().Feedback("step") end
            Advance(true)
        else
            Changed()
        end
    end)
end)
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "BAG_UPDATE" }) do pcall(bags.RegisterEvent, bags, e) end
-- (l'entrée d'un donjon atteinte)
ns.On("TRAVEL_ARRIVED", function(goal)
    local s = active and active.stops[active.at]
    if s and s.kind == "go" and goal and s.point and goal.x == s.point.x and goal.y == s.point.y then
        s.arrived = true
        Advance(true)
    end
end)
