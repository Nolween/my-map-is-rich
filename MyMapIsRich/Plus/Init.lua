-- Le début de My Map Is Rich : chargé le premier (le .toc).
--
-- L'espace de noms de l'addon (root, le « ... » de chaque fichier) ne porte
-- plus que les données de la carte (root.MapPlaces, root.MapFlights... :
-- Data/Map/) et Plus, tout le code de l'addon (root.Plus). Chaque fichier de
-- Plus commence par « local _, root = ... ; local ns = root.Plus ». Plus lit
-- les données par ns.Map.Data seulement (Map/Data.lua).
-- (Le nom « Plus » vient de la moitié reprise d'OpenMap On Gamepad ; depuis la
-- 1.0.0, il n'y a plus de code d'OpenMap à côté.)
local ADDON, root = ...
root.Plus = root.Plus or {}

-- Le chemin des textures de la carte (Media/Map/), dont les données ont
-- besoin dès leur chargement (Data/Map/CaveMinimap.lua, DungeonMinimap.lua)
root.Media = { path = "Interface\\AddOns\\" .. ADDON .. "\\Media\\" }
root.Media.tex = root.Media.path .. "Map\\"

-- (accès global : _G.MyMapIsRich.Plus, lu par My Gamepad Is Rich, débogage)
_G.MyMapIsRich = root

-- Les objets du jeu (ns.Item). Le client de Forever du 5 décembre 2026 n'a
-- plus les fonctions globales GetItemInfo, GetItemCount... : seulement leurs
-- jumelles de C_Item. Chaque appel prend celle de C_Item, sinon l'ancienne
-- globale si le client l'a encore ; sans l'une ni l'autre, rien (nil).
-- Jamais de global du jeu remplacé (GetItemInfo = ...) : le code de Blizzard
-- qui l'appelle tournerait au nom de l'addon. Chaque fichier qui s'en sert
-- les prend en local en tête (local GetItemInfo = ns.Item.Info).
local function ItemApi(new, old)
    return function(item, ...)
        if item == nil then return end
        local f = C_Item and C_Item[new]
        if type(f) ~= "function" then f = _G[old] end
        if type(f) == "function" then return f(item, ...) end
    end
end
root.Plus.Item = {
    Info = ItemApi("GetItemInfo", "GetItemInfo"),
    Count = ItemApi("GetItemCount", "GetItemCount"),
    Icon = ItemApi("GetItemIconByID", "GetItemIcon"),
    Stats = ItemApi("GetItemStats", "GetItemStats"),
}
