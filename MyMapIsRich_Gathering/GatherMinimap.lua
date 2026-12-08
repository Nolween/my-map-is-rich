-- La récolte sur la minimap (2.8.0) : les filons, les plantes, les bêtes à
-- dépecer et les bancs de poissons de tes métiers, comme sur la carte
-- (MyMapIsRich_Gathering/GatherLayer.lua : les mêmes cases, la même couleur, la même info-bulle),
-- ceux qui sont dans sa vue, les plus proches d'abord. Quel que soit l'objectif
-- suivi ; sans métier de récolte, rien.
-- Comme les quêtes sur la minimap (Layers/QuestMinimap.lua) : le placement est
-- celui du trajet (Travel/Minimap.lua : TravelMinimap.Viewer) ; rien n'est écrit
-- dans la minimap du jeu, nos icônes sont sur un cadre à nous, posé par-dessus ;
-- les points de ton continent sont relus par tranches (ns.Job) et rangés par
-- cases de CELL yards, et rien n'est refait si tu n'as pas bougé ni tourné.
-- Ils sont relus quand tu changes de continent, quand un de tes niveaux change
-- (GA.Gen) ou quand une case du calque change.
-- Le réglage « gatherMinimap » l'allume (« Aussi sur la minimap », dans les détails du calque
-- Récolte, et « La récolte » de Réglages › La minimap) ; depuis la 2.8.1, il ne suit plus le
-- calque de la carte (GL.Ready) : la carte sans récolte la garde sur la minimap.
-- Nos marqueurs disent où un nœud peut être. Quand le pistage du jeu d'un métier est actif
-- (Découverte de gisements, d'herbes, Pistage des bêtes : GA.Tracked), le jeu montre ses
-- vrais points jaunes, là où il y a vraiment quelque chose ; ils sont dessinés dans la
-- minimap, sous tout cadre posé dessus, et le jeu ne dit pas aux addons où ils sont. Les
-- marqueurs de ce métier deviennent alors un anneau vide de leur couleur (RING) : le point
-- jaune, s'il y est, se voit au milieu. Sans pistage, il n'y a pas de point : l'icône pleine.
-- Discrets (2.8.1) : un anneau fin et à demi transparent, des icônes un peu effacées, et un
-- seul marqueur là où plusieurs se toucheraient (GAP px) ; celui qui reste est choisi dans
-- un ordre fixe (ta couleur, puis le point), pour qu'il ne saute pas quand tu marches.
local _, root = ...
local ns = root.Plus

local Settings = ns.Map.Settings
local K = ns.Map.Coords

local GMM = {}
ns.GatherMinimap = GMM

Settings.Own("gatherMinimap", true)

local EVERY = 0.1               -- s entre deux mises à jour
local MAX_ICONS = 30
local SIZE = 11                 -- px
local ICON_ALPHA = 0.8
-- (l'anneau d'un métier pisté : fin, assez large pour le point jaune du jeu au milieu)
local RING = "Interface\\AddOns\\MyMapIsRich\\Media\\Textures\\GatherRing.tga"
local RING_SIZE = 14            -- px
local RING_ALPHA = 0.55
local GAP = 13                  -- px : plus près d'un marqueur montré, un point ne l'est pas
-- (l'ordre du marqueur qui reste : orange, jaune, vert, puis rouge, puis gris)
local RANK = { [0] = 0, [1] = 1, [2] = 2, [-1] = 3, [3] = 4 }
local CELL = 200                -- yards : le côté d'une case où les points sont rangés
local STILL = 1                 -- yards : moins que ça, les icônes ne bougent pas
local CONTINENT_MAP = { [0] = 1415, [1] = 1414 }   -- continent du jeu -> sa carte (comme Map/Coords.lua)

local frame
local icons = {}
local points                    -- { [case] = { { x, y, ref, prof, color, req }, ... } } sur le continent pointsCont
local pointsCont, pointsSig
local lastView = {}
local drawnPoints, drawnTrack
local near = {}
local reading

local function GL() return ns.Map.GatherLayer end

local function On()
    return Settings.Get("gatherMinimap") ~= false and GL() ~= nil and GL().Ready()
        and ns.Quests and ns.Quests.Db and ns.Quests.Db.Has()
end

-- Ce qui décide des points : tes niveaux et les cases du calque
local function Signature()
    local GA = ns.Gathering
    GA.Skills()
    local sig = tostring(GA.Gen())
    local want = GL().Want()
    for _, line in ipairs(GA.PROFS) do sig = sig .. (want[line] and "1" or "0") end
    return sig .. GL().Range()
end

-- (dans un long travail, ns.Job : seulement les points sur la carte de ce continent)
local function Read(cont, red, grey)
    local out = {}
    local To = ns.TravelMinimap.Projector(cont)
    local l, r, t, b = K.Rect(CONTINENT_MAP[cont])
    if not (To and l) then return out end
    local n = 0
    ns.Gathering.EachSpot(GL().Want(), red, function(ref, node, u, v, color, req)
        if u >= l and u <= r and v >= t and v <= b then
            local x, y = To(u, v)
            if x then
                local key = ns.TravelMinimap.CellOf(x, y, CELL)
                local list = out[key]
                if not list then
                    list = {}
                    out[key] = list
                end
                -- (7 : l'ordre fixe du choix entre marqueurs voisins)
                list[#list + 1] = { x, y, ref, node.prof, color, req, (RANK[color] or 3) * 1e7 + n }
            end
        end
        n = n + 1
        if n % 50 == 0 then ns.Slice() end
    end, grey)
    return out
end

-- Les points relus par tranches, sans figer le jeu ; ceux d'avant restent
-- montrés d'ici là (sur le même continent)
local function StartRead(cont, sig)
    if reading then
        if reading.cont == cont and reading.sig == sig then return end
        reading.Cancel()
        reading = nil
    end
    -- (« Quels points » du calque : les rouges, les gris)
    local red, grey = GL().Red(), GL().Grey()
    local job
    job = ns.Job(function() return Read(cont, red, grey) end, function(out)
        if reading ~= job then return end
        reading = nil
        points, pointsCont, pointsSig = out, cont, sig
    end)
    job.cont, job.sig = cont, sig
    reading = job
end

local function Build()
    local mm = _G.Minimap
    if frame or not mm then return frame end
    frame = CreateFrame("Frame", nil, UIParent)
    frame:SetAllPoints(mm)
    frame:EnableMouse(false)
    frame:Hide()
    return frame
end

local function Icon(i)
    local b = icons[i]
    if b then return b end
    b = CreateFrame("Button", nil, frame)
    b.Icon = b:CreateTexture(nil, "ARTWORK")
    b.Icon:SetAllPoints()
    b.Ring = b:CreateTexture(nil, "ARTWORK")
    b.Ring:SetAllPoints()
    b.Ring:SetTexture(RING)
    b.Ring:Hide()
    b.noClick = true
    -- (le survol pour l'info-bulle, les clics à la minimap dessous)
    if b.SetMouseClickEnabled then
        b:SetMouseClickEnabled(false)
        b:SetMouseMotionEnabled(true)
    end
    b:SetScript("OnEnter", function(self) if GL() then GL().Enter(self) end end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    icons[i] = b
    return b
end

local function HideFrom(n)
    for i = n, #icons do
        icons[i]:Hide()
        icons[i].point = nil
    end
end

local NONE = {}
local function Nearer(a, b) return a[4] < b[4] end
local function First(a, b) return a[1][7] < b[1][7] end
local kept = {}

local function Update()
    local mm = _G.Minimap
    if not (On() and mm and Build()) then
        if frame then frame:Hide() end
        return
    end
    local viewer = ns.TravelMinimap and ns.TravelMinimap.Viewer(frame)
    if not viewer then
        frame:Hide()
        return
    end
    local cont = viewer.here.cont
    local sig = Signature()
    if not points or pointsCont ~= cont or pointsSig ~= sig then StartRead(cont, sig) end
    if not points or pointsCont ~= cont then
        frame:Hide()
        return
    end
    -- (le pistage du jeu actif pour un métier : ses vrais points jaunes sur la minimap ; nos
    -- marqueurs de ce métier deviennent des anneaux, le point se voit au milieu)
    local tracked, trackSig = ns.Gathering.Tracked()
    -- (rien n'a bougé, ni les points, ni le pistage : les icônes restent)
    local moved = ns.TravelMinimap.Moved(lastView, viewer, STILL)
    if not moved and frame:IsShown() and drawnPoints == points and drawnTrack == trackSig then return end
    local restyle = drawnPoints ~= points or drawnTrack ~= trackSig
    drawnPoints, drawnTrack = points, trackSig
    frame:SetFrameStrata(mm:GetFrameStrata())
    frame:SetFrameLevel(mm:GetFrameLevel() + 5)
    frame:Show()
    local reach = viewer.radius * 1.5
    local px, py = viewer.here.x, viewer.here.y
    -- (ceux dans la vue, dans les cases autour de toi, les plus proches d'abord : MAX_ICONS au plus)
    local count = 0
    for cx = math.floor((px - reach) / CELL), math.floor((px + reach) / CELL) do
        for cy = math.floor((py - reach) / CELL), math.floor((py + reach) / CELL) do
            for _, p in ipairs(points[(cx + 1000) * 4096 + cy + 1000] or NONE) do
                local dx, dy = p[1] - px, p[2] - py
                if math.abs(dx) < reach and math.abs(dy) < reach then
                    local sx, sy = viewer.View(p[1], p[2])
                    if viewer.Inside(sx, sy) then
                        count = count + 1
                        local it = near[count]
                        if not it then
                            it = {}
                            near[count] = it
                        end
                        it[1], it[2], it[3], it[4] = p, sx, sy, dx * dx + dy * dy
                    end
                end
            end
        end
    end
    for i = #near, count + 1, -1 do near[i] = nil end
    -- (un seul marqueur là où plusieurs se toucheraient : le premier dans l'ordre fixe)
    table.sort(near, First)
    local k = 0
    local gap = GAP * GAP
    local s = viewer.scale
    for _, it in ipairs(near) do
        local x, y = it[2] * s, it[3] * s
        local free = true
        for j = 1, k do
            local o = kept[j]
            local dx, dy = o[2] * s - x, o[3] * s - y
            if dx * dx + dy * dy < gap then
                free = false
                break
            end
        end
        if free then
            k = k + 1
            kept[k] = it
        end
    end
    for i = #kept, k + 1, -1 do kept[i] = nil end
    table.sort(kept, Nearer)
    local n = 0
    local G = GL()
    for _, it in ipairs(kept) do
        if n >= MAX_ICONS then break end
        local p, sx, sy = it[1], it[2], it[3]
        n = n + 1
        local b = Icon(n)
        -- (le style seulement si l'icône montre un autre point)
        if restyle or b.point ~= p then
            local ring = tracked[p[4]] and true or false
            local c = G.COLORS[p[5]] or G.COLORS[2]
            -- (un gris, plus rien à gagner : effacé)
            local fade = p[5] == 3 and G.GREY_ALPHA or 1
            b:SetSize(ring and RING_SIZE or SIZE, ring and RING_SIZE or SIZE)
            b.Icon:SetShown(not ring)
            b.Ring:SetShown(ring)
            -- (un anneau laisse la souris au jeu : son info-bulle nomme le vrai nœud dessous)
            if b.SetMouseMotionEnabled then b:SetMouseMotionEnabled(not ring) else b:EnableMouse(not ring) end
            if ring then
                b.Ring:SetVertexColor(c[1], c[2], c[3], RING_ALPHA * fade)
            else
                b.Icon:SetTexture(G.LOOKS[p[4]])
                b.Icon:SetVertexColor(c[1], c[2], c[3], ICON_ALPHA * fade)
            end
            b.gather = { ref = p[3], req = p[6] }
            b.point = p
        end
        b:ClearAllPoints()
        b:SetPoint("CENTER", frame, "CENTER", sx * viewer.scale, sy * viewer.scale)
        b:Show()
    end
    HideFrom(n + 1)
end

local driver = CreateFrame("Frame")
local wait = 0
driver:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = EVERY
    local ok, err = pcall(Update)
    if not ok then
        driver:Hide()
        if frame then frame:Hide() end
        if geterrorhandler then geterrorhandler()(err) end
    end
end)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(driver, "OnUpdate", "Layers/GatherMinimap")
