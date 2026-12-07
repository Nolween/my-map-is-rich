-- Le calque Récolte (2.2.1, maquettes « Carte-Calques » et « Carte-Objectifs ») :
-- les filons et les plantes de tes métiers de récolte, sur la carte, quand
-- l'objectif Métiers est actif ; les 150 plus proches de toi seulement (tout le
-- monde, c'était des milliers d'icônes : la carte ramait). Chaque icône a ta couleur : orange (un point
-- sûr), jaune, vert ; rouge, trop haut pour toi (montré seulement si
-- « seulement ceux de ton niveau » est décoché) ; les gris ne sont pas montrés.
-- Les nœuds et leur niveau : Goals/Gathering.lua. Ses réglages : gatherShown
-- (le calque), gatherMining, gatherHerbs, gatherMyLevel (ses détails, le rail
-- des calques : UI/Layers.lua). Rien n'est accroché au jeu.
local _, root = ...
local ns = root.Plus
local L = ns.L

local GL = {}
ns.Map.GatherLayer = GL

local Settings = ns.Map.Settings
Settings.Own("gatherShown", true)
Settings.Own("gatherMining", true)
Settings.Own("gatherHerbs", true)
Settings.Own("gatherMyLevel", true)

local LOOKS = { [186] = "Interface\\Icons\\Trade_Mining", [182] = "Interface\\Icons\\Trade_Herbalism" }
local COLORS = { [-1] = { 1, 0.3, 0.3 }, [0] = { 1, 0.6, 0.3 }, [1] = { 1, 1, 0.3 }, [2] = { 0.4, 0.9, 0.4 } }
local SIZE = 14
local MAX_PINS = 150

local set

local function On(key) return Settings.Get(key) ~= false end

-- Le calque est-il à l'œuvre : allumé, et l'objectif Métiers actif
function GL.Active()
    return On("gatherShown") and ns.Goals ~= nil and ns.Goals.Active() == "craft" and ns.Gathering ~= nil
end

local function Enter(pin)
    local d = pin.gather
    if not d then return end
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(d.name or "", 1, 0.82, 0)
    GameTooltip:AddLine(L.GATHER_TIP:format(d.req), 1, 1, 1)
    GameTooltip:Show()
end

local function Redraw()
    if not set then return end
    local P = ns.Map.Pins
    P.Clear(set)
    local Pl = ns.TravelPlanner
    local here = Pl and Pl.PlayerPoint()
    local hu, hv
    if here and Pl.UV then hu, hv = Pl.UV(here) end
    if GL.Active() and hu then
        local GA = ns.Gathering
        local db = ns.Quests and ns.Quests.Db
        local myLevel = On("gatherMyLevel")
        local want = { [GA.MINING] = On("gatherMining"), [GA.HERBALISM] = On("gatherHerbs") }
        -- (les points à ta portée, puis les plus proches de toi seulement)
        local spots = {}
        for id, n in pairs(GA.Nodes()) do
            local color = want[n.prof] and GA.Color(n.prof, n.req)
            if color and color < 3 and (color >= 0 or not myLevel) then
                for _, p in ipairs(db and db.Places(-id) or {}) do
                    if not p.inside then
                        spots[#spots + 1] = { id = id, n = n, color = color, u = p[1], v = p[2],
                            d = (p[1] - hu) ^ 2 + (p[2] - hv) ^ 2 }
                    end
                end
            end
        end
        table.sort(spots, function(a, b) return a.d < b.d end)
        for i = 1, math.min(MAX_PINS, #spots) do
            local x = spots[i]
            local c = COLORS[x.color]
            local pin = P.Add(set, x.u, x.v, { texture = LOOKS[x.n.prof], size = SIZE, color = { c[1], c[2], c[3], 1 } })
            if pin then
                pin.gather = { name = db and db.Name(-x.id), req = x.n.req }
                pin:SetScript("OnEnter", Enter)
                pin:SetScript("OnLeave", GameTooltip_Hide)
                pin.openmapNoPress = true
            end
        end
    end
    P.SetOn(set, GL.Active())
end
GL.Refresh = Redraw

ns.On("MAP_BUILT", function()
    -- (de près seulement : des centaines de filons par continent)
    set = ns.Map.Pins.Set("gather", 3, 2)
    Redraw()
end)
-- (regroupé : ton sac et tes points changent souvent en récoltant)
local soon = false
local function Soon()
    if soon then return end
    soon = true
    C_Timer.After(0.5, function()
        soon = false
        Redraw()
    end)
end
ns.On("MAP_REFRESH", Soon)
ns.On("GOAL", Soon)
ns.On("CRAFTS", function() if ns.MapShown() then Soon() end end)
ns.On("MAP_SHOW", function() C_Timer.After(0, ns.Timing("Gathering.Redraw", Redraw)) end)
