-- Le module Guide de My Map Is Rich : chargé après ses fichiers, il s'inscrit
-- auprès du cœur (MyMapIsRich/Plus/Modules.lua) avec ce qu'il lui offre :
--   Show, Hide, Toggle   le Guide, ou les quêtes : depuis la 1.10.0, c'est
--                        l'objectif (Plus/Goals/Goals.lua) qui le décide ; Show
--                        prend la montée guidée, Hide les quêtes libres
--   Command(sub)         /mmir guide [pourquoi | sonde]
--   Body                 son contenu (Panel.lua), que le cœur loge dans le
--                        panneau de droite de la carte (UI/QuestPanel.lua) ou
--                        dans le suivi des quêtes (UI/Tracker.lua) quand
--                        l'objectif n'est pas « quêtes libres » (Count : le
--                        nombre de ses propositions ; SetTab : l'onglet montré)
--   Wheel                son action dans la roue des actions, View (UI/ActionBar.lua)
--   Goal                 l'objectif « Niveau · montée guidée » (Plus/Goals/Goals.lua) :
--                        le circuit en cours, en étapes du chemin (1.9.0)
-- Décoché dans la liste des AddOns, rien de tout cela n'est là.
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not (ns and ns.Modules) then return end
local L = ns.L

local GP, S, Plan = mod.Panel, mod.Suggest, mod.Plan
local ICON = "Interface\\Icons\\Ability_Hunter_Pathfinding"

-- (le Guide montré : la montée guidée, sauf si l'objectif le montre déjà ;
-- les quêtes : les quêtes libres. Puis le panneau de la carte, la manette y
-- entre : UI/QuestPanel.lua)
-- (décision du joueur, 6 décembre : depuis n'importe quel objectif, le Guide
-- passe en montée guidée, et le dit ; avant, depuis Métiers, Donjon, Raid,
-- Équipement ou Aucun, il passait en quêtes libres)
local function SetGuide(on, focus)
    local G = ns.Goals
    if G then
        local want = on and "level" or "free"
        if G.Active() ~= want then
            G.Set(want)
            if G.Active() == want then ns.Print(L.GOAL_NOW:format(G.Name(want))) end
        end
    end
    -- (la carte fermée : la discussion dit de l'ouvrir, le Guide s'y montre.
    -- Jamais ToggleWorldMap depuis l'addon : UI/MapOpener.lua du cœur)
    if on and focus and not ns.MapShown() and ns.MapOpener then ns.MapOpener.After(nil) end
    local QP = ns.QuestPanel
    if QP and QP.ShowBody then QP.ShowBody(focus) end
end

-- /mmir guide : la montée guidée ; déjà en montée guidée, les quêtes libres
local function Toggle()
    local G = ns.Goals
    SetGuide(not (G and G.Active() == "level"), true)
end

-- /mmir guide sonde : la route et ce qui la fait
local function Probe()
    local lo, hi = Plan.Window()
    ns.Print(L.GUIDE_PROBE_HEAD:format(UnitLevel("player") or 1, lo, hi, Plan.HereZone() or 0))
    Plan.Route(function(route)
        for i, step in ipairs(route) do
            ns.Print("  %d. %s %s-%s (%d) %s", i, S.ZoneName(step.zone), S.Decimal(step.from), S.Decimal(step.to),
                step.n, step.alt and ("/ " .. S.ZoneName(step.alt)) or "")
        end
        if #route == 0 then ns.Print("  " .. L.GUIDE_ROUTE_NONE) end
    end)
end

-- L'objectif « Niveau · montée guidée » du cœur (Plus/Goals/Goals.lua) : le
-- circuit en cours, ses étapes à partir de celle en cours (1.9.0) ; sans
-- circuit, pas d'étapes : le Guide propose quoi faire (1.10.0)
local C = mod.Circuit

-- (2.6.1 : who, le PNJ quand la phrase ne le dit pas : la Boussole l'écrit
-- devant le lieu)
local function Step(s, i, at)
    return { kind = s.kind, label = s.label, point = s.point, index = i, current = i == at, quests = s.quests,
        secs = s.secs, who = C.Who(s) }
end

local Goal = {
    label = "GOAL_LEVEL",
    color = { 1, 0.82, 0 },
    -- (1.13.0 : Tes objectifs ; la flèche, ses réglages dans Réglages › Objectifs de /mmir)
    glyph = "arrow",
    settings = "guide",
    -- (1.14.0 : « Régler › » ouvre l'écran Niveau, Level.lua)
    OpenSettings = function() mod.Level.Open("level") end,
    -- (son état : la zone de l'étape en cours et sa place, ou le Guide qui propose)
    Status = function()
        local c = C.Active()
        local s = c and c.stops[c.at]
        if not s then return L.GOAL_ST_LEVEL_IDLE end
        local Pl = ns.TravelPlanner
        local zone = s.point and Pl and Pl.ZoneName(s.point)
        if zone then return L.GOAL_ST_LEVEL:format(zone, c.at, #c.stops) end
        return L.GOAL_ST_LEVEL_STEP:format(c.at, #c.stops)
    end,
    Available = function() return true end,
    Steps = function()
        local c, out = C.Active(), {}
        if not c then return out end
        for i = c.at, #c.stops do
            local s = c.stops[i]
            if s.point then out[#out + 1] = Step(s, i, c.at) end
        end
        return out
    end,
    Current = function()
        local c = C.Active()
        local s = c and c.stops[c.at]
        return s and Step(s, c.at, c.at) or nil
    end,
    -- (2.6.0, choisir = partir : sans circuit, la première proposition du
    -- Guide, si elle est prête ; la choisir la lance)
    Preview = function()
        if C.Active() then return nil end
        local r = mod.Suggest.Ready()
        local c = r and r.cards and r.cards[1]
        return c and c.title or nil
    end,
    Begin = function()
        if C.Active() then return end
        local r = mod.Suggest.Ready()
        local c = r and r.cards and r.cards[1]
        if c then C.Start(C.Build(c)) end
    end,
    -- (2.6.2, demandé par le joueur : la montée guidée montre des quêtes, dans
    -- l'ordre du Guide, comme les quêtes libres ; le suivi et « Ta route » le
    -- lisent) Les quêtes du circuit à partir de l'étape en cours :
    -- { { id, state, at, current, point, ref, secs } }. state : "take" (pas
    -- encore prise : chez ref, au point), "log" (au journal), "turnin" (finie,
    -- à rendre). at : l'étape qui la concerne maintenant (la prendre, un
    -- objectif pas fini, la rendre) ; l'ordre est le leur
    Quests = function()
        local c, out = C.Active(), {}
        if not c then return out end
        local Log = ns.Quests.Log
        local inLog = Log.Quests()
        local seen, first = {}, {}
        for i = c.at, #c.stops do
            local s = c.stops[i]
            for _, id in ipairs(s.quests or {}) do
                if not seen[id] then
                    first[id] = first[id] or s
                    local lq = inLog[id]
                    local state
                    if not lq then
                        -- (2.6.3 : pas une élite que le joueur a écartée ; 3.3.1 : ni une
                        -- quête que son donneur ne propose pas, C.Denied)
                        local eliteOut = ns.Quests.Offers.EliteOut
                        if s.kind == "take" and not Log.Done(id) and not (eliteOut and eliteOut(id))
                            and not C.Denied(id, s.ref) then state = "take" end
                    elseif lq.complete then
                        if s.kind == "turnin" then state = "turnin" end
                    elseif s.kind == "turnin" or (s.kind ~= "take" and not C.StopFinished(s)) then
                        state = "log"
                    end
                    if state then
                        seen[id] = true
                        out[#out + 1] = { id = id, state = state, at = i, current = i == c.at, point = s.point,
                            ref = s.ref, secs = s.secs }
                    end
                end
            end
        end
        -- (une quête du journal que rien d'autre ne place : au bout, au point de
        -- sa première étape ; dans l'ordre des id, pour ne pas sauter d'une fois à l'autre)
        local rest = {}
        for id in pairs(first) do
            if not seen[id] and inLog[id] then rest[#rest + 1] = id end
        end
        table.sort(rest)
        for _, id in ipairs(rest) do
            local s = first[id]
            out[#out + 1] = { id = id, state = inLog[id].complete and "turnin" or "log", at = c.at, current = false,
                point = s.point, ref = s.ref, secs = s.secs }
        end
        return out
    end,
    Skip = function() C.Skip() end,
    Go = function(i) C.Jump(i) end,
    -- (1.13.1 : arrêter le circuit, le menu de « Ta route »)
    Stop = function() C.Stop() end,
    -- (1.11.1 : ce qu'il reste à faire à l'étape en cours, { { text, done, ready } } ; le suivi des quêtes)
    Progress = function()
        local c = C.Active()
        local s = c and c.stops[c.at]
        return s and C.Progress(s) or {}
    end,
    -- (sa place : l'étape en cours, le nombre d'étapes)
    Place = function()
        local c = C.Active()
        if c then return c.at, #c.stops end
    end,
    -- (1.13.1 : les dernières étapes faites, n au plus, pour « Ta route » :
    -- UI/PathView.lua ; la forme de Steps, done = true)
    History = function(n)
        local c, out = C.Active(), {}
        if not c then return out end
        for i = math.max(1, c.at - (n or 2)), c.at - 1 do
            local s = c.stops[i]
            if s and s.point then
                local st = Step(s, i, c.at)
                st.done = true
                out[#out + 1] = st
            end
        end
        return out
    end,
    -- (1.13.1 : d'une étape du circuit, son compte à droite (« 4 / 15 »,
    -- « 2 quêtes ») et sa raison, « Pourquoi » ; nil si rien à dire)
    StepInfo = function(i)
        local c = C.Active()
        local s = c and c.stops[i]
        if not s then return nil end
        local nq = #(s.quests or {})
        local count
        if s.kind == "turnin" or s.kind == "take" then
            if nq > 1 then count = L.PATH_N_QUESTS:format(nq) end
        else
            for _, l in ipairs(C.Progress(s)) do
                if not l.done then
                    local a, b = tostring(l.text or ""):match("(%d+)%s*/%s*(%d+)")
                    if a then count = a .. " / " .. b end
                    break
                end
            end
        end
        local why
        local lvl, at = nil, nil
        if s.kind == "turnin" then
            -- (le niveau d'après : l'XP des quêtes rendues d'ici là, Goal.LevelAt)
            local Db = ns.Quests and ns.Quests.Db
            local need = UnitXPMax and UnitXP and (UnitXPMax("player") or 0) - (UnitXP("player") or 0) or 0
            local level = UnitLevel and UnitLevel("player") or 1
            local sum = 0
            if Db and need > 0 then
                for k = c.at, i do
                    local t = c.stops[k]
                    if t and t.kind == "turnin" then
                        for _, id in ipairs(t.quests or {}) do sum = sum + (Db.XP(id, level) or 0) end
                    end
                    if sum >= need and not at then lvl, at = level + 1, k end
                end
            end
            if at == i then
                why = L.PATH_WHY_LEVEL:format(lvl)
            elseif nq > 1 then
                why = L.PATH_WHY_TURNIN:format(nq)
            end
        elseif s.kind == "take" then
            if nq > 1 then why = L.PATH_WHY_TAKE:format(nq) end
        elseif nq > 1 then
            why = L.PATH_WHY_SAME:format(nq)
        end
        return { count = count, why = why, quests = s.quests }
    end,
    -- (1.12.0 : le nom du circuit ; le titre du suivi. 2.6.1 : ce qu'il fait,
    -- « Préparer Maraudon », « Quêtes · Désolace », plutôt qu'un nom seul)
    Title = function()
        local c = C.Active()
        if not (c and c.title) then return nil end
        if c.kind == "dungeon" then return L.GUIDE_TITLE_DUNGEON:format(c.title) end
        if c.zone and c.kind ~= "road" then return L.GUIDE_TITLE_ZONE:format(c.title) end
        return c.title
    end,
    -- (2.6.1 : pourquoi l'étape en cours, une phrase ; le suivi l'écrit sous la Boussole)
    Why = function()
        local c = C.Active()
        if c then return C.Why(c, c.at) end
    end,
    -- (1.12.0 : le temps qu'il reste au circuit, en secondes ; le suivi, « La suite »)
    Remaining = function()
        if C.Active() then return C.Remaining() end
    end,
    -- (1.12.0 : le niveau suivant, et l'étape où il vient : l'XP des quêtes
    -- rendues d'ici là, au niveau d'aujourd'hui ; le suivi, sous sa barre d'XP)
    LevelAt = function()
        return C.LevelAt(C.Active())
    end,
    -- (« Ensuite » du suivi. 2.6.1 : la zone d'après sur ta route (Plan.lua),
    -- avec les niveaux que tu y feras, comme la maquette « Suivi » ; la route
    -- pas encore calculée, la zone de la dernière étape, si le circuit en change)
    NextZone = function()
        local c = C.Active()
        if not c then return end
        local route = Plan.Route()
        if type(route) == "table" then
            local hereZone = Plan.HereZone()
            for _, st in ipairs(route) do
                if st.zone ~= c.zone and st.zone ~= hereZone then
                    local from, to = math.floor(st.from or 0), math.floor(st.to or 0)
                    if to > from then return L.GUIDE_THEN_ZONE:format(S.ZoneName(st.zone), from, to) end
                    return S.ZoneName(st.zone) .. ", " .. L.TRACKER_LEVEL_N:format(from)
                end
            end
        end
        local last = c.stops[#c.stops]
        local Pl = ns.TravelPlanner
        if not (last and last.point and Pl) then return end
        local here = Pl.PlayerPoint and Pl.PlayerPoint()
        local zone = Pl.ZoneName(last.point)
        if zone and here and zone ~= Pl.ZoneName(here) then return zone end
    end,
}
-- (la Complétion des quêtes, Complete.lua, en reprend les étapes pour son circuit)
mod.LevelGoal = Goal

local function Command(sub)
    if sub == "pourquoi" or sub == "why" then
        S.Explain()
    elseif sub == "sonde" or sub == "probe" then
        Probe()
    else
        Toggle()
    end
end

ns.Modules.Register("guide", {
    Show = function() SetGuide(true, true) end,
    Hide = function() SetGuide(false) end,
    Toggle = Toggle,
    Command = Command,
    -- (1.14.0 : l'écran Niveau, pour l'objectif Quêtes libres du cœur)
    OpenLevel = function(key) mod.Level.Open(key) end,
    Body = { Attach = GP.Attach, Detach = GP.Detach, Shown = GP.Shown, First = GP.First, Count = GP.Count,
        SetTab = GP.SetTab, Tab = GP.Tab },
    Wheel = { "ACT_GUIDE", "ACT_GUIDE_TIP", ICON, function() SetGuide(true, true) end },
    Goal = Goal,
})
