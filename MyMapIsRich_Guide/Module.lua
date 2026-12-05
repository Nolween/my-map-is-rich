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
--   Button               l'icône, le nom et l'info-bulle du Guide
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
local function SetGuide(on, focus)
    local G = ns.Goals
    if G then
        if on and G.Active() == "free" then G.Set("level") end
        if not on then G.Set("free") end
    end
    local QP = ns.QuestPanel
    if QP and QP.ShowBody then QP.ShowBody(focus) end
end

local function Toggle()
    local G = ns.Goals
    SetGuide(not (G and G.Active() ~= "free"), true)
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

local function Step(s, i, at)
    return { kind = s.kind, label = s.label, point = s.point, index = i, current = i == at, quests = s.quests,
        secs = s.secs }
end

local Goal = {
    label = "GOAL_LEVEL",
    color = { 1, 0.82, 0 },
    -- (1.13.0 : Tes objectifs ; la flèche, ses réglages dans l'onglet Guide de /mmir)
    glyph = "arrow",
    settings = "guide",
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
    Skip = function() C.Skip() end,
    Go = function(i) C.Jump(i) end,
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
    -- (1.12.0 : le nom du circuit ; le titre du suivi)
    Title = function()
        local c = C.Active()
        return c and c.title or nil
    end,
    -- (1.12.0 : le temps qu'il reste au circuit, en secondes ; le suivi, « La suite »)
    Remaining = function()
        if C.Active() then return C.Remaining() end
    end,
    -- (1.12.0 : le niveau suivant, et l'étape où il vient : l'XP des quêtes
    -- rendues d'ici là, au niveau d'aujourd'hui ; le suivi, sous sa barre d'XP)
    LevelAt = function()
        local c = C.Active()
        local Db = ns.Quests and ns.Quests.Db
        if not (c and Db and UnitXP and UnitXPMax) then return end
        local need = (UnitXPMax("player") or 0) - (UnitXP("player") or 0)
        if need <= 0 then return end
        local level = UnitLevel and UnitLevel("player") or 1
        local sum = 0
        for i = c.at, #c.stops do
            local s = c.stops[i]
            if s.kind == "turnin" then
                for _, id in ipairs(s.quests or {}) do sum = sum + (Db.XP(id, level) or 0) end
                if sum >= need then return level + 1, i end
            end
        end
    end,
    -- (1.12.0 : la zone de la dernière étape, si le circuit en change ; « Ensuite »)
    NextZone = function()
        local c = C.Active()
        local last = c and c.stops[#c.stops]
        local Pl = ns.TravelPlanner
        if not (last and last.point and Pl) then return end
        local here = Pl.PlayerPoint and Pl.PlayerPoint()
        local zone = Pl.ZoneName(last.point)
        if zone and here and zone ~= Pl.ZoneName(here) then return zone end
    end,
}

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
    Body = { Attach = GP.Attach, Detach = GP.Detach, Shown = GP.Shown, First = GP.First, Count = GP.Count,
        SetTab = GP.SetTab, Tab = GP.Tab },
    Button = { texture = ICON, title = L.GUIDE_TITLE, short = L.GUIDE_TAB, tip = L.GUIDE_BUTTON_TIP },
    Wheel = { "ACT_GUIDE", "ACT_GUIDE_TIP", ICON, function() SetGuide(true, true) end },
    Goal = Goal,
})
