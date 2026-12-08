-- Les raccourcis du jeu (Raccourcis > My Map Is Rich, Bindings.xml) : me
-- localiser, poser une épingle, la liste des épingles, la plume, les
-- réglages de la carte. La carte fermée, ils attendent qu'elle s'ouvre (2.8.1,
-- UI/MapOpener.lua : l'addon ne l'ouvre plus). Depuis la 0.6.0, ils remplacent
-- ceux du menu d'OpenMap (Map/Panel.lua), qui ne répondaient plus sur la
-- carte plein écran.
local _, root = ...
local ns = root.Plus
local L = ns.L

-- (leurs noms dans la liste des raccourcis du jeu ; les globaux que le jeu cherche)
_G.BINDING_NAME_MYMAPISRICH_FIND = L.BINDING_FIND
_G.BINDING_NAME_MYMAPISRICH_PIN = L.BINDING_PIN
_G.BINDING_NAME_MYMAPISRICH_PINS = L.BINDING_PINS
_G.BINDING_NAME_MYMAPISRICH_QUILL = L.BINDING_QUILL
_G.BINDING_NAME_MYMAPISRICH_MENU = L.BINDING_MENU
_G.BINDING_NAME_MYMAPISRICH_GOAL = L.BINDING_GOAL

local ACTIONS = {
    find = function() ns.Map.View.FindMe() end,
    pin = function() ns.Map.MyPins.SetMode(true) end,
    pins = function() ns.Map.MyPins.Toggle(true) end,
    quill = function() ns.Map.Sketch.Toggle(true) end,
}

function _G.MyMapIsRich_Binding(id)
    if not (ns.db and ns.Ready()) or ns.Conflict() then return end
    if id == "menu" then
        ns.Map.Menu.Toggle()
        return
    end
    -- (⇄ Objectif : la fenêtre de l'addon sur Tes objectifs, carte ouverte ou fermée)
    if id == "goal" then
        if ns.GoalPicker then ns.GoalPicker.Toggle() end
        return
    end
    local run = ACTIONS[id]
    if not run then return end
    if ns.MapShown() then
        run()
        return
    end
    -- (la carte fermée : la discussion dit de l'ouvrir, et l'action suit à
    -- son ouverture, dans la minute. Jamais ToggleWorldMap depuis l'addon :
    -- le jeu bloquait ensuite le ciblage à la manette, UI/MapOpener.lua)
    if ns.MapOpener then ns.MapOpener.After(run) end
end
