-- Le module Récolte s'inscrit auprès du cœur (Plus/Modules.lua), chargé après
-- ses fichiers. Ce n'est pas un objectif : un calque de la carte et de la
-- minimap (GatherLayer.lua, GatherMinimap.lua), et ce que l'objectif Métiers
-- lit des métiers de récolte (ns.Gathering, Gathering.lua). Le cœur ne
-- l'appelle que par ns.Gathering, ns.Map.GatherLayer, ou
-- ns.Modules.Enabled("gather").
local _, root = ...
local ns = root.Plus
if not (ns and ns.Modules) then return end
ns.Modules.Register("gather", {})
