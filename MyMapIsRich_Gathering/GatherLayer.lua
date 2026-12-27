-- Le calque Récolte (2.2.1, maquettes « Carte-Calques » et « Carte-Objectifs ») :
-- les filons, les plantes, les bêtes à dépecer et les bancs de poissons de tes
-- métiers de récolte, sur la carte ; depuis la 2.8.0 quel que soit l'objectif
-- suivi, d'office pour les métiers que tu as (sans le métier, rien), et sur la
-- minimap (MyMapIsRich_Gathering/GatherMinimap.lua). Les 150 plus proches de toi seulement
-- (tout le monde, c'était des milliers d'icônes : la carte ramait), et pas plus
-- de BEAST_SPOTS points pour une même bête. Chaque icône a ta couleur : orange
-- (un point sûr), jaune, vert ; gris, plus rien à gagner, et rouge, trop haut
-- pour toi, selon « Quels points » (GL.Range, 2.8.1) : À ton niveau, Aussi plus
-- bas (les gris en plus, effacés, après les points utiles : GREY_PINS de plus
-- au plus), Tous (les rouges aussi).
-- Les nœuds et leur niveau : MyMapIsRich_Gathering/Gathering.lua. Ses réglages : gatherShown
-- (le calque), gatherMining, gatherHerbs, gatherSkinning, gatherFishing,
-- gatherMyLevel et gatherLow (« Quels points »), gatherMinimap (ses détails, le rail des calques :
-- UI/Layers.lua) ; l'info-bulle de chaque icône (carte et minimap) dit comment les cacher.
-- La minimap a sa case aussi dans Réglages › La minimap, et ne suit pas le calque
-- (2.8.1 : GL.Ready) ; les métiers et « Quels points » valent pour les deux.
-- Rien n'est accroché au jeu.
local _, root = ...
local ns = root.Plus
local L = ns.L
local GetItemInfo = ns.Item.Info

local GL = {}
ns.Map.GatherLayer = GL

local Settings = ns.Map.Settings
Settings.Own("gatherShown", true)
Settings.Own("gatherMining", true)
Settings.Own("gatherHerbs", true)
Settings.Own("gatherSkinning", true)
Settings.Own("gatherFishing", true)
Settings.Own("gatherMyLevel", true)
Settings.Own("gatherLow", false)

GL.LOOKS = { [186] = "Interface\\Icons\\Trade_Mining", [182] = "Interface\\Icons\\Trade_Herbalism",
    [393] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", [356] = "Interface\\Icons\\Trade_Fishing" }
GL.COLORS = { [-1] = { 1, 0.3, 0.3 }, [0] = { 1, 0.6, 0.3 }, [1] = { 1, 1, 0.3 }, [2] = { 0.4, 0.9, 0.4 },
    [3] = { 0.62, 0.62, 0.62 } }
GL.GREY_ALPHA = 0.7             -- (un point gris, plus rien à gagner : effacé)
-- (la case de chaque métier dans les réglages)
GL.KEYS = { [186] = "gatherMining", [182] = "gatherHerbs", [393] = "gatherSkinning", [356] = "gatherFishing" }
local SIZE = 14
local MAX_PINS = 150
local GREY_PINS = 60            -- les gris les plus proches, en plus des points utiles (« Aussi plus bas », « Tous »)
local BEAST_SPOTS = 6

local set
local drawn                     -- le dernier dessin : { u, v (où tu étais), state (State) }
local NEAR = 0.002              -- (le monde, 0..1) : tant que tu n'as pas bougé de plus, les points les plus proches restent les mêmes
local OPEN_AFTER = 0.3          -- s après l'ouverture de la carte : ses premières images d'abord

local function On(key) return Settings.Get(key) ~= false end

-- La récolte peut-elle se montrer (la carte ou la minimap) : hors veille, avec ses données
function GL.Ready()
    return ns.Gathering ~= nil and not (ns.Conflict and ns.Conflict())
end

-- Le calque est-il à l'œuvre : allumé (quel que soit l'objectif, depuis la 2.8.0)
function GL.Active()
    return On("gatherShown") and GL.Ready()
end

-- Les métiers à montrer : { [ligne] = vrai } (leur case cochée ; sans le métier, rien n'est montré)
function GL.Want()
    local want = {}
    for line, key in pairs(GL.KEYS) do want[line] = On(key) end
    return want
end

-- « Quels points » (2.8.1) : "mine" (à ton niveau), "low" (aussi plus bas, les
-- gris), "all" (tous, les rouges aussi). Gardé par deux réglages : gatherMyLevel
-- décoché (l'ancienne case, décochée avant la 2.8.1) vaut Tous ; gatherLow, Aussi plus bas
function GL.Range()
    if not On("gatherMyLevel") then return "all" end
    if Settings.Get("gatherLow") == true then return "low" end
    return "mine"
end
function GL.SetRange(range)
    Settings.Set("gatherMyLevel", range ~= "all")
    Settings.Set("gatherLow", range == "low")
end
-- (les rouges, les gris : à montrer ?)
function GL.Red() return GL.Range() == "all" end
function GL.Grey() return GL.Range() ~= "mine" end

-- L'info-bulle d'une icône (la carte et la minimap) : pin.gather = { ref, req }
function GL.Enter(pin)
    local d = pin.gather
    if not d then return end
    local GA = ns.Gathering
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(GA.Name(d.ref) or "", 1, 0.82, 0)
    if d.req then GameTooltip:AddLine(L.GATHER_TIP:format(d.req), 1, 1, 1) end
    local n = GA.Nodes()[d.ref]
    if n and n.items then
        local lo, hi = tonumber(n.minLevel), tonumber(n.maxLevel)
        local level = lo and (hi and hi > lo and (lo .. "-" .. hi) or tostring(lo)) or "?"
        local names = {}
        for _, it in ipairs(n.items) do
            names[#names + 1] = GetItemInfo(it) or ("#" .. it)
        end
        GameTooltip:AddLine(L.GATHER_TIP_BEAST:format(level, table.concat(names, ", ")), 0.8, 0.8, 0.8, true)
    end
    local r, g, b = ns.UI.RGB("textDim")
    -- (le pistage du jeu de ce métier, connu et pas lancé : avec lui, les vrais points sur la minimap)
    local track = n and GA.TrackHint(n.prof)
    if track then GameTooltip:AddLine(L.GATHER_TIP_TRACK:format(track), r, g, b, true) end
    -- (comment les cacher : le calque Récolte, leur seule place)
    GameTooltip:AddLine(L.GATHER_TIP_HIDE, r, g, b, true)
    GameTooltip:Show()
end

-- Ce dont le dessin dépend, à part ta place : les réglages du calque, tes niveaux
local function State()
    local parts = { GL.Active() and "1" or "0", GL.Range() }
    local skills = ns.Gathering and ns.Gathering.Skills() or {}
    for line, key in pairs(GL.KEYS) do
        parts[#parts + 1] = ("%d:%s:%s"):format(line, On(key) and "1" or "0", tostring(skills[line]))
    end
    table.sort(parts)
    return table.concat(parts, " ")
end

local function Redraw()
    if not set then return end
    drawn = nil
    local P = ns.Map.Pins
    P.Clear(set)
    local Pl = ns.TravelPlanner
    local here = Pl and Pl.PlayerPoint()
    local hu, hv
    if here and Pl.UV then hu, hv = Pl.UV(here) end
    local GA = ns.Gathering
    if GL.Active() and hu then
        -- (les points à ta portée, puis les plus proches de toi seulement)
        local spots = {}
        GA.EachSpot(GL.Want(), GL.Red(), function(ref, n, u, v, color, req)
            spots[#spots + 1] = { ref = ref, prof = n.prof, color = color, req = req, u = u, v = v,
                d = (u - hu) ^ 2 + (v - hv) ^ 2 }
        end, GL.Grey())
        table.sort(spots, function(a, b) return a.d < b.d end)
        -- (les points utiles d'abord, MAX_PINS au plus ; les gris en plus, GREY_PINS au plus :
        -- ils ne prennent jamais la place d'un point qui fait monter ton métier)
        local per, shown, greys = {}, 0, 0
        for _, x in ipairs(spots) do
            if shown >= MAX_PINS and greys >= GREY_PINS then break end
            local grey = x.color == 3
            local room = grey and greys < GREY_PINS or (not grey and shown < MAX_PINS)
            local k = per[x.ref] or 0
            if room and (x.ref < 0 or k < BEAST_SPOTS) then
                per[x.ref] = k + 1
                if grey then greys = greys + 1 else shown = shown + 1 end
                local c = GL.COLORS[x.color] or GL.COLORS[2]
                local pin = P.Add(set, x.u, x.v, { texture = GL.LOOKS[x.prof], size = SIZE,
                    color = { c[1], c[2], c[3], grey and GL.GREY_ALPHA or 1 } })
                if pin then
                    pin.gather = { ref = x.ref, req = x.req }
                    pin:SetScript("OnEnter", GL.Enter)
                    pin:SetScript("OnLeave", GameTooltip_Hide)
                    pin.openmapNoPress = true
                end
            end
        end
    end
    P.SetOn(set, GL.Active())
    if hu then drawn = { u = hu, v = hv, state = State() } end
end
GL.Refresh = Redraw

-- À l'ouverture de la carte : rien à refaire si tu n'as ni bougé ni changé de
-- niveau ou de réglage (les points sont restés posés)
local function RedrawAtOpen()
    if not (set and ns.MapShown()) then return end
    if drawn and drawn.state == State() then
        local Pl = ns.TravelPlanner
        local here = Pl and Pl.PlayerPoint()
        local hu, hv
        if here and Pl.UV then hu, hv = Pl.UV(here) end
        if hu and math.abs(hu - drawn.u) < NEAR and math.abs(hv - drawn.v) < NEAR then return end
    end
    Redraw()
end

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
ns.On("CRAFTS", function() if ns.MapShown() then Soon() end end)
ns.On("MAP_SHOW", function() C_Timer.After(OPEN_AFTER, ns.Timing("Gathering.Redraw", RedrawAtOpen)) end)
