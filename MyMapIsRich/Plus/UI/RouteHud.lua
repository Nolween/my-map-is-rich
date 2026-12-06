-- Les durées et les distances écrites, pour tout l'addon (le suivi, la
-- Boussole, les écrans d'objectif, les lieux, la fiche d'un point…).
-- Le fichier gardait autrefois le panneau de trajet (1.12.1, maquette
-- « Trajet-Hud »), retiré après la 2.3.4 : la Boussole et le suivi disent déjà
-- le trajet. Le nom ns.RouteHud reste, appelé à une trentaine d'endroits.
local _, root = ...
local ns = root.Plus
local L = ns.L

local H = {}
ns.RouteHud = H

-- Une durée lisible : « 4 min 40 », « 1 h 05 », « 38 s »
function H.Duration(secs)
    secs = math.max(0, math.floor((secs or 0) + 0.5))
    if secs >= 3600 then return L.TIME_H_MIN:format(math.floor(secs / 3600), math.floor(secs % 3600 / 60)) end
    if secs >= 60 then return L.TIME_MIN_SEC:format(math.floor(secs / 60), secs % 60) end
    return L.TIME_SEC:format(secs)
end

-- Une distance (donnée en yards, l'unité du jeu), comme le réglage
-- « Distances » (onglet Réglages) : « 380 yd », « 1 240 yd », ou en mètres,
-- « 347 m », « 1,1 km » (le kilomètre au-delà de 1 000 m, au dixième). Toutes
-- les distances de l'addon passent par ici : le suivi, la Boussole, la liste
-- des quêtes de la carte, les lieux
local METER = 0.9144            -- m par yard
function H.Yards(d)
    d = d or 0
    if ns.db and ns.db.options and ns.db.options.distances == "meters" then
        local m = math.floor(d * METER + 0.5)
        if m < 1000 then return L.HUD_METERS:format(tostring(m)) end
        local tenths = math.floor(m / 100 + 0.5)
        return L.HUD_KM:format(math.floor(tenths / 10), tenths % 10)
    end
    d = math.floor(d + 0.5)
    local s = tostring(d)
    if d >= 1000 then s = ("%d %03d"):format(math.floor(d / 1000), d % 1000) end
    return L.HUD_YARDS:format(s)
end
