-- Le calque Chemin (1.9.0) : les étapes de ton chemin (Path/Path.lua) sur la
-- carte, numérotées dans l'ordre où le trajet les suit, reliées par un trait.
-- Tes étapes en blanc, celles de ton objectif à sa couleur (l'or du Guide).
-- Le trajet en cours, lui, a déjà son tracé (Travel/Route.lua) : une étape
-- lancée à la main hors du chemin n'est pas redessinée ici.
-- Allumé d'office ; le rail des calques l'éteint (UI/Layers.lua, réglage
-- pathShown). Ses icônes ne prennent ni la souris ni le A : la carte et ses
-- vraies icônes restent dessous.
local _, root = ...
local ns = root.Plus

local Settings = ns.Map.Settings
Settings.Own("pathShown", true)          -- le calque Chemin montré (le rail des calques)

local DOT = { atlas = "WhiteCircle-RaidBlips", texture = "Interface\\Buttons\\WHITE8X8", size = 18 }
local HAND = { 0.95, 0.93, 0.88 }        -- tes étapes
local GOLD = { 1, 0.82, 0 }              -- (un objectif sans couleur)
local MAX = 40

local set

local function Shown() return Settings.Get("pathShown") ~= false end

local function UV(point)
    if point.u and point.v then return point.u, point.v end
    local Pl = ns.TravelPlanner
    if Pl and Pl.UV then return Pl.UV(point) end
end

local function ColorOf(step)
    if step.source == "hand" or step.source == "travel" then return HAND end
    local p = ns.Goals and ns.Goals.Get(step.source)
    return p and p.color or GOLD
end

local function Line(u1, v1, u2, v2, c)
    local P = ns.Map.Pins
    local edge = P.Line(set, u1, v1, u2, v2, 3.4, 0.12, 0.08, 0.03, 0.75)
    local core = P.Line(set, u1, v1, u2, v2, 1.8, c[1], c[2], c[3], 0.9)
    if edge then edge:SetDrawLayer("ARTWORK", 0) end
    if core then core:SetDrawLayer("ARTWORK", 1) end
end

local function Number(pin, n)
    if not pin.pathNum then
        pin.pathNum = pin:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pin.pathNum:SetPoint("CENTER", 0, 0)
        pin.pathNum:SetShadowOffset(1, -1)
    end
    pin.pathNum:SetText(n)
    pin.pathNum:Show()
end

local function Redraw()
    if not set then return end
    local P = ns.Map.Pins
    P.Clear(set)
    if Shown() and ns.Path then
        local prev, n = nil, 0
        for _, step in ipairs(ns.Path.Steps()) do
            if n >= MAX then break end
            -- (le trajet lancé à la main hors du chemin : son tracé suffit)
            if step.source ~= "travel" and step.point then
                local u, v = UV(step.point)
                if u then
                    n = n + 1
                    local c = ColorOf(step)
                    if prev and prev.cont == step.point.cont then Line(prev.u, prev.v, u, v, c) end
                    local pin = P.Add(set, u, v, DOT)
                    if pin then
                        pin.Icon:SetVertexColor(c[1], c[2], c[3], 1)
                        pin:EnableMouse(false)
                        pin.openmapNoPress = true
                        Number(pin, n)
                    end
                    prev = { u = u, v = v, cont = step.point.cont }
                end
            end
        end
    end
    P.SetOn(set, Shown())
end

ns.On("MAP_BUILT", function()
    -- (au-dessus du tracé du trajet, sous les épingles et la plume)
    set = ns.Map.Pins.Set("path", 0, 2)
    Redraw()
end)
ns.On("PATH", Redraw)
ns.On("MAP_REFRESH", Redraw)
ns.On("MAP_SHOW", function() C_Timer.After(0, Redraw) end)
