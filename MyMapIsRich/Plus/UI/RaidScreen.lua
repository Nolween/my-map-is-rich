-- L'écran Raid (2.3.0, maquette « Raid ») : préparer un raid, ta liste de
-- courses. Une grande fenêtre (le jeu reste visible autour, 2.3.3), comme les autres
-- écrans d'objectif (les onglets de l'en-tête, LB / RB : ns.ObjectiveScreens).
--   1 · Ce que tu vises      les raids ; Soirées à couvrir ; ton rôle (ta
--                            spécialisation) ; Préparer ce raid (Menu) en fait
--                            ton objectif
--   2 · Ce qu'il faut réunir ajouter un objet (la recherche) ; ta liste (ce que
--                            tu as / ce qu'il faut, la quantité par soirée :
--                            LT / RT ou − / +, X retire) ; le coût de ce qui
--                            manque, aux prix relevés ; Remettre les préréglages
--   3 · Où l'avoir           l'objet choisi : toi-même (un de tes métiers),
--                            un marchand, un monstre, l'hôtel des ventes ; le
--                            trajet ; View au chemin, Y la carte
-- Écarts à la maquette : pas de date de raid ni d'« écrit par toi » ; pas de
-- « Faire faire » à un ami ni de réputation ; pas de chemin « Avant le raid »
-- (banque, boîte aux lettres, pierre de rencontre) ; View ajoute au chemin (la
-- maquette dit X, qui retire ici, comme dans sa liste).
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

local RS = {}
ns.RaidScreen = RS

local W, H = 1248, 680
local HEAD_H = 48
local COL1, COL2, COL3 = 300, 440, 484
local GAP = 12
local TOP = HEAD_H + GAP
local SEC_H = H - TOP
local MAX_RAIDS, ROWS, MAX_RESULTS, MAX_SRC = 7, 7, 4, 3
local GREEN, RED = { 0.25, 1, 0.25 }, { 1, 0.38, 0.38 }
local KIND = {
    self = { "RAID_KIND_SELF", { 0.36, 0.83, 0.36 } }, object = { "GEAR_KIND_OBJECT", { 0.36, 0.83, 0.36 } },
    vendor = { "GEAR_KIND_VENDOR", { 0.78, 0.75, 0.69 } }, ah = { "GEAR_KIND_AH", { 0.78, 0.75, 0.69 } },
    drop = { "GEAR_KIND_DROP", { 1, 0.38, 0.38 } }, world = { "GEAR_KIND_WORLD", { 0.78, 0.75, 0.69 } },
}
local KIND_COLORS = { walk = { 1, 0.82, 0 }, flight = { 0.18, 0.42, 0.88 }, boat = { 0.35, 0.62, 1 },
    zeppelin = { 1, 0.38, 0.32 }, portal = { 0.75, 0.45, 1 }, tram = { 0.65, 0.72, 0.8 }, teleport = { 0.45, 0.85, 1 } }

local win
local itemSel, srcSel = 1, 1
local raidRows, resultRows, srcCards = {}, {}, {}
local raids, needs, sources, results = {}, {}, {}, {}
local query = ""

local function RG() return ns.RaidGoal end
local function OS() return ns.ObjectiveScreens end
local function Level() return UnitLevel("player") or 1 end
local function Money(c) return ns.Prices and ns.Prices.Money(c) or tostring(c) end

local function Section(x, w, title)
    local s = CreateFrame("Frame", nil, win)
    s:SetPoint("TOPLEFT", win, "TOPLEFT", x, -TOP)
    s:SetSize(w, SEC_H)
    s.bg = s:CreateTexture(nil, "BACKGROUND")
    s.bg:SetAllPoints()
    UI.Fade(s.bg, "VERTICAL", "panelBottom", 0.97, "panelTop", 0.97)
    UI.Border(s, "panelEdge", 1)
    s.bar = s:CreateTexture(nil, "BORDER")
    s.bar:SetPoint("TOPLEFT", 3, -3)
    s.bar:SetPoint("TOPRIGHT", -3, -3)
    s.bar:SetHeight(30)
    UI.Fade(s.bar, "VERTICAL", "headerBottom", 0.95, "headerTop", 0.95)
    s.title = UI.Text(s, "GameFontNormal", title)
    s.title:SetPoint("TOPLEFT", 15, -11)
    s.side = UI.DimText(s, "")
    s.side:SetPoint("TOPRIGHT", -15, -12)
    s.title:SetPoint("RIGHT", s.side, "LEFT", -8, 0)
    s.title:SetJustifyH("LEFT")
    s.title:SetWordWrap(false)
    return s
end

local function ListButton(parent, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(h)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    UI.Fade(b.bg, "VERTICAL", "panelBottom", 1, "panelTop", 1)
    b.edge = UI.Border(b, "panelEdge", 1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    function b:SetSelected(on)
        if on then self.edge:SetColor(1, 0.82, 0, 1) else self.edge:SetColor("panelEdge", 1) end
    end
    return b
end

local function Icon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    return t
end

local function Small(parent, text, onClick)
    local b = UI.Button(parent, text, 22, 20, "grey")
    b:SetScript("OnClick", onClick)
    return b
end

---------------------------------------------------------------------------
-- Les colonnes
---------------------------------------------------------------------------
local function FillRaids(s)
    raids = RG().Raids()
    local chosen = RG().Chosen()
    for _, b in ipairs(raidRows) do b:Hide() end
    for i, d in ipairs(raids) do
        if i > MAX_RAIDS then break end
        local b = raidRows[i]
        b.mapID = d.mapID
        b.name:SetText(d.name)
        b.lvl:SetText(L.RAID_LEVEL:format(d.lo or 60))
        b:SetSelected(chosen and chosen.mapID == d.mapID)
        b:Show()
    end
    s.empty:SetShown(#raids == 0)
    local y = 40 + math.min(#raids, MAX_RAIDS) * 40 + 8
    s.well:ClearAllPoints()
    s.well:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
    s.well:SetPoint("RIGHT", s, "RIGHT", -10, 0)
    s.well.nights:SetText(tostring(RG().Nights()))
    s.well.role:SetText(RG().Role())
    local isGoal = ns.Goals and ns.Goals.Active() == "raid"
    s.make:SetText(isGoal and L.CRAFT_IS_GOAL or L.RAID_MAKE)
    s.make:SetEnabled(chosen ~= nil and not isGoal)
end

-- (2.3.5, maquette « Raid », décision du 5 décembre : la recherche prend tout
-- objet que l'addon connaît, pas seulement le catalogue des préréglages : ce
-- que fabriquent les recettes (potions, flacons, nourriture : Data/Recipes.lua)
-- et les composants des métiers (Data/Crafts.lua). Le catalogue d'abord)
local pool
local function Pool()
    if pool then return pool end
    pool = {}
    local seen = {}
    local function Add(id)
        if type(id) == "number" and id > 0 and not seen[id] then
            seen[id] = true
            pool[#pool + 1] = id
        end
    end
    for _, id in ipairs(RG().CATALOG) do Add(id) end
    for _, recipes in pairs(ns.RecipeData or {}) do
        for _, s in pairs(recipes) do
            if type(s) == "string" then Add(tonumber(s:match("^[^;]*;(%d+)"))) end
        end
    end
    for id in pairs(ns.CraftData or {}) do Add(id) end
    return pool
end

-- (au plus tant d'objets demandés au jeu par recherche : leurs noms arrivent
-- un par un, GET_ITEM_INFO_RECEIVED redessine)
local MAX_LOADS = 40

local function FillList(s)
    needs = RG().Needs()
    if itemSel > #needs then itemSel = math.max(1, #needs) end
    s.side:SetText(L.RAID_MISSING:format(RG().Missing()))
    -- (la recherche : les objets connus de l'addon, par leur nom dans ta langue)
    wipe(results)
    local q = query:lower()
    if q ~= "" then
        local loads = 0
        for _, id in ipairs(Pool()) do
            local name = GetItemInfo(id)
            if name and name:lower():find(q, 1, true) then
                results[#results + 1] = id
                if #results >= MAX_RESULTS then break end
            elseif not name and loads < MAX_LOADS and C_Item and C_Item.RequestLoadItemDataByID then
                loads = loads + 1
                pcall(C_Item.RequestLoadItemDataByID, id)
            end
        end
    end
    for _, r in ipairs(resultRows) do r:Hide() end
    local inList = {}
    for _, n in ipairs(needs) do inList[n.item] = true end
    for i, id in ipairs(results) do
        local r = resultRows[i]
        r.item = id
        r.text:SetText(GetItemInfo(id) or "…")
        r.act:SetText(inList[id] and L.RAID_ALREADY or L.RAID_ADD)
        r:Show()
    end
    s.noResult:SetShown(q ~= "" and #results == 0)
    local y = 76 + (q ~= "" and math.max(1, #results) * 26 + 4 or 0)
    -- (ta liste)
    local l = s.list
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
    l:SetPoint("RIGHT", s, "RIGHT", -10, 0)
    l.items = needs
    l:SetOffset(l.offset)
    s.empty:SetShown(#needs == 0)
    -- (tout acheter)
    local copper, unknown = RG().Shopping()
    s.buy.cost:SetText(copper > 0 and Money(copper) or "")
    s.buy.sub:SetText(unknown > 0 and L.CRAFT_NO_PRICE:format(unknown) or L.CRAFT_SEEN)
end

local function FillWhere(s)
    local n = needs[itemSel]
    for _, c in ipairs(srcCards) do c:Hide() end
    for _, g in ipairs(s.legs) do g:Hide() end
    s.legsLabel:Hide()
    if not n then
        s.side:SetText("")
        s.none:SetText(L.CRAFT_PICK_MAT)
        s.none:Show()
        s.queue:SetEnabled(false)
        s.map:SetEnabled(false)
        return
    end
    s.side:SetText(GetItemInfo(n.item) or "")
    sources = RG().Sources(n.item)
    if srcSel > #sources then srcSel = 1 end
    s.none:SetText(L.RAID_NO_SOURCE)
    s.none:SetShown(#sources == 0)
    local y = 42
    for i, x in ipairs(sources) do
        if i > MAX_SRC then break end
        local c = srcCards[i]
        c.index = i
        local k = KIND[x.kind]
        c.tagBox:SetShown(k ~= nil)
        if k then
            c.tag:SetText(UI.Upper(L[k[1]]))
            c.tag:SetTextColor(k[2][1], k[2][2], k[2][3])
            c.tagEdge:SetColor(k[2][1], k[2][2], k[2][3], 0.9)
            c.tagBox:SetWidth(math.ceil(c.tag:GetStringWidth()) + 10)
        end
        c.title:SetText(x.where or "")
        c.rate:SetText(x.price and Money(x.price) or "")
        local why
        if x.kind == "self" then why = L.RAID_WHY_SELF
        elseif x.kind == "object" then why = L.CRAFT_WHY_OBJECT:format(x.name or "?")
        elseif x.kind == "vendor" then why = L.CRAFT_WHY_VENDOR:format(x.name or "?")
        elseif x.kind == "drop" then why = L.CRAFT_WHY_DROP:format(x.name or "?")
        elseif x.kind == "ah" then
            why = L.GEAR_WHY_AH:format(Money(x.price), ns.RouteHud and ns.RouteHud.Duration(x.age or 0) or "")
        else why = L.CRAFT_WHY_WORLD:format(x.count or 0) end
        c.why:SetText(why)
        local h = 34 + math.ceil(c.why:GetStringHeight()) + 10
        c:SetHeight(h)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
        c:SetPoint("RIGHT", s, "RIGHT", -10, 0)
        c:SetSelected(i == srcSel)
        c:Show()
        y = y + h + 6
    end
    local x = sources[srcSel]
    local point = x and x.point
    local p = point and ns.Travel and ns.Travel.Preview and ns.Travel.Preview(point)
    if p and p.legs and #p.legs > 0 then
        s.legsLabel:ClearAllPoints()
        s.legsLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -(y + 6))
        s.legsLabel:SetText(UI.Upper(L.LEVEL_HOW_TO_GO:format(ns.RouteHud and ns.RouteHud.Duration(p.secs) or "")))
        s.legsLabel:Show()
        y = y + 6 + 18
        local tot = 0
        for _, leg in ipairs(p.legs) do tot = tot + math.max(1, leg.secs or 1) end
        local width = COL3 - 28 - (#p.legs - 1) * 3
        local lx = 14
        for k, leg in ipairs(p.legs) do
            if k > #s.legs then break end
            local g = s.legs[k]
            local w = math.max(30, math.floor(width * math.max(1, leg.secs or 1) / tot))
            g:ClearAllPoints()
            g:SetPoint("TOPLEFT", s, "TOPLEFT", lx, -y)
            g:SetWidth(w)
            local lc = KIND_COLORS[leg.kind] or KIND_COLORS.walk
            g.bar:SetColorTexture(lc[1], lc[2], lc[3], 1)
            g.how:SetText(ns.Travel.LegText(leg))
            g.time:SetText(ns.RouteHud and ns.RouteHud.Duration(leg.secs or 0) or "")
            g:Show()
            lx = lx + w + 3
        end
    end
    s.queue:SetEnabled(point ~= nil)
    s.map:SetEnabled(point ~= nil)
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
function RS.AddPath()
    local n, x = needs[itemSel], sources[srcSel]
    if not (n and x and x.point and ns.Travel) then return end
    local g = ns.Travel.Copy(x.point)
    local name = GetItemInfo(n.item) or g.name
    g.name = name
    ns.Travel.Enqueue(g)
    ns.Print(L.GEAR_ADDED_PATH:format(name or "?"))
end

function RS.Make()
    local d = RG().Chosen()
    if not d then return end
    RG().MakeGoal()
    ns.Print(L.RAID_GOAL_SET:format(d.name))
    RS.Refresh()
end

-- LT / RT : la quantité de l'objet choisi
-- (LT à 1 retire l'objet : X garde son sens, la taille de la carte, décision
-- du joueur du 6 décembre)
function RS.Count(dir)
    local n = needs[itemSel]
    if not n then return end
    if dir < 0 and n.per <= 1 then return RS.Remove() end
    RG().SetCount(n.item, n.per + dir)
end

-- Retirer l'objet choisi (LT sous 1, ou son bouton à la souris)
function RS.Remove()
    local n = needs[itemSel]
    if n then RG().Remove(n.item) end
end

function RS.Show()
    local x = sources[srcSel]
    local view = ns.Map and ns.Map.View
    local Pl = ns.TravelPlanner
    if not (x and x.point and view and Pl and ns.MapShown() and view.Glide) then return end
    local u, v = Pl.UV(x.point)
    if not u then return end
    RS.Close()
    if ns.MapNav and ns.MapNav.SetFollow then ns.MapNav.SetFollow(false) end
    local _, _, zoom = view.Now()
    view.Glide(u, v, math.max(14, zoom or 1))
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function BuildRow(l)
    local b = ListButton(l, 44)
    b.icon = Icon(b, 30)
    b.icon:SetPoint("LEFT", 8, 0)
    b.del = Small(b, "x", function(self) local r = self:GetParent(); if r.need then RG().Remove(r.need.item) end end)
    b.del:SetPoint("RIGHT", -6, 0)
    b.del.noGamepad = true
    b.plus = Small(b, "+", function(self) local r = self:GetParent(); if r.need then RG().SetCount(r.need.item, r.need.per + 1) end end)
    b.plus:SetPoint("RIGHT", b.del, "LEFT", -8, 0)
    b.plus.noGamepad = true
    b.per = UI.Text(b, "GameFontHighlightSmall")
    b.per:SetPoint("RIGHT", b.plus, "LEFT", -4, 0)
    b.minus = Small(b, "-", function(self) local r = self:GetParent(); if r.need then RG().SetCount(r.need.item, r.need.per - 1) end end)
    b.minus:SetPoint("RIGHT", b.per, "LEFT", -4, 0)
    b.minus.noGamepad = true
    b.have = UI.Text(b, "GameFontHighlight")
    b.have:SetPoint("RIGHT", b.minus, "LEFT", -10, 0)
    b.name = UI.Text(b, "GameFontHighlight")
    b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 10, -1)
    b.name:SetPoint("RIGHT", b.have, "LEFT", -8, 0)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.note = UI.DimText(b, "")
    b.note:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 10, 1)
    b.note:SetPoint("RIGHT", b.have, "LEFT", -8, 0)
    b.note:SetJustifyH("LEFT")
    b.note:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
        if self.index then itemSel, srcSel = self.index, 1 end
        RS.Refresh()
    end)
    b:SetScript("OnEnter", function(self)
        if self.index and F.Current and F.Current() == self and itemSel ~= self.index then
            itemSel, srcSel = self.index, 1
            RS.Refresh()
        end
    end)
    return b
end

local function PaintRow(b, n, i)
    b.need, b.index = n, i
    local name, _, _, _, _, _, _, _, _, icon = GetItemInfo(n.item)
    b.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    b.name:SetText(name or "…")
    local best = RG().Sources(n.item)[1]
    b.note:SetText(best and best.where or L.RAID_NO_SOURCE_SHORT)
    local ok = n.have >= n.need
    b.have:SetText(("%d / %d"):format(n.have, n.need))
    local c = ok and GREEN or RED
    b.have:SetTextColor(c[1], c[2], c[3])
    b.per:SetText(tostring(n.per))
    b:SetSelected(i == itemSel)
end

local function Build()
    if win then return end
    win = CreateFrame("Frame", "MyMapIsRichRaid", UIParent)
    -- (2.3.6 : la fenêtre grossit d'un bloc avec la taille du texte)
    UI.Zoom(win)
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetFrameLevel(8700)
    win:SetToplevel(true)
    win:EnableMouse(true)
    win:Hide()
    local head = CreateFrame("Frame", nil, win)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(HEAD_H)
    OS().Frame(win, head)
    head.bg = head:CreateTexture(nil, "BACKGROUND")
    head.bg:SetAllPoints()
    UI.Fade(head.bg, "VERTICAL", "headerBottom", 0.97, "headerTop", 0.97)
    UI.Border(head, "panelEdge", 1)
    head.name = UI.Text(head, "GameFontNormalLarge")
    head.name:SetPoint("LEFT", 16, 0)
    head.who = UI.DimText(head, "")
    head.who:SetPoint("LEFT", head.name, "RIGHT", 6, -1)
    head.close = UI.CloseButton(head, 26, function() RS.Close() end)
    head.close:SetPoint("RIGHT", -10, 0)
    head.close.noGamepad = true
    head.where = UI.DimText(head, "")
    head.where:SetPoint("RIGHT", head.close, "LEFT", -12, 0)
    win.head = head
    -- 1 · ce que tu vises
    local c1 = Section(0, COL1, L.LEVEL_COL1)
    for i = 1, MAX_RAIDS do
        local b = ListButton(c1, 36)
        b:SetPoint("TOPLEFT", c1, "TOPLEFT", 10, -(40 + (i - 1) * 40))
        b:SetPoint("RIGHT", c1, "RIGHT", -10, 0)
        b.lvl = UI.DimText(b, "")
        b.lvl:SetPoint("RIGHT", -10, 0)
        b.name = UI.Text(b, "GameFontHighlight")
        b.name:SetPoint("LEFT", 10, 0)
        b.name:SetPoint("RIGHT", b.lvl, "LEFT", -6, 0)
        b.name:SetJustifyH("LEFT")
        b.name:SetWordWrap(false)
        b:SetScript("OnClick", function(self)
            RG().Choose(self.mapID)
            itemSel, srcSel = 1, 1
            RS.Refresh()
        end)
        b:Hide()
        raidRows[i] = b
    end
    c1.empty = UI.DimText(c1, L.RAID_NONE)
    c1.empty:SetPoint("TOPLEFT", 14, -46)
    c1.empty:SetPoint("RIGHT", c1, "RIGHT", -14, 0)
    c1.empty:SetJustifyH("LEFT")
    local well = UI.Well(c1)
    well:SetHeight(120)
    well.label = UI.Text(well, "GameFontHighlight", L.RAID_NIGHTS)
    well.label:SetPoint("TOPLEFT", 12, -14)
    well.plus = UI.Button(well, ">", 24, 22, "grey")
    well.plus:SetPoint("TOPRIGHT", -12, -10)
    well.plus:SetScript("OnClick", function() RG().SetNights(RG().Nights() + 1) end)
    well.nights = UI.Text(well, "GameFontHighlight")
    well.nights:SetPoint("RIGHT", well.plus, "LEFT", -8, 0)
    well.minus = UI.Button(well, "<", 24, 22, "grey")
    well.minus:SetPoint("RIGHT", well.nights, "LEFT", -8, 0)
    well.minus:SetScript("OnClick", function() RG().SetNights(RG().Nights() - 1) end)
    well.roleLabel = UI.Text(well, "GameFontHighlight", L.RAID_ROLE)
    well.roleLabel:SetPoint("TOPLEFT", 12, -44)
    well.role = UI.DimText(well, "")
    well.role:SetPoint("TOPRIGHT", -12, -45)
    well.note = UI.DimText(well, L.RAID_NOTE)
    well.note:SetPoint("TOPLEFT", 12, -70)
    well.note:SetPoint("RIGHT", well, "RIGHT", -12, 0)
    well.note:SetJustifyH("LEFT")
    c1.well = well
    c1.make = UI.Button(c1, L.RAID_MAKE, COL1 - 20, 32, "red")
    c1.make:SetPoint("BOTTOMLEFT", 10, 54)
    c1.make.glyph = UI.CreateGlyph(c1.make, 18)
    c1.make.glyph:SetPoint("LEFT", 8, 0)
    c1.make.glyph:SetKey("PADFORWARD")
    c1.make.noGamepad = true
    c1.make:SetScript("OnClick", function() RS.Make() end)
    c1.foot = UI.Text(c1, "GameFontDisableSmall", L.RAID_FOOT1)
    c1.foot:SetPoint("BOTTOMLEFT", 12, 12)
    c1.foot:SetPoint("RIGHT", c1, "RIGHT", -12, 0)
    c1.foot:SetJustifyH("LEFT")
    win.c1 = c1
    -- 2 · ce qu'il faut réunir
    local c2 = Section(COL1 + GAP, COL2, L.DG_COL2)
    local box = CreateFrame("EditBox", nil, c2)
    box:SetPoint("TOPLEFT", 10, -40)
    box:SetPoint("RIGHT", c2, "RIGHT", -10, 0)
    box:SetHeight(28)
    box:SetFontObject(UI.InputFont("GameFontHighlight", box))
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    box:SetTextInsets(26, 6, 0, 0)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    UI.SkinInput(box)
    box.plus = UI.Text(box, "GameFontNormal", "+")
    box.plus:SetPoint("LEFT", 9, 0)
    box.hint = UI.DimText(box, L.RAID_SEARCH)
    box.hint:SetPoint("LEFT", 26, 0)
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        query = self:GetText() or ""
        if RS.Shown() then RS.Refresh() end
    end)
    c2.box = box
    for i = 1, MAX_RESULTS do
        local r = ListButton(c2, 24)
        r:SetPoint("TOPLEFT", c2, "TOPLEFT", 10, -(70 + (i - 1) * 26))
        r:SetPoint("RIGHT", c2, "RIGHT", -10, 0)
        r.act = UI.Text(r, "GameFontNormalSmall")
        r.act:SetPoint("RIGHT", -8, 0)
        r.text = UI.Text(r, "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", 10, 0)
        r.text:SetPoint("RIGHT", r.act, "LEFT", -6, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r:SetScript("OnClick", function(self)
            if self.item and RG().Add(self.item) then ns.Print(L.RAID_ADDED:format(GetItemInfo(self.item) or "?")) end
            box:SetText("")
            box:ClearFocus()
        end)
        r:Hide()
        resultRows[i] = r
    end
    c2.noResult = UI.DimText(c2, L.RAID_NO_RESULT)
    c2.noResult:SetPoint("TOPLEFT", 14, -74)
    local l = CreateFrame("Frame", nil, c2)
    l:SetHeight(ROWS * 48)
    l.rows, l.items, l.offset, l.numRows = {}, {}, 0, ROWS
    for i = 1, ROWS do
        local row = BuildRow(l)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 48)
        row:SetPoint("RIGHT", l, "RIGHT", 0, 0)
        row:Hide()
        l.rows[i] = row
    end
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(self.offset - delta) end)
    function l:SetOffset(o)
        local maxOff = math.max(0, #self.items - self.numRows)
        self.offset = math.max(0, math.min(math.floor(o or 0), maxOff))
        for i, row in ipairs(self.rows) do
            local n = self.items[self.offset + i]
            if n then
                PaintRow(row, n, self.offset + i)
                row:Show()
            else
                row.need, row.index = nil, nil
                row:Hide()
            end
        end
    end
    c2.list = l
    c2.empty = UI.DimText(c2, L.RAID_EMPTY)
    c2.empty:SetPoint("TOPLEFT", 14, -80)
    c2.empty:SetPoint("RIGHT", c2, "RIGHT", -14, 0)
    c2.empty:SetJustifyH("LEFT")
    c2.hint = UI.Text(c2, "GameFontDisableSmall", L.RAID_LIST_HINT)
    c2.hint:SetPoint("BOTTOMLEFT", 14, 92)
    c2.hint:SetPoint("RIGHT", c2, "RIGHT", -14, 0)
    c2.hint:SetJustifyH("LEFT")
    c2.reset = UI.Button(c2, L.RAID_RESET, 180, 22, "grey")
    c2.reset:SetPoint("BOTTOMRIGHT", -10, 66)
    c2.reset:SetScript("OnClick", function() RG().Reset() end)
    local buy = UI.Well(c2)
    buy:SetPoint("BOTTOMLEFT", 10, 10)
    buy:SetPoint("BOTTOMRIGHT", -10, 10)
    buy:SetHeight(52)
    buy.title = UI.Text(buy, "GameFontHighlight", L.RAID_BUY)
    buy.title:SetPoint("TOPLEFT", 12, -10)
    buy.sub = UI.DimText(buy, "")
    buy.sub:SetPoint("TOPLEFT", buy.title, "BOTTOMLEFT", 0, -4)
    buy.cost = UI.Text(buy, "GameFontHighlight")
    buy.cost:SetPoint("RIGHT", -12, 0)
    c2.buy = buy
    win.c2 = c2
    -- 3 · où l'avoir
    local c3 = Section(COL1 + GAP + COL2 + GAP, COL3, L.GEAR_COL3)
    c3.none = UI.DimText(c3, "")
    c3.none:SetPoint("TOPLEFT", 14, -46)
    c3.none:SetPoint("RIGHT", c3, "RIGHT", -14, 0)
    c3.none:SetJustifyH("LEFT")
    for i = 1, MAX_SRC do
        local c = ListButton(c3, 70)
        c.tagBox = CreateFrame("Frame", nil, c)
        c.tagBox:SetHeight(16)
        c.tagBox:SetPoint("TOPLEFT", 12, -10)
        c.tagEdge = UI.Border(c.tagBox, 1, 1, 1, 0.9)
        c.tag = UI.Text(c.tagBox, "GameFontNormalSmall")
        c.tag:SetPoint("CENTER", 0, 0)
        c.rate = UI.Text(c, "GameFontHighlightSmall")
        c.rate:SetPoint("TOPRIGHT", -12, -11)
        c.rate:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
        c.title = UI.Text(c, "GameFontNormal")
        c.title:SetPoint("LEFT", c.tagBox, "RIGHT", 8, 0)
        c.title:SetPoint("RIGHT", c.rate, "LEFT", -8, 0)
        c.title:SetJustifyH("LEFT")
        c.title:SetWordWrap(false)
        c.why = UI.DimText(c, "", "GameFontHighlightSmall")
        c.why:SetPoint("TOPLEFT", 12, -34)
        c.why:SetPoint("RIGHT", c, "RIGHT", -12, 0)
        c.why:SetJustifyH("LEFT")
        c:SetScript("OnClick", function(self)
            srcSel = self.index
            RS.Refresh()
        end)
        c:Hide()
        srcCards[i] = c
    end
    c3.legsLabel = UI.Text(c3, "GameFontDisableSmall")
    c3.legs = {}
    for k = 1, 4 do
        local g = CreateFrame("Frame", nil, c3)
        g:SetHeight(40)
        g.bar = g:CreateTexture(nil, "ARTWORK")
        g.bar:SetPoint("TOPLEFT")
        g.bar:SetPoint("TOPRIGHT")
        g.bar:SetHeight(6)
        g.how = UI.Text(g, "GameFontHighlightSmall")
        g.how:SetPoint("TOPLEFT", 0, -10)
        g.how:SetPoint("RIGHT", g, "RIGHT", 0, 0)
        g.how:SetJustifyH("LEFT")
        g.how:SetWordWrap(false)
        g.time = UI.DimText(g, "")
        g.time:SetPoint("TOPLEFT", g.how, "BOTTOMLEFT", 0, -2)
        g:Hide()
        c3.legs[k] = g
    end
    local half = math.floor((COL3 - 20 - 6) / 2)
    local function Btn(text, style, key)
        local b = UI.Button(c3, text, half, 34, style)
        b.glyph = UI.CreateGlyph(b, 18)
        b.glyph:SetPoint("LEFT", 8, 0)
        b.glyph:SetKey(key)
        b.noGamepad = true
        return b
    end
    c3.queue = Btn(L.ACT_QUEUE, "red", "PADBACK")
    c3.queue:SetPoint("BOTTOMLEFT", 10, 10)
    c3.queue:SetScript("OnClick", function() RS.AddPath() end)
    c3.map = Btn(L.LEVEL_SHOW, "grey", "PAD4")
    c3.map:SetPoint("LEFT", c3.queue, "RIGHT", 6, 0)
    c3.map:SetScript("OnClick", function() RS.Show() end)
    win.c3 = c3
    F.RegisterWindow(win, {
        onBack = function() RS.Close() end,
        onY = function() RS.Show() end,
        yHint = "LEVEL_SHOW",
        first = function() return c2.list.rows[1]:IsShown() and c2.list.rows[1] or raidRows[1] end,
    })
    if ns.Map then ns.Map.Cursor.AddRoot(win) end
end

function RS.Refresh()
    if not (win and win:IsShown() and RG()) then return end
    local head = win.head
    head.name:SetText(UnitName("player") or "")
    head.who:SetText(L.LEVEL_WHO:format(UnitRace and UnitRace("player") or "", UnitClass and UnitClass("player") or "", Level()))
    local zone, sub = GetRealZoneText and GetRealZoneText() or "", GetSubZoneText and GetSubZoneText() or ""
    head.where:SetText(sub ~= "" and sub ~= zone and (zone .. " · " .. sub) or zone)
    if OS() then OS().Tabs(head, "raid", OS().MakeTab) end
    FillRaids(win.c1)
    FillList(win.c2)
    FillWhere(win.c3)
    local pad = ns.PadUI()
    for _, b in ipairs({ win.c3.queue, win.c3.map, win.c1.make }) do
        b.glyph:SetShown(pad)
        b:GetFontString():ClearAllPoints()
        if pad then b:GetFontString():SetPoint("LEFT", 32, 0) else b:GetFontString():SetPoint("CENTER") end
    end
end

function RS.Open()
    if not (ns.db and RG()) then return end
    Build()
    OS().Place(win)
    itemSel, srcSel = 1, 1
    win:Show()
    win:Raise()
    -- (les objets de ta liste : demandés au serveur, pour leur nom et leur icône)
    for _, x in ipairs(RG().List()) do
        if not GetItemInfo(x[1]) and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, x[1]) end
    end
    RS.Refresh()
end

function RS.Close() if win then win:Hide() end end
function RS.Shown() return win ~= nil and win:IsShown() end
function RS.Toggle() if RS.Shown() then RS.Close() else RS.Open() end end

if ns.ObjectiveScreens then
    ns.ObjectiveScreens.Register({ key = "raid", label = "GOAL_RAID", order = 3, Open = RS.Open, Close = RS.Close, Shown = RS.Shown })
end

-- À la manette : la croix d'un élément à l'autre, A les presse ; View au
-- chemin, Menu Préparer ce raid, LT / RT la quantité (LT à 1 retire), Y la
-- carte, X la taille de la carte, LB / RB l'objectif d'à côté, B ferme
P.DefineContext("raidscreen", 58, function() return RS.Shown() and F.Top() == win end, "window")
P.SetAction("raidscreen", "PADBACK", function() RS.AddPath() end, "LEVEL_HINT_ADD")
P.SetAction("raidscreen", "PADFORWARD", function() RS.Make() end, "CRAFT_HINT_MAKE")
P.SetAction("raidscreen", "PADLTRIGGER", function() RS.Count(-1) end, function()
    local n = needs[itemSel]
    return (n and n.per <= 1) and "RAID_HINT_REMOVE" or nil
end)
P.SetAction("raidscreen", "PADRTRIGGER", function() RS.Count(1) end, "RAID_HINT_COUNT")
P.SetAction("raidscreen", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
P.SetAction("raidscreen", "PADLSHOULDER", function() if OS() then OS().Cycle("raid", -1) end end)
P.SetAction("raidscreen", "PADRSHOULDER", function() if OS() then OS().Cycle("raid", 1) end end, function()
    return OS() and #OS().list > 1 and "DG_HINT_GOAL" or nil
end)
P.SetAction("raidscreen", "PAD2", function() RS.Close() end, "HINT_CLOSE")
F.WINDOW_CONTEXTS.raidscreen = true

for _, e in ipairs({ "RAID", "GOAL", "OPTIONS", "PRICES", "CRAFTS" }) do
    ns.On(e, function() if RS.Shown() then RS.Refresh() end end)
end
local items = CreateFrame("Frame")
pcall(items.RegisterEvent, items, "GET_ITEM_INFO_RECEIVED")
-- (le serveur envoie les objets un par un : un seul redessin pour la rafale)
local waiting = false
items:SetScript("OnEvent", function()
    if waiting or not RS.Shown() then return end
    waiting = true
    C_Timer.After(0.5, function()
        waiting = false
        RS.Refresh()
    end)
end)
