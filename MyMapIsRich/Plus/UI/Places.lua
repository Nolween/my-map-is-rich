-- Aller à… (LB sur la carte), d'après les maquettes de la 2.0 (1.16.1,
-- « AllerA-Rechercher », « AllerA-Parcourir », « AllerA-Epingles ») : quatre
-- onglets qu'on change à LB / RB.
--   Rechercher  le champ (le clavier virtuel s'ouvre à côté, à la manette),
--               les filtres Tout, Lieux, PNJ, Objets, Quêtes, Épingles (LT /
--               RT), les résultats en lignes de 40 px : un point à la couleur
--               de leur genre, le nom, « genre · zone » en gris, la distance ;
--               les plus proches d'abord parmi les meilleurs ; les lieux, les
--               quêtes de ton journal, tes épingles, et les PNJ et objets de
--               Questie s'il est là. A l'itinéraire, Y la carte y glisse.
--   Parcourir   trois colonnes : Continent, Zone · niveaux (aux couleurs de
--               ton niveau), Lieu (la zone entière, ses donjons, ses maîtres
--               de vol) ; en haut, le chemin « Monde › … » et « Ma position ».
--               A sur un lieu : la carte y va.
--   Récents     les derniers lieux choisis.
--   Épingles    tes épingles (Layers/MyPins.lua) : leur note, leur zone et
--               leurs coordonnées, « suivie », « dessin », « de Morwen », la
--               distance ; A leur fiche (Layers/PinsWindow.lua) ; Importer un
--               code…, Tout envoyer…
-- Partout : Y l'itinéraire jusqu'au lieu, View l'ajouter au chemin (X : la
-- taille de la carte). Ton chemin n'est plus ici : il est dans le panneau de
-- la carte (UI/PathView.lua ; en quêtes libres, QP.ShowPath). « Près de moi »
-- et « Où aller » s'en vont (le calque Citadins, l'objectif Aucun).
-- Les lieux sont ceux de la recherche d'OpenMap, lus dans ses tables : les
-- cartes du jeu (C_Map) qu'il sait dessiner (ns.Map.Coords.Rect), ses entrées
-- de donjon (MapPlaces.instances) et ses maîtres de vol (MapFlights.nodes).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

local PL = {}
ns.Places = PL

local W, H = 640, 470            -- Rechercher, Récents, Épingles
local WB, HB = 776, 520          -- Parcourir
local ROW_H = 40                 -- une ligne de résultat (44 pour une épingle)
local COL_ROW = 30               -- une ligne d'une colonne de Parcourir
local RECENT_MAX = 10
local RESULTS_MAX = 60
local TAB_ORDER = { "search", "places", "recent", "pins" }
-- (les filtres de la recherche, et leurs genres)
local FILTERS = { "all", "place", "npc", "object", "quest", "pin" }
local FILTER_CATS = { place = { place = true, flight = true }, npc = { npc = true }, object = { object = true },
    quest = { quest = true }, pin = { pin = true } }
-- (la couleur du point de chaque genre : maquette « AllerA-Rechercher »)
local CAT_COLORS = { place = { 0.9, 0.82, 0.63 }, flight = { 0.28, 0.65, 0.17 }, pin = { 0.9, 0.72, 0 },
    npc = { 0.35, 0.75, 1 }, object = { 0.75, 0.75, 0.75 }, quest = { 0.89, 0.7, 0.09 } }

local frame, tabs, box, chips, results, recentList, pinList, cols, crumb, findMe
local searchFoot, pinsHead, pinsHelp, pinButtons
local tab = "search"
local filter = "all"
local path = {}              -- Parcourir : { continent, zone } choisis
local Refill                 -- (remplit l'onglet en cours)

local function Pl() return ns.TravelPlanner end
local function T() return ns.Travel end
local function Pins() return ns.Map.MyPins end

---------------------------------------------------------------------------
-- Les lieux
---------------------------------------------------------------------------
local function ByName(a, b) return (a.text or "") < (b.text or "") end

-- Les cartes du jeu sous `parent`, d'un type, que la carte sait dessiner
local function Children(parent, kind)
    local K = ns.Map.Coords
    local out = {}
    local ok, found = pcall(C_Map.GetMapChildrenInfo, parent, kind, true)
    if not ok or type(found) ~= "table" then return out end
    local seen = {}
    for _, info in ipairs(found) do
        if info.mapID and not seen[info.mapID] and K.Rect(info.mapID) then
            seen[info.mapID] = true
            out[#out + 1] = { text = info.name, mapID = info.mapID }
        end
    end
    table.sort(out, ByName)
    return out
end

-- Les donjons et maîtres de vol, rangés par zone (une fois)
local byZone
local function Index()
    if byZone then return byZone end
    byZone = {}
    local K, D = ns.Map.Coords, ns.Map.Data
    local function Put(u, v, item)
        if not u then return end
        local chain = K.ChainAt(u, v)
        for _, id in ipairs(chain) do
            byZone[id] = byZone[id] or {}
            table.insert(byZone[id], item)
        end
    end
    for _, g in ipairs((D.Places() or {}).instances or {}) do
        local u, v = K.EntranceAt(g)
        if not u then u, v = K.FromYards(g[1], g[2], g[3]) end
        if u and type(g[4]) == "table" then
            for _, inst in ipairs(g[4]) do
                local name = K.InstanceName(inst)
                if name then
                    Put(u, v, { text = name, kind = inst[3] and L.PLACE_RAID or L.PLACE_DUNGEON, u = u, v = v, order = inst[3] and 2 or 1,
                        cat = "place" })
                end
            end
        end
    end
    for _, node in pairs((D.Flights() or {}).nodes or {}) do
        if type(node) == "table" and node[1] then
            local u, v = K.FromYards(node[2], node[3], node[4])
            if u then Put(u, v, { text = node[1], kind = L.PLACE_FLIGHT, u = u, v = v, order = 3, cat = "flight" }) end
        end
    end
    return byZone
end

local function ZoneItems(zone)
    local out = { { text = L.PLACE_WHOLE_ZONE, mapID = zone.mapID, kind = zone.text, name = zone.text } }
    local found = {}
    for _, it in ipairs(Index()[zone.mapID] or {}) do found[#found + 1] = it end
    table.sort(found, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.text < b.text
    end)
    for _, it in ipairs(found) do out[#out + 1] = it end
    return out
end

---------------------------------------------------------------------------
-- Un lieu : où il est, y aller sur la carte, l'itinéraire
---------------------------------------------------------------------------
local function Remember(item)
    local recent = ns.db.recent
    for i = #recent, 1, -1 do
        if recent[i].text == item.text and recent[i].kind == item.kind then table.remove(recent, i) end
    end
    local p = item.point
    table.insert(recent, 1, { text = item.text, kind = item.kind, mapID = item.mapID, u = item.u, v = item.v, name = item.name,
        cont = p and p.cont, x = p and p.x, y = p and p.y, cat = item.cat })
    while #recent > RECENT_MAX do table.remove(recent) end
end

-- Le point du monde d'un lieu (yards), pour un itinéraire
local function PointOf(item)
    if item.point then return item.point end
    local p
    if item.resolve then
        p = item.resolve()
    elseif item.cont and item.x then
        p = { cont = item.cont, x = item.x, y = item.y }
    elseif item.u then
        p = Pl().PointAtUV(item.u, item.v)
    elseif item.mapID then
        p = Pl().WorldOf(item.mapID, 0.5, 0.5)
    end
    if p then
        p.name = item.name or item.text
        item.point = p
    end
    return p
end

-- La carte glisse jusqu'au lieu
local function ShowOnMap(item)
    local view = ns.Map.View
    -- (la vue part vers ce lieu : elle ne suit plus le personnage, Pad/MapNav.lua)
    if ns.MapNav and ns.MapNav.SetFollow then ns.MapNav.SetFollow(false) end
    local u, v = item.u, item.v
    if not u and item.mapID then
        local l, r, t, b = ns.Map.Coords.Rect(item.mapID)
        if l then view.GlideToRect(l, t, r, b, 0.95) end
        return
    end
    if not u then
        local p = PointOf(item)
        if p then u, v = Pl().UV(p) end
    end
    if u then
        local _, _, zoom = view.Now()
        view.Glide(u, v, math.max(14, zoom or 1))
    end
end

local function Route(item)
    local p = PointOf(item)
    if not p then
        ns.Print(L.TRAVEL_NO_THERE)
        return
    end
    Remember(item)
    PL.Hide()
    T().Go(T().Copy(p))
end

local function Queue(item)
    local p = PointOf(item)
    if not p then
        ns.Print(L.TRAVEL_NO_THERE)
        return
    end
    Remember(item)
    local goal = T().Copy(p)
    T().Enqueue(goal)
    Refill()
end

---------------------------------------------------------------------------
-- La recherche : les lieux d'OpenMap, et les PNJ et objets de Questie
-- (leur nom traduit par Questie), indexés une fois, par morceaux
---------------------------------------------------------------------------
-- (les lettres accentuées de l'alphabet latin, U+00C0 à U+00FF, sans leur accent)
local PLAIN = { "a", "a", "a", "a", "a", "a", "ae", "c", "e", "e", "e", "e", "i", "i", "i", "i",
    "d", "n", "o", "o", "o", "o", "o", "x", "o", "u", "u", "u", "u", "y", "th", "ss",
    "a", "a", "a", "a", "a", "a", "ae", "c", "e", "e", "e", "e", "i", "i", "i", "i",
    "d", "n", "o", "o", "o", "o", "o", "", "o", "u", "u", "u", "u", "y", "th", "y" }
local ACCENTS = {}
for i, s in ipairs(PLAIN) do ACCENTS["\195" .. string.char(127 + i)] = s end

-- (les accents d'abord, puis les minuscules des seules lettres A à Z :
-- string.lower dépend de la langue de la machine, et pourrait abîmer les
-- octets d'un caractère UTF-8, russe, coréen, chinois)
-- (les capitales cyrilliques, l'inverse de UI.Upper : А-П D0 90-9F → D0 B0-BF,
-- Р-Я D0 A0-AF → D1 80-8F, Ё D0 81 → D1 91 ; « штормград » trouve « Штормград »)
local function LowerCyrillic(c)
    local b = c:byte()
    if b == 0x81 then return "\209\145" end
    if b <= 0x9F then return string.char(0xD0, b + 0x20) end
    return string.char(0xD1, b - 0x20)
end
local function Norm(s)
    s = (s or ""):gsub("\195[\128-\191]", ACCENTS)
    s = s:gsub("\208([\129\144-\175])", LowerCyrillic)
    return (s:gsub("[A-Z]", string.lower))
end
PL.Norm = Norm

local entries                -- { { text, norm, kind, order, u, v, mapID, ids, db }, ... }
local building = false
local questieDone = false

local function Questie()
    local loader = _G.QuestieLoader
    if not loader then return end
    local ok, db = pcall(loader.ImportModule, loader, "QuestieDB")
    local ok2, zones = pcall(loader.ImportModule, loader, "ZoneDB")
    if ok and ok2 and db and db.NPCPointers and db.QueryNPCSingle and zones then return db, zones end
end

local function PlacesEntries()
    local out = {}
    local function Add(item, order)
        out[#out + 1] = { text = item.text, norm = Norm(item.text), kind = item.kind, order = order,
            u = item.u, v = item.v, mapID = item.mapID, name = item.text, cat = item.cat or "place" }
    end
    for _, cont in ipairs(Children(ns.Map.Coords.World(), Enum.UIMapType.Continent)) do
        for _, zone in ipairs(Children(cont.mapID, Enum.UIMapType.Zone)) do
            Add({ text = zone.text, kind = L.PLACE_ZONE, mapID = zone.mapID }, 1)
        end
    end
    local seen = {}
    for _, items in pairs(Index()) do
        for _, it in ipairs(items) do
            if not seen[it] then
                seen[it] = true
                Add(it, 1)
            end
        end
    end
    return out
end

-- Les PNJ et objets de Questie : un nom, ses numéros (plusieurs PNJ portent
-- souvent le même nom) ; par morceaux, pour ne rien figer
local CHUNK = 700
local function BuildQuestie(done)
    local QDB = Questie()
    if not QDB then return done() end
    local byName = {}
    local jobs = {}
    for id in pairs(QDB.NPCPointers) do jobs[#jobs + 1] = { id, "npc" } end
    if QDB.ObjectPointers and QDB.QueryObjectSingle then
        for id in pairs(QDB.ObjectPointers) do jobs[#jobs + 1] = { id, "object" } end
    end
    local i = 0
    local function Step()
        for _ = 1, CHUNK do
            i = i + 1
            local job = jobs[i]
            if not job then
                questieDone = true
                return done()
            end
            local id, kind = job[1], job[2]
            local query = kind == "npc" and QDB.QueryNPCSingle or QDB.QueryObjectSingle
            local ok, name = pcall(query, id, "name")
            if ok and type(name) == "string" and name ~= "" then
                local key = kind .. "\1" .. name
                local e = byName[key]
                if not e then
                    e = { text = name, norm = Norm(name), kind = kind == "npc" and L.SEARCH_NPC or L.SEARCH_OBJECT,
                        order = kind == "npc" and 2 or 3, ids = {}, db = kind, name = name,
                        cat = kind == "npc" and "npc" or "object" }
                    byName[key] = e
                    entries[#entries + 1] = e
                end
                e.ids[#e.ids + 1] = id
            end
        end
        C_Timer.After(0, Step)
    end
    Step()
end

local function EnsureIndex(onReady)
    if entries and (questieDone or not Questie()) then return true end
    if building then return false end
    building = true
    entries = entries or PlacesEntries()
    BuildQuestie(function()
        building = false
        if onReady then onReady() end
    end)
    return questieDone or not Questie()
end

-- Le point d'un PNJ ou d'un objet : son apparition la plus proche du joueur
local function Resolve(e)
    local QDB, ZoneDB = Questie()
    if not QDB then return end
    local G = ns.TravelGraph
    local here = Pl().PlayerPoint()
    local best, bestD
    local query = e.db == "npc" and QDB.QueryNPCSingle or QDB.QueryObjectSingle
    for n, id in ipairs(e.ids) do
        if n > 12 then break end
        local ok, spawns = pcall(query, id, "spawns")
        if ok and type(spawns) == "table" then
            for areaID, coords in pairs(spawns) do
                local okM, uiMapID = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, areaID)
                if okM and uiMapID and type(coords) == "table" then
                    local step = math.max(1, math.floor(#coords / 30))
                    for k = 1, #coords, step do
                        local c = coords[k]
                        if type(c) == "table" and c[1] and c[1] >= 0 then
                            local p = Pl().WorldOf(uiMapID, c[1] / 100, c[2] / 100)
                            if p then
                                local d = 1e9
                                if here and here.cont == p.cont then d = G.Dist(here, p) elseif not here then d = 0 end
                                if not bestD or d < bestD then best, bestD = p, d end
                                if not here then return best end
                            end
                        end
                    end
                end
            end
        end
    end
    -- (une apparition, sans hauteur : visée dessous si elle est sur une grotte, Travel/Nav.lua)
    if best then best.spawn = true end
    return best
end

-- Ce qui ne s'indexe pas (cela change en jouant) : les quêtes de ton journal,
-- tes épingles
local function LiveEntries()
    local out = {}
    for id, q in pairs(ns.Quests.Log.Quests()) do
        if q.title then
            out[#out + 1] = { text = q.title, norm = Norm(q.title), kind = L.SEARCH_QUEST, order = 1, cat = "quest",
                questID = id, name = q.title }
        end
    end
    local E = ns.Map.MyPins
    local K = ns.Map.Coords
    for _, p in ipairs(E and E.List() or {}) do
        local text = p.note ~= "" and p.note or L.PINS_PIN
        local u, v = K.ToWorld(p.map, p.x, p.y)
        if u then
            out[#out + 1] = { text = text, norm = Norm(text .. " " .. E.ZoneName(p.map)), kind = L.PINS_PIN, order = 1,
                cat = "pin", u = u, v = v, name = text }
        end
    end
    return out
end

-- filter : all, place (lieux et vols), npc, object, quest, pin
local function Search(text, filter)
    local q = Norm(strtrim(text or ""))
    if q == "" then return {} end
    local cats = FILTER_CATS[filter or "all"]
    local found = {}
    local plainQ = q:gsub("%p", "%%%0")
    local function Try(e)
        if cats and not cats[e.cat or "place"] then return end
        local at = e.norm:find(q, 1, true)
        if at then
            local score = at == 1 and 0 or (e.norm:find("[%s%-']" .. plainQ) and 1 or 2)
            found[#found + 1] = { e = e, score = score }
        end
    end
    for _, e in ipairs(entries or {}) do Try(e) end
    for _, e in ipairs(LiveEntries()) do Try(e) end
    -- (la distance, quand elle ne coûte rien : un lieu, une épingle, une quête)
    local here = Pl().PlayerPoint()
    local function Dist(e)
        if e.dist then return e.dist end
        local p
        if e.questID then
            p = ns.Quests.Where.Point(e.questID)
        elseif e.u then
            p = Pl().PointAtUV(e.u, e.v)
        end
        e.dist = (p and here and p.cont == here.cont) and ns.TravelGraph.Dist(here, p) or 1e9
        return e.dist
    end
    table.sort(found, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        local da, db = Dist(a.e), Dist(b.e)
        if da ~= db then return da < db end
        if a.e.order ~= b.e.order then return a.e.order < b.e.order end
        if #a.e.text ~= #b.e.text then return #a.e.text < #b.e.text end
        return a.e.text < b.e.text
    end)
    for _, e in ipairs(entries or {}) do e.dist = nil end
    local out = {}
    for n = 1, math.min(#found, RESULTS_MAX) do
        local e = found[n].e
        local item = { text = e.text, name = e.name, kind = e.kind, u = e.u, v = e.v, mapID = e.mapID, search = true,
            cat = e.cat }
        if e.ids then item.resolve = function() return Resolve(e) end end
        if e.questID then
            local id = e.questID
            item.resolve = function() return ns.Quests.Where.Point(id) end
        end
        out[n] = item
    end
    return out
end

---------------------------------------------------------------------------
-- Les listes (le contrat de Focus : rows, offset, numRows, items, SetOffset)
---------------------------------------------------------------------------
-- Une ligne : « two » (le point de son genre, le nom, le détail gris dessous,
-- à droite la distance), ou « col » (le nom, une note à droite : Parcourir)
local function Row(l, rowH, kind)
    local r = CreateFrame("Button", nil, l)
    r:SetHeight(rowH - 2)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.stripe = r:CreateTexture(nil, "BACKGROUND")
    r.stripe:SetAllPoints()
    r.stripe:SetColorTexture(1, 1, 1, 0.03)
    r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.sel:SetAllPoints()
    r.sel:SetColorTexture(1, 0.82, 0, 0.12)
    r.sel:Hide()
    r.edge = UI.Border(r, 1, 0.82, 0, 0.8)
    r.edge:SetShown(false)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.08)
    r.right = UI.Text(r, "GameFontHighlightSmall")
    r.right:SetPoint("RIGHT", -10, 0)
    r.right:SetJustifyH("RIGHT")
    r.right:SetWordWrap(false)
    if kind == "col" then
        r.text = UI.Text(r, "GameFontHighlight")
        r.text:SetPoint("LEFT", 10, 0)
    else
        r.dot = UI.Disc(r, 8, "ARTWORK")
        r.dot:ClearAllPoints()
        r.dot:SetPoint("LEFT", 10, 0)
        r.dot:SetColorTexture(1, 1, 1, 1)
        r.text = UI.Text(r, "GameFontHighlight")
        r.text:SetPoint("TOPLEFT", 26, -(rowH - 30) / 2 - 1)
        r.sub = UI.DimText(r, "")
        r.sub:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -2)
        r.sub:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
        r.sub:SetJustifyH("LEFT")
        r.sub:SetWordWrap(false)
    end
    r.text:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    function r:SetSelected(on)
        self.sel:SetShown(on and true or false)
        self.edge:SetShown(on and true or false)
    end
    return r
end

-- Le détail d'un lieu : son genre, sa zone (calculés quand la ligne s'affiche)
local function Detail(item)
    if item.sub then return item.sub end
    local parts = { item.kind }
    local p = not item.mapID and PointOf(item) or nil
    if p then
        local zone = Pl().ZoneName(p)
        if zone and zone ~= item.text then parts[#parts + 1] = zone end
    end
    item.sub = table.concat(parts, ns.SEP)
    return item.sub
end

-- La distance jusqu'au lieu (« 480 yd »), ou rien sur un autre continent
local function Distance(item)
    local p = not item.mapID and PointOf(item) or nil
    local here = Pl().PlayerPoint()
    if p and here and here.cont == p.cont then return ns.RouteHud.Yards(ns.TravelGraph.Dist(here, p)) end
    return ""
end

local function Paint(row, item, i, kind)
    row.stripe:SetShown(i % 2 == 0)
    row:SetSelected(item.selected)
    row.text:SetText(item.label or item.text or "")
    if item.note then
        row.text:SetTextColor(UI.RGB("textDim"))
    else
        row.text:SetTextColor(1, 1, 1)
    end
    if kind == "col" then
        row.right:SetText(item.right or "")
        if item.rightColor then row.right:SetTextColor(unpack(item.rightColor)) else row.right:SetTextColor(UI.RGB("textDim")) end
        return
    end
    local c = CAT_COLORS[item.cat or "place"] or CAT_COLORS.place
    if item.color then c = item.color end
    row.dot:SetVertexColor(c[1], c[2], c[3], 1)
    row.dot:SetShown(not item.note)
    row.sub:SetText(item.note and "" or Detail(item))
    row.right:SetText(item.note and "" or (item.right or Distance(item)))
    row.right:SetTextColor(UI.RGB("textDim"))
end

local function BuildList(parent, rowH, numRows, kind)
    local inset = UI.Inset(parent)
    local l = CreateFrame("Frame", nil, inset)
    l:SetPoint("TOPLEFT", 6, -6)
    l:SetPoint("BOTTOMRIGHT", -6, 6)
    l.rows, l.items, l.offset, l.numRows = {}, {}, 0, numRows
    for i = 1, numRows do
        local row = Row(l, rowH, kind)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * rowH)
        row:SetPoint("RIGHT", l, "RIGHT", 0, 0)
        row:SetScript("OnClick", function(self, button)
            if self.item and l.onClick and not self.item.note then l.onClick(self.item, button) end
        end)
        row:SetScript("OnEnter", function(self)
            if self.item and self.item.tip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.item.text, 1, 0.82, 0)
                GameTooltip:AddLine(self.item.tip, 1, 1, 1, true)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row:Hide()
        l.rows[i] = row
    end
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(self.offset - delta * 3) end)
    function l:Refresh()
        for i, row in ipairs(self.rows) do
            local item = self.items[self.offset + i]
            row.item = item
            if item then
                Paint(row, item, i, kind)
                row:Show()
            else
                row:Hide()
            end
        end
    end
    function l:SetOffset(o)
        local maxOff = math.max(0, #self.items - self.numRows)
        self.offset = math.max(0, math.min(math.floor(o), maxOff))
        self:Refresh()
    end
    function l:SetItems(items)
        self.items = items or {}
        self:SetOffset(0)
    end
    l.inset = inset
    return l
end

-- La croix passe sur la ligne `i` d'une liste (la première par défaut)
local function FocusRow(l, i)
    C_Timer.After(0.05, function()
        if not (frame and frame:IsShown() and l and l:IsVisible()) then return end
        i = i or 1
        if i <= l.offset or i > l.offset + l.numRows then l:SetOffset(i - 1) end
        local row = l.rows[i - l.offset]
        if row and row:IsVisible() then F.SetCurrent(row) end
    end)
end

-- L'élément de la ligne choisie à la croix
local function Selected()
    local f = F.Current()
    return f and f.item
end

---------------------------------------------------------------------------
-- Les onglets
---------------------------------------------------------------------------
-- Parcourir : les trois colonnes
local function ZoneOfPlayer()
    if not (C_Map and C_Map.GetBestMapForUnit) then return end
    local id = C_Map.GetBestMapForUnit("player")
    local zone, cont
    local guard = 0
    while id and guard < 10 do
        guard = guard + 1
        local info = C_Map.GetMapInfo(id)
        if not info then break end
        if info.mapType == Enum.UIMapType.Zone and not zone then zone = { text = info.name, mapID = id } end
        if info.mapType == Enum.UIMapType.Continent then cont = { text = info.name, mapID = id } break end
        id = info.parentMapID
    end
    return cont, zone
end

local function FillPlaces()
    local parts = { L.PLACES_WORLD }
    for i, it in ipairs(path) do
        parts[#parts + 1] = i == #path and ("|cffffd100" .. it.text .. "|r") or it.text
    end
    crumb:SetText(table.concat(parts, "  |cff8a7a55›|r  "))
    local _, here = ZoneOfPlayer()
    findMe:SetText(here and L.PLACES_MY_POS:format(here.text) or L.PLACES_FIND_ME)
    findMe:SetWidth(math.min(300, findMe:GetFontString():GetStringWidth() + 24))
    -- (les continents)
    local items = {}
    for _, c in ipairs(Children(ns.Map.Coords.World(), Enum.UIMapType.Continent)) do
        c.col, c.level = 1, "continent"
        c.selected = path[1] and path[1].mapID == c.mapID
        items[#items + 1] = c
    end
    cols[1]:SetItems(items)
    -- (les zones du continent, avec leurs niveaux aux couleurs de ton niveau)
    items = {}
    if path[1] then
        local ZI = ns.ZoneInfo
        for _, z in ipairs(Children(path[1].mapID, Enum.UIMapType.Zone)) do
            z.col, z.level, z.kind, z.name = 2, "zone", L.PLACE_ZONE, z.text
            z.selected = path[2] and path[2].mapID == z.mapID
            local lo, hi
            if ZI then lo, hi = ZI.Levels(z.mapID) end   -- (pas « ZI and … » : une seule valeur en sortirait)
            if lo then
                z.right = lo == hi and tostring(lo) or (lo .. "-" .. hi)
                z.rightColor = { ZI.LevelRGB(lo, hi) }
                z.lo = lo
            end
            items[#items + 1] = z
        end
        table.sort(items, function(a, b)
            if (a.lo or 99) ~= (b.lo or 99) then return (a.lo or 99) < (b.lo or 99) end
            return a.text < b.text
        end)
    else
        items = { { text = L.PLACES_PICK_CONTINENT, note = true } }
    end
    cols[2]:SetItems(items)
    -- (les lieux de la zone)
    items = {}
    if path[2] then
        for _, it in ipairs(ZoneItems(path[2])) do
            it.col = 3
            it.right = it.kind ~= path[2].text and it.kind or ""
            items[#items + 1] = it
        end
    else
        items = { { text = L.PLACES_PICK_ZONE, note = true } }
    end
    cols[3]:SetItems(items)
end

local function FillRecent()
    local items = {}
    for _, r in ipairs(ns.db.recent) do
        items[#items + 1] = { text = r.text, kind = r.kind, mapID = r.mapID, u = r.u, v = r.v, name = r.name,
            cont = r.cont, x = r.x, y = r.y, cat = r.cat }
    end
    if #items == 0 then items = { { text = L.PLACES_RECENT_NONE, note = true } } end
    recentList:SetItems(items)
end

-- Épingles : tes épingles, du plus proche au plus loin
local function FillPins()
    local E = Pins()
    local items, shared = {}, 0
    local K = ns.Map.Coords
    for _, p in ipairs(E.List()) do
        local u, v = K.ToWorld(p.map, p.x, p.y)
        local c = E.COLORS[p.color] or E.COLORS[1]
        local tags = {}
        if E.Followed(p) then tags[#tags + 1] = "|cff80f070" .. L.PINS_FOLLOWED_TAG .. "|r" end
        if ns.Map.Sketch.Count(p.id) > 0 then tags[#tags + 1] = "|cffe6c27a" .. L.PINS_DRAWING_TAG .. "|r" end
        if p.from then
            shared = shared + 1
            tags[#tags + 1] = "|cff99ccff" .. L.PINS_FROM_TAG:format(p.from) .. "|r"
        end
        local item = { text = p.note ~= "" and p.note or L.PINS_PIN, sub = E.Place(p), u = u, v = v, cat = "pin",
            kind = L.PINS_PIN, name = p.note ~= "" and p.note or nil, pin = p, color = { c[2] or 1, c[3] or 0.82, c[4] or 0 } }
        local dist = u and Distance(item) or ""
        local tagText = table.concat(tags, ns.SEP)
        item.right = tagText ~= "" and (tagText .. (dist ~= "" and ("   " .. dist) or "")) or dist
        local here = Pl().PlayerPoint()
        local pt = u and PointOf(item)
        item.d = (pt and here and pt.cont == here.cont) and ns.TravelGraph.Dist(here, pt) or 1e9
        items[#items + 1] = item
    end
    table.sort(items, function(a, b) return a.d < b.d end)
    local n = #items
    pinsHead.count:SetText(shared > 0 and L.PINS_COUNT_SHARED:format(n, shared) or L.PINS_COUNT:format(n))
    if n == 0 then items = { { text = L.PINS_EMPTY, note = true } } end
    pinList:SetItems(items)
end

local function FillSearch()
    local ready = EnsureIndex(function()
        if frame and frame:IsShown() and tab == "search" then Refill() end
    end)
    local items = Search(box:GetText(), filter)
    local n = #items
    if n == 0 then
        local text = strtrim(box:GetText() or "")
        local note = text == "" and L.SEARCH_HINT or (ready and L.SEARCH_NONE or L.SEARCH_BUILDING)
        items = { { text = note, note = true } }
    elseif not ready then
        items[#items + 1] = { text = L.SEARCH_BUILDING, note = true }
    end
    results:SetItems(items)
    for key, b in pairs(chips) do b.on:SetShown(key == filter) end
    local foot = n > 0 and L.SEARCH_COUNT:format(n) or ""
    if not Questie() then foot = foot .. (foot ~= "" and " " or "") .. L.SEARCH_QUESTIE_NOTE end
    searchFoot:SetText(foot)
end

-- Ce que font A, View, Y dans chaque onglet, et leur aide
local function ShowAndHide(item)
    Remember(item)
    ShowOnMap(item)
    PL.Hide()
end

local HANDLERS = {
    -- (comme les autres onglets, et la règle : A montre, Y l'itinéraire ; avant
    -- le 6 décembre, c'était l'inverse ici seulement)
    search = {
        a = ShowAndHide, x = Queue, y = Route,
        hints = { { "PAD1", "PLACES_SHOW" }, { "PAD4", "PLACES_ROUTE" }, { "PADBACK", "PLACES_QUEUE" }, { "PADRTRIGGER", "SEARCH_HINT_FILTER" } },
    },
    places = {
        a = function(item)
            if item.level == "continent" then
                path = { item }
                FillPlaces()
                FocusRow(cols[2], 1)
            elseif item.level == "zone" then
                path[2] = item
                FillPlaces()
                ShowOnMap({ mapID = item.mapID })
                FocusRow(cols[3], 1)
            else
                ShowAndHide(item)
            end
        end,
        y = function(item) if item.level ~= "continent" then Route(item) end end,
        x = function(item) if item.level ~= "continent" then Queue(item) end end,
        hints = { { "PAD1", "PLACES_OPEN" }, { "PAD4", "PLACES_ROUTE" }, { "PADBACK", "PLACES_QUEUE" } },
    },
    recent = {
        a = ShowAndHide, y = Route, x = Queue,
        hints = { { "PAD1", "PLACES_SHOW" }, { "PAD4", "PLACES_ROUTE" }, { "PADBACK", "PLACES_QUEUE" } },
    },
    pins = {
        a = function(item) if item.pin and ns.PinsWindow then ns.PinsWindow.Edit(item.pin) end end,
        y = Route, x = Queue,
        hints = { { "PAD1", "PATH_SHEET" }, { "PAD4", "PLACES_ROUTE" }, { "PADBACK", "PLACES_QUEUE" } },
    },
}

local function Handle(key, item)
    item = item or Selected()
    local h = HANDLERS[tab]
    if not (item and h and h[key]) or item.note then return end
    local ok, err = pcall(h[key], item)
    if not ok and geterrorhandler then geterrorhandler()(err) end
end

-- (un clic : A ; un clic droit : au chemin ; Maj+clic : l'itinéraire)
local function Click(item, button)
    if button == "RightButton" then
        Handle("x", item)
    elseif IsShiftKeyDown() then
        Handle("y", item)
    else
        Handle("a", item)
    end
end

-- Le cadre sur lequel la fenêtre se pose : la carte plein écran ouverte (plein
-- écran ou réduite), sa vue, pour rester sur la carte ; sinon l'écran
local function Host()
    local view = ns.FullMap() and ns.MapShown() and ns.Map.View.Frame()
    return view or UIParent
end

local function Place()
    frame:ClearAllPoints()
    if tab == "search" and ns.PadUI() then
        -- (le clavier à gauche, les résultats à droite)
        frame:SetPoint("TOPLEFT", Host(), "TOP", 4, -60)
    else
        frame:SetPoint("CENTER", Host(), "CENTER", 0, 20)
    end
end

Refill = function()
    if not frame then return end
    local browse = tab == "places"
    frame:SetSize(browse and WB or W, browse and HB or H)
    for key, t in pairs(tabs) do
        t.text:SetFontObject(UI.Font(key == tab and "GameFontNormalLarge" or "GameFontDisable", t.text))
        t.line:SetShown(key == tab)
        t:SetWidth(t.text:GetStringWidth() + 8)
    end
    for key, page in pairs(frame.pages) do page:SetShown(key == tab) end
    if tab == "places" then FillPlaces()
    elseif tab == "search" then FillSearch()
    elseif tab == "recent" then FillRecent()
    else FillPins() end
end

local function OpenKeyboard()
    -- (à la souris : le vrai clavier, le champ prend la main)
    if not ns.PadUI() then
        box:SetFocus()
        return
    end
    if ns.Keyboard then ns.Keyboard.Open(box) end
end

local function FirstList()
    if tab == "search" then return results end
    if tab == "recent" then return recentList end
    if tab == "pins" then return pinList end
    return path[2] and cols[3] or (path[1] and cols[2] or cols[1])
end

local function SetTab(key)
    if ns.Keyboard and ns.Keyboard.Shown() then ns.Keyboard.Close() end
    tab = key
    Place()
    Refill()
    if key == "search" then
        C_Timer.After(0.05, OpenKeyboard)
    else
        FocusRow(FirstList(), 1)
    end
end

local function CycleTab(dir)
    local at = 1
    for i, k in ipairs(TAB_ORDER) do if k == tab then at = i end end
    SetTab(TAB_ORDER[(at - 1 + dir) % #TAB_ORDER + 1])
end

-- LT / RT : le filtre de la recherche
local function CycleFilter(dir)
    if tab ~= "search" then return end
    local at = 1
    for i, k in ipairs(FILTERS) do if k == filter then at = i end end
    filter = FILTERS[(at - 1 + dir) % #FILTERS + 1]
    FillSearch()
end

-- B : dans Parcourir, remonter d'un niveau ; sinon fermer
local function Back()
    if tab == "places" and #path > 0 then
        table.remove(path)
        FillPlaces()
        FocusRow(FirstList(), 1)
        return
    end
    PL.Hide()
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Tab(parent, key, label, prev)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(24)
    b.noGamepad = true   -- (LB / RB : la croix ne s'y arrête pas)
    b.text = UI.Text(b, "GameFontDisable", label)
    b.text:SetPoint("CENTER", 0, 1)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT", 0, 0)
    b.line:SetPoint("BOTTOMRIGHT", 0, 0)
    b.line:SetColorTexture(1, 0.82, 0, 1)
    b:SetScript("OnClick", function() SetTab(key) end)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 14, 0) end
    return b
end

-- Un petit bouton gris, avec un liseré d'or quand il est choisi (les filtres)
local function Chip(parent, text)
    local b = UI.Button(parent, text, 10, 22, "grey")
    b:SetWidth(math.ceil(b:GetFontString():GetStringWidth()) + 22)
    b.on = UI.Border(b, 1, 0.82, 0, 1)
    b.on:SetShown(false)
    return b
end

local function Page(c)
    local p = CreateFrame("Frame", nil, c)
    p:SetAllPoints(c)
    p:Hide()
    return p
end

local function BuildSearch(c)
    local p = Page(c)
    box = CreateFrame("EditBox", nil, p)
    box:SetPoint("TOPLEFT", 4, -2)
    box:SetPoint("RIGHT", p, "RIGHT", -4, 0)
    box:SetHeight(28)
    box:SetFontObject(UI.InputFont("GameFontHighlight", box))
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    box:SetTextInsets(26, 6, 0, 0)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    UI.SkinInput(box)
    local glass = box:CreateTexture(nil, "OVERLAY")
    glass:SetSize(14, 14)
    glass:SetPoint("LEFT", 7, 0)
    glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    glass:SetVertexColor(1, 0.82, 0)
    local hint = UI.DimText(box, L.SEARCH_PLACEHOLDER)
    UI.OnTheme(hint, function() hint:SetTextColor(UI.RGB("textFaint")) end)
    hint:SetPoint("RIGHT", -8, 0)
    -- (le clavier à gauche de la fenêtre)
    box.keyboardPlace = function(kb) kb:SetPoint("TOPRIGHT", Host(), "TOP", -4, -60) end
    local pending = false
    box:SetScript("OnTextChanged", function()
        if pending then return end
        pending = true
        C_Timer.After(0.12, function()
            pending = false
            if frame:IsShown() and tab == "search" then FillSearch() end
        end)
    end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        FocusRow(results, 1)
    end)
    -- (les filtres)
    chips = {}
    local labels = { all = L.SEARCH_F_ALL, place = L.SEARCH_F_PLACES, npc = L.SEARCH_F_NPC, object = L.SEARCH_F_OBJECTS,
        quest = L.SEARCH_F_QUESTS, pin = L.SEARCH_F_PINS }
    local prev
    for _, key in ipairs(FILTERS) do
        local b = Chip(p, labels[key])
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -38) end
        b:SetScript("OnClick", function()
            filter = key
            FillSearch()
        end)
        chips[key] = b
        prev = b
    end
    -- (les résultats)
    local n = math.floor((H - 42 - 70 - 24 - 12) / ROW_H)
    results = BuildList(p, ROW_H, n, "two")
    results.inset:SetPoint("TOPLEFT", 0, -68)
    results.inset:SetPoint("RIGHT", p, "RIGHT", 0, 0)
    results.inset:SetHeight(n * ROW_H + 12)
    results.onClick = Click
    searchFoot = UI.DimText(p, "")
    UI.OnTheme(searchFoot, function() searchFoot:SetTextColor(UI.RGB("textFaint")) end)
    searchFoot:SetPoint("TOPLEFT", results.inset, "BOTTOMLEFT", 4, -6)
    searchFoot:SetPoint("RIGHT", p, "RIGHT", -4, 0)
    searchFoot:SetJustifyH("LEFT")
    return p
end

local function BuildBrowse(c)
    local p = Page(c)
    crumb = UI.Text(p, "GameFontHighlight")
    crumb:SetPoint("TOPLEFT", 6, -8)
    crumb:SetJustifyH("LEFT")
    crumb:SetWordWrap(false)
    findMe = UI.Button(p, "", 200, 22, "grey")
    findMe:SetPoint("TOPRIGHT", -4, -3)
    crumb:SetPoint("RIGHT", findMe, "LEFT", -8, 0)
    findMe:SetScript("OnClick", function()
        local cont, zone = ZoneOfPlayer()
        if cont then
            path = { cont, zone }
            FillPlaces()
        end
        ns.Map.View.FindMe()
    end)
    cols = {}
    local colW = math.floor((WB - 12 - 12) / 3)
    local listH = HB - 42 - 32
    local n = math.floor((listH - 24 - 12) / COL_ROW)
    local titles = { L.PLACES_COL_CONTINENT, L.PLACES_COL_ZONE, L.PLACES_COL_PLACE }
    for i = 1, 3 do
        local l = BuildList(p, COL_ROW, n, "col")
        l.inset:SetPoint("TOPLEFT", (i - 1) * (colW + 6), -30)
        l.inset:SetSize(colW, listH)
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", 6, -26)
        l:SetPoint("BOTTOMRIGHT", -6, 6)
        local label = UI.DimText(l.inset, UI.Upper(titles[i]))
        label:SetPoint("TOPLEFT", 10, -8)
        l.onClick = Click
        cols[i] = l
    end
    return p
end

local function BuildRecent(c)
    local p = Page(c)
    local intro = UI.DimText(p, L.PLACES_RECENT_INTRO)
    intro:SetPoint("TOPLEFT", 6, -6)
    intro:SetPoint("RIGHT", p, "RIGHT", -6, 0)
    intro:SetJustifyH("LEFT")
    local n = math.floor((H - 42 - 26 - 12) / ROW_H)
    recentList = BuildList(p, ROW_H, n, "two")
    recentList.inset:SetPoint("TOPLEFT", 0, -26)
    recentList.inset:SetPoint("RIGHT", p, "RIGHT", 0, 0)
    recentList.inset:SetHeight(n * ROW_H + 12)
    recentList.onClick = Click
    return p
end

local function BuildPins(c)
    local p = Page(c)
    local E = Pins()
    pinsHead = UI.Text(p, "GameFontNormal", L.PINS_MINE)
    pinsHead:SetPoint("TOPLEFT", 6, -6)
    pinsHead.count = UI.DimText(p, "")
    pinsHead.count:SetPoint("LEFT", pinsHead, "RIGHT", 8, 0)
    local n = math.floor((H - 42 - 26 - 36 - 44 - 12) / 44)
    pinList = BuildList(p, 44, n, "two")
    pinList.inset:SetPoint("TOPLEFT", 0, -26)
    pinList.inset:SetPoint("RIGHT", p, "RIGHT", 0, 0)
    pinList.inset:SetHeight(n * 44 + 12)
    pinList.onClick = Click
    local import = UI.Button(p, L.PINS_IMPORT_CODE, 170, 24, "grey")
    import:SetPoint("TOPLEFT", pinList.inset, "BOTTOMLEFT", 0, -6)
    import:SetScript("OnClick", function() if ns.PinsWindow then ns.PinsWindow.Code(nil) end end)
    local send = UI.Button(p, L.PINS_SEND_ALL, 170, 24, "grey")
    send:SetPoint("LEFT", import, "RIGHT", 6, 0)
    send:SetScript("OnClick", function()
        local x, y = send:GetCenter()
        local es = send:GetEffectiveScale()
        UI.ShowMenu({
            { L.PINS_ALL_CODE, function() if ns.PinsWindow then ns.PinsWindow.Code(E.CodeOf(E.List())) end end },
            { L.PINS_ALL_GROUP, function() E.Share(E.List(), "group") end },
            { L.PINS_ALL_GUILD, function() E.Share(E.List(), "guild") end },
        }, x * es, y * es, L.PINS_SHARE_ALL)
    end)
    pinButtons = { import, send }
    pinsHelp = UI.DimText(p, "")
    pinsHelp:SetPoint("TOPLEFT", import, "BOTTOMLEFT", 2, -8)
    pinsHelp:SetPoint("RIGHT", p, "RIGHT", -6, 0)
    pinsHelp:SetJustifyH("LEFT")
    p:SetScript("OnShow", function() pinsHelp:SetText(ns.PadUI() and L.PINS_HELP_PAD or L.PINS_HELP_MOUSE) end)
    return p
end

local function Build()
    if frame then return end
    frame = UI.MapWindow("MyMapIsRichPlusPlaces", W, H, L.PLACES_TITLE)
    local c = frame.content
    -- (les onglets, dans la barre de titre, entre les pastilles LB et RB)
    local lb = UI.CreateGlyph(frame, 18)
    lb:SetKey("PADLSHOULDER")
    lb:SetPoint("LEFT", frame.title, "RIGHT", 16, 0)
    tabs = {}
    local labels = { search = L.PLACES_TAB_SEARCH, places = L.PLACES_TAB_PLACES, recent = L.PLACES_TAB_RECENT,
        pins = L.PLACES_TAB_PINS }
    local prev
    for _, key in ipairs(TAB_ORDER) do
        local t = Tab(frame, key, labels[key], prev)
        if not prev then t:SetPoint("LEFT", lb, "RIGHT", 10, 0) end
        tabs[key] = t
        prev = t
    end
    local rb = UI.CreateGlyph(frame, 18)
    rb:SetKey("PADRSHOULDER")
    rb:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    frame.pages = { search = BuildSearch(c), places = BuildBrowse(c), recent = BuildRecent(c), pins = BuildPins(c) }
    F.RegisterWindow(frame, { onBack = Back, onTab = CycleTab, first = function()
        local l = FirstList()
        return l and l.rows[1] or nil
    end })
end

-- which : l'onglet (search, places, recent, pins ; les noms d'avant mènent à Rechercher)
function PL.Show(which)
    if not ns.Ready() then return end
    Build()
    tab = (which and frame.pages[which]) and which or "search"
    Place()
    frame:Show()
    Refill()
    if tab == "search" then C_Timer.After(0.05, OpenKeyboard) else FocusRow(FirstList(), 1) end
    P.Dirty()
end

function PL.Hide()
    if ns.Keyboard and ns.Keyboard.Shown() then ns.Keyboard.Close() end
    if frame then frame:Hide() end
    P.Dirty()
end

function PL.Shown() return frame and frame:IsShown() or false end

function PL.Toggle()
    if PL.Shown() then PL.Hide() else PL.Show() end
end

-- Le contexte d'Aller à… : celui des fenêtres (la croix, A sur une ligne,
-- LB / RB les onglets), plus Y, View, LT / RT selon l'onglet
local function Label(key)
    return function()
        for _, hint in ipairs(HANDLERS[tab].hints) do
            if hint[1] == key then return hint[2] end
        end
    end
end

P.DefineContext("places", 52, function() return PL.Shown() and F.Top() == frame end, "window")
P.SetAction("places", "PAD4", function() Handle("y") end, Label("PAD4"))
-- (View : au chemin ; X : la taille de la carte, rien d'autre)
P.SetAction("places", "PADBACK", function() Handle("x") end, Label("PADBACK"))
P.SetAction("places", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
P.SetAction("places", "PAD2", Back, function() return tab == "places" and #path > 0 and "HINT_BACK" or "HINT_CLOSE" end)
P.SetAction("places", "PADLTRIGGER", function() CycleFilter(-1) end)
P.SetAction("places", "PADRTRIGGER", function() CycleFilter(1) end, Label("PADRTRIGGER"))
F.WINDOW_CONTEXTS.places = true

-- (tes épingles changent pendant que leur onglet est ouvert : la liste suit)
ns.On("MAP_REFRESH", function()
    if frame and frame:IsShown() and tab == "pins" then FillPins() end
end)
ns.On("MAP_HIDE", PL.Hide)
