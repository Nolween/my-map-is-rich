-- La catégorie Réglages de la fenêtre (3.4.0, maquettes « Réglages repensés »,
-- page 9b du canevas « My Map Is Rich 3 »). On part de ce que le joueur veut
-- changer, pas du vocabulaire de l'addon :
--   « Que veux-tu régler ? »  l'entrée : cinq familles, chacune dit l'état de
--                             ses sujets ; cinq gestes pour qui sait ce qu'il
--                             veut ; « La tour » et « Tout remettre d'origine »
--   une famille               sa liste de sujets à gauche (leur état, un point
--                             or quand le joueur y a touché), la page du sujet
--                             choisi à droite (UI/SettingsPages.lua : K.BuildSubject)
--   la recherche              « Chercher un réglage… » (Y à la manette) : le nom
--                             d'un sujet ou d'un réglage mène à sa page
-- Chaque réglage a une page, et des portes : le rail des calques, « Régler › »
-- des écrans d'objectif, la carte, la tour. Les sujets sont ceux de K.Rubric
-- (UI/SettingsPages.lua, UI/MapPage.lua), plus un par calque de la carte, tiré
-- de UI/Layers.lua. Les deux éditent le même réglage.
-- Pas de colonne d'aperçu pour l'instant (la maquette en montre une à droite).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local K = ns.SettingsKit

local Nav = {}
ns.SettingsNav = Nav

local GAP = UI.PAGE_GAP
local TOP = 38            -- (le haut des panneaux, sous la bande)
local LIST_W = 270        -- (la liste des sujets d'une famille)
local I = "Interface\\Icons\\"

Nav.FAMILIES = {
    { id = "map", label = "NAV_F_MAP", desc = "NAV_F_MAP_DESC", icon = I .. "INV_Misc_Map_01" },
    { id = "go", label = "NAV_F_GO", desc = "NAV_F_GO_DESC", icon = I .. "Ability_Rogue_Sprint" },
    { id = "quests", label = "NAV_F_QUESTS", desc = "NAV_F_QUESTS_DESC", icon = I .. "INV_Misc_Book_08" },
    { id = "group", label = "NAV_F_GROUP", desc = "NAV_F_GROUP_DESC", icon = I .. "Spell_Holy_PrayerOfFortitude" },
    { id = "comfort", label = "NAV_F_COMFORT", desc = "NAV_F_COMFORT_DESC", icon = I .. "Trade_Engineering" },
}

local function Family(id)
    for _, f in ipairs(Nav.FAMILIES) do if f.id == id then return f end end
end

---------------------------------------------------------------------------
-- Les sujets : ceux de K.Rubric, et un par calque de la carte
---------------------------------------------------------------------------
local layerSubjects = {}

-- Le sujet d'un calque : s'il est montré, puis chacun de ses détails (les mêmes
-- que ceux du rail : UI/Layers.lua)
local function LayerSubject(layer, order)
    local id = "layer:" .. layer.id
    if layerSubjects[id] then return layerSubjects[id] end
    local LY = ns.Layers
    local r = { id = id, family = "map", order = order, text = L[layer.label], intro = "NAV_D_LAYER",
        layer = layer, icon = layer.texture,
        state = function()
            return (LY.Available(layer) and LY.IsOn(layer)) and L.NAV_SHOWN or L.NAV_HIDDEN
        end,
        build = function(c)
            local total = 1 + #layer.details
            local half = math.ceil(total / 2)
            -- (la même phrase pour tous les calques : pas dans la recherche)
            local sink = c.sink
            c.sink = nil
            K.Row(c, L.NAV_LAYER_SHOW, nil, function() return LY.IsOn(layer) end,
                function(on) LY.Set(layer, on) end, { enabled = function() return LY.Available(layer) end })
            c.sink = sink
            if half == 1 then K.Next(c) end
            for i, d in ipairs(layer.details) do
                K.Row(c, L[d[1]], nil, function() return LY.DetailOn(d) end,
                    function(on) LY.SetDetail(d, on) end,
                    { enabled = function() return LY.DetailAvailable(layer, d) end })
                if i + 1 == half then K.Next(c) end
            end
            if #layer.details == 0 then K.Text(c, L.LAYERS_NO_DETAILS, true) end
            -- (2.3.4 : en Métiers, Équipement et Raid, les quêtes sont cachées par l'objectif)
            if layer.id == "quests" then
                local quiet = K.Text(c, L.LAYERS_QUESTS_QUIET, true)
                c.ctx.Add(function() quiet:SetShown(ns.Goals ~= nil and ns.Goals.HidesQuests() or false) end)
            end
        end }
    layerSubjects[id] = r
    return r
end

-- Les sujets d'une famille, dans l'ordre
function Nav.Subjects(famId)
    local out = {}
    for _, r in ipairs(K.RUBRICS) do
        if r.family == famId then out[#out + 1] = r end
    end
    if famId == "map" then
        local LY = ns.Layers
        if LY and LY.List then
            for i, layer in ipairs(LY.List()) do out[#out + 1] = LayerSubject(layer, 4 + i / 100) end
        end
    end
    table.sort(out, function(a, b) return a.order < b.order end)
    return out
end

-- Un sujet par son nom : sa famille et lui
function Nav.Find(id)
    for _, f in ipairs(Nav.FAMILIES) do
        for _, r in ipairs(Nav.Subjects(f.id)) do
            if r.id == id then return f, r end
        end
    end
end

-- Où mène un nom d'avant la 3.4.0 (ou d'une porte) : la page (« home » ou une
-- famille) et le sujet à montrer
local OLD = {
    essential = "home", display = { "map", "map" }, travel = { "go", "walk" }, quests = { "quests", "tracker" },
    guide = { "quests", "modules" }, goals = { "quests", "modules" }, interface = { "comfort", "look" },
}

function Nav.Resolve(sub, arg)
    if sub == nil or sub == "home" then return "home", nil end
    if Family(sub) then return sub, arg end
    if type(sub) == "string" and sub:sub(1, 6) == "layer:" then return "map", sub end
    local old = OLD[sub]
    if old == "home" then return "home", nil end
    if old then return old[1], arg or old[2] end
    local f = Nav.Find(sub)
    if f then return f.id, sub end
    return "home", nil
end

---------------------------------------------------------------------------
-- Petites pièces
---------------------------------------------------------------------------
local function StateOf(r)
    if not r.state then return "" end
    local ok, v = pcall(r.state)
    return ok and v or ""
end

-- Un élément de liste : le nom, l'état à droite (précédé d'une puce or quand
-- le joueur a changé quelque chose)
local function MakeRow(parent, h)
    local b = UI.NavButton(parent, h)
    b:SetLevel(2)
    return b
end

local function PaintRow(b, r)
    local state = StateOf(r)
    if K.Modified(r) then state = "|cffffd100" .. ns.BULLET .. "|r" .. state end
    b.count:SetText(state)
end

-- La bande du haut : (retour), le titre, sa phrase, la recherche. Rend la
-- recherche (Y à la manette : page.pad.onY).
local function Band(page, W, title, desc, back)
    local x = 0
    if back then
        local b = UI.Button(page, L.NAV_BACK, 90, 24, "grey")
        b:SetWidth(math.ceil(b:GetFontString():GetStringWidth() or 60) + 28)
        b:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -4)
        b:SetScript("OnClick", function() UI.Show("settings", "home") end)
        x = b:GetWidth() + 12
    end
    local box = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    box:SetAutoFocus(false)
    box:SetFontObject(UI.InputFont("ChatFontNormal", box))
    box:SetSize(240, 22)
    box:SetPoint("TOPRIGHT", page, "TOPRIGHT", -8, -5)
    UI.SkinInput(box)
    box.hint = UI.DimText(box, L.NAV_SEARCH, "GameFontDisableSmall")
    box.hint:SetPoint("LEFT", 2, 0)
    local t = UI.Text(page, "GameFontNormalLarge", title)
    t:SetPoint("LEFT", page, "TOPLEFT", x, -16)
    local d = UI.DimText(page, desc)
    d:SetPoint("LEFT", t, "RIGHT", 14, 0)
    d:SetPoint("RIGHT", box, "LEFT", -18, 0)
    d:SetJustifyH("LEFT")
    d:SetWordWrap(false)
    return box
end

---------------------------------------------------------------------------
-- La recherche : le nom d'un sujet, ou d'un réglage (les libellés notés à la
-- construction des pages : K.BuildSubject, r.index)
---------------------------------------------------------------------------
-- Toutes les pages construites, une fois, la première fois qu'on cherche
function Nav.EnsureAll()
    if Nav.allBuilt then return end
    Nav.allBuilt = true
    for _, f in ipairs(Nav.FAMILIES) do
        local page = UI.EnsurePage and UI.EnsurePage("settings", f.id)
        if page and page.nav then page.nav.BuildAll() end
    end
end

local MAX_RESULTS = 9

function Nav.Search(q)
    q = (q or ""):lower()
    q = q:gsub("^%s+", ""):gsub("%s+$", "")
    if #q < 2 then return {} end
    Nav.EnsureAll()
    local out, seen = {}, {}
    local function Add(f, r, label)
        local key = r.id .. "|" .. label
        if seen[key] or #out >= MAX_RESULTS then return end
        seen[key] = true
        out[#out + 1] = { family = f, subject = r, label = label }
    end
    for _, f in ipairs(Nav.FAMILIES) do
        for _, r in ipairs(Nav.Subjects(f.id)) do
            local name = K.Name(r)
            if name:lower():find(q, 1, true) then Add(f, r, name) end
        end
    end
    for _, f in ipairs(Nav.FAMILIES) do
        for _, r in ipairs(Nav.Subjects(f.id)) do
            for _, label in ipairs(r.index or {}) do
                if label:lower():find(q, 1, true) then Add(f, r, label) end
            end
        end
    end
    return out
end

-- Écrire dans le champ : à la souris, le vrai clavier (le champ prend la main) ;
-- à la manette, le clavier virtuel (UI/Keyboard.lua), comme la recherche de
-- « Aller à… ». Un champ qui prend la main au clavier d'une manette ne se quitterait pas.
function Nav.TypeIn(box)
    if ns.PadUI and ns.PadUI() and ns.Keyboard then
        ns.Keyboard.Open(box)
    else
        box:SetFocus()
    end
end

-- La liste des résultats, sous la recherche
local function SearchResults(page, box)
    local panel = UI.Inset(page)
    panel:SetFrameLevel(page:GetFrameLevel() + 40)
    panel:SetSize(440, 10)
    panel:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -6)
    panel:EnableMouse(true)
    panel:Hide()
    local none = UI.DimText(panel, L.NAV_SEARCH_NONE)
    none:SetPoint("TOPLEFT", 12, -12)
    none:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
    none:SetJustifyH("LEFT")
    local rows = {}
    for i = 1, MAX_RESULTS do
        local b = MakeRow(panel, 28)
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6 - (i - 1) * 30)
        b:SetPoint("RIGHT", panel, "RIGHT", -6, 0)
        b:SetScript("OnClick", function(self)
            local hit = self.hit
            box:SetText("")
            box:ClearFocus()
            if hit then UI.Show("settings", hit.family.id, hit.subject.id) end
        end)
        b:Hide()
        rows[i] = b
    end
    local function Update()
        local text = box:GetText() or ""
        box.hint:SetShown(text == "")
        if #text < 2 then
            panel:Hide()
            return
        end
        local hits = Nav.Search(text)
        for i, b in ipairs(rows) do
            local hit = hits[i]
            b.hit = hit
            b:SetShown(hit ~= nil)
            if hit then
                b.text:SetText(hit.label)
                b.count:SetText(L[hit.family.label] .. ns.SEP .. K.Name(hit.subject))
            end
        end
        none:SetShown(#hits == 0)
        panel:SetHeight(#hits == 0 and 40 or (#hits * 30 + 12))
        panel:Show()
    end
    box:SetScript("OnTextChanged", Update)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
        panel:Hide()
    end)
    box:SetScript("OnEnterPressed", function(self)
        local first = rows[1]
        if first and first:IsShown() and first.hit then
            first:Click()
        else
            self:ClearFocus()
        end
    end)
    page:HookScript("OnHide", function()
        box:SetText("")
        box:ClearFocus()
        panel:Hide()
    end)
end

---------------------------------------------------------------------------
-- L'entrée : « Que veux-tu régler ? »
---------------------------------------------------------------------------
local COL_H = 270

function UI.BuildSettingsHome(page, W, H, Add)
    local ctx = K.Context(Add)
    local box = Band(page, W, L.NAV_ASK, L.NAV_ASK_DESC, false)
    SearchResults(page, box)
    local colW = math.floor((W - 4 * GAP) / 5)
    local rowsByFamily = {}
    local firstRow

    -- (1) cinq familles : ce qu'elles règlent, et l'état de chaque sujet
    for i, fam in ipairs(Nav.FAMILIES) do
        local p = UI.Inset(page)
        p:SetPoint("TOPLEFT", page, "TOPLEFT", (i - 1) * (colW + GAP), -TOP)
        p:SetSize(colW, COL_H)
        local icon = p:CreateTexture(nil, "ARTWORK")
        icon:SetSize(28, 28)
        icon:SetPoint("TOPLEFT", 10, -10)
        icon:SetTexture(fam.icon)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local t = UI.Text(p, "GameFontNormal", L[fam.label])
        t:SetPoint("LEFT", icon, "RIGHT", 8, 0)
        t:SetPoint("RIGHT", p, "RIGHT", -8, 0)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
        local d = UI.DimText(p, L[fam.desc])
        d:SetPoint("TOPLEFT", 12, -48)
        d:SetWidth(colW - 24)
        d:SetJustifyH("LEFT")
        if d.SetMaxLines then d:SetMaxLines(3) end
        local y = -100
        local rows = {}
        local layerDone = false
        for _, r in ipairs(Nav.Subjects(fam.id)) do
            -- (les calques : une seule ligne ici, « Les calques 7/10 »)
            local entry = r
            if r.layer then
                if layerDone then entry = nil else
                    layerDone = true
                    entry = { id = r.id, text = L.NAV_LAYERS_ROW, state = function()
                        local LY, on, n = ns.Layers, 0, 0
                        for _, layer in ipairs(LY.List()) do
                            n = n + 1
                            if LY.Available(layer) and LY.IsOn(layer) then on = on + 1 end
                        end
                        return on .. "/" .. n
                    end }
                end
            end
            if entry then
                local b = MakeRow(p, 30)
                b:SetPoint("TOPLEFT", p, "TOPLEFT", 6, y)
                b:SetPoint("RIGHT", p, "RIGHT", -6, 0)
                b.text:SetText(K.Name(entry))
                local target = r.id
                b:SetScript("OnClick", function() UI.Show("settings", fam.id, target) end)
                rows[#rows + 1] = { b = b, r = entry }
                firstRow = firstRow or b
                y = y - 32
            end
        end
        rowsByFamily[fam.id] = rows
    end
    ctx.Add(function()
        for _, rows in pairs(rowsByFamily) do
            for _, row in ipairs(rows) do PaintRow(row.b, row.r) end
        end
    end)

    -- (2) « Ou tu sais ce que tu veux faire » : cinq gestes
    local qy = -(TOP + COL_H + 16)
    local label = UI.Label(page, L.NAV_QUICK)
    label:SetPoint("TOPLEFT", page, "TOPLEFT", 4, qy)
    local ay = qy - 20
    local function At(i) return (i - 1) * (colW + GAP) end
    local c = { ctx = ctx, parent = page, x = At(1), y = ay, w = colW }
    K.Stepper(c, L.MAP_STYLE, K.StyleChoices(), function() return ns.Layers.Style() end,
        function(v) ns.Layers.SetStyle(v) end, { labelW = 96, boxW = colW, unknown = L.MAP_STYLE_CUSTOM })
    local function Action(i, text, onClick)
        local b = UI.Button(page, text, colW, 26, "grey")
        b:SetPoint("TOPLEFT", page, "TOPLEFT", At(i), ay)
        b:SetScript("OnClick", onClick)
        return b
    end
    Action(2, L.NAV_ACT_KEY, function() UI.Show("settings", "comfort", "key") end)
    Action(3, L.NAV_ACT_REPLACE, function()
        ns.Map.ResetPlace()
        ns.Print(L.MAP_PLACE_RESET)
    end)
    local Offers = ns.Quests and ns.Quests.Offers
    local unhide = Action(4, "", function()
        if not Offers then return end
        Offers.Unhide()
        ns.Print(L.OPT_MAP_UNHIDE_DONE)
        C_Timer.After(0.2, ctx.Refresh)
    end)
    ctx.Add(function()
        local n = Offers and Offers.NumHidden() or 0
        unhide:SetText(L.OPT_MAP_UNHIDE_N:format(n))
        unhide:SetEnabled(n > 0)
    end)
    Action(5, L.NAV_ACT_MODULES, function() UI.Show("settings", "quests", "modules") end)

    -- (3) la tour, et quand quelque chose cloche
    local cy = ay - 26 - 22
    local half = math.floor((W - GAP) / 2)
    local function Card(x, title, text, buttonText, onClick)
        local card = UI.Inset(page)
        card:SetPoint("TOPLEFT", page, "TOPLEFT", x, cy)
        card:SetSize(half, 96)
        local h = UI.Text(card, "GameFontNormalLarge", title)
        h:SetPoint("TOPLEFT", 16, -12)
        local t = UI.DimText(card, text)
        t:SetPoint("TOPLEFT", 16, -38)
        t:SetWidth(half - 32)
        t:SetJustifyH("LEFT")
        if t.SetMaxLines then t:SetMaxLines(2) end
        local b = UI.Button(card, buttonText, 240, 24, "grey")
        b:SetPoint("BOTTOMLEFT", 16, 12)
        b:SetScript("OnClick", onClick)
        return b
    end
    Card(0, L.NAV_GUIDE, L.NAV_GUIDE_D, L.TOUR_BUTTON, function()
        if ns.Tour and ns.Tour.Open then ns.Tour.Open() end
    end)
    Card(half + GAP, L.NAV_TROUBLE, L.NAV_TROUBLE_D, L.OPT_RESET, function()
        UI.Confirm(L.OPT_RESET, L.OPT_RESET_TIP, nil, L.OPT_RESET, function() K.ResetAll(ctx) end)
    end)

    page.pad = {
        onY = function() Nav.TypeIn(box) end,
        yHint = "NAV_SEARCH",
        first = function() return firstRow end,
    }
    page:HookScript("OnShow", ctx.Refresh)
    ctx.Refresh()
end

---------------------------------------------------------------------------
-- Une famille : la liste de ses sujets, la page du sujet choisi
---------------------------------------------------------------------------
Nav.last = {}      -- famille -> le dernier sujet montré (pendant la session)

function UI.BuildSettingsFamily(page, famId, W, H, Add)
    local fam = Family(famId)
    if not fam then return end
    local box = Band(page, W, L[fam.label], L[fam.desc], true)
    SearchResults(page, box)
    local subjects = Nav.Subjects(famId)
    local list = UI.Inset(page)
    list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -TOP)
    list:SetSize(LIST_W, H - TOP)
    local area = CreateFrame("Frame", nil, page)
    area:SetPoint("TOPLEFT", page, "TOPLEFT", LIST_W + GAP, -TOP)
    local areaW, areaH = W - LIST_W - GAP, H - TOP
    area:SetSize(areaW, areaH)

    local rows, frames, byId = {}, {}, {}
    local y, headDone = -8, false
    for _, r in ipairs(subjects) do
        if r.layer and not headDone then
            headDone = true
            local head = UI.Label(list, L.NAV_LAYERS_HEAD)
            head:SetPoint("TOPLEFT", list, "TOPLEFT", 12, y - 6)
            y = y - 24
        end
        local b = MakeRow(list, 30)
        b:SetPoint("TOPLEFT", list, "TOPLEFT", 6, y)
        b:SetPoint("RIGHT", list, "RIGHT", -6, 0)
        if r.icon then b:SetIconTexture(r.icon) end
        b.text:SetText(K.Name(r))
        b:SetScript("OnClick", function() page.nav.Select(r.id) end)
        rows[#rows + 1] = { b = b, r = r }
        byId[r.id] = r
        y = y - 32
    end

    local current
    local function Build(r)
        if frames[r.id] then return frames[r.id] end
        local f = K.BuildSubject(area, r, areaW, areaH, Add)
        f:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 0)
        f:Hide()
        UI.SkinControls(f)
        frames[r.id] = f
        return f
    end

    page.nav = {}
    function page.nav.Select(id)
        local r = byId[id or Nav.last[famId] or ""] or subjects[1]
        if not r then return end
        current = r
        Nav.last[famId] = r.id
        local f = Build(r)
        for _, other in pairs(frames) do if other ~= f then other:Hide() end end
        f:Show()
        for _, row in ipairs(rows) do row.b:SetSelected(row.r == r) end
        if ns.Pad and ns.Pad.Dirty then ns.Pad.Dirty() end
    end
    function page.nav.BuildAll()
        for _, r in ipairs(subjects) do Build(r) end
    end

    Add(function()
        for _, row in ipairs(rows) do PaintRow(row.b, row.r) end
    end)
    page.pad = {
        onY = function() Nav.TypeIn(box) end,
        yHint = "NAV_SEARCH",
        first = function()
            for _, row in ipairs(rows) do
                if row.r == current then return row.b end
            end
            return rows[1] and rows[1].b
        end,
    }
    for _, row in ipairs(rows) do PaintRow(row.b, row.r) end
end

-- Un sujet de Réglages par son nom (d'avant la 3.4.0 : une rubrique ; UI.Show
-- le mène à sa famille et à sa page)
function UI.SelectRubric(id)
    if id then UI.Show("settings", id) end
end
