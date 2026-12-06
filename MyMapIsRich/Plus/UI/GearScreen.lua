-- L'écran Équipement (2.1.0, maquette « Equipement ») : ta meilleure
-- amélioration, et où l'avoir. Une grande fenêtre (le jeu reste visible autour, 2.3.3),
-- comme les écrans Niveau et Donjon (les onglets de l'en-tête, LB / RB :
-- ns.ObjectiveScreens, UI/DungeonScreen.lua).
--   1 · Ton équipement   ★ Ma liste, puis tes emplacements : ce que tu portes,
--                        « ▲ n » : combien d'objets chargés font mieux
--   2 · L'emplacement    ce qui y va, du meilleur au moins bien (Goals/Gear.lua :
--                        ▲▲ / ▲ / = / ▼ et le gain en %), ce que tu portes au
--                        liseré doré ; la recherche par nom ; Niveau x à y ou
--                        tous (Menu) ; dans Ma liste, « Toute ma liste au
--                        chemin » (Menu) en fait ton objectif
--   3 · Où l'avoir       l'objet choisi : ce qu'il change, sa meilleure source,
--                        le trajet ; View au chemin, X ★ Ma liste, Y la carte
-- Écart à la maquette : View ajoute au chemin et X met l'étoile (la maquette
-- dit l'inverse ; « au chemin » est sur View partout dans l'addon, décision du
-- 5 décembre 2026). Les chances de butin ne sont pas connues.
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

local GS = {}
ns.GearScreen = GS

local W, H = 1248, 680
local HEAD_H = 48
local COL1, COL2, COL3 = 300, 440, 484
local GAP = 12
local TOP = HEAD_H + GAP
local SEC_H = H - TOP
local ROW_H, ROWS = 53, 8                -- la liste de la colonne 2
local SLOT_H = 33
local MAX_REQUESTS = 300                 -- objets demandés au serveur par recherche
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local ARROW = "Interface\\AddOns\\MyMapIsRich\\Media\\Arrow"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"
local CROSS = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:12:12|t"
local GREEN, RED, GOLD = { 0.25, 1, 0.25 }, { 1, 0.38, 0.38 }, { 1, 0.82, 0 }
local KIND = {
    quest = { "GEAR_KIND_QUEST", { 1, 0.82, 0 } }, vendor = { "GEAR_KIND_VENDOR", { 0.78, 0.75, 0.69 } },
    dungeon = { "GEAR_KIND_DUNGEON", { 0.75, 0.54, 1 } }, raid = { "GEAR_KIND_RAID", { 1, 0.6, 0.25 } },
    drop = { "GEAR_KIND_DROP", { 0.78, 0.75, 0.69 } }, object = { "GEAR_KIND_OBJECT", { 0.78, 0.75, 0.69 } },
    world = { "GEAR_KIND_WORLD", { 0.78, 0.75, 0.69 } }, worn = { "GEAR_KIND_WORN", { 1, 0.82, 0 } },
    ah = { "GEAR_KIND_AH", { 0.78, 0.75, 0.69 } },
}
local KIND_COLORS = { walk = { 1, 0.82, 0 }, flight = { 0.18, 0.42, 0.88 }, boat = { 0.35, 0.62, 1 },
    zeppelin = { 1, 0.38, 0.32 }, portal = { 0.75, 0.45, 1 }, tram = { 0.65, 0.72, 0.8 }, teleport = { 0.45, 0.85, 1 } }

local win
local slotKey = "wish"                   -- l'emplacement choisi (ou « wish », Ma liste)
local allLevels = false                  -- Menu : tous les niveaux
local query = ""                         -- la recherche par nom
local sel                                -- l'objet choisi
local items = {}                         -- la colonne 2 : { id, name, q, icon, gain, arrow, worn, slot }
local hidden, loading = 0, 0
local slotRows = {}
local requested = 0

local function G() return ns.GearGoal end
local function Level() return UnitLevel("player") or 1 end
local function OS() return ns.ObjectiveScreens end

local function QColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- « + 8,1 % » (la virgule ou le point de la langue : LARGE_NUMBER_SEPARATOR n'y est pour rien)
local function Pct(gain) return G().Pct(gain) end

---------------------------------------------------------------------------
-- Les petites pièces : la flèche (une ou deux, ou =), l'étoile
---------------------------------------------------------------------------
local function Arrows(parent)
    local a = CreateFrame("Frame", nil, parent)
    a:SetSize(30, 14)
    a.t1 = a:CreateTexture(nil, "OVERLAY")
    a.t1:SetSize(13, 13)
    a.t1:SetTexture(ARROW)
    a.t2 = a:CreateTexture(nil, "OVERLAY")
    a.t2:SetSize(13, 13)
    a.t2:SetTexture(ARROW)
    a.t2:SetPoint("RIGHT", a, "RIGHT", 0, 0)
    a.t1:SetPoint("RIGHT", a.t2, "LEFT", 1, 0)
    a.eq = UI.Text(a, "GameFontNormal", "=")
    a.eq:SetPoint("RIGHT", a, "RIGHT", -2, 0)
    function a:Set(kind)
        local c = (kind == "up" or kind == "up2") and GREEN or (kind == "down" and RED or GOLD)
        local rot = kind == "down" and math.pi or 0
        for _, t in ipairs({ self.t1, self.t2 }) do
            t:SetVertexColor(c[1], c[2], c[3], 1)
            if t.SetRotation then t:SetRotation(rot) end
        end
        self.t1:SetShown(kind == "up2")
        self.t2:SetShown(kind == "up" or kind == "up2" or kind == "down")
        self.eq:SetShown(kind == "same")
        self.eq:SetTextColor(c[1], c[2], c[3])
    end
    return a
end

local function StarTexture(parent, size)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetSize(size, size)
    t:SetTexture(STAR)
    return t
end

local function SetStar(t, on)
    t:SetDesaturated(not on)
    t:SetAlpha(on and 1 or 0.35)
end

-- Une section : le fond des panneaux, sa barre de titre en or (comme l'écran Donjon)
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

-- Un bouton de liste : fond, liseré d'or quand choisi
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

-- Une icône d'objet bordée à la couleur de sa qualité
local function ItemIcon(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.edge = f:CreateTexture(nil, "BACKGROUND")
    f.edge:SetAllPoints()
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetPoint("TOPLEFT", 1, -1)
    f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    function f:Set(icon, q)
        self.tex:SetTexture(icon or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        local r, g, b = QColor(q)
        self.edge:SetColorTexture(r, g, b, icon and 0.9 or 0.3)
    end
    return f
end

---------------------------------------------------------------------------
-- Ce qu'il montre
---------------------------------------------------------------------------
local function Entry(id, slot, worn)
    local name, q, icon = G().Info(id)
    if not name then
        loading = loading + 1
        return
    end
    local gain = worn and 0 or G().Gain(id, slot)
    if not gain and not worn then
        loading = loading + 1
        return
    end
    return { id = id, name = name, q = q, icon = icon, gain = gain, arrow = worn and "same" or G().Arrow(gain),
        worn = worn, slot = slot, best = not worn and G().Best(id) or nil }
end

local function Collect()
    wipe(items)
    hidden, loading = 0, 0
    if not (G() and ns.GearData) then return end
    local seen = {}
    local function Add(id, slot, worn)
        if seen[id] then return end
        seen[id] = true
        local e = Entry(id, slot, worn)
        if e then items[#items + 1] = e end
    end
    local q = query:lower()
    if q ~= "" then
        -- (la recherche : ce que tu peux porter, à tous les niveaux ; seuls les
        -- objets déjà chargés ont un nom, les autres sont demandés au serveur)
        for _, s in ipairs(G().SLOTS) do
            for _, id in ipairs(G().Candidates(s.key, true)) do
                local name = GetItemInfo(id)
                if name then
                    if name:lower():find(q, 1, true) then Add(id, s.key) end
                elseif requested < MAX_REQUESTS then
                    requested = requested + 1
                    G().Request(id)
                end
            end
        end
    elseif slotKey == "wish" then
        for _, id in ipairs(G().Wish()) do
            Add(id, G().SlotOf(id) or "main", false)
        end
    else
        for _, x in ipairs(G().WornIn(slotKey)) do
            if x.id then Add(x.id, slotKey, true) end
        end
        local list = G().Candidates(slotKey, allLevels)
        for _, id in ipairs(list) do Add(id, slotKey) end
        if not allLevels then hidden = math.max(0, #G().Candidates(slotKey, true) - #list) end
    end
    if slotKey ~= "wish" or q ~= "" then
        table.sort(items, function(a, b)
            if (a.gain or -1e9) ~= (b.gain or -1e9) then return (a.gain or -1e9) > (b.gain or -1e9) end
            return a.name < b.name
        end)
    end
end

local function Selected()
    for _, e in ipairs(items) do if e.id == sel then return e end end
    -- (sinon le premier qui n'est pas porté, sinon le premier)
    for _, e in ipairs(items) do
        if not e.worn then
            sel = e.id
            return e
        end
    end
    sel = items[1] and items[1].id
    return items[1]
end

-- Combien d'objets chargés font mieux, par emplacement (la colonne 1)
local function Ups(key)
    local n = 0
    for _, id in ipairs(G().Candidates(key, false)) do
        if GetItemInfo(id) then
            local gain = G().Gain(id, key)
            if gain and gain > G().SMALL then n = n + 1 end
        end
    end
    return n
end

---------------------------------------------------------------------------
-- Les colonnes
---------------------------------------------------------------------------
local function FillSlots(s)
    local sp = G().Spec()
    s.side:SetText(sp.name or "")
    s.wish.count:SetText(tostring(#G().Wish()))
    s.wish:SetSelected(slotKey == "wish" and query == "")
    for i, slot in ipairs(G().SLOTS) do
        local b = slotRows[i]
        b.key = slot.key
        b.label:SetText(G().SlotName(slot.key))
        local x = G().Replaced(slot.key)
        local name, q, icon = nil, 1, nil
        if x and x.id then name, q, icon = G().Info(x.id) end
        b.icon:Set(icon, q)
        if x then
            b.name:SetText(name or "…")
            b.name:SetTextColor(QColor(q))
        else
            b.name:SetText(L.GEAR_SLOT_EMPTY)
            b.name:SetTextColor(UI.RGB("textFaint"))
        end
        local n = Ups(slot.key)
        b.ups:SetText(n > 0 and tostring(n) or "")
        b.upArrow:SetShown(n > 0)
        b:SetSelected(slotKey == slot.key and query == "")
    end
end

-- L'étiquette de la sorte de source (Donjon, Quête…), bordée à sa couleur ;
-- aucune si la source n'est pas connue
local function SetTag(f, e)
    local kind = e.worn and "worn" or (e.best and e.best.kind)
    local k = kind and KIND[kind]
    f.tagBox:SetShown(k ~= nil)
    if not k then return end
    f.tag:SetText(UI.Upper(L[k[1]]))
    f.tag:SetTextColor(k[2][1], k[2][2], k[2][3])
    f.tagEdge:SetColor(k[2][1], k[2][2], k[2][3], 0.9)
    f.tagBox:SetWidth(math.ceil(f.tag:GetStringWidth()) + 10)
end

local function PaintRow(row, e)
    row.item = e
    row.icon:Set(e.icon, e.q)
    row.name:SetText(e.name)
    row.name:SetTextColor(QColor(e.q))
    SetTag(row, e)
    local r = G().Record(e.id)
    local parts = {}
    if query ~= "" or slotKey == "wish" then parts[#parts + 1] = G().SlotName(e.slot) end
    if e.worn then
        parts[#parts + 1] = L.GEAR_IS_WORN
    elseif e.best and e.best.where then
        parts[#parts + 1] = e.best.where
    end
    if r then parts[#parts + 1] = L.GEAR_REQ:format(r.req > 0 and r.req or 1) end
    row.sub:SetText(table.concat(parts, " · "))
    row.arrows:Set(e.arrow)
    row.gain:SetText(e.worn and L.GEAR_WORN or Pct(e.gain))
    local c = (e.gain or 0) > G().SMALL and GREEN or ((e.gain or 0) < -G().SMALL and RED or GOLD)
    row.gain:SetTextColor(c[1], c[2], c[3])
    row.wornEdge:SetShown(e.worn == true)
    row.star:SetShown(not e.worn)
    SetStar(row.starTex, G().InWish(e.id))
    row:SetSelected(e.id == sel)
end

local function FillList(s)
    local l = s.list
    l.items = items
    l:SetOffset(l.offset)
    local title
    if query ~= "" then title = L.GEAR_COL2_SEARCH
    elseif slotKey == "wish" then title = L.GEAR_COL2:format(L.GEAR_WISH)
    else title = L.GEAR_COL2:format(G().SlotName(slotKey)) end
    s.title:SetText(title)
    s.side:SetText(#items == 1 and L.GEAR_COUNT_ONE or L.GEAR_COUNT:format(#items))
    -- (le filtre des niveaux : pas dans Ma liste ni dans la recherche)
    local lo, hi = G().Window()
    s.chip.text:SetText(allLevels and L.GEAR_LEVELS_ALL or L.GEAR_LEVELS:format(lo, hi))
    s.chip:SetShown(slotKey ~= "wish" and query == "")
    s.chip:SetSelected(not allLevels)
    local notes = {}
    if hidden > 0 then notes[#notes + 1] = L.GEAR_HIDDEN:format(hidden) end
    if loading > 0 then notes[#notes + 1] = L.GEAR_LOADING:format(loading) end
    s.note:SetText(table.concat(notes, " · "))
    -- (une liste vide dit pourquoi)
    local empty
    if #items == 0 and loading == 0 then
        if query ~= "" then empty = L.GEAR_EMPTY_SEARCH
        elseif slotKey == "wish" then empty = L.GEAR_EMPTY_WISH
        else empty = L.GEAR_EMPTY_SLOT_LIST end
    elseif slotKey ~= "wish" and query == "" and #items > 0 then
        local better = false
        for _, e in ipairs(items) do if not e.worn and (e.gain or 0) > G().SMALL then better = true end end
        if not better then empty = L.GEAR_NOTHING_BETTER end
    end
    s.empty:SetText(empty or "")
    s.empty:ClearAllPoints()
    s.empty:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -(110 + math.min(#items, ROWS) * ROW_H + 6))
    s.empty:SetPoint("RIGHT", s, "RIGHT", -14, 0)
    s.empty:SetShown(empty ~= nil)
    s.all:SetShown(slotKey == "wish" and query == "" and #items > 0)
end

-- Ce qui change : « + 32 Puissance des sorts », du plus important au moins
local function Diffs(e)
    local out = {}
    local _, _, _, link = G().Info(e.id)
    local new = link and G().Stats(link) or {}
    local loc = C_Item and C_Item.GetItemInfoInstant and select(4, C_Item.GetItemInfoInstant(e.id))
        or (GetItemInfoInstant and select(4, GetItemInfoInstant(e.id)))
    local old = G().Replaced(e.slot, loc == "INVTYPE_2HWEAPON")
    local oldStats = old and old.link and G().Stats(old.link) or {}
    local w = G().Spec().weights
    local keys = {}
    for k in pairs(new) do keys[k] = true end
    for k in pairs(oldStats) do keys[k] = true end
    for k in pairs(keys) do
        local d = (tonumber(new[k]) or 0) - (tonumber(oldStats[k]) or 0)
        if math.abs(d) >= 0.05 then
            local name = _G[k]
            if type(name) == "string" then
                local weight = math.abs(w[k] or (k == ns.GearWeights.DPS_KEY and (w.DPS or 0)) or 0)
                local v = math.floor(math.abs(d) * 10 + 0.5) / 10
                local text = (d > 0 and "+ " or "− ") .. (v == math.floor(v) and ("%d"):format(v) or ("%.1f"):format(v)) .. " " .. name
                out[#out + 1] = { text = text, good = d > 0, rank = math.abs(d) * (weight > 0 and weight or 0.001) }
            end
        end
    end
    table.sort(out, function(a, b) return a.rank > b.rank end)
    return out, old
end

local function Why(e)
    local s = e.best
    local why
    if e.worn then return L.GEAR_WHY_WORN end
    if not s then why = L.GEAR_NO_SOURCE
    elseif s.kind == "quest" then why = L.GEAR_WHY_QUEST:format(s.name or "?", s.where or "?")
    elseif s.kind == "vendor" then why = L.GEAR_WHY_VENDOR:format(s.where or "?")
    elseif s.kind == "dungeon" or s.kind == "raid" then why = L.GEAR_WHY_DUNGEON:format(s.name or "?", s.where or "?")
    elseif s.kind == "drop" then why = L.GEAR_WHY_DROP:format(s.name or "?")
    elseif s.kind == "object" then why = L.GEAR_WHY_OBJECT:format(s.name or "?")
    elseif s.kind == "ah" then
        why = L.GEAR_WHY_AH:format(ns.Prices.Money(s.price), ns.RouteHud and ns.RouteHud.Duration(s.age or 0) or "")
    else why = L.GEAR_WHY_WORLD end
    if (e.gain or 0) < -G().SMALL then why = L.GEAR_WHY_WORSE .. " " .. why end
    return why
end

local function FillWhere(s)
    for _, g in ipairs(s.legs) do g:Hide() end
    for _, d in ipairs(s.diffs) do d:Hide() end
    s.legsLabel:Hide()
    local e = Selected()
    s.body:SetShown(e ~= nil)
    s.none:SetShown(e == nil)
    if not e then
        s.queue:SetEnabled(false)
        s.star:SetEnabled(false)
        s.map:SetEnabled(false)
        return
    end
    s.icon:Set(e.icon, e.q)
    s.name:SetText(e.name)
    s.name:SetTextColor(QColor(e.q))
    local diffs, old = Diffs(e)
    local oldName = old and old.id and G().Info(old.id)
    s.vs:SetText(G().SlotName(e.slot) .. " · " .. (e.worn and L.GEAR_IS_WORN or (oldName and L.GEAR_VS:format(oldName) or L.GEAR_VS_NONE)))
    s.gain:SetText(e.worn and L.GEAR_WORN or Pct(e.gain))
    local c = (e.gain or 0) > G().SMALL and GREEN or ((e.gain or 0) < -G().SMALL and RED or GOLD)
    s.gain:SetTextColor(c[1], c[2], c[3])
    -- (ce qui change, sur deux colonnes, sous l'en-tête de l'objet)
    local y = 100
    local shown = e.worn and 0 or math.min(#diffs, #s.diffs)
    for i = 1, shown do
        local d = s.diffs[i]
        d:ClearAllPoints()
        local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
        d:SetPoint("TOPLEFT", s.well, "TOPLEFT", 12 + col * 220, -(10 + line * 18))
        d:SetText(diffs[i].text)
        local dc = diffs[i].good and GREEN or RED
        d:SetTextColor(dc[1], dc[2], dc[3])
        d:Show()
    end
    s.well:SetShown(shown > 0)
    if shown > 0 then
        s.well:SetHeight(20 + math.ceil(shown / 2) * 18)
        y = y + 20 + math.ceil(shown / 2) * 18 + 10
    end
    -- (où l'avoir)
    s.whereLabel:ClearAllPoints()
    s.whereLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -y)
    y = y + 18
    s.card:ClearAllPoints()
    s.card:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
    s.card:SetPoint("RIGHT", s, "RIGHT", -10, 0)
    SetTag(s.card, e)
    s.card.where:SetText(e.worn and "" or (e.best and e.best.where or ""))
    s.card.why:SetText(Why(e))
    local r = G().Record(e.id)
    local checks = {}
    if r and not e.worn and r.req > 0 then
        checks[#checks + 1] = (Level() >= r.req and CHECK or CROSS) .. " " .. L.GEAR_CHECK_LEVEL:format(r.req)
    end
    -- (l'hôtel des ventes : as-tu de quoi payer ?)
    if e.best and e.best.kind == "ah" and GetMoney then
        local money = GetMoney()
        checks[#checks + 1] = (money >= e.best.price and CHECK or CROSS) .. " " .. L.GEAR_CHECK_MONEY:format(ns.Prices.Money(money))
    end
    if e.best and e.best.quest and ns.Quests.Log and ns.Quests.Log.Quests()[e.best.quest] then
        checks[#checks + 1] = CHECK .. " " .. L.GEAR_CHECK_IN_LOG
    end
    s.card.checks:SetText(table.concat(checks, "\n"))
    local ch = 30 + math.ceil(s.card.why:GetStringHeight()) + (#checks > 0 and (6 + #checks * 15) or 0) + 10
    s.card:SetHeight(ch)
    y = y + ch + 10
    -- (comment y aller)
    local point = e.best and e.best.point
    local p = point and ns.Travel and ns.Travel.Preview and ns.Travel.Preview(point)
    if p and p.legs and #p.legs > 0 then
        s.legsLabel:ClearAllPoints()
        s.legsLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -(y + 4))
        s.legsLabel:SetText(UI.Upper(L.LEVEL_HOW_TO_GO:format(ns.RouteHud and ns.RouteHud.Duration(p.secs) or "")))
        s.legsLabel:Show()
        y = y + 4 + 18
        local tot = 0
        for _, leg in ipairs(p.legs) do tot = tot + math.max(1, leg.secs or 1) end
        local width = COL3 - 28 - (#p.legs - 1) * 3
        local x = 14
        for i, leg in ipairs(p.legs) do
            if i > #s.legs then break end
            local g = s.legs[i]
            local w = math.max(30, math.floor(width * math.max(1, leg.secs or 1) / tot))
            g:ClearAllPoints()
            g:SetPoint("TOPLEFT", s, "TOPLEFT", x, -y)
            g:SetWidth(w)
            local lc = KIND_COLORS[leg.kind] or KIND_COLORS.walk
            g.bar:SetColorTexture(lc[1], lc[2], lc[3], 1)
            g.how:SetText(ns.Travel.LegText(leg))
            g.time:SetText(ns.RouteHud and ns.RouteHud.Duration(leg.secs or 0) or "")
            g:Show()
            x = x + w + 3
        end
    end
    s.queue:SetEnabled(point ~= nil)
    s.star:SetEnabled(not e.worn)
    s.star:SetText(G().InWish(e.id) and L.GEAR_STAR_IN or L.GEAR_STAR_ADD)
    s.map:SetEnabled(point ~= nil)
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
-- View : la meilleure source de l'objet choisi, au chemin
function GS.AddPath()
    local e = Selected()
    local point = e and e.best and e.best.point
    if not (point and ns.Travel) then return end
    local g = ns.Travel.Copy(point)
    g.name = e.name
    ns.Travel.Enqueue(g)
    ns.Print(L.GEAR_ADDED_PATH:format(e.name))
end

-- A sur un objet (ou ★ à la souris) : l'objet choisi dans Ma liste (ou retiré)
function GS.Star(e)
    e = e or Selected()
    if not e or e.worn then return end
    local on = G().ToggleWish(e.id)
    ns.Print((on and L.GEAR_WISH_ADDED or L.GEAR_WISH_REMOVED):format(e.name))
end

-- Menu : tous les niveaux (ou ta fourchette) ; dans Ma liste, toute ta liste au
-- chemin (l'Équipement devient ton objectif)
function GS.Menu()
    if slotKey == "wish" and query == "" then
        if #G().Wish() == 0 then return end
        G().MakeGoal()
        ns.Print(L.GEAR_GOAL_SET:format(#G().Wish()))
    else
        allLevels = not allLevels
        win.c2.list.offset = 0
    end
    GS.Refresh()
end

-- Y : la source sur la carte (la carte ouverte glisse jusqu'à elle)
function GS.Show()
    local e = Selected()
    local point = e and e.best and e.best.point
    local view = ns.Map and ns.Map.View
    local Pl = ns.TravelPlanner
    if not (point and view and Pl and ns.MapShown() and view.Glide) then return end
    local u, v = Pl.UV(point)
    if not u then return end
    GS.Close()
    if ns.MapNav and ns.MapNav.SetFollow then ns.MapNav.SetFollow(false) end
    local _, _, zoom = view.Now()
    view.Glide(u, v, math.max(14, zoom or 1))
end

local function PickSlot(key)
    slotKey, sel = key, nil
    query = ""
    if win.c2.box:GetText() ~= "" then win.c2.box:SetText("") end
    win.c2.list.offset = 0
    -- (ses objets à ta portée : demandés au serveur une fois)
    if key ~= "wish" then
        for _, id in ipairs(G().Candidates(key, allLevels)) do
            if not GetItemInfo(id) then G().Request(id) end
        end
    else
        for _, id in ipairs(G().Wish()) do if not GetItemInfo(id) then G().Request(id) end end
    end
    GS.Refresh()
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function BuildRow(l)
    local row = ListButton(l, ROW_H - 3)
    row.wornEdge = row:CreateTexture(nil, "ARTWORK")
    row.wornEdge:SetPoint("TOPLEFT")
    row.wornEdge:SetPoint("BOTTOMLEFT")
    row.wornEdge:SetWidth(3)
    row.wornEdge:SetColorTexture(1, 0.82, 0, 1)
    row.icon = ItemIcon(row, 36)
    row.icon:SetPoint("LEFT", 10, 0)
    row.star = CreateFrame("Button", nil, row)
    row.star:SetSize(26, 26)
    row.star:SetPoint("RIGHT", -6, 0)
    row.star.noGamepad = true
    row.starTex = StarTexture(row.star, 18)
    row.starTex:SetPoint("CENTER")
    row.star:SetScript("OnClick", function() GS.Star(row.item) end)
    row.gain = UI.Text(row, "GameFontHighlightSmall")
    row.gain:SetPoint("BOTTOMRIGHT", row.star, "BOTTOMLEFT", -6, 2)
    row.gain:SetJustifyH("RIGHT")
    row.arrows = Arrows(row)
    row.arrows:SetPoint("BOTTOMRIGHT", row.gain, "TOPRIGHT", 0, 3)
    row.name = UI.Text(row, "GameFontHighlight")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -100, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.tagBox = CreateFrame("Frame", nil, row)
    row.tagBox:SetHeight(15)
    row.tagBox:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 0)
    row.tagEdge = UI.Border(row.tagBox, 1, 1, 1, 0.9)
    row.tag = UI.Text(row.tagBox, "GameFontNormalSmall")
    row.tag:SetPoint("CENTER", 0, 0)
    row.sub = UI.DimText(row, "")
    row.sub:SetPoint("LEFT", row.tagBox, "RIGHT", 6, 0)
    row.sub:SetPoint("RIGHT", row, "RIGHT", -100, 0)
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        if self.item then
            sel = self.item.id
            GS.Refresh()
        end
    end)
    row:SetScript("OnEnter", function(self)
        if self.item and F.Current and F.Current() == self and sel ~= self.item.id then
            sel = self.item.id
            GS.Refresh()
        end
        if self.item then
            local _, _, _, link = G().Info(self.item.id)
            if link then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(link)
                GameTooltip:Show()
            end
        end
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function Build()
    if win then return end
    win = CreateFrame("Frame", "MyMapIsRichGear", UIParent)
    -- (2.3.6 : la fenêtre grossit d'un bloc avec la taille du texte)
    UI.Zoom(win)
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetFrameLevel(8700)
    win:SetToplevel(true)
    win:EnableMouse(true)
    win:Hide()
    -- (l'en-tête)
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
    head.close = UI.CloseButton(head, 26, function() GS.Close() end)
    head.close:SetPoint("RIGHT", -10, 0)
    head.close.noGamepad = true
    head.where = UI.DimText(head, "")
    head.where:SetPoint("RIGHT", head.close, "LEFT", -12, 0)
    win.head = head
    -- 1 · ton équipement
    local c1 = Section(0, COL1, L.GEAR_COL1)
    c1.wish = ListButton(c1, 30)
    c1.wish:SetPoint("TOPLEFT", 10, -40)
    c1.wish:SetPoint("RIGHT", c1, "RIGHT", -10, 0)
    c1.wish.star = StarTexture(c1.wish, 16)
    c1.wish.star:SetPoint("LEFT", 10, 0)
    c1.wish.text = UI.Text(c1.wish, "GameFontHighlight", L.GEAR_WISH)
    c1.wish.text:SetPoint("LEFT", c1.wish.star, "RIGHT", 10, 0)
    c1.wish.count = UI.DimText(c1.wish, "")
    c1.wish.count:SetPoint("RIGHT", -10, 0)
    c1.wish:SetScript("OnClick", function() PickSlot("wish") end)
    for i in ipairs(G().SLOTS) do
        local b = ListButton(c1, SLOT_H - 1)
        b:SetPoint("TOPLEFT", c1, "TOPLEFT", 10, -(76 + (i - 1) * SLOT_H))
        b:SetPoint("RIGHT", c1, "RIGHT", -10, 0)
        b.icon = ItemIcon(b, 24)
        b.icon:SetPoint("LEFT", 6, 0)
        b.label = UI.DimText(b, "", "GameFontDisableSmall")
        b.label:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, 1)
        b.name = UI.Text(b, "GameFontHighlightSmall")
        b.name:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 8, -1)
        b.name:SetPoint("RIGHT", b, "RIGHT", -40, 0)
        b.name:SetJustifyH("LEFT")
        b.name:SetWordWrap(false)
        b.ups = UI.Text(b, "GameFontNormalSmall")
        b.ups:SetPoint("RIGHT", -8, 0)
        b.ups:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
        b.upArrow = b:CreateTexture(nil, "OVERLAY")
        b.upArrow:SetSize(11, 11)
        b.upArrow:SetTexture(ARROW)
        b.upArrow:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 1)
        b.upArrow:SetPoint("RIGHT", b.ups, "LEFT", -2, 0)
        b:SetScript("OnClick", function(self) PickSlot(self.key) end)
        slotRows[i] = b
    end
    win.c1 = c1
    -- 2 · ce qui va à cet emplacement
    local c2 = Section(COL1 + GAP, COL2, "")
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
    local glass = box:CreateTexture(nil, "OVERLAY")
    glass:SetSize(14, 14)
    glass:SetPoint("LEFT", 7, 0)
    glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    glass:SetVertexColor(1, 0.82, 0)
    box.hint = UI.DimText(box, L.GEAR_SEARCH)
    box.hint:SetPoint("LEFT", 26, 0)
    local typing = false
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        if typing then return end
        typing = true
        C_Timer.After(0.15, function()
            typing = false
            if not GS.Shown() then return end
            local text = box:GetText() or ""
            if text ~= query then
                query, sel = text, nil
                requested = 0
                c2.list.offset = 0
                GS.Refresh()
            end
        end)
    end)
    c2.box = box
    c2.chip = ListButton(c2, 24)
    c2.chip:SetPoint("TOPLEFT", 10, -76)
    c2.chip:SetWidth(150)
    c2.chip.text = UI.Text(c2.chip, "GameFontHighlightSmall")
    c2.chip.text:SetPoint("CENTER", 0, 0)
    c2.chip:SetScript("OnClick", function() GS.Menu() end)
    c2.note = UI.DimText(c2, "", "GameFontDisableSmall")
    c2.note:SetPoint("LEFT", c2.chip, "RIGHT", 10, 0)
    c2.sorted = UI.Text(c2, "GameFontDisableSmall", L.GEAR_SORTED)
    c2.sorted:SetPoint("TOPRIGHT", -14, -82)
    -- (la liste : le contrat de Pad/Focus.lua, rows, offset, SetOffset)
    local l = CreateFrame("Frame", nil, c2)
    l:SetPoint("TOPLEFT", 10, -110)
    l:SetPoint("RIGHT", c2, "RIGHT", -10, 0)
    l:SetHeight(ROWS * ROW_H)
    l.rows, l.items, l.offset, l.numRows = {}, {}, 0, ROWS
    for i = 1, ROWS do
        local row = BuildRow(l)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        row:SetPoint("RIGHT", l, "RIGHT", 0, 0)
        row:Hide()
        l.rows[i] = row
    end
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(self.offset - delta * 2) end)
    function l:SetOffset(o)
        local maxOff = math.max(0, #self.items - self.numRows)
        self.offset = math.max(0, math.min(math.floor(o or 0), maxOff))
        for i, row in ipairs(self.rows) do
            local e = self.items[self.offset + i]
            if e then
                PaintRow(row, e)
                row:Show()
            else
                row.item = nil
                row:Hide()
            end
        end
    end
    c2.list = l
    c2.empty = UI.DimText(c2, "")
    c2.empty:SetJustifyH("LEFT")
    c2.all = UI.Button(c2, L.GEAR_WISH_ALL, COL2 - 20, 30, "red")
    c2.all:SetPoint("BOTTOMLEFT", 10, 56)
    c2.all.glyph = UI.CreateGlyph(c2.all, 18)
    c2.all.glyph:SetPoint("LEFT", 8, 0)
    c2.all.glyph:SetKey("PADFORWARD")
    c2.all.noGamepad = true
    c2.all:SetScript("OnClick", function() GS.Menu() end)
    c2.foot = UI.Text(c2, "GameFontDisableSmall", L.GEAR_FOOT2)
    c2.foot:SetPoint("BOTTOMLEFT", 14, 12)
    c2.foot:SetPoint("RIGHT", c2, "RIGHT", -14, 0)
    c2.foot:SetJustifyH("LEFT")
    win.c2 = c2
    -- 3 · où l'avoir
    local c3 = Section(COL1 + GAP + COL2 + GAP, COL3, L.GEAR_COL3)
    c3.none = UI.DimText(c3, L.GEAR_PICK)
    c3.none:SetPoint("TOPLEFT", 14, -46)
    c3.body = CreateFrame("Frame", nil, c3)
    c3.body:SetAllPoints()
    c3.icon = ItemIcon(c3.body, 48)
    c3.icon:SetPoint("TOPLEFT", 14, -42)
    c3.gain = UI.Text(c3.body, "GameFontNormalHuge")
    c3.gain:SetPoint("TOPRIGHT", -14, -50)
    c3.name = UI.Text(c3.body, "GameFontNormalLarge")
    c3.name:SetPoint("TOPLEFT", c3.icon, "TOPRIGHT", 12, -4)
    c3.name:SetPoint("RIGHT", c3.gain, "LEFT", -10, 0)
    c3.name:SetJustifyH("LEFT")
    c3.name:SetWordWrap(false)
    c3.vs = UI.DimText(c3.body, "")
    c3.vs:SetPoint("TOPLEFT", c3.name, "BOTTOMLEFT", 0, -5)
    c3.vs:SetPoint("RIGHT", c3.gain, "LEFT", -10, 0)
    c3.vs:SetJustifyH("LEFT")
    c3.vs:SetWordWrap(false)
    c3.well = UI.Well(c3.body)
    c3.well:SetPoint("TOPLEFT", c3, "TOPLEFT", 10, -100)
    c3.well:SetPoint("RIGHT", c3, "RIGHT", -10, 0)
    c3.diffs = {}
    for i = 1, 8 do
        local d = UI.Text(c3.well, "GameFontHighlightSmall")
        d:SetWidth(210)
        d:SetJustifyH("LEFT")
        d:SetWordWrap(false)
        c3.diffs[i] = d
    end
    -- (la well commence à y = 100 : le reste suit depuis FillWhere)
    c3.whereLabel = UI.Label(c3.body, L.GEAR_WHERE)
    local card = CreateFrame("Frame", nil, c3.body)
    card.bg = card:CreateTexture(nil, "BACKGROUND")
    card.bg:SetAllPoints()
    card.bg:SetColorTexture(1, 0.82, 0, 0.08)
    UI.Border(card, 1, 0.82, 0, 0.8)
    card.tagBox = CreateFrame("Frame", nil, card)
    card.tagBox:SetHeight(16)
    card.tagBox:SetPoint("TOPLEFT", 12, -10)
    card.tagEdge = UI.Border(card.tagBox, 1, 1, 1, 0.9)
    card.tag = UI.Text(card.tagBox, "GameFontNormalSmall")
    card.tag:SetPoint("CENTER", 0, 0)
    card.where = UI.Text(card, "GameFontNormal")
    card.where:SetPoint("LEFT", card.tagBox, "RIGHT", 8, 0)
    card.where:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    card.where:SetJustifyH("LEFT")
    card.where:SetWordWrap(false)
    card.why = UI.DimText(card, "", "GameFontHighlightSmall")
    card.why:SetPoint("TOPLEFT", 12, -32)
    card.why:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    card.why:SetJustifyH("LEFT")
    card.checks = UI.DimText(card, "", "GameFontHighlightSmall")
    card.checks:SetPoint("TOPLEFT", card.why, "BOTTOMLEFT", 0, -6)
    card.checks:SetJustifyH("LEFT")
    c3.card = card
    c3.legsLabel = UI.Text(c3.body, "GameFontDisableSmall")
    c3.legs = {}
    for k = 1, 4 do
        local g = CreateFrame("Frame", nil, c3.body)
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
    -- (en bas : au chemin, ★ Ma liste, la carte)
    local function Btn(text, style, key, w)
        local b = UI.Button(c3, text, w, 34, style)
        b.glyph = UI.CreateGlyph(b, 18)
        b.glyph:SetPoint("LEFT", 8, 0)
        b.glyph:SetKey(key)
        b.noGamepad = true
        return b
    end
    local third = math.floor((COL3 - 20 - 12) / 3)
    c3.queue = Btn(L.ACT_QUEUE, "red", "PADBACK", third + 20)
    c3.queue:SetPoint("BOTTOMLEFT", 10, 10)
    c3.queue:SetScript("OnClick", function() GS.AddPath() end)
    c3.star = Btn(L.GEAR_STAR_ADD, "grey", "PAD1", third - 20)
    c3.star:SetPoint("LEFT", c3.queue, "RIGHT", 6, 0)
    c3.star:SetScript("OnClick", function() GS.Star() end)
    c3.map = Btn(L.LEVEL_SHOW, "grey", "PAD4", third)
    c3.map:SetPoint("LEFT", c3.star, "RIGHT", 6, 0)
    c3.map:SetScript("OnClick", function() GS.Show() end)
    win.c3 = c3
    F.RegisterWindow(win, {
        onBack = function() GS.Close() end,
        onY = function() GS.Show() end,
        yHint = "LEVEL_SHOW",
        first = function() return c2.list.rows[1]:IsShown() and c2.list.rows[1] or c1.wish end,
    })
    if ns.Map then ns.Map.Cursor.AddRoot(win) end
end

function GS.Refresh()
    if not (win and win:IsShown() and G()) then return end
    local head = win.head
    head.name:SetText(UnitName("player") or "")
    head.who:SetText(L.LEVEL_WHO:format(UnitRace and UnitRace("player") or "", UnitClass and UnitClass("player") or "", Level()))
    local zone, sub = GetRealZoneText and GetRealZoneText() or "", GetSubZoneText and GetSubZoneText() or ""
    head.where:SetText(sub ~= "" and sub ~= zone and (zone .. " · " .. sub) or zone)
    if OS() then OS().Tabs(head, "gear", OS().MakeTab) end
    Collect()
    Selected()
    FillSlots(win.c1)
    FillList(win.c2)
    FillWhere(win.c3)
    local pad = ns.PadUI()
    for _, b in ipairs({ win.c3.queue, win.c3.star, win.c3.map, win.c2.all }) do
        b.glyph:SetShown(pad)
        b:GetFontString():ClearAllPoints()
        if pad then b:GetFontString():SetPoint("LEFT", 32, 0) else b:GetFontString():SetPoint("CENTER") end
    end
end

-- key : un emplacement à ouvrir (sinon Ma liste si elle a des objets, sinon le
-- premier emplacement qui a mieux)
function GS.Open(key)
    if not (ns.db and G() and ns.GearData) then return end
    Build()
    OS().Place(win)
    win:Show()
    win:Raise()
    if type(key) ~= "string" then key = #G().Wish() > 0 and "wish" or (slotKey ~= "wish" and slotKey or "head") end
    PickSlot(key)
end

function GS.Close() if win then win:Hide() end end
function GS.Shown() return win ~= nil and win:IsShown() end
function GS.Toggle() if GS.Shown() then GS.Close() else GS.Open() end end

if ns.ObjectiveScreens then
    ns.ObjectiveScreens.Register({ key = "gear", label = "GOAL_GEAR", order = 5, Open = GS.Open, Close = GS.Close, Shown = GS.Shown })
end

-- À la manette (carte ouverte) : la croix d'un élément à l'autre, A les
-- presse ; sur un objet, la ligne suit déjà la croix (OnEnter) et A le met
-- dans ★ Ma liste (ou l'en retire) ; View au chemin, Menu les niveaux (dans
-- Ma liste : toute ta liste au chemin), Y la carte, X la taille de la carte
-- (décision du joueur du 6 décembre : X n'a qu'un sens), LB / RB l'objectif
-- d'à côté, B ferme
local function OnItem()
    local cur = F.Current and F.Current()
    if cur and cur.item and cur.starTex and cur:IsShown() and not cur.item.worn then return cur.item end
    return nil
end
P.DefineContext("gearscreen", 58, function() return GS.Shown() and F.Top() == win end, "window")
P.SetAction("gearscreen", "PAD1", function()
    local e = OnItem()
    if e then GS.Star(e) else F.Activate("LeftButton") end
end, function() return OnItem() and "GEAR_HINT_STAR" or "HINT_SELECT" end)
P.SetAction("gearscreen", "PADBACK", function() GS.AddPath() end, "LEVEL_HINT_ADD")
P.SetAction("gearscreen", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
P.SetAction("gearscreen", "PADFORWARD", function() GS.Menu() end, function()
    return (slotKey == "wish" and query == "") and "GEAR_HINT_ALL" or "GEAR_HINT_LEVELS"
end)
P.SetAction("gearscreen", "PADLSHOULDER", function() if OS() then OS().Cycle("gear", -1) end end)
P.SetAction("gearscreen", "PADRSHOULDER", function() if OS() then OS().Cycle("gear", 1) end end, function()
    return OS() and #OS().list > 1 and "DG_HINT_GOAL" or nil
end)
P.SetAction("gearscreen", "PAD2", function() GS.Close() end, "HINT_CLOSE")
F.WINDOW_CONTEXTS.gearscreen = true

for _, e in ipairs({ "GEAR", "GEAR_ITEMS", "GOAL", "OPTIONS" }) do
    ns.On(e, function() if GS.Shown() then GS.Refresh() end end)
end
