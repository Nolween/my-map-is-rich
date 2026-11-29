-- Le module Guide de My Map Is Rich : chargé après ses fichiers, il s'inscrit
-- auprès du cœur (MyMapIsRich/Plus/Modules.lua) avec ce qu'il lui offre :
--   Show, Hide, Toggle   son panneau sur la carte (Panel.lua)
--   Command(sub)         /mmir guide [pourquoi | sonde]
--   MapButton            son bouton en haut à droite de la carte (UI/MapChrome.lua)
--   HudButton            son bouton dans le panneau de trajet (UI/RouteHud.lua) :
--                        le Guide en fenêtre sur le côté de l'écran, en jeu
--   Wheel                son action dans la roue des actions, View (UI/ActionBar.lua)
-- Décoché dans la liste des AddOns, rien de tout cela n'est là.
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not (ns and ns.Modules) then return end
local L = ns.L

local GP, S, Plan = mod.Panel, mod.Suggest, mod.Plan
local ICON = "Interface\\Icons\\Ability_Hunter_Pathfinding"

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

local function Command(sub)
    if sub == "pourquoi" or sub == "why" then
        S.Explain()
    elseif sub == "sonde" or sub == "probe" then
        Probe()
    else
        GP.Toggle()
    end
end

ns.Modules.Register("guide", {
    Show = function() GP.Show() end,
    Hide = function() GP.Hide() end,
    Toggle = function() GP.Toggle() end,
    Command = Command,
    MapButton = { texture = ICON, title = L.GUIDE_TITLE, tip = L.GUIDE_BUTTON_TIP, onClick = function() GP.Toggle() end },
    -- (le bouton du panneau de trajet, en jeu : le Guide en fenêtre sur le côté de l'écran ; UI/RouteHud.lua)
    HudButton = { texture = ICON, title = L.GUIDE_TITLE, tip = L.GUIDE_HUD_TIP, onClick = function() GP.Toggle() end },
    Wheel = { "ACT_GUIDE", "ACT_GUIDE_TIP", ICON, function() GP.Show() end },
})
