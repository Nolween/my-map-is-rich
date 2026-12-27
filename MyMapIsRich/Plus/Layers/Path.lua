-- Le calque Chemin (1.9.0 ; aux maquettes « Main », « Fond » et « Carte-Calques »
-- en 1.13.4) : les étapes de ton chemin (Path/Path.lua) sur la carte.
--   le tracé    depuis toi, puis d'étape en étape : un trait noir dessous, des
--               tirets d'or dessus
--   les étapes  l'étape en cours : un rond d'or de 30 px, cerclé de noir, son
--               numéro sombre, un halo d'or ; les suivantes : un rond sombre de
--               24 px cerclé d'or, leur numéro en or ; les deux dernières faites
--               de l'objectif : un rond cerclé de vert, une coche pâle
--   la minimap  les étapes en vue, en petits ronds numérotés ; l'étape en
--               cours posée au bord quand elle est hors de vue
-- Le trajet en cours a déjà son tracé (Travel/Route.lua) : une étape lancée à
-- la main hors du chemin n'est pas redessinée ici.
-- Le premier calque du rail (UI/Layers.lua, réglage pathShown), avec trois
-- détails : les étapes numérotées (pathNumbers), le tracé qui les relie
-- (pathLine), le chemin sur la minimap (pathMinimap, aussi dans Réglages › La
-- minimap ; depuis la 2.8.1, la minimap ne suit plus le calque). Ses icônes ne prennent ni
-- la souris ni le A : la carte et ses vraies icônes restent dessous.
local _, root = ...
local ns = root.Plus

local Settings = ns.Map.Settings
Settings.Own("pathShown", true)          -- le calque Chemin montré (le rail des calques)
Settings.Own("pathNumbers", true)        -- ... les étapes numérotées
Settings.Own("pathLine", true)           -- ... le tracé qui les relie
Settings.Own("pathMinimap", true)        -- ... le chemin sur la minimap

local CIRCLE = { atlas = "WhiteCircle-RaidBlips", texture = "Interface\\Buttons\\WHITE8X8" }
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local GOLD = { 1, 0.82, 0 }
local GREEN = { 0.25, 1, 0.25 }
local DARK = { 0.08, 0.06, 0.04 }
local MAX = 40
local HISTORY = 2
local DASH, DASH_GAP = 25, 18            -- yd : les tirets du tracé
local MAX_DASHES = 40                    -- par segment, au plus
local MOVED = 10                         -- yd : bougé de plus, le tracé depuis toi est refait
local MM_EVERY = 0.1                     -- s : la minimap
local STILL = 1                          -- yd : bougé de moins (et pas tourné), la minimap reste
local MM_MAX = 8                         -- étapes au plus sur la minimap
local MM_SIZE = 14                       -- px

local set

local function On(key) return Settings.Get(key) ~= false end
local function Shown() return On("pathShown") end

local function UV(point)
    if point.u and point.v then return point.u, point.v end
    local Pl = ns.TravelPlanner
    if Pl and Pl.UV then return Pl.UV(point) end
end

-- Les étapes à dessiner : { point, state = "done" | "now" | "next", n }
local function Steps()
    local out = {}
    local Gl = ns.Goals
    for _, s in ipairs(Gl and Gl.Call("History", HISTORY) or {}) do
        if s.point then out[#out + 1] = { point = s.point, state = "done" } end
    end
    local n = 0
    for _, s in ipairs(ns.Path and ns.Path.Steps() or {}) do
        if #out >= MAX then break end
        -- (le trajet lancé à la main hors du chemin : son tracé suffit)
        if s.source ~= "travel" and s.point then
            n = n + 1
            out[#out + 1] = { point = s.point, state = n == 1 and "now" or "next", n = n }
        end
    end
    return out, n
end

---------------------------------------------------------------------------
-- La carte
---------------------------------------------------------------------------
local function Dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end

-- Un segment du tracé : le trait noir, puis les tirets d'or
local function Segment(a, ua, va, b, ub, vb)
    local P = ns.Map.Pins
    local under = P.Line(set, ua, va, ub, vb, 7, 0, 0, 0, 0.65)
    if under then under:SetDrawLayer("ARTWORK", 0) end
    local yards = Dist(a, b)
    local period = DASH + DASH_GAP
    local count = math.floor(yards / period)
    if count > MAX_DASHES then count, period = MAX_DASHES, yards / MAX_DASHES end
    if count < 1 then
        local l = P.Line(set, ua, va, ub, vb, 3, GOLD[1], GOLD[2], GOLD[3], 1)
        if l then l:SetDrawLayer("ARTWORK", 1) end
        return
    end
    local on = period * DASH / (DASH + DASH_GAP) / yards
    local step = period / yards
    for k = 0, count - 1 do
        local s0, s1 = k * step, math.min(1, k * step + on)
        local l = P.Line(set, ua + (ub - ua) * s0, va + (vb - va) * s0, ua + (ub - ua) * s1, va + (vb - va) * s1,
            3, GOLD[1], GOLD[2], GOLD[3], 1)
        if l then l:SetDrawLayer("ARTWORK", 1) end
    end
end

-- (les textures en plus d'une icône : le fond, le halo, le numéro, la coche ;
-- une icône recyclée les garde, cachées)
local function Parts(pin)
    if pin.pathFill then return end
    pin.pathGlow = pin:CreateTexture(nil, "BACKGROUND")
    pin.pathGlow:SetPoint("CENTER")
    ns.Map.Pins.Look(pin.pathGlow, CIRCLE)
    pin.pathFill = pin:CreateTexture(nil, "ARTWORK", nil, 1)
    pin.pathFill:SetPoint("CENTER")
    ns.Map.Pins.Look(pin.pathFill, CIRCLE)
    pin.pathNum = pin:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pin.pathNum:SetPoint("CENTER", 0, 0)
    pin.pathCheck = pin:CreateTexture(nil, "OVERLAY")
    pin.pathCheck:SetPoint("CENTER")
    pin.pathCheck:SetTexture(CHECK)
end

-- (les maquettes : en cours, à venir, faite)
local function Paint(pin, st, numbers)
    Parts(pin)
    local glow, fill, num, check = pin.pathGlow, pin.pathFill, pin.pathNum, pin.pathCheck
    local UI = ns.UI
    if st.state == "now" then
        pin.Icon:SetVertexColor(0, 0, 0, 1)
        fill:SetSize(26, 26)
        fill:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
        glow:SetSize(40, 40)
        glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.3)
        glow:Show()
        num:SetFontObject(UI and UI.BaseFont("GameFontHighlight") or "GameFontHighlight")
        num:SetTextColor(DARK[1], DARK[2], DARK[3])
        check:Hide()
    elseif st.state == "done" then
        pin.Icon:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 0.9)
        fill:SetSize(22, 22)
        fill:SetVertexColor(DARK[1], DARK[2], DARK[3], 0.95)
        glow:Hide()
        check:SetSize(12, 12)
        check:SetVertexColor(0.7, 0.7, 0.7, 0.8)
        check:Show()
    else
        pin.Icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
        fill:SetSize(22, 22)
        fill:SetVertexColor(DARK[1], DARK[2], DARK[3], 1)
        glow:Hide()
        num:SetFontObject(UI and UI.BaseFont("GameFontNormal") or "GameFontNormal")
        num:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        check:Hide()
    end
    fill:Show()
    num:SetText(st.n and tostring(st.n) or "")
    num:SetShown(numbers and st.state ~= "done" and st.n ~= nil)
end

local lastHere = {}

local function Redraw()
    if not set then return end
    local P = ns.Map.Pins
    P.Clear(set)
    if Shown() and ns.Path then
        local steps = Steps()
        local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
        if here then lastHere.cont, lastHere.x, lastHere.y = here.cont, here.x, here.y end
        -- (le tracé : depuis toi, puis d'étape en étape ; pas les étapes faites)
        if On("pathLine") then
            local prev, pu, pv = nil, nil, nil
            if here then
                pu, pv = UV(here)
                if pu then prev = here end
            end
            for _, st in ipairs(steps) do
                if st.state ~= "done" then
                    local u, v = UV(st.point)
                    if u and prev and prev.cont == st.point.cont then Segment(prev, pu, pv, st.point, u, v) end
                    if u then prev, pu, pv = st.point, u, v end
                end
            end
        end
        local numbers = On("pathNumbers")
        for _, st in ipairs(steps) do
            local u, v = UV(st.point)
            if u then
                local size = st.state == "now" and 30 or 24
                local pin = P.Add(set, u, v, { atlas = CIRCLE.atlas, texture = CIRCLE.texture, size = size })
                if pin then
                    Paint(pin, st, numbers)
                    pin:EnableMouse(false)
                    pin.openmapNoPress = true
                    -- (l'étape en cours au-dessus des autres)
                    if st.state == "now" then pin:SetFrameLevel(pin:GetFrameLevel() + 5) end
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
ns.On("MAP_SHOW", function() C_Timer.After(0, ns.Timing("Path.Redraw", Redraw)) end)

-- (carte ouverte, tu bouges : le tracé depuis toi suit)
local follower = CreateFrame("Frame")
local followWait = 0
follower:SetScript("OnUpdate", function(_, elapsed)
    followWait = followWait - elapsed
    if followWait > 0 then return end
    followWait = 1
    if not (set and ns.MapShown() and Shown() and On("pathLine")) then return end
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    if not here then return end
    if lastHere.cont ~= here.cont or (lastHere.x - here.x) ^ 2 + (lastHere.y - here.y) ^ 2 > MOVED * MOVED then
        Redraw()
    end
end)

---------------------------------------------------------------------------
-- La minimap : les étapes en vue, numérotées ; l'étape en cours au bord
-- quand elle est hors de vue. Un cadre à nous posé sur la minimap (rien
-- n'est écrit dans celle du jeu) ; le placement de Travel/Minimap.lua
---------------------------------------------------------------------------
local mmFrame
local mmDots = {}
local lastView, drawn = {}, {}           -- (la vue, le chemin et l'option de la dernière mise à jour)

local function MiniDot(i)
    local d = mmDots[i]
    if d then return d end
    d = CreateFrame("Frame", nil, mmFrame)
    d:SetSize(MM_SIZE, MM_SIZE)
    d.ring = d:CreateTexture(nil, "OVERLAY", nil, 4)
    d.ring:SetAllPoints()
    ns.Map.Pins.Look(d.ring, CIRCLE)
    d.fill = d:CreateTexture(nil, "OVERLAY", nil, 5)
    d.fill:SetPoint("CENTER")
    d.fill:SetSize(MM_SIZE - 2, MM_SIZE - 2)
    ns.Map.Pins.Look(d.fill, CIRCLE)
    d.num = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.num:SetPoint("CENTER", 0, 0)
    d.num:SetScale(0.8)
    mmDots[i] = d
    return d
end

local function MiniHide(from)
    for i = from, #mmDots do mmDots[i]:Hide() end
end

local function MiniUpdate()
    local MM = ns.TravelMinimap
    local v = MM and MM.Viewer(mmFrame)
    if not v then
        mmFrame:Hide()
        return
    end
    -- (3.6.3 : rien à refaire si tu n'as pas bougé ni tourné, et que le chemin
    -- et ses numéros sont les mêmes ; Path.Steps rend une autre table quand il change)
    local steps, numbers = ns.Path.Steps(), On("pathNumbers")
    local moved = MM.Moved(lastView, v, STILL)
    if not moved and mmFrame:IsShown() and drawn.steps == steps and drawn.numbers == numbers then return end
    drawn.steps, drawn.numbers = steps, numbers
    mmFrame:Show()
    local n, k = 0, 0
    for _, s in ipairs(steps) do
        if s.source ~= "travel" and s.point then
            k = k + 1
            if n >= MM_MAX then break end
            local p = s.point
            if p.cont == v.here.cont then
                local sx, sy = v.View(p.x, p.y)
                local inside = v.Inside(sx, sy)
                -- (l'étape en cours, hors de vue : au bord, dans sa direction)
                if not inside and k == 1 then
                    local d = math.sqrt(sx * sx + sy * sy)
                    if d > 0 then sx, sy = sx / d * v.limit, sy / d * v.limit end
                    inside = true
                end
                if inside then
                    n = n + 1
                    local dot = MiniDot(n)
                    dot:ClearAllPoints()
                    dot:SetPoint("CENTER", mmFrame, "CENTER", sx * v.scale, sy * v.scale)
                    if k == 1 then
                        dot.ring:SetVertexColor(0, 0, 0, 1)
                        dot.fill:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
                        dot.num:SetTextColor(DARK[1], DARK[2], DARK[3])
                    else
                        dot.ring:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
                        dot.fill:SetVertexColor(DARK[1], DARK[2], DARK[3], 1)
                        dot.num:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
                    end
                    dot.num:SetText(numbers and tostring(k) or "")
                    dot:Show()
                end
            end
        end
    end
    MiniHide(n + 1)
end

local mmDriver = CreateFrame("Frame")
mmDriver:Hide()
local mmWait = 0
mmDriver:SetScript("OnUpdate", function(_, elapsed)
    mmWait = mmWait - elapsed
    if mmWait > 0 then return end
    mmWait = MM_EVERY
    local ok, err = pcall(MiniUpdate)
    if not ok then
        mmDriver:Hide()
        if mmFrame then mmFrame:Hide() end
        if geterrorhandler then geterrorhandler()(err) end
    end
end)

-- (la minimap : seulement avec des étapes et sa case cochée)
local function MiniRefresh()
    local mm = _G.Minimap
    if not mmFrame and mm then
        mmFrame = CreateFrame("Frame", nil, UIParent)
        mmFrame:SetAllPoints(mm)
        mmFrame:SetFrameStrata(mm:GetFrameStrata())
        mmFrame:SetFrameLevel(mm:GetFrameLevel() + 7)
        mmFrame:EnableMouse(false)
        mmFrame:Hide()
    end
    if not mmFrame then return end
    local steps = 0
    if ns.Path then
        for _, s in ipairs(ns.Path.Steps()) do
            if s.source ~= "travel" and s.point then steps = steps + 1 end
        end
    end
    -- (2.8.1 : sans suivre le calque de la carte ; sa case est aussi dans Réglages › La minimap)
    local on = steps > 0 and On("pathMinimap") and not (ns.Conflict and ns.Conflict())
    mmDriver:SetShown(on and true or false)
    if not on then
        mmFrame:Hide()
        MiniHide(1)
    end
end
ns.On("PATH", MiniRefresh)
ns.On("OPTIONS", MiniRefresh)
ns.On("MAP_REFRESH", MiniRefresh)
ns.On("READY", MiniRefresh)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(mmDriver, "OnUpdate", "Layers/Path minimap")
ns.MeterScript(follower, "OnUpdate", "Layers/Path")
