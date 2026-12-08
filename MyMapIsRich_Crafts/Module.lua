-- Le module Métiers s'inscrit auprès du cœur (Plus/Modules.lua), chargé après
-- ses fichiers. Son objectif s'est déjà inscrit lui-même (ns.Goals.Register),
-- son écran aussi (ns.ObjectiveScreens) : le cœur ne l'appelle que par eux, ou
-- par ns.Modules.Enabled("craft").
local _, root = ...
local ns = root.Plus
if not (ns and ns.Modules) then return end
ns.Modules.Register("craft", {})
