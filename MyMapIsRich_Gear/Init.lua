-- Le module Équipement de My Map Is Rich (3.0.0) : chargé le premier (son .toc).
-- Ses fichiers viennent du cœur et commencent, comme là-bas, par
-- « local _, root = ... ; local ns = root.Plus » : root est ici l'espace du
-- module, et on y pose Plus, l'espace de noms du cœur (le global MyMapIsRich,
-- posé par Plus/Init.lua du cœur, dont le module dépend : ## Dependencies).
local _, mod = ...
mod.Plus = MyMapIsRich and MyMapIsRich.Plus
