-- Signaler un problème (1.16.2, maquette « Signaler » ; il existait sous
-- OpenMap, parti en 0.10.0) : sur la carte, l'endroit que tu regardes est
-- entouré d'or ; la fenêtre dit ce qui ne va pas (une icône mal placée, un
-- nom faux, un trajet bizarre, autre chose), une phrase si tu veux, et
-- donne un code à copier avec le lien des signalements. Rien n'est envoyé :
-- un addon ne le peut pas ; tu colles le code dans un signalement sur GitHub.
-- Le code : MMIR1|version|langue|mapID|u|v|zoom|sorte|phrase (une ligne ;
-- la phrase sans « | » ni retour à la ligne). Les dix derniers sont gardés
-- (ns.char.reports).
-- Il s'ouvre par /mmir signaler, la carte ouverte d'abord (hors combat).
-- À la manette : la croix va d'un élément à l'autre, A choisit (A sur la
-- phrase : le clavier), B ferme.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus

local RP = {}
ns.Report = RP

local W, H = 560, 380
local ISSUES_URL = "https://github.com/Nolween/my-map-is-rich/issues/new"
local KINDS = { "icon", "name", "route", "other" }
local KIND_LABELS = { icon = "REPORT_KIND_ICON", name = "REPORT_KIND_NAME", route = "REPORT_KIND_ROUTE", other = "REPORT_KIND_OTHER" }
local KEEP = 10                  -- les derniers codes gardés
local HALO = 64                  -- px : le rond d'or autour de l'endroit
local GOLD = { 1, 0.82, 0 }

local frame, chips, phrase, codeBox, linkBox, step1
local kind = "icon"
local spot                       -- { u, v, zoom, mapID }
local set                        -- les icônes de la carte : le rond

-- Le code du signalement
local function Code()
    if not spot then return "" end
    local text = (phrase and phrase:GetText() or ""):gsub("[|\r\n]", " ")
    local lang = GetLocale and GetLocale() or "enUS"
    return ("MMIR1|%s|%s|%d|%.5f|%.5f|%.2f|%s|%s"):format(ns.VERSION or "?", lang, spot.mapID or 0, spot.u, spot.v,
        spot.zoom or 0, kind, text)
end

local function Refresh()
    if not frame then return end
    for key, b in pairs(chips) do b.on:SetShown(key == kind) end
    codeBox:SetCopyText(Code())
end

-- Le rond d'or sur la carte, autour de l'endroit
local function Halo(on)
    if not set then set = ns.Map.Pins.Set("report", 0, 3) end
    if not set then return end   -- (la carte pas encore dessinée)
    local P = ns.Map.Pins
    P.Clear(set)
    if on and spot then
        local pin = P.Add(set, spot.u, spot.v, { atlas = "WhiteCircle-RaidBlips", texture = "Interface\\Buttons\\WHITE8X8", size = HALO })
        if pin then
            pin.Icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.3)
            pin:EnableMouse(false)
            pin.openmapNoPress = true
        end
        local dot = P.Add(set, spot.u, spot.v, { atlas = "WhiteCircle-RaidBlips", texture = "Interface\\Buttons\\WHITE8X8", size = 12 })
        if dot then
            dot.Icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
            dot:EnableMouse(false)
            dot.openmapNoPress = true
        end
    end
    P.SetOn(set, on and true or false)
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Chip(parent, text)
    local b = UI.Button(parent, text, 10, 24, "grey")
    b:SetWidth(math.ceil(b:GetFontString():GetStringWidth()) + 24)
    b.on = UI.Border(b, 1, 0.82, 0, 1)
    b.on:SetShown(false)
    return b
end

local function Build()
    if frame then return end
    frame = UI.MapWindow("MyMapIsRichReport", W, H, L.REPORT_TITLE)
    local c = frame.content
    -- (les deux étapes : l'endroit, en vert, c'est fait ; ce qui ne va pas, en or)
    step1 = UI.Text(c, "GameFontHighlightSmall")
    step1:SetPoint("TOPLEFT", 12, -6)
    step1:SetTextColor(0.25, 1, 0.25)
    local step2 = UI.Text(c, "GameFontNormalSmall", L.REPORT_STEP2)
    step2:SetPoint("LEFT", step1, "RIGHT", 14, 0)
    -- (la sorte de problème)
    chips = {}
    local prev
    for _, key in ipairs(KINDS) do
        local b = Chip(c, L[KIND_LABELS[key]])
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 10, -26) end
        b:SetScript("OnClick", function()
            kind = key
            Refresh()
        end)
        chips[key] = b
        prev = b
    end
    -- (la phrase)
    local label = UI.Text(c, "GameFontNormal", L.REPORT_PHRASE)
    label:SetPoint("TOPLEFT", 12, -60)
    local well = UI.Well(c)
    well:SetPoint("TOPLEFT", 10, -78)
    well:SetPoint("RIGHT", c, "RIGHT", -10, 0)
    well:SetHeight(58)
    phrase = CreateFrame("EditBox", nil, well)
    phrase:SetPoint("TOPLEFT", 6, -6)
    phrase:SetPoint("BOTTOMRIGHT", -6, 6)
    phrase:SetMultiLine(true)
    phrase:SetMaxLetters(200)
    phrase:SetAutoFocus(false)
    phrase:SetFontObject(UI.InputFont("GameFontHighlight", phrase))
    phrase:SetScript("OnEscapePressed", phrase.ClearFocus)
    phrase:SetScript("OnTextChanged", function() if frame:IsShown() then codeBox:SetCopyText(Code()) end end)
    -- (le code, et le lien des signalements)
    local codeLabel = UI.Text(c, "GameFontNormal", L.REPORT_CODE)
    codeLabel:SetPoint("TOPLEFT", 12, -146)
    local codeTip = UI.DimText(c, L.REPORT_CODE_TIP)
    codeTip:SetPoint("LEFT", codeLabel, "RIGHT", 6, 0)
    codeTip:SetPoint("RIGHT", c, "RIGHT", -10, 0)
    codeTip:SetJustifyH("LEFT")
    codeTip:SetWordWrap(false)
    codeBox = UI.CopyField(c, W - 32, 24)
    codeBox:SetPoint("TOPLEFT", 10, -166)
    linkBox = UI.CopyField(c, W - 32, 24)
    linkBox:SetPoint("TOPLEFT", 10, -196)
    linkBox:SetCopyText(ISSUES_URL)
    -- (en bas : Retour, Copier le code)
    local copy = UI.Button(c, L.REPORT_COPY, 170, 28, "red")
    copy:SetPoint("BOTTOMRIGHT", -8, 8)
    copy:SetScript("OnClick", function()
        RP.Keep()
        codeBox:SetFocus()
        codeBox:HighlightText()
        ns.Print(L.REPORT_COPY_HINT)
    end)
    local back = UI.Button(c, L.REPORT_BACK, 110, 28, "grey")
    back:SetPoint("RIGHT", copy, "LEFT", -8, 0)
    back:SetScript("OnClick", function() RP.Close() end)
    frame:SetScript("OnHide", function() Halo(false) end)
    F.RegisterWindow(frame, { onBack = function() RP.Close() end, first = function() return chips[kind] end })
end

-- Garder le code (les dix derniers)
function RP.Keep()
    if not ns.char then return end
    local code = Code()
    if code == "" then return end
    ns.char.reports = ns.char.reports or {}
    local list = ns.char.reports
    if list[#list] ~= code then list[#list + 1] = code end
    while #list > KEEP do table.remove(list, 1) end
end

-- Ouvrir : l'endroit que regarde la carte (son milieu), entouré. La carte,
-- c'est le jeu qui l'ouvre (le clic du bouton Signaler, UI/MapOpener.lua),
-- ou le joueur, que la discussion prévient : jamais l'addon
local OpenNow
function RP.Open()
    if not (ns.Ready and ns.Ready()) then return end
    if ns.MapOpener then ns.MapOpener.After(OpenNow) end
end

OpenNow = function()
    if not (ns.MapShown() and ns.Ready and ns.Ready()) then return end
    local u, v, zoom = ns.Map.View.Now()
    if not u then return end
    local chain = ns.Map.Coords.ChainAt(u, v) or {}
    spot = { u = u, v = v, zoom = zoom, mapID = chain[#chain] }
    Build()
    local info = spot.mapID and C_Map.GetMapInfo(spot.mapID)
    step1:SetText(L.REPORT_STEP1 .. (info and info.name and (ns.SEP .. info.name) or ""))
    kind = "icon"
    phrase:SetText("")
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", ns.Map.View.Frame() or UIParent, "TOPRIGHT", -20, -80)
    frame:Show()
    frame:Raise()
    Refresh()
    Halo(true)
    if ns.Pad and ns.Pad.Dirty then ns.Pad.Dirty() end
end

function RP.Close()
    if frame then frame:Hide() end
    if ns.Pad and ns.Pad.Dirty then ns.Pad.Dirty() end
end

function RP.Shown() return frame ~= nil and frame:IsShown() end

-- (la carte fermée : la fenêtre aussi)
ns.On("MAP_HIDE", RP.Close)
