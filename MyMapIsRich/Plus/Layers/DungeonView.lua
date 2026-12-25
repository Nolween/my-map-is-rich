-- La carte d'un donjon, en code et aux couleurs de My Map Is Rich depuis la
-- 0.10.0 (c'était la vue de donjon de Map/Dungeons.lua d'OpenMap).
-- Elle se pose sur la carte du monde, dans le même cadre :
--   en haut      le retour à la zone d'où l'on vient, l'étage entre deux
--                flèches (un clic sur son nom : la liste des étages), la croix ;
--   à gauche     la carte de l'étage (les 12 images de Blizzard, ou celles de
--                la minicarte), ses boss numérotés, les traits de la plume ;
--   à droite     le panneau du donjon : ses niveaux, et les onglets Pour toi,
--                Boss, Quêtes, Butin (1.15.2, maquette « Carte-Donjon » : les
--                étages se choisissent en haut, plus d'onglet Étages).
--   Pour toi     « Ce qui t'intéresse ici » : tes quêtes du donjon (celles de
--                ton journal, à finir dedans ; celles à prendre avant d'entrer,
--                et après une chaîne), le groupe et les niveaux ; « Préparer ce
--                donjon » ouvre l'écran Donjon (MyMapIsRich_Dungeons/DungeonScreen.lua) ; ta
--                meilleure amélioration dans son butin.
--   Boss         un clic (A) : son butin ; sur la carte aussi.
--   Depuis la 3.6.0, quand le panneau de droite de la carte est là, c'est lui
--   qui montre le donjon (Quêtes, Carte, Butin : MyMapIsRich_Dungeons/DungeonPanel.lua)
--   et la vue s'arrête à son bord ; son propre panneau ne sert que sans lui (le
--   module Donjon décoché, le panneau fermé). Sur le plan : les boss tués, le boss
--   visé, et le chemin jusqu'à lui depuis le dernier tué.
--   Butin        (2.5.0) ce que lâche chaque boss (Data/Loot.lua, DN.Loot),
--                par boss puis par qualité ; en vert, une amélioration pour
--                ta spé (MyMapIsRich_Gear/Gear.lua) ; un clic (A), dans ta liste ★ ou
--                hors d'elle ; Maj+clic, le lien ; Ctrl+clic, l'essayer.
-- Sans carte de ce donjon dans le jeu, une page grise le dit ; le panneau reste.
-- Souris : la molette zoome autour du curseur, tirer déplace, un clic droit
-- revient au monde. Manette : Pad/Dungeon.lua, par ns.Map.Dungeons.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local DV = {}
ns.DungeonView = DV
local DN = ns.Dungeons
local PA = ns.DungeonPath
local LO = ns.DungeonLoot
local DG = ns.Map.Dungeons
local K = ns.Map.Coords
local SK = ns.Map.Sketch
local Settings = ns.Map.Settings
local Get = Settings.Get

local PIC_W, PIC_H = 1002, 668   -- l'image d'un étage dans ses 4 x 3 images de 256 (1024 x 768)
local HEAD_H = 40                -- la barre du haut
local SIDE_W = 320               -- le panneau du donjon
local GAP = UI.PAGE_GAP          -- entre deux panneaux
local ZOOM_MIN, ZOOM_MAX = 0.5, 8
local HINTS = 3                  -- les premières cartes ouvertes disent comment revenir
local TAB_H = 24
local ROW_H = 24
local PIN_SIZE = 22
-- (au-dessus de l'habillage de la carte, UI/MapChrome.lua : 9940, et de la
-- fiche d'un point : 9960 ; sous le curseur de la manette : 9990)
local VIEW_LEVEL = 9962

local MARK_STEP = 3              -- px que parcourt le curseur avant que la plume ajoute un point
local MARK_MAX = 300             -- points dans un trait
local MARK_INK = { 0.92, 0.18, 0.14 }

local TABS = {
    { key = "pour", label = "DUNGEON_TAB_FOR_YOU" },
    { key = "bosses", label = "DUNGEON_TAB_BOSSES" },
    { key = "quests", label = "DUNGEON_TAB_QUESTS" },
    { key = "loot", label = "DUNGEON_TAB_LOOT" },
}

local view
local Layout, Fill, ShowFloor, PlaceMarks, PlacePins, PlaceTrace, EndMarkup

local function Sound(name)
    if PlaySound and SOUNDKIT and SOUNDKIT[name] then PlaySound(SOUNDKIT[name]) end
end

local function Shown() return view and view:IsShown() or false end

local function TextWidth(fs)
    local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
    return w or 0
end

local function Atlas(tex, name)
    if UI.HasAtlas(name) then
        tex:SetAtlas(name)
        return true
    end
    return false
end

-- Le nom d'un étage : celui des données, sinon « Étage 2 », sinon le donjon
local function FloorName(i)
    local f = view.floors[i]
    return (f and f.name) or (#view.floors > 1 and L.DUNGEON_FLOOR:format(i)) or K.InstanceName(view.inst)
end

---------------------------------------------------------------------------
-- La carte de l'étage : sa place, son zoom
---------------------------------------------------------------------------
Layout = function()
    -- (aucun étage encore : la vue montrée avant ShowFloor)
    if not Shown() or not view.zoom then return end
    local w, h = view.port:GetWidth(), view.port:GetHeight()
    if not w or w <= 0 or not h or h <= 0 then return end
    local s = math.min(w / PIC_W, h / PIC_H) * view.zoom
    local pw, ph = PIC_W * s, PIC_H * s
    -- (gardée dans la vue quand elle est plus grande, au milieu sinon)
    local mx, my = math.max(0, (pw - w) / 2), math.max(0, (ph - h) / 2)
    view.ox = math.max(-mx, math.min(mx, view.ox))
    view.oy = math.max(-my, math.min(my, view.oy))
    view.page:SetSize(pw, ph)
    view.page:ClearAllPoints()
    view.page:SetPoint("CENTER", view.port, "CENTER", view.ox, view.oy)
    for i, t in ipairs(view.tiles) do
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        local tw, th = math.min(256, PIC_W - col * 256), math.min(256, PIC_H - row * 256)
        t:SetSize(tw * s, th * s)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", view.page, "TOPLEFT", col * 256 * s, -row * 256 * s)
        t:SetTexCoord(0, tw / 256, 0, th / 256)
    end
    PlaceTrace(pw, ph)
    PlaceMarks(pw, ph)
    PlacePins(pw, ph)
end

-- Zoomer d'un cran autour d'un point de l'écran (px, comme GetCursorPosition ;
-- rien : le milieu)
local function ZoomAt(delta, x, y)
    if not Shown() or not view.zoom then return end
    local z = math.max(ZOOM_MIN, math.min(ZOOM_MAX, view.zoom * (delta > 0 and 1.25 or 0.8)))
    if math.abs(z - view.zoom) < 1e-3 then return end
    local dx, dy = 0, 0
    local cx, cy = view.port:GetCenter()
    if x and y and cx then
        local es = view:GetEffectiveScale()
        dx, dy = x / es - cx - view.ox, y / es - cy - view.oy
    end
    view.ox, view.oy = view.ox - dx * (z / view.zoom - 1), view.oy - dy * (z / view.zoom - 1)
    view.zoom = z
    Layout()
end

local wheelPoint             -- (Pad/Dungeon.lua : le curseur de la manette, quand elle mène)
local function Wheel(delta)
    if wheelPoint then
        local pad, x, y = wheelPoint()
        if pad then return ZoomAt(delta, x, y) end
    end
    ZoomAt(delta, GetCursorPosition())
end

local function UpdateFloorBar()
    local n = #view.floors
    local text = "|cffffd100" .. FloorName(view.floor) .. "|r"
    if n > 1 then text = text .. "  " .. UI.Hex("textDim") .. ("%d / %d"):format(view.floor, n) .. "|r" end
    view.floorButton:SetText(text)
    view.floorButton:SetWidth(math.max(180, math.min(360, TextWidth(view.floorButton:GetFontString()) + 28)))
    view.floorButton:SetEnabled(n > 1)
    view.prev:SetShown(n > 1)
    view.next:SetShown(n > 1)
end

ShowFloor = function(i, quiet)
    local floors = view.floors
    i = ((i - 1) % #floors) + 1
    if not quiet and i ~= view.floor then Sound("IG_ABILITY_PAGE_TURN") end
    view.floor = i
    local f = floors[i]
    for k, t in ipairs(view.tiles) do
        if f.tiles then t:SetTexture(f.tiles[k], nil, nil, "TRILINEAR") end
        t:SetShown(f.tiles and true or false)
    end
    view.blank:SetShown(f.blank and true or false)
    view.blankText:SetShown(f.blank and true or false)
    UpdateFloorBar()
    view.zoom, view.ox, view.oy = 1, 0, 0
    Layout()
end

---------------------------------------------------------------------------
-- La plume sur la carte d'un donjon : ses traits sur l'image de l'étage, à
-- sa mesure (0..1 en largeur et en hauteur : ils gardent leur place au zoom),
-- chacun sur l'étage où il a été tracé. Ils sont gardés avec les dessins de
-- la plume (Layers/Sketch.lua, sketch.dungeons), par mapID de l'instance.
-- Tirer à gauche trace, tirer à droite déplace ; sa barre : Défaire, Effacer, Terminé.
---------------------------------------------------------------------------
local function StrokesKey(inst)
    return inst and (inst[1] ~= 0 and inst[1] or inst[2])   -- (0 : un donjon inconnu du jeu, par son nom)
end

local function Kept(make) return SK.DungeonStrokes(StrokesKey(view.inst), make) end

PlaceMarks = function(pw, ph)
    view.markLines = view.markLines or {}
    local lines = view.markLines
    local list = view.markup and view.markup.strokes or (SK.Shown() and Kept()) or {}
    local n = 0
    for _, st in ipairs(list) do
        if st.floor == view.floor and type(st.pts) == "table" then
            local p = st.pts
            local ink = st.ink or MARK_INK
            for k = 1, #p - 3, 2 do
                n = n + 1
                local line = lines[n]
                if not line then
                    line = view.page:CreateLine(nil, "OVERLAY")
                    line:SetThickness(3)
                    lines[n] = line
                end
                line:SetColorTexture(ink[1], ink[2], ink[3], 1)
                line:SetStartPoint("TOPLEFT", view.page, p[k] * pw, -p[k + 1] * ph)
                line:SetEndPoint("TOPLEFT", view.page, p[k + 2] * pw, -p[k + 3] * ph)
                line:Show()
            end
        end
    end
    for i = n + 1, #lines do lines[i]:Hide() end
end

local function RedrawMarks()
    local pw, ph = view.page:GetSize()
    if pw and pw > 0 then PlaceMarks(pw, ph) end
end

-- Le curseur sur l'image : 0..1 en largeur et en hauteur (nil hors d'elle ;
-- clamp : ramené au bord)
local function PageAt(clamp)
    local x, y = GetCursorPosition()
    local es = view.page:GetEffectiveScale()
    local l, t, w, h = view.page:GetLeft(), view.page:GetTop(), view.page:GetWidth(), view.page:GetHeight()
    if not (l and t and w and h and w > 0 and h > 0) then return end
    local px, py = (x / es - l) / w, (t - y / es) / h
    if clamp then return math.max(0, math.min(1, px)), math.max(0, math.min(1, py)) end
    if px < 0 or px > 1 or py < 0 or py > 1 then return end
    return px, py
end

local function Round4(x) return math.floor(x * 1e4 + 0.5) / 1e4 end

local function MarkStart()
    local m = view.markup
    local px, py = PageAt()
    if not m or not px then return end
    local st = { floor = view.floor, pts = { Round4(px), Round4(py) }, ink = m.ink }
    m.strokes[#m.strokes + 1] = st
    local x, y = GetCursorPosition()
    m.live = { st = st, x = x, y = y }
end

local function MarkFinish()
    local m = view.markup
    local live = m and m.live
    if not live then return end
    m.live = nil
    if #live.st.pts < 4 then table.remove(m.strokes) end   -- (un clic : rien de tracé)
    RedrawMarks()
    SK.Changed()
end

local function MarkMove()
    local live = view.markup and view.markup.live
    if not live then return end
    if not IsMouseButtonDown("LeftButton") then MarkFinish() return end
    local x, y = GetCursorPosition()
    if math.abs(x - live.x) + math.abs(y - live.y) < MARK_STEP or #live.st.pts >= MARK_MAX * 2 then return end
    live.x, live.y = x, y
    local px, py = PageAt(true)
    if not px then return end
    local p = live.st.pts
    p[#p + 1], p[#p + 2] = Round4(px), Round4(py)
    RedrawMarks()
end

-- Les traits de l'étage montré : le dernier retiré, ou tous
local function DropStrokes(all)
    local m = view.markup
    if not m then return end
    for i = #m.strokes, 1, -1 do
        if m.strokes[i].floor == view.floor then
            table.remove(m.strokes, i)
            if not all then break end
        end
    end
    RedrawMarks()
    SK.Changed()
end

-- La barre de la plume, en haut de la carte : ce qu'on fait, Défaire, Effacer, Terminé
local function DrawBar()
    if view.drawBar then return view.drawBar end
    local bar = UI.Panel(view)
    bar:SetPoint("TOP", view.port, "TOP", 0, -8)
    bar:SetSize(620, 38)
    bar:SetFrameLevel(view:GetFrameLevel() + 14)
    bar:EnableMouse(true)
    local text = UI.Text(bar, "GameFontHighlightSmall", L.DUNGEON_DRAW)
    text:SetPoint("LEFT", 12, 0)
    text:SetPoint("RIGHT", bar, "RIGHT", -284, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    local done = UI.Button(bar, L.DUNGEON_DRAW_DONE, 86, 24)
    done:SetPoint("RIGHT", -8, 0)
    done:SetScript("OnClick", function() EndMarkup() end)
    local clear = UI.Button(bar, L.DUNGEON_DRAW_CLEAR, 86, 24, "grey")
    clear:SetPoint("RIGHT", done, "LEFT", -6, 0)
    clear:SetScript("OnClick", function() DropStrokes(true) end)
    local undo = UI.Button(bar, L.DUNGEON_DRAW_UNDO, 86, 24, "grey")
    undo:SetPoint("RIGHT", clear, "LEFT", -6, 0)
    undo:SetScript("OnClick", function() DropStrokes(false) end)
    view.drawBar = bar
    return bar
end

EndMarkup = function()
    local m = view and view.markup
    if not m then return end
    view.markup = nil
    if view.drawBar then view.drawBar:Hide() end
    RedrawMarks()
    SK.Changed()
end

-- La plume sur la carte du donjon montrée (Layers/Sketch.lua, SKM.Toggle) : on ou off
function DG.Draw(on)
    if not view then return end
    if not on then
        EndMarkup()
        return
    end
    if not Shown() then return end
    EndMarkup()
    view.markup = { strokes = Kept(true), ink = SK.Ink() }
    view.hint:Hide()
    DrawBar():Show()
    RedrawMarks()
    SK.Changed()
end
function DG.Drawing() return view and view.markup and true or false end

---------------------------------------------------------------------------
-- Les boss sur la carte : là où Data/Map/DungeonBosses.lua les met (et
-- ceux que tu avais placés à la main), numérotés comme l'onglet Boss
---------------------------------------------------------------------------
-- (une carte tirée de la minicarte a ses propres étages, donc ses propres places)
local function BossKey(inst)
    local key = StrokesKey(inst)
    if key and view.source == "minimap" then return "minimap:" .. key end
    return key
end

-- Les boss du donjon dans l'ordre du chemin (Layers/DungeonPath.lua), puis
-- ceux que tu as placés en plus
local function BossNames(inst)
    local names, seen = {}, {}
    for _, n in ipairs(PA.Bosses(inst[1])) do names[#names + 1], seen[n] = n, true end
    local db = ns.Map.DB()
    local extra = {}
    for n in pairs(db and db.bossPlaced and db.bossPlaced[BossKey(inst)] or {}) do
        n = PA.Canon(inst[1], n)
        if not seen[n] then extra[#extra + 1], seen[n] = n, true end
    end
    table.sort(extra)
    for _, n in ipairs(extra) do names[#names + 1] = n end
    return names
end

-- La place d'un boss : { étage, x, y }, la tienne d'abord ; nil s'il n'en a pas
local function BossAt(inst, name) return PA.Place(inst[1], name, BossKey(inst)) end

-- Les boss tués dans ton passage (MyMapIsRich_Dungeons/Kills.lua) : boss -> sa
-- mort ; et le dernier. Sans le module Donjon : aucun
local function Kills(inst)
    local KL = ns.DungeonKills
    local out = {}
    if not KL then return out end
    for _, b in ipairs((KL.Bosses(inst[1]))) do
        if b.boss and b.kill then out[b.boss] = b.kill end
    end
    return out, KL.Last(inst[1])
end

-- Le boss visé : celui que tu as choisi, sinon le premier encore debout
local function NextBoss(inst)
    local kills = Kills(inst)
    local names = BossNames(inst)
    for _, n in ipairs(names) do if not kills[n] and BossAt(inst, n) then return n end end
    return nil
end

local function BossTip(pin)
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:AddLine(("%d. %s"):format(pin.index, pin.name), 1, 0.82, 0)
    if pin.mine then GameTooltip:AddLine(L.DUNGEON_BOSS_MINE, 0.6, 0.6, 0.6) end
    if pin.kill then
        GameTooltip:AddLine(L.DG_KILLED_AT:format(date("%H:%M", pin.kill.at)), 0.25, 1, 0.25)
        for _, it in ipairs(pin.kill.loot or {}) do
            local who = it.me and L.DG_YOU or it.who and ns.ShortName(it.who) or nil
            if it.link then GameTooltip:AddDoubleLine(it.link, who or "", 1, 1, 1, 0.8, 0.8, 0.8) end
        end
    end
    GameTooltip:AddLine(L.DG_BOSS_CLICK, 0.6, 0.6, 0.6)
    if _G.NeedRoll_ShowMap then GameTooltip:AddLine(L.DUNGEON_NR_MAP, 0.6, 0.6, 0.6) end
    GameTooltip:Show()
end

local function MakePin(i)
    local pin = CreateFrame("Button", nil, view.page)
    pin:SetSize(PIN_SIZE, PIN_SIZE)
    pin:SetFrameLevel(view.page:GetFrameLevel() + 3)
    -- (le boss visé : un anneau d'or)
    pin.gold = UI.Disc(pin, PIN_SIZE + 12, "BACKGROUND", -1)
    pin.gold:SetColorTexture(1, 0.82, 0, 1)
    local ring = UI.Disc(pin, PIN_SIZE + 6, "BACKGROUND")
    ring:SetColorTexture(0, 0, 0, 0.85)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints()
    if not Atlas(pin.icon, "DungeonSkull") then pin.icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull") end
    pin.check = pin:CreateTexture(nil, "OVERLAY")
    pin.check:SetSize(PIN_SIZE - 4, PIN_SIZE - 4)
    pin.check:SetPoint("CENTER")
    pin.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    pin.num = UI.Text(pin, "GameFontNormalSmall")
    pin.num:SetPoint("CENTER", pin, "BOTTOMRIGHT", -2, 3)
    pin.num:SetShadowColor(0, 0, 0, 1)
    pin.num:SetShadowOffset(1, -1)
    pin:SetScript("OnEnter", BossTip)
    pin:SetScript("OnLeave", GameTooltip_Hide)
    pin:SetScript("OnClick", function(self) DV.PickBoss(self.name) end)
    view.bossPins[i] = pin
    return pin
end

PlacePins = function(pw, ph)
    view.bossPins = view.bossPins or {}
    local n, aimed = 0, nil
    local inst = view.inst
    local f = view.floors and view.floors[view.floor]
    if inst and Get("dungeonBosses") ~= false and f and not f.blank then
        local kills = Kills(inst)
        for i, name in ipairs(BossNames(inst)) do
            local p, mine = BossAt(inst, name)
            if type(p) == "table" and p[1] == view.floor then
                n = n + 1
                local pin = view.bossPins[n] or MakePin(n)
                local dead = kills[name] ~= nil
                pin.index, pin.name, pin.mine, pin.kill = i, name, mine, kills[name]
                pin.num:SetText(i)
                pin.num:SetShown(not dead)
                pin.icon:SetDesaturated(dead)
                pin.icon:SetAlpha(dead and 0.45 or 1)
                pin.check:SetShown(dead)
                pin.gold:SetShown(name == view.boss)
                if name == view.boss then aimed = pin end
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", view.page, "TOPLEFT", p[2] * pw, -p[3] * ph)
                pin:Show()
            end
        end
    end
    for i = n + 1, #view.bossPins do view.bossPins[i]:Hide() end
    -- (le nom du boss visé, sous lui)
    local tag = view.bossTag
    if aimed and not tag then
        tag = UI.Panel(view.page)
        tag:SetHeight(22)
        tag:SetFrameLevel(view.page:GetFrameLevel() + 4)
        tag.text = UI.Text(tag, "GameFontNormalSmall")
        tag.text:SetPoint("CENTER")
        view.bossTag = tag
    end
    if tag then
        tag:SetShown(aimed ~= nil)
        if aimed then
            tag.text:SetText(aimed.kill and aimed.kill.name or aimed.name)
            tag:SetWidth(TextWidth(tag.text) + 18)
            tag:ClearAllPoints()
            tag:SetPoint("TOP", aimed, "BOTTOM", 0, -8)
        end
    end
end

---------------------------------------------------------------------------
-- Le chemin jusqu'au boss visé (3.6.0, Layers/DungeonPath.lua) : il part du
-- dernier boss tué, sinon de l'entrée (le jeu ne dit pas où tu es dans un
-- donjon). À un escalier, un petit bouton : l'étage où le chemin continue
---------------------------------------------------------------------------
local TRACE = { { 7, 0.1, 0.04, 0.17, 0.9 }, { 3.5, 0.75, 0.54, 1, 1 } }   -- épaisseur, couleur (celle de l'objectif Donjon)

local function StairsButton(i)
    local b = view.stairs[i]
    if b then return b end
    b = UI.Button(view.page, "", 80, 22, "grey")
    b:SetFrameLevel(view.page:GetFrameLevel() + 4)
    b:SetScript("OnClick", function(self) ShowFloor(self.to) end)
    view.stairs[i] = b
    return b
end

PlaceTrace = function(pw, ph)
    view.traceLines, view.stairs = view.traceLines or { {}, {} }, view.stairs or {}
    local n, stairs = 0, 0
    local f = view.floors and view.floors[view.floor]
    local inst = view.inst
    local shown = inst and f and not f.blank and Get("dungeonBosses") ~= false
    local t = shown and view.boss and PA.Trace(inst[1], view.boss, view.lastKill, BossKey(inst)) or nil
    for i, seg in ipairs(t or {}) do
        if seg[1] == view.floor then
            for k = 2, #seg - 3, 2 do
                n = n + 1
                for layer, look in ipairs(TRACE) do
                    local line = view.traceLines[layer][n]
                    if not line then
                        line = view.page:CreateLine(nil, "BORDER", nil, layer)
                        line:SetThickness(look[1])
                        line:SetColorTexture(look[2], look[3], look[4], look[5])
                        view.traceLines[layer][n] = line
                    end
                    line:SetStartPoint("TOPLEFT", view.page, seg[k] * pw, -seg[k + 1] * ph)
                    line:SetEndPoint("TOPLEFT", view.page, seg[k + 2] * pw, -seg[k + 3] * ph)
                    line:Show()
                end
            end
            local after = t[i + 1]
            if after and after[1] ~= seg[1] and view.floors[after[1]] then
                stairs = stairs + 1
                local b = StairsButton(stairs)
                b.to = after[1]
                b:SetText(FloorName(after[1]) .. "  |cffffd100>|r")
                b:SetWidth(TextWidth(b:GetFontString()) + 20)
                b:ClearAllPoints()
                b:SetPoint("CENTER", view.page, "TOPLEFT", seg[#seg - 1] * pw, -seg[#seg] * ph)
                b:Show()
            end
        end
    end
    for _, layer in ipairs(view.traceLines) do
        for i = n + 1, #layer do layer[i]:Hide() end
    end
    for i = stairs + 1, #view.stairs do view.stairs[i]:Hide() end
    -- (la porte)
    local floor, x, y
    if shown then floor, x, y = PA.Start(inst[1], view.boss, BossKey(inst)) end
    local on = floor ~= nil and floor == view.floor
    if on and not view.door then
        view.door = CreateFrame("Frame", nil, view.page)
        view.door:SetSize(10, 10)
        view.door:SetFrameLevel(view.page:GetFrameLevel() + 2)
        local dot = UI.Disc(view.door, 12, "ARTWORK")
        dot:SetColorTexture(1, 0.82, 0, 1)
        local text = UI.Text(view.door, "GameFontNormal", L.DG_DOOR)
        text:SetPoint("TOP", view.door, "BOTTOM", 0, -4)
        text:SetShadowColor(0, 0, 0, 1)
        text:SetShadowOffset(1, -1)
    end
    if view.door then
        view.door:SetShown(on)
        if on then
            view.door:ClearAllPoints()
            view.door:SetPoint("CENTER", view.page, "TOPLEFT", x * pw, -y * ph)
        end
    end
end

local function RedrawPins()
    local pw, ph = view.page:GetSize()
    if pw and pw > 0 then
        PlaceTrace(pw, ph)
        PlacePins(pw, ph)
    end
end

-- Le boss visé
function DV.Boss() return Shown() and view.boss or nil end

-- Viser ce boss : son étage, son chemin (stay : sans changer d'étage)
function DV.SetBoss(name, stay)
    if not Shown() then return end
    view.boss = name
    local p = name and BossAt(view.inst, name)
    if p and p[1] ~= view.floor and view.floors[p[1]] and not stay then
        ShowFloor(p[1])
    else
        RedrawPins()
    end
    ns.Fire("DUNGEON_BOSS", name)
end

-- Un clic sur un boss du plan : le viser ; dans le panneau du donjon, sa ligne
-- s'éclaire ; sans ce panneau, son butin. Maj+clic : la carte de NeedRoll
function DV.PickBoss(name)
    if not Shown() then return end
    if IsShiftKeyDown() and _G.NeedRoll_ShowMap then
        DN.OpenNeedRoll(view.inst, name, "map")
        return
    end
    DV.SetBoss(name, true)
    if not view.hosted then DV.BossLoot(name) end
end

-- La place d'un boss sur le plan de ce donjon (étage, ou nil), et le nom de l'étage
function DV.FloorOf(inst, name)
    local floors, source = DN.Floors(inst)
    if not floors then return nil end
    local key = StrokesKey(inst)
    local p = PA.Place(inst[1], name, source == "minimap" and key and ("minimap:" .. key) or key)
    local f = p and floors[p[1]]
    if not f then return nil end
    return p[1], f.name or L.DUNGEON_FLOOR:format(p[1]), #floors
end

---------------------------------------------------------------------------
-- Le panneau du donjon : ses onglets, et leurs lignes (faites au besoin, gardées)
---------------------------------------------------------------------------
local function TabsShown()
    return {
        pour = true,
        bosses = Get("dungeonBosses") ~= false,
        quests = Get("dungeonQuests") ~= false,
        loot = true,
    }
end

local function CurrentTab(shown)
    local tab = Get("dungeonTab")
    if not shown[tab] then
        tab = shown.pour and "pour" or shown.bosses and "bosses" or shown.quests and "quests" or "loot"
    end
    return tab
end

-- (boss : l'onglet Butin, le sien seul ; sans, tout le donjon)
local function SelectTab(key, boss)
    if Get("dungeonTab") ~= key then Sound("IG_CHARACTER_INFO_TAB") end
    Settings.Set("dungeonTab", key)
    view.lootBoss = key == "loot" and boss or nil
    Fill()
end

-- Le butin d'un boss (un clic sur lui, dans l'onglet Boss ou sur la carte)
function DV.BossLoot(name)
    if not Shown() then return end
    SelectTab("loot", name)
end

local function NewItem(kind)
    local side = view.side
    local w
    if kind == "row" then
        w = CreateFrame("Button", nil, side.child)
        w:SetHeight(ROW_H)
        UI.RowBackground(w)
        -- (une amélioration pour ta spé : un fond vert pâle, maquette « Carte-Donjon »)
        w.tint = w:CreateTexture(nil, "BACKGROUND", nil, 2)
        w.tint:SetAllPoints()
        w.tint:SetColorTexture(0.25, 1, 0.25, 0.06)
        w.tint:Hide()
        local hl = w:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.09)
        w.right = UI.Text(w, "GameFontDisableSmall")
        w.right:SetPoint("RIGHT", -6, 0)
        w.left = UI.Text(w, "GameFontHighlight")
        w.left:SetPoint("LEFT", 6, 0)
        w.left:SetPoint("RIGHT", w.right, "LEFT", -6, 0)
        w.left:SetJustifyH("LEFT")
        w.left:SetWordWrap(false)
        w.right:SetWordWrap(false)
        w:SetScript("OnEnter", function(self) if self.item.tip then self.item.tip(self) end end)
        w:SetScript("OnLeave", GameTooltip_Hide)
        w:SetScript("OnClick", function(self) if self.item.click then self.item.click() end end)
    elseif kind == "text" then
        w = UI.Text(side.child, "GameFontHighlightSmall")
        w:SetJustifyH("LEFT")
        w:SetSpacing(3)
    elseif kind == "button" then
        w = UI.Button(side.child, "", 190, 24)
        w:SetScript("OnClick", function(self) if self.item.click then self.item.click() end end)
        -- (la pastille de sa touche, à la manette, si le bouton en a une : it.key)
        w.glyph = UI.CreateGlyph(w, 16)
        w.glyph:SetPoint("LEFT", 6, 0)
    else
        -- (une case en retrait : un titre, une phrase grise dessous ; maquette « Carte-Donjon »)
        w = UI.Well(side.child)
        w.title = UI.Text(w, "GameFontNormal")
        w.title:SetPoint("TOPLEFT", 10, -8)
        w.title:SetPoint("RIGHT", w, "RIGHT", -10, 0)
        w.title:SetJustifyH("LEFT")
        w.text = UI.DimText(w, "")
        w.text:SetPoint("TOPLEFT", w.title, "BOTTOMLEFT", 0, -4)
        w.text:SetPoint("RIGHT", w, "RIGHT", -10, 0)
        w.text:SetJustifyH("LEFT")
        w.text:SetSpacing(2)
    end
    return w
end

local function Dim(text) return UI.Hex("textDim") .. text .. "|r" end

-- « Pour toi » : ce qui t'intéresse dans ce donjon ; d : le donjon de
-- l'objectif (Goals/DungeonData.lua), s'il le connaît
local function DungeonOf(inst)
    local D = ns.DungeonPlan
    return D and inst and inst[1] and D.Find(inst[1]) or nil
end

---------------------------------------------------------------------------
-- Le butin (Layers/DungeonLoot.lua)
---------------------------------------------------------------------------
-- Le clic sur un objet : Maj, son lien ; Ctrl, l'essayer ; sinon (A à la
-- manette), un équipement entre dans ta liste ★ ou en sort
local function LootClick(x)
    if not LO.Click(x) and LO.Star(x) then Fill(true) end
end

-- La ligne d'un objet : son nom dans sa couleur ; à droite l'étoile (ta
-- liste), la coche (tu l'as), le boss (tout le donjon) ou le gain (un seul
-- boss), en vert pour une amélioration. (Les polices n'ont ni « ★ » ni « ✓ » :
-- des icônes du jeu, comme l'écran Équipement et le suivi.)
local STAR, CHECK = LO.STAR, LO.CHECK
local function LootRow(x, one)
    local left = LO.Name(x)
    local right = {}
    if x.wish then right[#right + 1] = STAR end
    if x.owned then right[#right + 1] = CHECK end
    local what = one and (x.gain and ns.GearGoal.Pct(x.gain) or "") or x.e.boss
    if what ~= "" then right[#right + 1] = x.up and ("|cff40ff40" .. what .. "|r") or what end
    return { kind = "row", left, right = table.concat(right, " "), good = x.up,
        click = function() LootClick(x) end, tip = function(owner) LO.Tip(owner, x, true) end }
end

-- Ce que montre chaque onglet : { kind = "row" | "text" | "button" | "well", ... }
local function Items(tab, inst)
    local items = {}
    local function Text(t) items[#items + 1] = { kind = "text", t } end
    local function Button(label, click, key) items[#items + 1] = { kind = "button", label, click = click, key = key } end
    if tab == "pour" then
        items[#items + 1] = { kind = "text", "|cffffd100" .. UI.Upper(L.DUNGEON_FOR_LABEL) .. "|r", small = true }
        local d = DungeonOf(inst)
        local log, offer, lock = 0, 0, 0
        if d then
            for _, e in ipairs(ns.DungeonPlan.Quests(d).list) do
                if e.status == "log" then log = log + 1
                elseif e.status == "offer" then offer = offer + 1
                elseif e.status == "lock" and ns.DungeonPlan.Road(e.id).status ~= "closed" then lock = lock + 1 end
            end
        end
        local take = offer + lock
        if log + take == 0 then
            items[#items + 1] = { kind = "well", L.DUNGEON_FOR_NONE, text = L.DUNGEON_FOR_NONE_TEXT }
        else
            local title = log == 0 and L.DUNGEON_FOR_NO_LOG or (log == 1 and L.DUNGEON_FOR_LOG_ONE or L.DUNGEON_FOR_LOG:format(log))
            local parts = {}
            if log > 0 then parts[#parts + 1] = log == 1 and L.DUNGEON_FOR_ENDS_ONE or L.DUNGEON_FOR_ENDS end
            if take > 0 then
                parts[#parts + 1] = lock > 0 and L.DUNGEON_FOR_TAKE_CHAIN:format(take, lock) or L.DUNGEON_FOR_TAKE:format(take)
            end
            items[#items + 1] = { kind = "well", title, text = table.concat(parts, " ") }
        end
        -- (ta meilleure amélioration dans son butin, s'il y en a une)
        local best
        for _, e in ipairs(DN.Loot(inst)) do
            local x = LO.Line(e)
            if x.up and (not best or x.gain > best.gain) then best = x end
        end
        if best then
            local r, g, b = UI.QualityColor(best.quality)
            local text = L.DUNGEON_FOR_LOOT:format(ns.GearGoal.Pct(best.gain), best.e.boss)
            if best.wish then text = L.GEAR_STAR_IN .. ns.SEP .. text end
            items[#items + 1] = { kind = "well", ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, best.name),
                text = text }
        end
        local range = DN.Range(inst)
        if range then Text(Dim((inst[3] and L.DUNGEON_FOR_RAID or L.DUNGEON_FOR_GROUP):format(range))) end
        -- (préparer ce donjon : l'écran Donjon ; pas pour un raid, son objectif viendra en 2.1)
        if d and not d.raid and ns.DungeonScreen then
            Button(L.DG_PREPARE, function() DG.Prepare() end)
            Text(UI.Hex("textFaint") .. L.DUNGEON_FOR_PREP_TEXT .. "|r")
        end
    elseif tab == "bosses" then
        local bosses = BossNames(inst)
        -- (un clic, ou A : son butin)
        for i, name in ipairs(bosses) do
            items[#items + 1] = { kind = "row", Dim(i .. ".") .. "  " .. name,
                click = function() DV.PickBoss(name) end,
                tip = function(owner)
                    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
                    GameTooltip:AddLine(name, 1, 0.82, 0)
                    GameTooltip:AddLine(L.DUNGEON_BOSS_LOOT, 0.6, 0.6, 0.6)
                    if _G.NeedRoll_ShowMap then GameTooltip:AddLine(L.DUNGEON_NR_MAP, 0.6, 0.6, 0.6) end
                    GameTooltip:Show()
                end }
        end
        if #bosses == 0 then Text(Dim(L.DUNGEON_NO_BOSSES)) end
        if DN.JournalName(inst) then Button(L.DUNGEON_OPEN_JOURNAL, function() DN.OpenJournal(inst) end) end
    elseif tab == "quests" then
        local source = DN.QuestSource()
        if source == "base" then
            -- (la base des quêtes de l'addon : à prendre, en cours, faites ; un clic, l'itinéraire jusqu'au donneur)
            local list = DN.BaseQuests(inst)
            if #list == 0 then Text(Dim(L.DUNGEON_BASE_NONE)) end
            for _, q in ipairs(list) do
                local right = q.done and L.DUNGEON_DONE or q.inLog and ("|cff80f070" .. L.DUNGEON_IN_LOG .. "|r")
                    or q.offer and ("|cffffd100" .. L.DUNGEON_TO_TAKE .. "|r") or L.DUNGEON_NOT_YET
                local giverName = ns.Quests.Db.Name(q.giver)
                items[#items + 1] = { kind = "row", ("%s[%d] %s|r"):format(DN.QuestColour(q), q.level, q.name),
                    right = right,
                    click = not (q.done or q.inLog) and function() DN.RouteToGiver(q) end or nil,
                    tip = function(owner)
                        GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
                        GameTooltip:AddLine(q.name, 1, 0.82, 0, true)
                        local level = (LEVEL or "Level") .. " " .. q.level
                        if q.minLevel > 0 then level = level .. "  (" .. L.DUNGEON_FROM_LEVEL:format(q.minLevel) .. ")" end
                        GameTooltip:AddLine(level, 0.8, 0.8, 0.8)
                        if giverName then
                            local zone = DN.GiverZone(q)
                            GameTooltip:AddLine(zone and L.DUNGEON_GIVER_AT:format(giverName, zone)
                                or L.DUNGEON_GIVER:format(giverName), 1, 1, 1, true)
                        end
                        if q.done then GameTooltip:AddLine(L.DUNGEON_COMPLETED, 0.5, 0.95, 0.4)
                        elseif q.inLog then GameTooltip:AddLine(L.DUNGEON_IN_QUEST_LOG, 0.5, 0.95, 0.4)
                        elseif q.offer then GameTooltip:AddLine(L.DUNGEON_CAN_TAKE, 0.5, 0.95, 0.4)
                        elseif q.why then GameTooltip:AddLine(q.why, 0.6, 0.6, 0.6, true) end
                        if not (q.done or q.inLog) then GameTooltip:AddLine(L.DUNGEON_ROUTE_GIVER, 0.6, 0.6, 0.6) end
                        GameTooltip:Show()
                    end }
            end
        elseif source == "journal" then
            if DN.JournalName(inst) then
                Text(L.DUNGEON_JOURNAL_QUESTS)
                Button(L.DUNGEON_OPEN_JOURNAL, function() DN.OpenJournal(inst, true) end)
            else
                Text(Dim(L.DUNGEON_JOURNAL_NONE))
            end
        elseif source == "needroll" then
            Text(L.DUNGEON_NR_QUESTS)
            Button(L.DUNGEON_OPEN_NR, function() DN.OpenNeedRoll(inst) end)
        elseif not DN.Questie() then
            Text(Dim(L.DUNGEON_QUESTS_NEED))
        else
            DN.EnsureQuests(function() if Shown() then Fill() end end)
            local list = DN.QuestList(inst)
            if not list then
                Text(Dim(L.DUNGEON_READING))
            elseif #list == 0 then
                Text(Dim(L.DUNGEON_NO_QUESTS))
            else
                local QDB = DN.Questie()
                for _, q in ipairs(list) do
                    items[#items + 1] = { kind = "row", ("%s[%d] %s|r"):format(DN.QuestColour(q), q.level, q.name),
                        right = q.done and L.DUNGEON_DONE or q.inLog and ("|cff80f070" .. L.DUNGEON_IN_LOG .. "|r") or nil,
                        click = _G.NeedRoll_ShowQuest and function() DN.OpenNeedRoll(inst, nil, nil, q.id) end,
                        tip = function(owner)
                            GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
                            GameTooltip:AddLine(q.name, 1, 0.82, 0, true)
                            local okText, text = pcall(QDB.QueryQuestSingle, q.id, "objectivesText")
                            if okText and type(text) == "table" then
                                for _, line in ipairs(text) do GameTooltip:AddLine(line, 1, 1, 1, true) end
                            end
                            local okReq, req = pcall(QDB.QueryQuestSingle, q.id, "requiredLevel")
                            local level = (LEVEL or "Level") .. " " .. q.level
                            if okReq and req and req > 0 then level = level .. "  (" .. L.DUNGEON_FROM_LEVEL:format(req) .. ")" end
                            GameTooltip:AddLine(level, 0.8, 0.8, 0.8)
                            if q.done then GameTooltip:AddLine(L.DUNGEON_COMPLETED, 0.5, 0.95, 0.4)
                            elseif q.inLog then GameTooltip:AddLine(L.DUNGEON_IN_QUEST_LOG, 0.5, 0.95, 0.4) end
                            if _G.NeedRoll_ShowQuest then GameTooltip:AddLine(L.DUNGEON_NR_QUEST, 0.6, 0.6, 0.6) end
                            GameTooltip:Show()
                        end }
                end
            end
        end
    else
        -- (le butin, 2.5.0 : celui d'un boss choisi dans l'onglet Boss ou sur
        -- la carte, sinon celui de tout le donjon ; maquette « Carte-Donjon »)
        local boss = view.lootBoss
        if boss then
            Button(L.DUNGEON_LOOT_ALL, function() SelectTab("loot") end)
            items[#items + 1] = { kind = "text", "|cffffd100" .. boss .. "|r", small = true }
        end
        local lines = LO.Lines(inst, boss)
        local gear = false
        for _, x in ipairs(lines) do
            items[#items + 1] = LootRow(x, boss ~= nil)
            gear = gear or x.gear
        end
        if #lines == 0 then
            Text(Dim(boss and L.DUNGEON_LOOT_NONE_BOSS or L.DUNGEON_LOOT_NONE))
        elseif gear then
            Text(UI.Hex("textFaint") .. L.DUNGEON_LOOT_UPGRADE_NOTE .. "|r")
        end
        if DN.NeedRoll() then Button(L.DUNGEON_OPEN_NR, function() DN.OpenNeedRoll(inst, boss) end) end
    end
    return items
end

-- (keep : garder la place dans la liste, quand seule une ligne a changé)
Fill = function(keep)
    if not Shown() or view.hosted then return end
    local side, inst = view.side, view.inst
    local offset = keep and side.scroll:GetVerticalScroll() or 0
    side.title:SetText(K.InstanceName(inst) or "")
    local sub = {}
    if DN.Range(inst) then sub[#sub + 1] = (LEVEL or "Level") .. " " .. DN.Range(inst) end
    if inst[3] then sub[#sub + 1] = L.DUNGEON_RAID end
    side.sub:SetText(table.concat(sub, "   "))
    -- les onglets là (selon les réglages), celui montré
    local shown = TabsShown()
    local tab = CurrentTab(shown)
    local list = {}
    for _, b in ipairs(side.tabs) do
        b:SetShown(shown[b.key] and true or false)
        if shown[b.key] then list[#list + 1] = b end
        b:SetSelected(b.key == tab)
    end
    local inner = SIDE_W - 24
    local tw = math.floor((inner - (#list - 1) * 4) / #list)
    for i, b in ipairs(list) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", side, "TOPLEFT", 12 + (i - 1) * (tw + 4), -56)
        b:SetWidth(tw)
    end
    side.shownTabs = list
    -- ses lignes
    for _, pool in pairs(side.pool) do
        for _, w in ipairs(pool) do w:Hide() end
    end
    local used = { row = 0, text = 0, button = 0, well = 0 }
    local pad = ns.PadUI and ns.PadUI()
    local width = math.max(100, (side.scroll:GetWidth() or 0) - 2)
    if width <= 100 then width = SIDE_W - 40 end
    side.child:SetWidth(width)
    local y = 0
    for _, it in ipairs(Items(tab, inst)) do
        used[it.kind] = used[it.kind] + 1
        local w = side.pool[it.kind][used[it.kind]]
        if not w then
            w = NewItem(it.kind)
            side.pool[it.kind][used[it.kind]] = w
        end
        w.item = it
        w:ClearAllPoints()
        if it.kind == "row" then
            w:SetPoint("TOPLEFT", 0, -y)
            w:SetWidth(width)
            w.stripe:SetShown(used.row % 2 == 0)
            w.left:SetText(it[1])
            w.right:SetWidth(0)
            w.right:SetText(it.right or "")
            -- (un nom de boss trop long à droite finit par « … » : l'objet garde sa place)
            if TextWidth(w.right) > width * 0.45 then w.right:SetWidth(width * 0.45) end
            w.tint:SetShown(it.good and true or false)
            w:EnableMouse(true)
            y = y + ROW_H
        elseif it.kind == "text" then
            w:SetPoint("TOPLEFT", 4, -y - 4)
            w:SetWidth(width - 8)
            w:SetText(it[1])
            y = y + (w:GetStringHeight() or 14) + (it.small and 6 or 12)
        elseif it.kind == "button" then
            w:SetPoint("TOPLEFT", 4, -y - 2)
            w:SetText(it[1])
            local key = it.key and pad
            w.glyph:SetShown(key and true or false)
            if key then w.glyph:SetKey(it.key) end
            local fs = w:GetFontString()
            fs:ClearAllPoints()
            if key then fs:SetPoint("LEFT", 28, 0) else fs:SetPoint("CENTER") end
            w:SetWidth(math.min(width - 8, math.max(170, TextWidth(fs) + 24 + (key and 24 or 0))))
            y = y + 34
        else
            w:SetPoint("TOPLEFT", 0, -y)
            w:SetWidth(width)
            w.title:SetText(it[1])
            w.text:SetText(it.text or "")
            local h = 8 + math.ceil(w.title:GetStringHeight() or 14) + 4 + math.ceil(w.text:GetStringHeight() or 12) + 8
            w:SetHeight(h)
            y = y + h + 6
        end
        w:Show()
    end
    side.child:SetHeight(math.max(1, y))
    side.scroll:ToTop()
    if offset > 0 then side.scroll:SetVerticalScroll(math.min(offset, math.max(0, y - (side.scroll:GetHeight() or 0)))) end
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function FloorMenu()
    local items = {}
    for i = 1, #view.floors do
        local name = FloorName(i)
        items[#items + 1] = { i == view.floor and ("|cffffffff" .. name .. "|r") or name, function() ShowFloor(i) end,
            key = ("%d / %d"):format(i, #view.floors) }
    end
    local x, y = view.floorButton:GetCenter()
    local es = view.floorButton:GetEffectiveScale()
    local w = view.floorButton:GetWidth() or 0
    UI.ShowMenu(items, x and (x - w / 2 - 14) * es, y and (y - 12) * es, K.InstanceName(view.inst))
end

local function BuildBar()
    local bar = CreateFrame("Frame", nil, view)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(HEAD_H)
    bar:SetFrameLevel(view:GetFrameLevel() + 10)
    bar:EnableMouse(true)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    UI.Fade(bg, "VERTICAL", "headerBottom", 1, "headerTop", 1)
    local line = bar:CreateTexture(nil, "BORDER")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    UI.Fill(line, "panelEdge")
    -- (le retour au monde, à gauche ; la croix fait de même, à droite)
    view.back = UI.Button(bar, "", 160, 24, "grey")
    view.back:SetPoint("LEFT", 10, 0)
    view.back:SetScript("OnClick", function() DV.Close() end)
    UI.Tip(view.back, function() return view.back:GetText() end, L.DUNGEON_BACK_TIP)
    local close = UI.CloseButton(bar, 22, function() DV.Close() end)
    close:SetPoint("RIGHT", -10, 0)
    close.noGamepad = true      -- (à la manette, le bouton « < … » à gauche revient au monde : la croix n'est pas un élément à choisir)
    -- l'étage : son nom (la liste de tous au clic) entre deux flèches
    view.floorButton = UI.Button(bar, "", 200, 24, "grey")
    view.floorButton:SetPoint("CENTER")
    view.floorButton:SetScript("OnClick", FloorMenu)
    view.prev = UI.Button(bar, "<", 26, 24, "grey")
    view.prev:SetPoint("RIGHT", view.floorButton, "LEFT", -4, 0)
    view.prev:SetScript("OnClick", function() ShowFloor(view.floor - 1) end)
    view.next = UI.Button(bar, ">", 26, 24, "grey")
    view.next:SetPoint("LEFT", view.floorButton, "RIGHT", 4, 0)
    view.next:SetScript("OnClick", function() ShowFloor(view.floor + 1) end)
    view.bar = bar
end

local function BuildPort()
    -- la carte de l'étage : sa zone, découpée (zoomée, elle y reste)
    local port = CreateFrame("Frame", nil, view)
    port:SetPoint("TOPLEFT", GAP, -(HEAD_H + GAP))
    port:SetPoint("BOTTOMRIGHT", -(SIDE_W + 2 * GAP), GAP)
    port:SetClipsChildren(true)
    port:SetScript("OnSizeChanged", function() Layout() end)
    local well = port:CreateTexture(nil, "BACKGROUND")
    well:SetAllPoints()
    UI.Fill(well, "well", 0.9)
    view.port = port
    view.page = CreateFrame("Frame", nil, port)
    view.page:SetSize(PIC_W, PIC_H)
    view.page:SetPoint("CENTER")
    view.tiles = {}
    for i = 1, 12 do view.tiles[i] = view.page:CreateTexture(nil, "ARTWORK") end
    -- (un donjon dont le jeu n'a pas de carte : une page vide, et pourquoi)
    view.blank = view.page:CreateTexture(nil, "ARTWORK")
    view.blank:SetAllPoints()
    UI.Fade(view.blank, "VERTICAL", "panelBottom", 1, "panelTop", 1)
    view.blank:Hide()
    -- (par-dessus la carte, si loin qu'elle soit zoomée : son liseré, et le texte de la page vide)
    local over = CreateFrame("Frame", nil, view)
    over:SetAllPoints(port)
    over:SetFrameLevel(view:GetFrameLevel() + 8)
    UI.Border(over, "panelEdge", 1)
    view.blankText = UI.DimText(over, L.DUNGEON_NO_MAP, "GameFontNormalLarge")
    view.blankText:SetPoint("CENTER")
    view.blankText:SetWidth(420)
    view.blankText:Hide()
    view.over = over
end

local function BuildSide()
    local side = UI.Inset(view)
    side:SetPoint("TOPRIGHT", -GAP, -(HEAD_H + GAP))
    side:SetPoint("BOTTOMRIGHT", -GAP, GAP)
    side:SetWidth(SIDE_W)
    side:SetFrameLevel(view:GetFrameLevel() + 6)
    side:EnableMouse(true)
    side:EnableMouseWheel(true)
    side.title = UI.Text(side, "GameFontNormalLarge")
    side.title:SetPoint("TOPLEFT", 12, -12)
    side.title:SetPoint("RIGHT", side, "RIGHT", -12, 0)
    side.title:SetJustifyH("LEFT")
    side.title:SetWordWrap(false)
    side.sub = UI.DimText(side)
    side.sub:SetPoint("TOPLEFT", side.title, "BOTTOMLEFT", 0, -5)
    side.sub:SetPoint("RIGHT", side, "RIGHT", -12, 0)
    side.sub:SetJustifyH("LEFT")
    side.tabs = {}
    for _, t in ipairs(TABS) do
        local b = UI.NavButton(side, TAB_H)
        b:SetLevel(2)
        b.key = t.key
        b.text:SetText(L[t.label])
        b:SetScript("OnClick", function(self) SelectTab(self.key) end)
        side.tabs[#side.tabs + 1] = b
    end
    local rule = UI.Rule(side)
    rule:SetPoint("TOPLEFT", 12, -(56 + TAB_H + 8))
    rule:SetPoint("TOPRIGHT", -12, -(56 + TAB_H + 8))
    side.scroll = UI.Scroll(side, nil, 48)
    side.child = side.scroll.child
    side.child:SetSize(SIDE_W - 40, 1)
    side.scroll:SetPoint("TOPLEFT", 12, -(56 + TAB_H + 16))
    side.scroll:SetPoint("BOTTOMRIGHT", -22, 12)
    side.pool = { row = {}, text = {}, button = {}, well = {} }
    view.side = side
end

local function BuildHint()
    -- (comment revenir au monde, les premières fois)
    local hint = UI.Panel(view)
    hint:SetSize(1, 30)
    hint:SetPoint("BOTTOM", view.port, "BOTTOM", 0, 14)
    hint:SetFrameLevel(view:GetFrameLevel() + 12)
    hint.text = UI.Text(hint, "GameFontHighlightSmall", L.DUNGEON_HINT)
    hint.text:SetPoint("CENTER")
    hint.fade = hint:CreateAnimationGroup()
    local fade = hint.fade:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetStartDelay(5)
    fade:SetDuration(1.2)
    hint.fade:SetScript("OnFinished", function() hint:Hide() end)
    hint:Hide()
    view.hint = hint
end

local function Build()
    if view then return view end
    local host = ns.Map.View.Frame()
    if not host then return end
    view = CreateFrame("Frame", "MyMapIsRichDungeonView", host)
    local strata = ns.Map.View.Strata()
    if strata then view:SetFrameStrata(strata) end
    view:SetAllPoints(host)
    -- (2.3.6 : la carte du donjon et ses bandes grossissent d'un bloc avec la
    -- taille du texte ; collée aux bords de la carte, elle garde sa place)
    UI.Zoom(view, { fit = false })
    view:SetFrameLevel(VIEW_LEVEL)
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    view:SetClipsChildren(true)
    local bg = view:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints()
    UI.Fade(bg, "VERTICAL", "windowBottom", 0.98, "windowTop", 0.98)
    BuildBar()
    BuildPort()
    BuildSide()
    BuildHint()
    -- la souris : la molette zoome, tirer déplace, un clic droit revient au monde
    -- (la plume : tirer à gauche trace, à droite déplace)
    view:SetScript("OnMouseWheel", function(_, delta) Wheel(delta) end)
    view:SetScript("OnMouseDown", function(self, button)
        if self.markup and button == "LeftButton" then MarkStart() return end
        local x, y = GetCursorPosition()
        self.drag = { x, y, self.ox or 0, self.oy or 0, button = button }
    end)
    view:SetScript("OnMouseUp", function(self, button)
        local d = self.drag
        self.drag = nil
        if self.markup then
            if button == "LeftButton" then MarkFinish() end
            return
        end
        if button == "RightButton" then
            local x, y = GetCursorPosition()
            if not d or math.abs(x - d[1]) + math.abs(y - d[2]) <= 6 then DV.Close() end
        end
    end)
    view:SetScript("OnUpdate", function(self)
        if self.markup then MarkMove() end
        local d = self.drag
        if not d then return end
        if not IsMouseButtonDown(d.button) then self.drag = nil return end
        local x, y = GetCursorPosition()
        local es = self:GetEffectiveScale()
        self.ox, self.oy = d[3] + (x - d[1]) / es, d[4] + (y - d[2]) / es
        Layout()
    end)
    view:SetScript("OnHide", function(self)
        self.drag = nil
        EndMarkup()
        self.hint:Hide()
        GameTooltip:Hide()
    end)
    view:Hide()
    -- (le curseur de la manette presse ses onglets, ses boutons, ses boss)
    ns.Map.Cursor.AddRoot(view)
    return view
end

-- La vue dans la carte : jusqu'au panneau de droite de la carte (UI/QuestPanel.lua)
-- quand il est posé dessus (la carte réduite l'a dehors). Le panneau du donjon
-- (MyMapIsRich_Dungeons/DungeonPanel.lua) s'y montre avec ses onglets : la vue
-- n'a alors pas le sien (3.6.0 : le butin s'ouvrait caché derrière les quêtes)
function DV.Place()
    if not view then return end
    local host = ns.Map.View.Frame()
    local QP, DP = ns.QuestPanel, ns.DungeonPanel
    local panel = QP and QP.Shown() and QP.Frame() or nil
    local inset = 0
    if panel and not ns.MapSmall() then
        local left, right = panel:GetLeft(), host:GetRight()
        if left and right then
            inset = math.max(0, right * host:GetEffectiveScale() - left * panel:GetEffectiveScale()) / view:GetEffectiveScale()
        end
    end
    view:ClearAllPoints()
    view:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    view:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -inset, 0)
    local was = view.hosted
    view.hosted = view.inst ~= nil and DP ~= nil and DP.Hosts ~= nil and DP.Hosts(view.inst[1]) or false
    view.side:SetShown(not view.hosted)
    view.port:SetPoint("BOTTOMRIGHT", -(view.hosted and GAP or SIDE_W + 2 * GAP), GAP)
    if was ~= view.hosted then Fill() end
end

-- Ouvrir la carte d'un donjon ; pin : son entrée (d'où l'on revient) ;
-- inside : ouverte parce que tu es dedans
function DV.Open(inst, pin, inside)
    if not inst or not Build() then return false end
    local floors, source = DN.Floors(inst)
    if not floors or #floors == 0 then floors, source = DN.BLANK, nil end
    EndMarkup()
    if ns.PointCard and ns.PointCard.Shown() then ns.PointCard.Close() end
    UI.HideMenu()
    view.inst, view.floors, view.source = inst, floors, source
    view.lootBoss = nil
    view.inside = inside and true or false
    view.fromU, view.fromV = pin and pin.u, pin and pin.v
    -- le retour : la zone de l'entrée
    local chain = view.fromU and K.ChainAt(view.fromU, view.fromV)
    local info = chain and chain[#chain] and C_Map.GetMapInfo(chain[#chain])
    view.back:SetText("|cffffd100<|r  " .. (info and info.name and L.DUNGEON_BACK_TO:format(info.name) or L.DUNGEON_BACK))
    view.back:SetWidth(math.max(110, math.min(300, TextWidth(view.back:GetFontString()) + 28)))
    view.floor = nil
    local _, last = Kills(inst)
    view.lastKill = last
    view.boss = NextBoss(inst)
    view:Show()
    -- (le panneau de droite de la carte devient celui de ce donjon)
    if ns.DungeonPanel and ns.DungeonPanel.Welcome then ns.DungeonPanel.Welcome(inst) end
    DV.Place()
    Sound("IG_QUEST_LOG_OPEN")
    -- (dedans, là où tu en es ; sinon le début)
    local at = inside and view.boss and BossAt(inst, view.boss)
    ShowFloor(at and floors[at[1]] and at[1] or DN.FirstFloor(inst, floors), true)
    Fill()
    ns.Fire("DUNGEON_VIEW", true)
    -- (les premières fois : comment revenir)
    local hints = Get("dungeonHints") or 0
    if hints < HINTS then
        Settings.Set("dungeonHints", hints + 1)
        view.hint:SetWidth(TextWidth(view.hint.text) + 28)
        view.hint:SetAlpha(1)
        view.hint:Show()
        view.hint.fade:Stop()
        view.hint.fade:Play()
    else
        view.hint:Hide()
    end
    return true
end

-- Revenir au monde. Ouverte dedans : le monde autour de l'entrée du donjon
function DV.Close(quiet)
    if not Shown() then return end
    if not quiet then Sound("IG_QUEST_LOG_CLOSE") end
    local inside = view.inside
    view:Hide()
    ns.Fire("DUNGEON_VIEW", false)
    if inside and not quiet then
        local u, v, zoom = DN.EntranceView()
        local _, _, now = ns.Map.View.Now()
        if u and (zoom or now) then ns.Map.View.Show(u, v, zoom or now) end
    end
end

-- Un boss tué : son signe, et le chemin repart de lui vers le suivant
ns.On("DUNGEON_KILLS", function(mapID)
    if not Shown() or view.inst[1] ~= mapID then return end
    local kills, last = Kills(view.inst)
    local fresh = last ~= view.lastKill
    view.lastKill = last
    if fresh and (not view.boss or kills[view.boss]) then
        DV.SetBoss(NextBoss(view.inst))
    else
        RedrawPins()
    end
    Fill(true)
end)

-- Les réglages ont changé : le panneau, les boss, les traits
function DV.Refresh()
    if not Shown() then return end
    -- (les cartes tirées de la minicarte allumées ou éteintes : d'autres étages)
    local floors, source = DN.Floors(view.inst)
    if not floors or #floors == 0 then floors, source = DN.BLANK, nil end
    if floors ~= view.floors then
        EndMarkup()
        view.floors, view.source = floors, source
        view.floor = nil
        ShowFloor(DN.FirstFloor(view.inst, floors), true)
    end
    Fill()
    RedrawPins()
    RedrawMarks()
end

---------------------------------------------------------------------------
-- Pour le reste de Plus (ns.Map.Dungeons) : la manette (Pad/Dungeon.lua),
-- le rail des calques, Pad/Focus.lua
---------------------------------------------------------------------------
-- La carte d'un donjon est ouverte, et son cadre
function DG.Shown() return Shown() end
function DG.Frame() return view end
function DG.Close(quiet) DV.Close(quiet) end
-- Le panneau du donjon (la manette y passe), la zone de la carte
function DG.Side() return Shown() and not view.hosted and view.side or nil end
-- Le donjon montré (son inst), et si le panneau de droite de la carte est le sien
function DG.Inst() return Shown() and view.inst or nil end
function DG.Hosted() return Shown() and view.hosted or false end
function DG.Port() return Shown() and view.port or nil end
-- Déplacer la carte de dx, dy px (vers la droite, vers le haut : on regarde plus loin de ce côté)
function DG.Pan(dx, dy)
    if not Shown() then return end
    view.ox = (view.ox or 0) - dx
    view.oy = (view.oy or 0) - dy
    Layout()
end
-- Zoomer d'un cran autour d'un point de l'écran (px ; rien : le milieu)
function DG.Zoom(delta, x, y) ZoomAt(delta, x, y) end
-- (fn() rend true, x, y quand la manette mène : la molette zoome autour de ce point)
function DG.SetWheelPoint(fn) wheelPoint = fn end
-- L'étage précédent ou suivant ; s'il y en a plusieurs
function DG.HasFloors() return Shown() and #view.floors > 1 or false end
function DG.Floor(dir)
    if not DG.HasFloors() then return false end
    ShowFloor(view.floor + (dir < 0 and -1 or 1))
    return true
end
-- Préparer ce donjon (l'écran Donjon, sur lui) ; pas pour un raid
function DG.CanPrepare()
    if not (Shown() and ns.DungeonScreen) then return false end
    local d = DungeonOf(view.inst)
    return d ~= nil and not d.raid
end

function DG.Prepare()
    if not DG.CanPrepare() then return false end
    ns.DungeonScreen.Open(DungeonOf(view.inst).mapID)
    return true
end

-- L'onglet précédent ou suivant du panneau
function DG.SideTab(dir)
    if not Shown() then return false end
    if view.hosted then return ns.DungeonPanel.StepTab(dir) end
    local list = view.side.shownTabs or {}
    if #list == 0 then return false end
    local at = 1
    local tab = CurrentTab(TabsShown())
    for i, b in ipairs(list) do
        if b.key == tab then at = i end
    end
    local b = list[(at - 1 + (dir < 0 and -1 or 1)) % #list + 1]
    SelectTab(b.key)
    return true
end

ns.On("MAP_HIDE", function() DV.Close(true) end)

-- (une quête rendue ou acceptée, la carte d'un donjon ouverte : son onglet Quêtes suit le journal)
local questEvents = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED" }) do pcall(questEvents.RegisterEvent, questEvents, e) end
questEvents:SetScript("OnEvent", function()
    if Shown() then C_Timer.After(0.5, function() if Shown() then Fill() end end) end
end)

-- (un objet du butin arrivé du serveur : les lignes se redessinent à leur place)
ns.On("DUNGEON_LOOT", function() if Shown() and not view.hosted then Fill(true) end end)
