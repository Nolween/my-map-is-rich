-- Le chemin (1.9.0, le moteur de la 2.0) : la liste d'étapes que suit le
-- trajet, lue par le calque Chemin (Layers/Path.lua) et l'onglet Chemin
-- d'Aller à… (UI/Places.lua). Dans l'ordre :
--   1. le trajet en cours, s'il n'est pas celui d'une étape de l'objectif
--      (tu l'as lancé toi-même, ou c'est une de tes étapes) ;
--   2. tes étapes, celles que tu as ajoutées (View, Ctrl+clic, « Au chemin ») :
--      la file du trajet (Travel/Guide.lua : T.Queue), gardée par personnage
--      comme avant ;
--   3. les étapes de ton objectif (Goals/Goals.lua), à partir de celle en cours.
-- Tes étapes passent d'abord, et restent quand l'objectif change.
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

local function T() return ns.Travel end
local paused = false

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

function Path.Steps()
    if cache then return cache end
    local list = {}
    local t = T()
    if t then
        local goal = t.Goal()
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
    if paused and not force then return end
    local goal = t.Goal()
    if goal then
        if goal.corpse or goal.path == "hand" then return end
        if goal.path ~= "goal" and not force then return end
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
    local dest = t.Copy(step.point)
    dest.name = dest.name or step.label
    dest.path = "goal"
    t.Go(dest, true)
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

-- (la liste a changé : on ne prévient que si les étapes ont vraiment bougé,
-- pas à chaque nouvelle du trajet)
local function Refresh()
    cache = nil
    local parts = {}
    for i, s in ipairs(Path.Steps()) do
        local p = s.point
        parts[i] = (s.source or "") .. ":" .. (s.kind or "") .. ":" .. tostring(p.x) .. ":" .. tostring(p.y)
            .. ((s.current and "*") or "")
    end
    local sig = table.concat(parts, "|")
    if sig == lastSig then return end
    lastSig = sig
    ns.Fire("PATH")
end

ns.On("TRAVEL", Refresh)
ns.On("GOAL_STEPS", Refresh)
-- (un nouvel objectif : son chemin, et le trajet y va s'il ne suit rien d'autre)
ns.On("GOAL", function()
    Refresh()
    Path.Drive()
end)
