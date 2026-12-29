-- Le chemin (1.9.0, le moteur de la 2.0) : la liste d'étapes que suit le
-- trajet, lue par le calque Chemin (Layers/Path.lua) et l'onglet Chemin
-- d'Aller à… (UI/Places.lua). Dans l'ordre :
--   1. le trajet en cours, s'il n'est pas celui d'une étape de l'objectif
--      (tu l'as lancé toi-même, ou c'est une de tes étapes) ;
--   2. tes étapes, celles que tu as ajoutées (View, Ctrl+clic, « Au chemin ») :
--      la file du trajet (Travel/Guide.lua : T.Queue), gardée par personnage
--      comme avant ;
--   3. les étapes de ton objectif (Goals/Goals.lua), à partir de celle en cours.
-- Tes étapes passent d'abord. Depuis la 2.6.0 (décision du joueur, le
-- 6 décembre : « on ne peut qu'ajouter, jamais vider »), changer d'objectif
-- vide ton chemin : le trajet que tu as lancé et tes étapes partent, le chemin
-- repart avec les étapes du nouvel objectif. « Vider » (Path.Clear, après une
-- confirmation depuis la 2.7.2) enlève tout : tes étapes, le trajet en cours
-- et les étapes de l'objectif, qui reste choisi mais au chemin vide jusqu'à
-- « Reprendre le chemin » (Path.Resume). Dans les deux cas, Path.Undo remet
-- tout pendant UNDO_SECS (le bandeau « Annuler » du panneau et du suivi).
--
-- Une étape : { kind = "go" | "take" | "turnin" | "kill" | "loot" | "use" |
-- "explore", label, point (une destination du trajet : cont, x, y, map, mx,
-- my, u, v...), source = "hand" | "travel" | la clé de l'objectif, index (sa
-- place dans sa liste : la file, ou les étapes de l'objectif), current }.
--
-- Path.Drive est le seul à faire avancer le trajet le long du chemin (à
-- l'arrivée, quand une étape de l'objectif est faite, quand il change). Il ne
-- remplace jamais un trajet que tu as lancé toi-même, ni une de tes étapes,
-- ni le retour au corps : seulement un trajet vers une étape de l'objectif
-- (marqué path = "goal").
local _, root = ...
local ns = root.Plus

local Path = {}
ns.Path = Path

local MAX = 40               -- étapes au plus (le calque, l'onglet)
local UNDO_SECS = 10         -- s : le temps d'« Annuler » après que ton chemin a été vidé
local AROUND = 150           -- yd : le même endroit (les PNJ d'un camp, les monstres d'une quête)
local SAME_STEP = 400        -- yd : la même étape, un peu plus loin (d'autres monstres de la même quête)

local function T() return ns.Travel end
local paused = false
local reached = false        -- arrivé à une étape de l'objectif, pas encore faite : la suivante attend (3.5.0)
local at                     -- l'étape (StepId) où tu es arrivé
local told                   -- la dernière arrivée signalée : { point, id } (3.5.1)

local cache, lastSig

-- Une destination du trajet, en étape
local function TravelStep(goal, source, index, current)
    return { kind = "go", label = T().GoalName(goal), point = goal, source = source, index = index, current = current }
end

-- Les étapes de l'objectif actif (celle en cours d'abord), sans les faites
local function GoalSteps()
    local G = ns.Goals
    if not G then return {} end
    local steps = G.Call("Steps")
    if type(steps) ~= "table" then return {} end
    local key, out = G.Active(), {}
    for _, s in ipairs(steps) do
        if type(s) == "table" and not s.done and s.point then
            s.source = s.source or key
            out[#out + 1] = s
        end
    end
    return out
end

-- (deux destinations au même endroit : comme le circuit du Guide les reconnaît)
local function Same(a, b)
    return a and b and a.x == b.x and a.y == b.y and a.cont == b.cont
end

-- (la même étape, même si son point a changé : le monstre le plus proche
-- n'est plus le même)
local function StepId(step)
    if type(step) ~= "table" then return nil end
    local what = step.key
    if what == nil and type(step.quests) == "table" and #step.quests > 0 then what = table.concat(step.quests, ",") end
    return tostring(step.kind or "") .. ":" .. tostring(what or step.label or "")
end

local function Within(a, b, yards)
    return a and b and a.cont == b.cont and (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 <= yards * yards or false
end

local function Here() return ns.TravelPlanner and ns.TravelPlanner.PlayerPoint() end

-- Un seul signal par endroit (3.5.1, demandé par le joueur : « une fois qu'on
-- est arrivé, c'est bon ») : un petit trajet vers un point tout près de
-- l'arrivée déjà signalée se fait sans son ni vibration. Revenir de loin
-- signale de nouveau
local function Quiet(point, id)
    if not told then return false end
    local yards = id ~= nil and id == told.id and SAME_STEP or AROUND
    return Within(point, told.point, yards) and Within(Here(), point, yards)
end

-- Une étape qui se fait en arrivant (prendre, rendre, aller à), là où
-- l'arrivée vient d'être signalée : la dire faite ne sonne pas une fois de plus
function Path.Told(step)
    if not (step and (step.kind == "take" or step.kind == "turnin" or step.kind == "go")) then return false end
    return told ~= nil and Within(step.point, told.point, AROUND)
end

function Path.Steps()
    if cache then return cache end
    local list = {}
    local t = T()
    if t then
        -- (aussi celle qui attend la sortie d'un donjon, 3.6.6)
        local goal = t.Goal() or t.Waiting()
        if goal and not goal.corpse and goal.path ~= "goal" then
            list[1] = TravelStep(goal, goal.path == "hand" and "hand" or "travel", 0, true)
        end
        for i, g in ipairs(t.Queue()) do
            if #list >= MAX then break end
            list[#list + 1] = TravelStep(g, "hand", i)
        end
    end
    -- (une étape de l'objectif au même endroit qu'une des tiennes ne compte
    -- qu'une fois : « Cette quête au chemin » puis « Tout ajouter au chemin »
    -- de l'écran Donjon la mettaient deux fois)
    local mine = #list
    for _, s in ipairs(GoalSteps()) do
        if #list >= MAX then break end
        local twice = false
        for k = 1, mine do
            if Same(list[k].point, s.point) then twice = true break end
        end
        if not twice then list[#list + 1] = s end
    end
    cache = list
    return list
end

-- Le nombre d'étapes du chemin
function Path.Count() return #Path.Steps() end

-- « Tout mon journal au chemin » (2.3.5, le menu de Ta route) : chaque quête
-- du journal, à l'endroit le plus proche de ce qu'il lui reste (Where.Point) ;
-- celles déjà dans tes étapes n'y sont pas remises (T.EnqueueMany). Rend le
-- nombre d'étapes ajoutées
function Path.QueueLog()
    local Q, t = ns.Quests, T()
    if not (Q and Q.Log and Q.Where and t) then return 0 end
    local goals = {}
    for id in pairs(Q.Log.Quests()) do
        local g = Q.Where.Point(id)
        if g then goals[#goals + 1] = g end
    end
    if #goals == 0 then
        ns.Print(ns.L.TRAVEL_QUEUED_NONE)
        return 0
    end
    return t.EnqueueMany(goals) or 0
end

-- Le nombre de tes étapes (ajoutées à la main, ou le trajet que tu as lancé),
-- sans celles de l'objectif : le lien « Ton chemin » des panneaux d'objectif
function Path.Mine()
    local n = 0
    for _, s in ipairs(Path.Steps()) do
        if s.source == "hand" or s.source == "travel" then n = n + 1 end
    end
    return n
end

-- Les étapes de l'objectif seulement (le calque les dessine d'une autre façon)
function Path.FromGoal(step) return step and step.source ~= "hand" and step.source ~= "travel" end

-- Faire avancer le trajet vers la prochaine étape du chemin.
-- force : remplacer aussi un trajet que tu as lancé toi-même (un circuit
-- qu'on vient de lancer exprès) ; jamais une de tes étapes ni le corps.
function Path.Drive(force)
    local t = T()
    if not (t and ns.db and ns.db.options.travel) then return end
    -- (2.7.2 : lancé exprès, il remet aussi les étapes d'un chemin vidé)
    if force and ns.Goals and ns.Goals.Emptied() then ns.Goals.Empty(false) end
    if paused and not force then return end
    local goal = t.Goal()
    if goal then
        if goal.corpse or goal.path == "hand" then return end
        if goal.path ~= "goal" and not force then return end
    elseif not force then
        -- (3.6.6 : une destination à toi attend la sortie du donjon : elle repart d'abord)
        local held = t.Waiting()
        if held and held.path ~= "goal" then return end
    end
    -- (tes étapes d'abord : la tête de la file)
    if #t.Queue() > 0 then
        if goal then t.Cancel(false) end
        t.Next()
        return
    end
    local step = ns.Goals and ns.Goals.Call("Current")
    if not (type(step) == "table" and step.point) then return end
    -- (déjà en route vers elle : rien à refaire)
    if goal and goal.path == "goal" and Same(goal, step.point) then return end
    -- (3.5.1 : arrivé à cette étape, tu y es encore, elle n'est pas finie : pas
    -- de nouveau trajet pour un pas de côté ou le monstre d'après)
    local id = StepId(step)
    if not goal and not force and reached and id == at and Within(Here(), step.point, AROUND) then return end
    local dest = t.Copy(step.point)
    dest.step, dest.quiet = id, Quiet(step.point, id)
    dest.name = dest.name or step.label
    dest.path = "goal"
    -- (tu y es déjà : pas de trajet, le suivant partira quand elle sera faite)
    if not t.Go(dest, true) and not t.Goal() then reached, at = true, id end
end

-- La pause (1.12.0) : la Boussole la met quand tu t'éloignes d'une étape
-- depuis 2 min (tu fais autre chose) ; le chemin ne lance plus de trajet
-- jusqu'à ce que tu reviennes vers lui, ou qu'un trajet soit lancé exprès.
function Path.Paused() return paused end
function Path.SetPaused(on)
    on = on and true or false
    if on == paused then return end
    paused = on
    ns.Fire("PATH_PAUSE", on)
    if not on then Path.Drive() end
end

-- (2.7.2) Le chemin de l'objectif vidé (Goals.Emptied) ; à l'arrêt : en pause
-- ou vidé, ce que « Reprendre le chemin » lève (les panneaux d'objectif)
function Path.Emptied() return ns.Goals ~= nil and ns.Goals.Emptied() end
function Path.Held() return paused or Path.Emptied() end

-- « Reprendre le chemin » : les étapes de l'objectif reviennent, et le trajet y part
function Path.Resume()
    if ns.Goals then ns.Goals.Empty(false) end
    Path.SetPaused(false)
    Path.Drive(true)
end

---------------------------------------------------------------------------
-- Vider ton chemin (2.6.0), et revenir en arrière. Depuis la 2.7.2 (demandé
-- par le joueur), « Vider » enlève tout, après une confirmation (UI.Confirm,
-- Path.AskClear) : tes étapes, le trajet en cours et les étapes de ton
-- objectif (Goals.Empty) ; l'objectif reste choisi
---------------------------------------------------------------------------
local cleared                -- { from, n, queue, travel, emptied, at } : de quoi annuler, UNDO_SECS
local clearedSeq = 0

-- Le nombre d'étapes de l'objectif sur ton chemin (0 s'il est déjà vidé)
local function GoalCount()
    local G = ns.Goals
    if not G or G.Emptied() then return 0 end
    local n = 0
    for _, s in ipairs(Path.Steps()) do
        if Path.FromGoal(s) then n = n + 1 end
    end
    if n == 0 then
        local step = G.Call("Current")
        if type(step) == "table" and step.point then n = 1 end
    end
    return n
end

-- Tes étapes à toi : le trajet que tu as lancé (ni une étape de l'objectif, ni
-- le corps) et la file ; des copies, pour les remettre
local function Snapshot()
    local t = T()
    if not t then return nil, 0 end
    local goal = t.Goal() or t.Waiting()
    local travel = goal and not goal.corpse and goal.path ~= "goal" and t.Copy(goal) or nil
    local queue = {}
    for i, g in ipairs(t.Queue()) do queue[i] = t.Copy(g) end
    return { travel = travel, queue = queue }, #queue + (travel and 1 or 0)
end

-- (vide ce que Snapshot a pris)
local function Empty(snap)
    local t = T()
    if not t then return end
    if #snap.queue > 0 then t.ClearQueue() end
    if snap.travel then t.Cancel(false) end
end

local function Remember(snap, n, from, emptied)
    clearedSeq = clearedSeq + 1
    local seq = clearedSeq
    cleared = { from = from, n = n, queue = snap.queue, travel = snap.travel, emptied = emptied, at = GetTime() }
    ns.Fire("PATH_CLEARED")
    C_Timer.After(UNDO_SECS, function()
        if seq ~= clearedSeq or not cleared then return end
        cleared = nil
        ns.Fire("PATH_CLEARED")
    end)
end

-- Ce que tu peux encore annuler : { from (l'objectif d'avant, ou nil pour
-- « Vider »), n (le nombre d'étapes parties), left (s) }, ou nil
function Path.Cleared()
    if not cleared then return nil end
    local left = UNDO_SECS - (GetTime() - cleared.at)
    if left <= 0 then return nil end
    return { from = cleared.from, n = cleared.n, left = left, secs = UNDO_SECS }
end

-- Ce que « Vider » retirerait : tes étapes (avec le trajet que tu as lancé),
-- celles de l'objectif (comptées sur le chemin, comme on les voit)
function Path.ClearCounts()
    return Path.Mine(), GoalCount()
end

-- « Vider » : tout part, tes étapes ajoutées, le trajet en cours et les étapes
-- de l'objectif (2.7.2 ; avant, celles de l'objectif restaient). Rend le
-- nombre d'étapes retirées
function Path.Clear()
    local snap = Snapshot()
    if not snap then return 0 end
    local mine, goalN = Path.ClearCounts()
    if mine + goalN == 0 then return 0 end
    local G, t = ns.Goals, T()
    local emptied
    -- (l'objectif d'abord : plus rien ne relance un trajet vers ses étapes)
    if goalN > 0 and G then
        emptied = G.Active()
        G.Empty(true)
    end
    if mine > 0 then Empty(snap) end
    local goal = t.Goal()
    if emptied and goal and goal.path == "goal" then t.Cancel(false) end
    Remember(snap, mine + goalN, nil, emptied)
    return mine + goalN
end

-- Demander avant de vider (2.7.2) : une fenêtre dit ce qui part, « Vider »
-- vide. Rien à vider : la phrase le dit, sans fenêtre
function Path.AskClear()
    local mine, goalN = Path.ClearCounts()
    if mine + goalN == 0 then
        ns.Print(ns.L.PATH_ALREADY_EMPTY)
        return
    end
    local L = ns.L
    local text
    if goalN > 0 then
        text = L.PATH_CONFIRM_ALL:format(ns.Goals and ns.Goals.Name() or "")
    else
        text = L.PATH_CONFIRM_MINE
    end
    local UI = ns.UI
    if not (UI and UI.Confirm) then
        Path.Clear()
        return
    end
    UI.Confirm(L.PATH_CONFIRM_TITLE, text, L.PATH_CONFIRM_UNDO, L.PATH_CLEAR_SHORT, function() Path.Clear() end)
end

-- « Annuler » : l'objectif d'avant revient (s'il a changé), et tes étapes
function Path.Undo()
    local c = cleared
    if not (c and Path.Cleared()) then return false end
    cleared = nil
    clearedSeq = clearedSeq + 1
    local t = T()
    if c.from and ns.Goals then ns.Goals.Set(c.from, true) end
    -- (2.7.2 : les étapes de l'objectif reviennent sur ton chemin)
    if c.emptied and ns.Goals and ns.Goals.Active() == c.emptied then ns.Goals.Empty(false) end
    if t then
        t.RestoreQueue(c.queue)
        if c.travel then
            local goal = t.Goal()
            if goal and goal.path == "goal" then t.Cancel(false) end
            if not t.Goal() then
                local back = t.Copy(c.travel)
                local ok, why = t.Go(back, true)
                if not ok and why == "nohere" then t.Wait(back) end
            end
        else
            -- (tes étapes passent d'abord : la tête de la file repart)
            Path.Drive()
        end
    end
    ns.Fire("PATH_CLEARED")
    return true
end

-- (un nouvel objectif choisi par le joueur : tes étapes partent ; from :
-- l'objectif d'avant, nil quand ce n'est pas un geste (la connexion, Annuler))
local function OnNewGoal(from)
    if not from then return end
    local snap, n = Snapshot()
    if not snap then return end
    if n > 0 then Empty(snap) end
    -- (rien de parti : le bandeau dit quand même que le chemin suit le nouvel
    -- objectif, et Annuler y ramène)
    Remember(snap, n, from)
end

-- (la liste a changé : on ne prévient que si les étapes ont vraiment bougé,
-- pas à chaque nouvelle du trajet)
local function Refresh()
    cache = nil
    local parts = {}
    for i, s in ipairs(Path.Steps()) do
        local p = s.point
        parts[i] = tostring(s.source or "") .. ":" .. tostring(s.kind or "") .. ":" .. tostring(p.x) .. ":" .. tostring(p.y)
            .. ((s.current and "*") or "")
    end
    local sig = table.concat(parts, "|")
    if sig == lastSig then return end
    lastSig = sig
    ns.Fire("PATH")
end

ns.On("TRAVEL", function()
    if T() and T().Goal() then reached = false end
    Refresh()
end)
ns.On("TRAVEL_ARRIVED", function(goal)
    if not goal then return end
    if goal.path == "goal" then reached, at = true, goal.step end
    if not (goal.corpse or goal.quiet) then
        told = { point = { cont = goal.cont, x = goal.x, y = goal.y }, id = goal.step }
    end
end)
-- (une étape de l'objectif faite ou changée sans que tu sois arrivé : « Juste
-- l'entrée », un autre donjon suivi, une quête finie ailleurs. Le trajet vers
-- l'ancienne étape part vers la nouvelle ; Drive garde la pause, le corps, tes
-- étapes et les trajets que tu as lancés toi-même. Depuis la 3.5.0, une étape
-- faite une fois sur place (la quête prise chez son donneur : le trajet s'est
-- arrêté à l'arrivée) lance aussi le trajet vers la suivante ; un trajet que tu
-- as annulé ne repart pas)
function Path.Follow()
    local t = T()
    local goal = t and t.Goal()
    if t and not goal and reached then
        Path.Drive()
        return
    end
    if not (goal and goal.path == "goal") then return end
    local step = ns.Goals and ns.Goals.Call("Current")
    if not (type(step) == "table" and step.point) or Same(goal, step.point) then return end
    Path.Drive()
end
ns.On("GOAL_STEPS", function()
    Refresh()
    Path.Follow()
end)
-- (un nouvel objectif : ton chemin se vide (un geste du joueur), puis son
-- chemin, et le trajet y va tout de suite : choisir, c'est partir)
ns.On("GOAL", function(_, from)
    OnNewGoal(from)
    paused, reached, at, told = false, false, nil, nil
    Refresh()
    Path.Drive()
    -- (le trajet vers une étape de l'ancien objectif : Drive l'a remplacé par
    -- celui du nouveau ; sans étape (quêtes libres, aucun), il s'arrête)
    local t = T()
    local goal = t and t.Goal()
    if from and goal and goal.path == "goal" then
        local step = ns.Goals and ns.Goals.Call("Current")
        if not (type(step) == "table" and step.point and Same(goal, step.point)) then t.Cancel(false) end
    end
end)
