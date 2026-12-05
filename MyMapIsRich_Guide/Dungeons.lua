-- Le Guide de My Map Is Rich (module MyMapIsRich_Guide) : l'onglet Donjons.
-- Ce qu'il montre est dans le cœur depuis la 1.15.0 (Plus/Goals/DungeonData.lua,
-- ns.DungeonPlan : la liste des donjons, leurs quêtes, la feuille de route d'une
-- quête), pour l'objectif Donjon qui marche le module décoché ; Panel.lua le
-- dessine par mod.Dungeons, le même.
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not ns then return end

mod.Dungeons = ns.DungeonPlan
