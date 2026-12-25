-- L'écran Métiers (2.2.0, maquette « Metiers ») : monter un métier. Une grande
-- page, comme les écrans Niveau, Donjon et
-- Équipement : depuis la 2.7.0, une page de la fenêtre de l'addon (Objectifs ›
-- Métiers ; ns.ObjectiveScreens), avec en bas la barre d'action.
--   1 · Ce que tu vises      tes métiers (ceux que l'addon a lus : ouvre leur
--                            fenêtre une fois), leur niveau et sa barre ;
--                            « Monter jusqu'à » (LT / RT) ; la barre d'action :
--                            Monter ce métier (Menu) en fait ton objectif
--   2 · Ce qu'il faut réunir le plan (MyMapIsRich_Crafts/CraftPlan.lua, 2.3.2 : en tranches
--                            « 245 › 260 », leur couleur au départ, la recette,
--                            combien de fois ; celles à apprendre, les rangs du
--                            maître) ; ce qu'il te faut pour la première (sacs
--                            et banque) ; le coût, aux prix relevés
--   3 · Où l'avoir           le composant choisi : ses sources (ramasser,
--                            acheter, tuer), la plus proche d'abord ; le trajet
--                            de la choisie ; View au chemin, X la carte
-- Écarts à la maquette : pas de « ≈ 2 h 40 de jeu » ni de taux par heure
-- (inconnus) ; pas de « Lié à ton équipement » ; View ajoute au chemin (la
-- maquette dit X) ; « Monter ce métier » (Menu) en plus ; « › » au lieu de « → »
-- (la police n'a pas la flèche).
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

local CS = {}
ns.CraftScreen = CS

local COL1, COL2, COL3 = 300, 440, 484
local GAP = 12
local TOP = 0
local SEC_H = ns.ObjectiveScreens.COL_H   -- (au-dessus de la barre d'action, 2.7.0)
-- (3.1.0 : 5 métiers au plus, deux grands et trois petits, sous les deux façons)
local MAX_PROFS, MAX_PLAN, MAX_MATS, MAX_SRC = 5, 5, 5, 3
local WALLET_Y, PROFS_Y = 40, 114       -- (3.1.0 : J'achète / Je récolte et leur phrase, puis tes métiers)
local WALLETS = {
    { key = "buy", label = "CRAFT_WALLET_BUY", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    { key = "gather", label = "CRAFT_WALLET_GATHER", icon = "Interface\\Icons\\INV_Pick_02" },
}
local ROW_STEP = 40                      -- (3.0.5 : deux lignes, la chance et le coût par point dessous)
local DIFF_COLORS = { [0] = { 1, 0.5, 0.25 }, [1] = { 1, 1, 0 }, [2] = { 0.25, 0.75, 0.25 } }
local RANK_ICON = "Interface\\Icons\\INV_Misc_Book_11"
local KIND = {
    object = { "GEAR_KIND_OBJECT", { 0.36, 0.83, 0.36 } }, vendor = { "GEAR_KIND_VENDOR", { 0.78, 0.75, 0.69 } },
    ah = { "GEAR_KIND_AH", { 0.78, 0.75, 0.69 } }, drop = { "GEAR_KIND_DROP", { 1, 0.38, 0.38 } },
    world = { "GEAR_KIND_WORLD", { 0.78, 0.75, 0.69 } }, skin = { "GEAR_KIND_SKIN", { 0.36, 0.83, 0.36 } },
}
local KIND_COLORS = { walk = { 1, 0.82, 0 }, flight = { 0.18, 0.42, 0.88 }, boat = { 0.35, 0.62, 1 },
    zeppelin = { 1, 0.38, 0.32 }, portal = { 0.75, 0.45, 1 }, tram = { 0.65, 0.72, 0.8 }, teleport = { 0.45, 0.85, 1 } }
local GREEN, RED = { 0.25, 1, 0.25 }, { 1, 0.38, 0.38 }

local win
local matSel, srcSel = 1, 1
local profRows, planRows, matRows, srcCards = {}, {}, {}, {}
local profs, needs, sources = {}, {}, {}

local function CG() return ns.CraftGoal end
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

local function Tag(parent)
    local box = CreateFrame("Frame", nil, parent)
    box:SetHeight(16)
    box.edge = UI.Border(box, 1, 1, 1, 0.9)
    box.text = UI.Text(box, "GameFontNormalSmall")
    box.text:SetPoint("CENTER", 0, 0)
    function box:Set(kind)
        local k = KIND[kind]
        self:SetShown(k ~= nil)
        if not k then return end
        self.text:SetText(UI.Upper(L[k[1]]))
        self.text:SetTextColor(k[2][1], k[2][2], k[2][3])
        self.edge:SetColor(k[2][1], k[2][2], k[2][3], 0.9)
        self:SetWidth(math.ceil(self.text:GetStringWidth()) + 10)
    end
    return box
end

---------------------------------------------------------------------------
-- Les colonnes
---------------------------------------------------------------------------
local function FillProfs(s)
    -- (3.1.0 : ta façon ; aucune choisie, aucune n'est en or)
    local chosenWallet = CG().WalletChosen() and CG().Wallet()
    for _, b in ipairs(s.wallets) do b:SetSelected(b.key == chosenWallet) end
    s.walletNote:SetText(not chosenWallet and L.CRAFT_WALLET_PICK
        or chosenWallet == "gather" and L.CRAFT_WALLET_GATHER_DESC or L.CRAFT_WALLET_BUY_DESC)
    if chosenWallet then s.walletNote:SetTextColor(UI.RGB("textDim")) else s.walletNote:SetTextColor(1, 0.82, 0) end
    profs = CG().Professions()
    local chosen = CG().Chosen()
    for _, b in ipairs(profRows) do b:Hide() end
    for i, p in ipairs(profs) do
        if i > MAX_PROFS then break end
        local b = profRows[i]
        b.id = p.id
        b.name:SetText(p.name)
        b.num:SetText(("%d / %d"):format(p.skill, p.max))
        local done = p.skill >= p.max
        if done then b.num:SetTextColor(GREEN[1], GREEN[2], GREEN[3]) else b.num:SetTextColor(UI.RGB("textDim")) end
        b.fill:SetWidth(math.max(1, (COL1 - 20 - 2) * math.min(1, p.skill / math.max(1, p.max))))
        if done then b.fill:SetColorTexture(0.25, 0.68, 0.25, 1) else b.fill:SetColorTexture(1, 0.82, 0, 1) end
        b:SetSelected(p.id == chosen)
        b:Show()
    end
    s.empty:SetShown(#profs == 0)
    local _, p = CG().Chosen()
    local y = PROFS_Y + math.min(#profs, MAX_PROFS) * 50 + 8
    s.well:ClearAllPoints()
    s.well:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
    s.well:SetPoint("RIGHT", s, "RIGHT", -10, 0)
    s.well:SetShown(p ~= nil)
    if p then s.well.value:SetText(tostring(CG().Target() or 0)) end
end

-- (3.0.5) Le nom d'une ligne : en haut s'il a sa ligne de détail dessous, au milieu sinon
local function PlaceText(r, two)
    r.text:ClearAllPoints()
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 10, two and 7 or 0)
    r.text:SetPoint("RIGHT", r.times, "LEFT", -8, 0)
    r.detail:SetShown(two)
end

-- (3.0.5) « 100 % › 45 % · 12 pa le point » : la chance au premier et au dernier
-- point de la tranche, ce qu'un point coûte en composants (≈ : un prix estimé)
local function Detail(x)
    local chance = (x.chFrom or 0) == (x.chTo or 0) and L.CRAFT_CHANCE_ONE:format(x.chFrom or 0)
        or L.CRAFT_CHANCE:format(x.chFrom or 0, x.chTo or 0)
    local per = math.floor((x.perPoint or 0) + 0.5)
    -- (3.1.0 : tout se récolte, en « Je récolte »)
    if per < 1 then return x.self and chance .. ns.SEP .. L.CRAFT_SELF or chance end
    return chance .. ns.SEP .. L.CRAFT_PER_POINT:format((x.guess and ns.ABOUT or "") .. Money(per))
end

local function FillPlan(s)
    local id, p = CG().Chosen()
    -- (3.1.0 : ta façon d'abord ; le plan en dépend)
    local wallet = CG().WalletChosen()
    local plan = wallet and CG().Plan() or {}
    s.side:SetText(p and L.CRAFT_ST:format(p.name or "?", p.skill or 0, CG().Target() or 0) or "")
    for _, r in ipairs(planRows) do r:Hide() end
    for i, x in ipairs(plan) do
        if i > MAX_PLAN then break end
        local r = planRows[i]
        local dim = i == 1 and 1 or 0.78
        if x.rec then
            -- (une tranche : de, à, la recette, combien de fois ; à apprendre)
            local c = DIFF_COLORS[x.color] or DIFF_COLORS[2]
            r.range:SetText(x.from and ("%d › %d"):format(x.from, x.to) or "")
            r.range:SetTextColor(c[1], c[2], c[3])
            r.icon:SetTexture(x.rec.i or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.text:SetText(x.rec.n or "?")
            r.times:SetText(x.learn and L.CRAFT_TIMES_LEARN:format(x.crafts) or L.CRAFT_TIMES:format(x.crafts))
            r.text:SetTextColor(dim, i == 1 and 1 or 0.75, i == 1 and 1 or 0.69)
            r.detail:SetText(x.chFrom and Detail(x) or "")
            PlaceText(r, x.chFrom ~= nil)
        else
            PlaceText(r, false)
            -- (le rang suivant chez le maître ; un niveau qui manque ; plus rien à faire)
            r.range:SetText(tostring(x.from or ""))
            r.range:SetTextColor(1, 0.82, 0)
            r.icon:SetTexture(RANK_ICON)
            r.times:SetText("")
            if x.rank and x.blocked then
                r.text:SetText(L.CRAFT_RANK_LEVEL:format(x.level or 0))
                r.text:SetTextColor(RED[1], RED[2], RED[3])
            elseif x.rank then
                r.text:SetText(L.CRAFT_RANK:format(x.rank))
                r.text:SetTextColor(dim, i == 1 and 1 or 0.75, i == 1 and 1 or 0.69)
            else
                r.text:SetText(L.CRAFT_GAP)
                r.text:SetTextColor(UI.RGB("textDim"))
            end
        end
        r:Show()
    end
    s.more:SetText(#plan > MAX_PLAN and L.CRAFT_MORE:format(#plan - MAX_PLAN) or "")
    local empty
    if not p then empty = L.CRAFT_EMPTY_PROFS
    elseif not wallet and not CG().Gathering(id) then empty = L.CRAFT_WALLET_FIRST
    elseif (p.skill or 0) >= (CG().Target() or 0) then empty = L.CRAFT_DONE:format(p.skill or 0)
    elseif #plan == 0 then
        -- (la récolte se monte en récoltant : le panneau de la carte et le calque Récolte, 2.2.1)
        empty = CG().Gathering(id) and L.CRAFT_GATHER_PLAN or L.CRAFT_NO_RECIPE
    end
    s.planEmpty:SetText(empty or "")
    s.planEmpty:SetShown(empty ~= nil)
    if empty == L.CRAFT_WALLET_FIRST then s.planEmpty:SetTextColor(1, 0.82, 0) else s.planEmpty:SetTextColor(UI.RGB("textDim")) end
    local y = 64 + math.max(1, math.min(#plan, MAX_PLAN)) * ROW_STEP + 4
    s.more:ClearAllPoints()
    s.more:SetPoint("TOPRIGHT", s, "TOPRIGHT", -16, -y)
    s.legend:ClearAllPoints()
    s.legend:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -y)
    s.legend:SetShown(#plan > 0)
    y = y + 26
    s.needLabel:ClearAllPoints()
    s.needLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -y)
    y = y + 18
    -- (ce qu'il te faut)
    needs = wallet and CG().Needs() or {}
    if matSel > #needs then matSel = 1 end
    for _, b in ipairs(matRows) do b:Hide() end
    for i, n in ipairs(needs) do
        -- (2.7.0 : pas plus que la colonne n'en tient, au-dessus de « Tout acheter »)
        if i > MAX_MATS or y + i * 54 > SEC_H - 66 then break end
        local b = matRows[i]
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -(y + (i - 1) * 54))
        b:SetPoint("RIGHT", s, "RIGHT", -10, 0)
        b.index = i
        local name, _, _, _, _, _, _, _, _, icon = GetItemInfo(n.item)
        b.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        b.name:SetText(name or "…")
        local best = CG().Sources(n.item)[1]
        b.note:SetText(best and best.where or (best and best.kind == "world" and L.GEAR_KIND_WORLD) or "")
        b.have:SetText(("%d"):format(n.have))
        local ok = n.have >= n.need
        local c = ok and GREEN or RED
        b.have:SetTextColor(c[1], c[2], c[3])
        b.need:SetText(" / " .. n.need)
        b:SetSelected(i == matSel)
        b:Show()
    end
    s.needLabel:SetShown(#needs > 0)
    -- (tout acheter : en « J'achète » seulement, 3.1.0)
    local copper, unknown = CG().Shopping()
    s.buy:SetShown(#needs > 0 and CG().Wallet() == "buy")
    s.buy.cost:SetText(copper > 0 and Money(copper) or "")
    s.buy.sub:SetText(unknown > 0 and L.CRAFT_NO_PRICE:format(unknown) or L.CRAFT_SEEN)
end

local function FillWhere(s)
    local n = needs[matSel]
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
    sources = CG().Sources(n.item)
    if srcSel > #sources then srcSel = 1 end
    s.none:SetText(L.CRAFT_NO_SOURCE)
    s.none:SetShown(#sources == 0)
    local y = 42
    for i, x in ipairs(sources) do
        if i > MAX_SRC then break end
        local c = srcCards[i]
        c.index = i
        c.tag:Set(x.kind)
        c.title:SetText(x.where or "")
        c.rate:SetText(x.price and Money(x.price) or "")
        local why
        if x.kind == "object" then why = L.CRAFT_WHY_OBJECT:format(x.name or "?")
        elseif x.kind == "vendor" then why = L.CRAFT_WHY_VENDOR:format(x.name or "?")
        elseif x.kind == "drop" then why = L.CRAFT_WHY_DROP:format(x.name or "?")
        elseif x.kind == "skin" then why = L.CRAFT_WHY_SKIN:format(x.name or "?")
        elseif x.kind == "ah" and not x.price then
            -- (3.1.0 : pas encore de prix : le relevé de l'hôtel des ventes le dira)
            why = L.CRAFT_WHY_AH_NOPRICE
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
    -- (le trajet de la source choisie)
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
-- View : la source choisie au chemin
function CS.AddPath()
    local n, x = needs[matSel], sources[srcSel]
    if not (n and x and x.point and ns.Travel) then return end
    local g = ns.Travel.Copy(x.point)
    local name = GetItemInfo(n.item) or g.name
    g.name = name
    ns.Travel.Enqueue(g)
    ns.Print(L.GEAR_ADDED_PATH:format(name or "?"))
end

-- Menu : ce métier devient ton objectif
function CS.Make()
    local _, p = CG().Chosen()
    if not p then return end
    CG().MakeGoal()
    ns.Print(L.CRAFT_GOAL_SET:format(p.name or "?"))
    CS.Refresh()
end

-- LT / RT : le niveau visé, de 5 en 5
function CS.Target(dir)
    local t = CG().Target()
    if not t then return end
    CG().SetTarget(t + dir * 5)
end

-- Y : la source sur la carte
function CS.Show()
    local x = sources[srcSel]
    local view = ns.Map and ns.Map.View
    local Pl = ns.TravelPlanner
    if not (x and x.point and view and Pl and ns.MapShown() and view.Glide) then return end
    local u, v = Pl.UV(x.point)
    if not u then return end
    CS.Close()
    if ns.MapNav and ns.MapNav.SetFollow then ns.MapNav.SetFollow(false) end
    local _, _, zoom = view.Now()
    view.Glide(u, v, math.max(14, zoom or 1))
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Build()
    if win then return end
    -- (une page de la fenêtre de l'addon, 2.7.0 : Objectifs › Métiers)
    win = CreateFrame("Frame", nil, OS().Host("craft"))
    win:SetAllPoints()
    -- 1 · ce que tu vises
    local c1 = Section(0, COL1, L.LEVEL_COL1)
    -- (3.1.0 : ta façon, J'achète / Je récolte, deux grands boutons côte à côte)
    c1.wallets = {}
    local half = math.floor((COL1 - 20 - 6) / 2)
    for i, w in ipairs(WALLETS) do
        local b = ListButton(c1, 40)
        b:SetWidth(half)
        b:SetPoint("TOPLEFT", c1, "TOPLEFT", 10 + (i - 1) * (half + 6), -WALLET_Y)
        b.key = w.key
        b.icon = Icon(b, 24)
        b.icon:SetPoint("LEFT", 8, 0)
        b.icon:SetTexture(w.icon)
        b.label = UI.Text(b, "GameFontHighlight", L[w.label])
        b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
        b.label:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        b.label:SetJustifyH("LEFT")
        b.label:SetWordWrap(false)
        b:SetScript("OnClick", function(self)
            CG().SetWallet(self.key)
            CS.Refresh()
        end)
        c1.wallets[i] = b
    end
    c1.walletNote = UI.DimText(c1, "", "GameFontHighlightSmall")
    c1.walletNote:SetPoint("TOPLEFT", 14, -(WALLET_Y + 45))
    c1.walletNote:SetPoint("RIGHT", c1, "RIGHT", -14, 0)
    c1.walletNote:SetJustifyH("LEFT")
    for i = 1, MAX_PROFS do
        local b = ListButton(c1, 46)
        b:SetPoint("TOPLEFT", c1, "TOPLEFT", 10, -(PROFS_Y + (i - 1) * 50))
        b:SetPoint("RIGHT", c1, "RIGHT", -10, 0)
        b.name = UI.Text(b, "GameFontHighlight")
        b.name:SetPoint("TOPLEFT", 10, -8)
        b.num = UI.Text(b, "GameFontHighlightSmall")
        b.num:SetPoint("TOPRIGHT", -10, -9)
        b.track = b:CreateTexture(nil, "ARTWORK")
        b.track:SetPoint("BOTTOMLEFT", 10, 9)
        b.track:SetPoint("BOTTOMRIGHT", -10, 9)
        b.track:SetHeight(4)
        b.track:SetColorTexture(0, 0, 0, 0.6)
        b.fill = b:CreateTexture(nil, "OVERLAY")
        b.fill:SetPoint("TOPLEFT", b.track, "TOPLEFT")
        b.fill:SetHeight(4)
        b:SetScript("OnClick", function(self)
            CG().Choose(self.id)
            matSel, srcSel = 1, 1
            CS.Refresh()
        end)
        b:Hide()
        profRows[i] = b
    end
    c1.empty = UI.DimText(c1, L.CRAFT_EMPTY_PROFS)
    c1.empty:SetPoint("TOPLEFT", 14, -(PROFS_Y + 6))
    c1.empty:SetPoint("RIGHT", c1, "RIGHT", -14, 0)
    c1.empty:SetJustifyH("LEFT")
    local well = UI.Well(c1)
    well:SetHeight(108)
    well.label = UI.Text(well, "GameFontHighlight", L.CRAFT_TARGET)
    well.label:SetPoint("TOPLEFT", 12, -14)
    well.plus = UI.Button(well, ">", 24, 22, "grey")
    well.plus:SetPoint("TOPRIGHT", -12, -10)
    well.plus:SetScript("OnClick", function() CS.Target(1) end)
    well.value = UI.Text(well, "GameFontHighlight")
    well.value:SetPoint("RIGHT", well.plus, "LEFT", -8, 0)
    well.minus = UI.Button(well, "<", 24, 22, "grey")
    well.minus:SetPoint("RIGHT", well.value, "LEFT", -8, 0)
    well.minus:SetScript("OnClick", function() CS.Target(-1) end)
    well.note = UI.DimText(well, L.CRAFT_NOTE)
    well.note:SetPoint("TOPLEFT", 12, -44)
    well.note:SetPoint("RIGHT", well, "RIGHT", -12, 0)
    well.note:SetJustifyH("LEFT")
    c1.well = well
    c1.foot = UI.Text(c1, "GameFontDisableSmall", L.CRAFT_FOOT1)
    c1.foot:SetPoint("BOTTOMLEFT", 12, 12)
    c1.foot:SetPoint("RIGHT", c1, "RIGHT", -12, 0)
    c1.foot:SetJustifyH("LEFT")
    win.c1 = c1
    -- 2 · ce qu'il faut réunir
    local c2 = Section(COL1 + GAP, COL2, L.DG_COL2)
    c2.planLabel = UI.Label(c2, L.CRAFT_PLAN)
    c2.planLabel:SetPoint("TOPLEFT", 14, -44)
    for i = 1, MAX_PLAN do
        local r = CreateFrame("Frame", nil, c2)
        r:SetHeight(ROW_STEP - 2)
        r:SetPoint("TOPLEFT", c2, "TOPLEFT", 10, -(64 + (i - 1) * ROW_STEP))
        r:SetPoint("RIGHT", c2, "RIGHT", -10, 0)
        -- (maquette : la tranche à la couleur de son départ, sur 62 px)
        r.range = UI.Text(r, "GameFontHighlightSmall")
        r.range:SetPoint("LEFT", 4, 0)
        r.range:SetWidth(62)
        r.range:SetJustifyH("LEFT")
        r.icon = Icon(r, 22)
        r.icon:SetPoint("LEFT", r.range, "RIGHT", 6, 0)
        r.times = UI.DimText(r, "")
        r.times:SetPoint("RIGHT", -6, 0)
        r.text = UI.Text(r, "GameFontHighlight")
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        -- (3.0.5 : sous le nom, la chance du premier au dernier point et le coût par point)
        r.detail = UI.Text(r, "GameFontDisableSmall")
        r.detail:SetPoint("LEFT", r.icon, "RIGHT", 10, -8)
        r.detail:SetPoint("RIGHT", r.times, "LEFT", -8, 0)
        r.detail:SetJustifyH("LEFT")
        r.detail:SetWordWrap(false)
        r:Hide()
        planRows[i] = r
    end
    c2.more = UI.DimText(c2, "")
    c2.planEmpty = UI.DimText(c2, "")
    c2.planEmpty:SetPoint("TOPLEFT", 14, -66)
    c2.planEmpty:SetPoint("RIGHT", c2, "RIGHT", -14, 0)
    c2.planEmpty:SetJustifyH("LEFT")
    c2.legend = UI.Text(c2, "GameFontDisableSmall", L.CRAFT_LEGEND)
    c2.legend:SetWidth(COL2 - 28)
    c2.legend:SetJustifyH("LEFT")
    c2.needLabel = UI.Label(c2, L.CRAFT_NEED)
    for i = 1, MAX_MATS do
        local b = ListButton(c2, 50)
        b.icon = Icon(b, 34)
        b.icon:SetPoint("LEFT", 8, 0)
        b.need = UI.DimText(b, "")
        b.need:SetPoint("TOPRIGHT", -10, -10)
        b.have = UI.Text(b, "GameFontHighlight")
        b.have:SetPoint("RIGHT", b.need, "LEFT", 0, 0)
        b.bags = UI.Text(b, "GameFontDisableSmall", L.CRAFT_BAGS)
        b.bags:SetPoint("BOTTOMRIGHT", -10, 9)
        b.name = UI.Text(b, "GameFontHighlight")
        b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 10, -1)
        b.name:SetPoint("RIGHT", b.have, "LEFT", -8, 0)
        b.name:SetJustifyH("LEFT")
        b.name:SetWordWrap(false)
        b.note = UI.DimText(b, "")
        b.note:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 10, 1)
        b.note:SetPoint("RIGHT", b.bags, "LEFT", -8, 0)
        b.note:SetJustifyH("LEFT")
        b.note:SetWordWrap(false)
        b:SetScript("OnClick", function(self)
            matSel, srcSel = self.index, 1
            CS.Refresh()
        end)
        b:SetScript("OnEnter", function(self)
            if F.PadEnter and F.PadEnter(self) and matSel ~= self.index then
                matSel, srcSel = self.index, 1
                CS.Refresh()
            end
        end)
        b:Hide()
        matRows[i] = b
    end
    local buy = UI.Well(c2)
    buy:SetPoint("BOTTOMLEFT", 10, 10)
    buy:SetPoint("BOTTOMRIGHT", -10, 10)
    buy:SetHeight(52)
    buy.title = UI.Text(buy, "GameFontHighlight", L.CRAFT_BUY)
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
        c.tag = Tag(c)
        c.tag:SetPoint("TOPLEFT", 12, -10)
        c.rate = UI.Text(c, "GameFontHighlightSmall")
        c.rate:SetPoint("TOPRIGHT", -12, -11)
        c.rate:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
        c.title = UI.Text(c, "GameFontNormal")
        c.title:SetPoint("LEFT", c.tag, "RIGHT", 8, 0)
        c.title:SetPoint("RIGHT", c.rate, "LEFT", -8, 0)
        c.title:SetJustifyH("LEFT")
        c.title:SetWordWrap(false)
        c.why = UI.DimText(c, "", "GameFontHighlightSmall")
        c.why:SetPoint("TOPLEFT", 12, -34)
        c.why:SetPoint("RIGHT", c, "RIGHT", -12, 0)
        c.why:SetJustifyH("LEFT")
        c:SetScript("OnClick", function(self)
            srcSel = self.index
            CS.Refresh()
        end)
        c:SetScript("OnEnter", function(self)
            if F.PadEnter and F.PadEnter(self) and srcSel ~= self.index then
                srcSel = self.index
                CS.Refresh()
            end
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
    c3.queue:SetScript("OnClick", function() CS.AddPath() end)
    c3.map = Btn(L.LEVEL_SHOW, "grey", "PAD3")
    c3.map:SetPoint("LEFT", c3.queue, "RIGHT", 6, 0)
    c3.map:SetScript("OnClick", function() CS.Show() end)
    win.c3 = c3
    -- (en bas : la barre d'action ; monter ce métier en fait ton objectif)
    OS().Bar(win, {
        goal = "craft",
        Subject = function() local _, p = CG().Chosen() return p and p.name end,
        Followed = function() return ns.Goals ~= nil and ns.Goals.Active() == "craft" end,
        Follow = function() CS.Make() end,
        yLabel = "LEVEL_SHOW",
        onY = function() CS.Show() end,
    })
    OS().Pad("craft", {
        onY = function() CS.Show() end,
        yHint = "LEVEL_SHOW",
        -- (3.1.0 : ta façon pas encore choisie, le focus va d'abord à J'achète)
        first = function()
            if not CG().WalletChosen() then return win.c1.wallets[1] end
            return matRows[matSel] and matRows[matSel]:IsShown() and matRows[matSel] or profRows[1]
        end,
        panes = function()
            return {
                { frame = win.c1, at = function()
                    if not CG().WalletChosen() then return win.c1.wallets[1] end
                    local chosen = CG().Chosen()
                    for _, b in ipairs(profRows) do if b:IsShown() and b.id == chosen then return b end end
                    return profRows[1]
                end },
                { frame = win.c2, at = function() return matRows[matSel] end },
                { frame = win.c3, at = function() return srcCards[srcSel] end },
            }
        end,
    })
end

function CS.Refresh()
    if not (win and win:IsVisible() and CG()) then return end
    FillProfs(win.c1)
    FillPlan(win.c2)
    FillWhere(win.c3)
    local pad = ns.PadUI()
    for _, b in ipairs({ win.c3.queue, win.c3.map }) do
        b.glyph:SetShown(pad)
        b:GetFontString():ClearAllPoints()
        if pad then b:GetFontString():SetPoint("LEFT", 32, 0) else b:GetFontString():SetPoint("CENTER") end
    end
end

function CS.Open()
    if not (ns.db and CG()) then return end
    Build()
    matSel, srcSel = 1, 1
    OS().Show("craft")
    CS.Refresh()
end

function CS.Close() OS().Close("craft") end
function CS.Shown() return win ~= nil and win:IsVisible() end
function CS.Toggle() if CS.Shown() then CS.Close() else CS.Open() end end

if ns.ObjectiveScreens then
    ns.ObjectiveScreens.Register({ key = "craft", label = "GOAL_CRAFT", order = 1.5, Open = CS.Open, Close = CS.Close, Shown = CS.Shown })
end

-- À la manette : la croix d'un élément à l'autre, A les presse ; View au
-- chemin, Menu Monter ce métier, LT / RT le niveau visé, X la carte, Y y
-- aller, LB / RB l'objectif d'à côté, B ferme
P.DefineContext("craftscreen", 58, function() return OS().Active("craft") end, "window")
P.SetAction("craftscreen", "PADBACK", function() CS.AddPath() end, "LEVEL_HINT_ADD")
P.SetAction("craftscreen", "PADFORWARD", function() CS.Make() end, "CRAFT_HINT_MAKE")
P.SetAction("craftscreen", "PADLTRIGGER", function() CS.Target(-1) end)
P.SetAction("craftscreen", "PADRTRIGGER", function() CS.Target(1) end, "CRAFT_HINT_TARGET")
-- (Y : y aller, ton objectif suivi ; X : voir sur la carte ; LB / RB : la ligne
-- d'à côté dans la colonne de la fenêtre)
if OS() then OS().PadKeys("craftscreen", "craft", function() return win end) end
P.SetAction("craftscreen", "PAD2", function() CS.Close() end, "HINT_CLOSE")
F.WINDOW_CONTEXTS.craftscreen = true

for _, e in ipairs({ "CRAFTS", "GOAL", "OPTIONS", "PRICES" }) do
    ns.On(e, function() if CS.Shown() then CS.Refresh() end end)
end
