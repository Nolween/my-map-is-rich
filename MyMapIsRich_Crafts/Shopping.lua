-- Tes courses à l'hôtel des ventes (3.1.0, demandé par le joueur le 12 décembre
-- 2026 : « si riche, on fait un scan de l'hôtel des ventes… ludique, simple,
-- basique ») : un petit panneau à droite de la fenêtre de l'hôtel des ventes,
-- quand Métiers est ton objectif. Fait comme l'Atelier (Workbench.lua).
--   Relever les prix   le relevé complet de l'hôtel des ventes (Plus/Goals/Prices.lua,
--                      PR.Scan : une fois toutes les 15 minutes, la limite du
--                      serveur) ; les composants de tes métiers et de la tournée
--   ce qu'il te faut   les composants de l'arrêt « hôtel des ventes » de la
--                      tournée (MyMapIsRich_Crafts/Crafts.lua, CG.Courses), ce qui
--                      manque, au prix relevé ; un objet qui ne s'empile pas
--                      s'achète à la main
--   acheter            comme My Auction House Is Rich (Buy.lua) et Auctionator sur
--                      Forever : StartCommoditiesPurchase (le serveur rend le prix
--                      exact), puis ta confirmation, ConfirmCommoditiesPurchase
--                      (le jeu exige un vrai geste : c'est le tien). Un seul achat
--                      à la fois ; rien ne part sans ton geste. La fenêtre du jeu
--                      n'est pas touchée (rien n'y est écrit ni cherché)
--   à la manette       tant que le panneau est là, hors combat : X relève les prix
--                      (ou annule une confirmation), Y achète le composant suivant
--                      (ou confirme), par des raccourcis prioritaires
--                      (SetOverrideBindingClick, comme l'Atelier), rendus à la
--                      fermeture ; leurs pastilles sont sur les boutons. Jamais
--                      EnableGamePadButton ; la croix, A et B restent au jeu
-- Le panneau est le nôtre ; caché en combat ; rien dans UISpecialFrames.
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local GetItemIcon = ns.Item.Icon
local L = ns.L
local UI = ns.UI

local SH = {}
ns.Shopping = SH

local W = 300
local PADDING = 12
local ROW_H = 30
local MAX_ROWS = 8
local TIMEOUT = 15                       -- (secondes sans réponse du serveur à un achat : abandon)
local TOLERANCE = 0.10                   -- (plus cher que le relevé : en rouge)
local SCAN_KEY, BUY_KEY = "PAD3", "PAD4"
local HOSTS = { "AuctionHouseFrame", "AuctionFrame" }

local f                                  -- le panneau, fait à la première ouverture
local rows = {}
local list = {}                          -- { { item, missing, unit, stack } } : ce que montre le panneau
local pending                            -- l'achat en cours : { item, qty, expected, phase, token, unit, total }
local token = 0
local keysOn = false
local keyOwner = CreateFrame("Frame")
local scanKey = CreateFrame("Button", "MyMapIsRichShoppingScan", UIParent)
local buyKey = CreateFrame("Button", "MyMapIsRichShoppingBuy", UIParent)
scanKey:Hide()
buyKey:Hide()

local function CG() return ns.CraftGoal end
local function PR() return ns.Prices end
local function Money(c) return PR() and PR().Money(c) or tostring(c) end

local function Host()
    for _, name in ipairs(HOSTS) do
        local fr = _G[name]
        if fr and fr.IsShown and fr:IsShown() then return fr end
    end
end

-- Le panneau a-t-il lieu d'être : l'hôtel des ventes ouvert, Métiers est ton objectif
local function Wanted()
    if not (ns.db and CG() and PR() and ns.Goals) or ns.Conflict() or InCombatLockdown() then return false end
    if not PR().AhOpen() then return false end
    return ns.Goals.Active() == "craft" and CG().Chosen() ~= nil
end

local function CanBuy()
    local AH = C_AuctionHouse
    return AH ~= nil and AH.StartCommoditiesPurchase ~= nil and AH.ConfirmCommoditiesPurchase ~= nil
end

---------------------------------------------------------------------------
-- Ce qu'il te faut : l'arrêt « hôtel des ventes » de la tournée
---------------------------------------------------------------------------
local function Collect()
    wipe(list)
    for _, s in ipairs(CG().Courses().stops) do
        if s.kind == "ah" then
            for _, x in ipairs(s.items) do
                local stack = select(8, GetItemInfo(x.item))
                list[#list + 1] = { item = x.item, missing = x.missing, unit = PR().Get(x.item),
                    stack = type(stack) ~= "number" or stack > 1 }
            end
        end
    end
end

-- Le prochain composant que Y achète : un qui s'empile, pas encore en cours
local function NextBuy()
    for _, x in ipairs(list) do
        if x.stack and x.missing > 0 then return x end
    end
end

---------------------------------------------------------------------------
-- Acheter (comme Buy.lua de My Auction House Is Rich)
---------------------------------------------------------------------------
local Update

local function CancelOnServer()
    local AH = C_AuctionHouse
    if AH and AH.CancelCommoditiesPurchase then pcall(AH.CancelCommoditiesPurchase) end
end

local function Name(item) return GetItemInfo(item) or ("#" .. item) end

local function Finish(message, ...)
    pending = nil
    token = token + 1
    if message then ns.Print(message, ...) end
    Update()
end

local function Watch(phase)
    local t = token
    C_Timer.After(TIMEOUT, function()
        if pending and pending.token == t and pending.phase == phase then
            CancelOnServer()
            Finish(L.SHOP_BUY_TIMEOUT)
        end
    end)
end

-- Demander le prix exact de ce qui manque d'un composant
function SH.Start(x)
    if pending or not (x and x.stack and x.missing > 0) or not CanBuy() or InCombatLockdown() then return end
    token = token + 1
    pending = { item = x.item, qty = x.missing, expected = x.unit and x.unit * x.missing, phase = "price", token = token }
    local ok = pcall(C_AuctionHouse.StartCommoditiesPurchase, x.item, x.missing)
    if not ok then
        Finish(L.SHOP_BUY_FAILED)
        return
    end
    Watch("price")
    Update()
end

-- Ta confirmation : acheter au prix dit
function SH.Confirm()
    local p = pending
    if not (p and p.phase == "confirm") or InCombatLockdown() then return end
    if p.total > (GetMoney and GetMoney() or p.total) then
        CancelOnServer()
        Finish(L.SHOP_NO_MONEY, Money(p.total))
        return
    end
    p.phase = "buy"
    local ok = pcall(C_AuctionHouse.ConfirmCommoditiesPurchase, p.item, p.qty)
    if not ok then
        Finish(L.SHOP_BUY_FAILED)
        return
    end
    Watch("buy")
    Update()
end

function SH.Cancel()
    if not pending then return end
    CancelOnServer()
    Finish()
end

-- Relever les prix
function SH.Scan()
    if pending or not PR() or not PR().CanScan() then return end
    PR().Scan(CG().ScanItems())
end

-- Les deux touches de la manette : X relève ou annule, Y achète ou confirme
scanKey:SetScript("OnClick", function()
    if pending then SH.Cancel() else SH.Scan() end
end)
buyKey:SetScript("OnClick", function()
    if pending then
        SH.Confirm()
    else
        SH.Start(NextBuy())
    end
end)

local function SetKeys(on)
    on = on and true or false
    if on == keysOn or InCombatLockdown() then return end
    keysOn = on
    ClearOverrideBindings(keyOwner)
    if on then
        SetOverrideBindingClick(keyOwner, true, SCAN_KEY, scanKey:GetName(), "LeftButton")
        SetOverrideBindingClick(keyOwner, true, BUY_KEY, buyKey:GetName(), "LeftButton")
    end
end

---------------------------------------------------------------------------
-- Le panneau
---------------------------------------------------------------------------
local function GlyphButton(parent, text, width, style, key)
    local b = UI.Button(parent, text, width, 28, style)
    b.glyph = UI.CreateGlyph(b, 18)
    b.glyph:SetPoint("LEFT", 6, 0)
    b.glyph:SetKey(key)
    return b
end

local function ShowGlyph(b, pad)
    b.glyph:SetShown(pad and true or false)
    local fs = b:GetFontString()
    if fs then
        fs:ClearAllPoints()
        if pad then fs:SetPoint("LEFT", 28, 0) else fs:SetPoint("CENTER") end
    end
end

local function Build()
    if f then return end
    f = UI.Inset(UIParent)
    UI.Zoom(f)
    f:SetFrameStrata("HIGH")
    f:SetWidth(W)
    f:Hide()
    f.title = UI.Text(f, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", PADDING, -PADDING)
    f.title:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
    f.title:SetJustifyH("LEFT")
    f.title:SetTextColor(1, 0.82, 0)
    f.scan = GlyphButton(f, L.SHOP_SCAN, W - 2 * PADDING, "grey", SCAN_KEY)
    f.scan:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -10)
    f.scan:SetScript("OnClick", SH.Scan)
    f.status = UI.DimText(f, "", "GameFontHighlightSmall")
    f.status:SetPoint("TOPLEFT", f.scan, "BOTTOMLEFT", 0, -6)
    f.status:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
    f.status:SetJustifyH("LEFT")
    f.bar = f:CreateTexture(nil, "ARTWORK")
    f.bar:SetHeight(3)
    f.bar:SetPoint("TOPLEFT", f.status, "BOTTOMLEFT", 0, -4)
    f.bar:SetColorTexture(1, 0.82, 0, 1)
    f.label = UI.Label(f, L.SHOP_NEED)
    for i = 1, MAX_ROWS do
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(ROW_H - 2)
        b.edge = UI.Border(b, "panelEdge", 1)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.07)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(20, 20)
        b.icon:SetPoint("LEFT", 5, 0)
        b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        b.price = UI.Text(b, "GameFontHighlightSmall")
        b.price:SetPoint("RIGHT", -6, 0)
        b.name = UI.Text(b, "GameFontHighlightSmall")
        b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
        b.name:SetPoint("RIGHT", b.price, "LEFT", -6, 0)
        b.name:SetJustifyH("LEFT")
        b.name:SetWordWrap(false)
        b:SetScript("OnClick", function(self) SH.Start(self.x) end)
        b:Hide()
        rows[i] = b
    end
    f.empty = UI.DimText(f, "", "GameFontHighlightSmall")
    f.empty:SetJustifyH("LEFT")
    f.total = UI.Text(f, "GameFontHighlight")
    f.total:SetJustifyH("LEFT")
    -- (la confirmation d'un achat, en bas)
    f.ask = UI.Text(f, "GameFontHighlight")
    f.ask:SetJustifyH("LEFT")
    f.buy = GlyphButton(f, L.SHOP_BUY_NEXT, W - 2 * PADDING, "red", BUY_KEY)
    f.buy:SetScript("OnClick", function()
        if pending then SH.Confirm() else SH.Start(NextBuy()) end
    end)
    f.cancel = GlyphButton(f, L.SHOP_CANCEL, W - 2 * PADDING, "grey", SCAN_KEY)
    f.cancel:SetScript("OnClick", SH.Cancel)
    -- (le temps avant le prochain relevé, chaque seconde)
    local acc = 0
    f:SetScript("OnUpdate", function(_, dt)
        acc = acc + dt
        if acc < 1 then return end
        acc = 0
        if PR() and PR().ScanLeft() > 0 and not PR().Scanning() and f.statusFor then f.statusFor() end
    end)
end

local function Hgt(fs) return fs:IsShown() and math.ceil(fs:GetStringHeight() or 0) or 0 end

local function Place(region, y, gap)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", f, "TOPLEFT", PADDING, -(y + gap))
    region:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
end

-- La ligne sous Relever les prix : la lecture, le temps à attendre, ou prêt
local function Status()
    local P = PR()
    local p = P.Scanning()
    f.bar:SetShown(p ~= nil)
    if p then
        f.status:SetText(L.SHOP_SCAN_READING:format(math.floor(p * 100 + 0.5)))
        f.bar:SetWidth(math.max(1, (W - 2 * PADDING) * p))
    elseif not P.ScanAvailable() then
        f.status:SetText(L.SHOP_SCAN_NONE)
    elseif P.ScanLeft() > 0 then
        f.status:SetText(L.SHOP_SCAN_WAIT:format(math.ceil(P.ScanLeft() / 60)))
    else
        f.status:SetText(L.SHOP_SCAN_READY)
    end
    f.scan:SetEnabled(P.CanScan() and not pending)
end

local function Fill()
    local _, prof = CG().Chosen()
    f.title:SetText(L.SHOP_TITLE:format(prof and prof.name or "?"))
    local pad = ns.PadUI()
    f.statusFor = Status
    Status()
    ShowGlyph(f.scan, pad and not pending)
    local y = PADDING + Hgt(f.title) + 10 + 28 + 6 + Hgt(f.status) + 10
    Collect()
    Place(f.label, y, 0)
    y = y + Hgt(f.label) + 6
    for _, b in ipairs(rows) do b:Hide() end
    local total, unknown = 0, 0
    for i, x in ipairs(list) do
        local b = rows[i]
        if b then
            b.x = x
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", f, "TOPLEFT", PADDING, -(y + (i - 1) * ROW_H))
            b:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
            b.icon:SetTexture(GetItemIcon and GetItemIcon(x.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
            b.name:SetText(("%s × %d"):format(Name(x.item), x.missing))
            local busy = pending and pending.item == x.item
            if busy then b.edge:SetColor(1, 0.82, 0, 1) else b.edge:SetColor("panelEdge", 1) end
            if not x.stack then
                b.price:SetText(L.SHOP_BY_HAND)
                b.price:SetTextColor(UI.RGB("textDim"))
            elseif x.unit then
                b.price:SetText(Money(x.unit * x.missing))
                b.price:SetTextColor(1, 1, 1)
            else
                b.price:SetText(L.SHOP_NO_PRICE)
                b.price:SetTextColor(UI.RGB("textDim"))
            end
            b:SetEnabled(x.stack and not pending)
            b:Show()
        end
        if x.unit then total = total + x.unit * x.missing else unknown = unknown + 1 end
    end
    local shown = math.min(#list, MAX_ROWS)
    y = y + shown * ROW_H
    -- (une liste vide dit pourquoi)
    if #list == 0 then
        f.empty:SetText(CG().Wallet() == "gather" and L.SHOP_EMPTY_GATHER or L.SHOP_EMPTY)
        f.empty:Show()
        Place(f.empty, y, 0)
        y = y + Hgt(f.empty)
    else
        f.empty:Hide()
    end
    if #list > 0 then
        f.total:SetText(unknown > 0 and L.SHOP_TOTAL_SOME:format(Money(total), unknown) or L.SHOP_TOTAL:format(Money(total)))
        f.total:Show()
        Place(f.total, y, 8)
        y = y + 8 + Hgt(f.total)
    else
        f.total:Hide()
    end
    -- (l'achat : la question, Acheter, Annuler ; sinon Acheter le suivant)
    local p = pending
    if p and p.phase == "confirm" then
        local text = L.SHOP_ASK:format(p.qty, Name(p.item), Money(p.total))
        if p.expected and p.expected > 0 and p.total > p.expected * (1 + TOLERANCE) then
            local more = math.floor((p.total / p.expected - 1) * 100 + 0.5)
            text = text .. "\n" .. "|cffff6060" .. L.SHOP_PRICIER:format(more) .. "|r"
        end
        f.ask:SetText(text)
    elseif p then
        f.ask:SetText(p.phase == "buy" and L.SHOP_BUYING or L.SHOP_ASKING)
    end
    f.ask:SetShown(p ~= nil)
    if p then
        Place(f.ask, y, 12)
        y = y + 12 + Hgt(f.ask)
    end
    local nextBuy = NextBuy()
    local canBuy = CanBuy()
    f.buy:SetShown(canBuy and (p ~= nil or nextBuy ~= nil))
    if f.buy:IsShown() then
        if p then
            f.buy:SetText(L.SHOP_BUY)
            f.buy:SetEnabled(p.phase == "confirm")
        else
            f.buy:SetText(L.SHOP_BUY_ITEM:format(Name(nextBuy.item)))
            f.buy:SetEnabled(true)
        end
        ShowGlyph(f.buy, pad)
        Place(f.buy, y, 10)
        f.buy:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
        y = y + 10 + 28
    end
    f.cancel:SetShown(p ~= nil and p.phase == "confirm")
    if f.cancel:IsShown() then
        ShowGlyph(f.cancel, pad)
        Place(f.cancel, y, 6)
        y = y + 6 + 28
    end
    f:SetHeight(y + PADDING)
    SetKeys(pad and true or false)
end

Update = function()
    if not Wanted() then
        if f then f:Hide() end
        SetKeys(false)
        return
    end
    Build()
    local host = Host()
    f:ClearAllPoints()
    if host then
        f:SetPoint("TOPLEFT", host, "TOPRIGHT", 6, 0)
    else
        f:SetPoint("LEFT", UIParent, "CENTER", 200, 0)
    end
    f:SetHeight(200)
    f:Show()
    local ok, err = pcall(Fill)
    if not ok and geterrorhandler then geterrorhandler()(err) end
end
SH.Update = Update

local soon = false
local function Soon()
    if soon then return end
    soon = true
    C_Timer.After(0.2, function()
        soon = false
        Update()
    end)
end

---------------------------------------------------------------------------
-- Ce que dit le serveur d'un achat ; l'hôtel des ventes, le combat
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, e in ipairs({ "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_SUCCEEDED",
    "COMMODITY_PURCHASE_FAILED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GAME_PAD_ACTIVE_CHANGED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, a1, a2)
    if not ns.db or ns.Conflict() then return end
    if event == "PLAYER_REGEN_DISABLED" then
        if pending then
            CancelOnServer()
            pending = nil
        end
        if f then f:Hide() end
        SetKeys(false)
        return
    end
    local p = pending
    if event == "COMMODITY_PRICE_UPDATED" and p and p.phase == "price" then
        p.phase, p.unit, p.total = "confirm", a1, a2
        Update()
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" and p and p.phase == "price" then
        CancelOnServer()
        Finish(L.SHOP_UNAVAILABLE, Name(p.item))
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" and p and p.phase == "buy" then
        Finish(L.SHOP_BOUGHT, p.qty, Name(p.item), Money(p.total or 0))
    elseif event == "COMMODITY_PURCHASE_FAILED" and p and p.phase == "buy" then
        Finish(L.SHOP_BUY_FAILED)
    else
        Soon()
    end
end)
ns.On("AH_OPEN", function(open)
    if open then
        -- (la fenêtre du jeu se montre au même avis : on se pose contre elle un instant après)
        Soon()
        return
    end
    if pending then
        CancelOnServer()
        pending = nil
        token = token + 1
    end
    Update()
end)
for _, e in ipairs({ "CRAFTS", "GOAL", "PRICES", "PRICES_SCAN", "THEME" }) do
    ns.On(e, function() if PR() and PR().AhOpen() then Soon() end end)
end
