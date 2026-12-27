-- La carte réduite, une vraie fenêtre (2.6.0, maquette « Carte-Quetes » :
-- « 7 · La carte réduite, une vraie fenêtre »). Autour de la vue de la carte
-- réduite (Map/View.lua), un cadre Rich UI couvre la fenêtre de la carte du jeu
-- restée dessous : son liseré doré, son titre, sa croix, la bande à droite de
-- son canevas ne se voient plus.
--   en haut   la barre de titre : le nom de la zone en or et son continent ;
--             on la tire pour déplacer la carte (hors combat) ; à droite, la
--             croix sécurisée de l'habillage (UI/MapChrome.lua) ;
--   dedans    la vue, avec le rail des calques, « Aller à… », les icônes du
--             haut et les cases Moi / Curseur ; à droite, à 6 px, le panneau
--             de la carte (UI/QuestPanel.lua) : ouvert, la fenêtre s'élargit ;
--             fermé, elle se resserre sur la carte ;
--   en bas    la barre d'aide (UI/HintBar.lua), le pied de la fenêtre ;
--   au coin   la poignée : tirée à la souris, la carte grandit ou rapetisse
--             (la taille de Réglages › Carte, 70 à 200 %, gardée). À la
--             manette, ce réglage reste le moyen.
-- Rien n'est écrit dans la carte du jeu : ce cadre est à nous, posé sur
-- l'écran au-dessus d'elle, dans la strate de la vue, juste sous l'habillage.
-- Il ne passe jamais sur la vue : quatre bandes l'entourent (le jeu remonte
-- les niveaux de sa carte, et de la vue avec elle, en l'ouvrant : un fond
-- posé « sous la vue » finissait entre ses cadres et cachait la carte).
-- Il suit la vue : sa place et sa taille sont relues quand la carte
-- bouge, change de taille, que le panneau s'ouvre ou se ferme, et cinq fois par
-- seconde. La carte plein écran, hors de nos continents ou la vue pas encore
-- faite : il est caché (« MAP_WINDOW » prévient quand il paraît ou part).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local W = {}
ns.MapWindow = W

local TITLE_H = 40           -- px : la barre de titre
local EDGE = 6               -- px : le bord, autour de la vue, du panneau et du pied
local CLOSE = 28             -- px : la croix, dans la barre de titre
local GRIP = 16              -- px : la poignée d'angle
local EVERY = 0.2            -- s : la place et le titre relus

local win
local wait = 0
local sizing                 -- la poignée tirée : { k (la taille au départ), d (la diagonale au départ), l, t }
local wasShown = false

-- Le rectangle d'un cadre, en unités de l'écran (UIParent)
local function Rect(f)
    if not f then return end
    local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
    if not (l and r and b and t) then return end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return l * k, r * k, b * k, t * k
end

local function View() return ns.Map.View.Frame and ns.Map.View.Frame() end

-- La fenêtre voulue : la carte réduite ouverte, la vue posée, sur nos continents
local function Wanted()
    if ns.Conflict() or not ns.MapSmall() then return false end
    local map = _G.WorldMapFrame
    if not (map and map:IsShown()) or (map.IsMaximized and map:IsMaximized()) then return false end
    local view = View()
    return view ~= nil and view:IsShown() and ns.Map.View.On() and true or false
end

---------------------------------------------------------------------------
-- La poignée d'angle : la diagonale depuis le coin haut gauche de la vue,
-- au départ et maintenant, donne la nouvelle taille (par pas de 5 %)
---------------------------------------------------------------------------
local function StartSizing()
    sizing = nil
    if InCombatLockdown() then return end
    local l, _, _, t = Rect(View())
    if not l then return end
    local x, y = GetCursorPosition()
    local es = UIParent:GetEffectiveScale()
    local dx, dy = x / es - l, t - y / es
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 20 then return end
    local V = ns.Map.View
    sizing = { k = V.SmallScale and V.SmallScale() or 1, d = d, l = l, t = t }
end

local function Size()
    local s = sizing
    if not s then return end
    if not IsMouseButtonDown("LeftButton") or InCombatLockdown() then
        sizing = nil
        return
    end
    local x, y = GetCursorPosition()
    local es = UIParent:GetEffectiveScale()
    local dx, dy = x / es - s.l, s.t - y / es
    local k = s.k * math.sqrt(dx * dx + dy * dy) / s.d
    local V = ns.Map.View
    local now = V.SmallScale and V.SmallScale() or 1
    if math.abs(k - now) >= 0.05 then ns.Map.SetSmallScale(k) end
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
local function Title()
    local text, fish, _, continent = ns.Map.View.Place()
    win.name:SetText(text or "My Map Is Rich")
    local sub = continent or ""
    if fish and fish ~= "" then sub = sub ~= "" and (sub .. ns.SEP .. fish) or fish end
    win.sub:SetText(sub)
end

-- (la strate de la vue, juste sous l'habillage de la carte : au-dessus de toute
-- la carte du jeu, dont les niveaux bougent quand elle s'ouvre. La fenêtre ne
-- passe jamais sur la vue, elle l'entoure : ses bandes laissent un trou à sa
-- place, et une autre à celle du panneau de droite, que le jeu fait aussi
-- descendre avec sa carte)
local function Stack()
    local view = View()
    if not view then return end
    local strata = view:GetFrameStrata()
    local level = ((ns.MapChrome and ns.MapChrome.LEVEL) or 9940) - 40
    if win:GetFrameStrata() ~= strata then win:SetFrameStrata(strata) end
    if win:GetFrameLevel() ~= level then
        win:SetFrameLevel(level)
        for _, band in pairs(win.bands) do band:SetFrameLevel(level + 1) end
        win.edges:SetFrameLevel(level + 2)
        win.bar:SetFrameLevel(level + 3)
        win.grip:SetFrameLevel(level + 5)
    end
end

-- (le fond : un seul dégradé du bas vers le haut de la fenêtre, coupé en
-- bandes autour de la vue et du panneau ; chacune prend sa part du dégradé,
-- sans raccord)
local geo = {}

local function PaintBands()
    if not (win and geo.h and geo.h > 0) then return end
    local r1, g1, b1 = UI.RGB("windowBottom")
    local r2, g2, b2 = UI.RGB("windowTop")
    local function At(y)
        local k = math.min(1, math.max(0, y / geo.h))
        return CreateColor and CreateColor(r1 + (r2 - r1) * k, g1 + (g2 - g1) * k, b1 + (b2 - b1) * k, 1), k
    end
    local spans = {
        top = { geo.vt, geo.h }, bottom = { 0, geo.vb },
        left = { geo.vb, geo.vt }, right = { geo.vb, geo.vt }, far = { geo.vb, geo.vt },
    }
    for key, span in pairs(spans) do
        local tex = win.bands[key].tex
        local lo, klo = At(span[1])
        local hi, khi = At(span[2])
        tex:SetColorTexture(1, 1, 1, 1)
        if not (lo and tex.SetGradient and pcall(tex.SetGradient, tex, "VERTICAL", lo, hi)) then
            local k = (klo + khi) / 2
            tex:SetColorTexture(r1 + (r2 - r1) * k, g1 + (g2 - g1) * k, b1 + (b2 - b1) * k, 1)
        end
    end
end

-- (les bandes : en haut le titre, à gauche le bord, entre la vue et le
-- panneau, après le panneau, en bas la barre d'aide ; en unités de la fenêtre,
-- depuis son coin bas gauche. pl, pr : le panneau ouvert, sinon nil)
local function PlaceBands(w, h, vl, vr, vb, vt, pl, pr)
    local b = win.bands
    b.top:ClearAllPoints()
    b.top:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
    b.top:SetPoint("BOTTOMRIGHT", win, "BOTTOMLEFT", w, vt)
    b.bottom:ClearAllPoints()
    b.bottom:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 0, 0)
    b.bottom:SetPoint("TOPRIGHT", win, "BOTTOMLEFT", w, vb)
    b.left:ClearAllPoints()
    b.left:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 0, vb)
    b.left:SetPoint("TOPRIGHT", win, "BOTTOMLEFT", vl, vt)
    b.right:ClearAllPoints()
    b.right:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", vr, vb)
    b.right:SetPoint("TOPRIGHT", win, "BOTTOMLEFT", pl or w, vt)
    b.far:ClearAllPoints()
    if pr and pr < w then
        b.far:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", pr, vb)
        b.far:SetPoint("TOPRIGHT", win, "BOTTOMLEFT", w, vt)
        b.far:Show()
    else
        b.far:Hide()
    end
    if geo.w ~= w or geo.h ~= h or geo.vb ~= vb or geo.vt ~= vt then
        geo.w, geo.h, geo.vb, geo.vt = w, h, vb, vt
        PaintBands()
    end
end

-- (la vue, le panneau ouvert, la carte du jeu dessous et la barre d'aide :
-- la fenêtre les entoure)
local function Layout()
    local vl, vr, vb, vt = Rect(View())
    if not vl then return end
    local right, bottom = vr, vb
    local ml, mr, mb = Rect(_G.WorldMapFrame)
    if ml then
        right = math.max(right, mr)
        bottom = math.min(bottom, mb)
    end
    local QP = ns.QuestPanel
    local panel = QP and QP.Frame and QP.Frame()
    local pl, pr
    if panel and panel:IsVisible() then
        local l, r, pb = Rect(panel)
        if l then
            pl, pr = l, r
            right = math.max(right, r)
            bottom = math.min(bottom, pb)
        end
    end
    local hb = ns.HintBar and ns.HintBar.Frame and ns.HintBar.Frame()
    if hb and hb:IsShown() then
        local _, _, hbb = Rect(hb)
        if hbb then bottom = math.min(bottom, hbb) end
    end
    local left, top = vl - EDGE, vt + TITLE_H
    right, bottom = right + EDGE, bottom - EDGE
    local w, h = math.max(100, right - left), math.max(100, top - bottom)
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    win:SetSize(w, h)
    -- (le trou de la vue, en unités de la fenêtre, arrondi au pixel près)
    local function R(x) return math.floor(x + 0.5) end
    PlaceBands(R(w), R(h), R(vl - left), R(vr - left), R(vb - bottom), R(vt - bottom),
        pl and R(pl - left), pr and R(pr - left))
    -- (ce que la fenêtre ajoute autour de la carte : la carte réduite grandit
    -- jusqu'au bord de l'écran, cela compris ; Map/View.lua)
    if ns.Map.View.SetExtra then ns.Map.View.SetExtra(2 * EDGE, TITLE_H + EDGE + math.max(0, vb - bottom - EDGE)) end
end

local function Build()
    if win then return true end
    local view = View()
    if not view then return false end
    win = CreateFrame("Frame", "MyMapIsRichMapWindow", UIParent)
    -- (la strate et le niveau : Stack ; la fenêtre elle-même ne prend pas la
    -- souris, ses bandes oui, pour que rien n'aille à la carte du jeu dessous)
    win:SetFrameStrata(view:GetFrameStrata())
    win:Hide()
    win.bands = {}
    for _, key in ipairs({ "top", "bottom", "left", "right", "far" }) do
        local band = CreateFrame("Frame", nil, win)
        band:EnableMouse(true)
        band.tex = band:CreateTexture(nil, "BACKGROUND", nil, -7)
        band.tex:SetAllPoints()
        win.bands[key] = band
    end
    UI.OnTheme(win, PaintBands)
    -- (les liserés, au bord de la fenêtre, loin de la vue)
    local edges = CreateFrame("Frame", nil, win)
    edges:SetAllPoints()
    edges:SetFrameLevel(win:GetFrameLevel() + 2)
    UI.Border(edges, "windowEdge", 1, 0, "BORDER")
    UI.Border(edges, "windowInner", 1, 1, "BORDER")
    win.edges = edges
    -- (la barre de titre : on la tire pour déplacer la carte)
    local bar = CreateFrame("Frame", nil, win)
    bar:SetPoint("TOPLEFT", 2, -2)
    bar:SetPoint("TOPRIGHT", -2, -2)
    bar:SetHeight(TITLE_H - 4)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    UI.Fade(bar.bg, "VERTICAL", "headerBottom", 1, "headerTop", 1)
    local rule = bar:CreateTexture(nil, "BORDER")
    rule:SetPoint("BOTTOMLEFT", 0, 0)
    rule:SetPoint("BOTTOMRIGHT", 0, 0)
    rule:SetHeight(1)
    rule:SetColorTexture(1, 0.82, 0, 0.35)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function()
        GameTooltip:Hide()
        ns.Map.StartMove()
    end)
    bar:SetScript("OnDragStop", function() ns.Map.StopMove() end)
    UI.Tip(bar, L.MAPWIN_MOVE_TIP)
    win.name = UI.Text(bar, "GameFontNormalLarge")
    win.name:SetPoint("TOPLEFT", 12, -4)
    win.name:SetPoint("RIGHT", bar, "RIGHT", -(CLOSE + 16), 0)
    win.name:SetJustifyH("LEFT")
    win.name:SetWordWrap(false)
    win.sub = UI.DimText(bar, nil, "GameFontHighlightSmall")
    win.sub:SetPoint("TOPLEFT", win.name, "BOTTOMLEFT", 0, -1)
    win.sub:SetPoint("RIGHT", bar, "RIGHT", -(CLOSE + 16), 0)
    win.sub:SetJustifyH("LEFT")
    win.sub:SetWordWrap(false)
    win.bar = bar
    -- (la poignée d'angle : six points dorés en escalier, à la souris)
    local g = CreateFrame("Button", nil, win)
    g:SetSize(GRIP, GRIP)
    g:SetPoint("BOTTOMRIGHT", -2, 2)
    g:SetFrameLevel(win:GetFrameLevel() + 5)
    g.noGamepad = true
    for _, at in ipairs({ { 2, 2 }, { 6, 2 }, { 10, 2 }, { 2, 6 }, { 6, 6 }, { 2, 10 } }) do
        local dot = g:CreateTexture(nil, "ARTWORK")
        dot:SetSize(2, 2)
        dot:SetPoint("BOTTOMRIGHT", -at[1], at[2])
        dot:SetColorTexture(1, 0.82, 0, 0.7)
    end
    local hl = g:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.15)
    g:SetScript("OnMouseDown", StartSizing)
    g:SetScript("OnMouseUp", function() sizing = nil end)
    UI.Tip(g, L.MAPWIN_SIZE, L.MAPWIN_SIZE_TIP)
    win.grip = g
    win:SetScript("OnUpdate", function(_, elapsed)
        if sizing then Size() end
        wait = wait - elapsed
        if wait > 0 then return end
        wait = EVERY
        W.Refresh()
    end)
    ns.MeterScript(win, "OnUpdate", "UI/MapWindow")
    return true
end

---------------------------------------------------------------------------
-- Pour le reste de Plus
---------------------------------------------------------------------------
-- Montrée ou cachée selon la carte, posée autour de la vue
function W.Refresh()
    local want = Wanted() and Build()
    if want then
        Stack()
        Layout()
        Title()
        win:Show()
        -- (la croix sécurisée suit la barre de titre, hors combat : UI/MapChrome.lua)
        if ns.MapChrome and ns.MapChrome.PlaceClose then ns.MapChrome.PlaceClose() end
    elseif win then
        win:Hide()
        sizing = nil
        -- (la carte fermée : sa place à elle reste comptée, la prochaine ouverture garde sa taille. Oubliée,
        -- la carte agrandie s'ouvrait plus grande, puis changeait de taille à l'image suivante)
        if ns.Map.View.SetExtra and ns.MapShown() then ns.Map.View.SetExtra(0, 0) end
    end
    local shown = win ~= nil and win:IsShown()
    if shown ~= wasShown then
        wasShown = shown
        ns.Fire("MAP_WINDOW", shown)
    end
end

function W.Shown() return win ~= nil and win:IsShown() end
function W.Frame() return win end

-- La place de la croix dans la barre de titre (unités de l'écran) : { right,
-- top, size } ; nil, la fenêtre cachée
function W.CloseSpot()
    if not W.Shown() then return nil end
    local _, r, _, t = Rect(win)
    if not r then return nil end
    return { right = r - 8, top = t - math.floor((TITLE_H - CLOSE) / 2), size = CLOSE }
end

ns.On("MAP_SHOW", function()
    W.Refresh()
    -- (nommés pour /mmir carte temps : un rappel n'a pas de nom sinon)
    C_Timer.After(0, ns.Timing("MapWindow.Refresh", W.Refresh))
    C_Timer.After(0.2, ns.Timing("MapWindow.Refresh", W.Refresh))
end)
ns.On("MAP_HIDE", function() W.Refresh() end)
for _, e in ipairs({ "MAP_SIZE", "MAP_MOVED", "MAP_SCALED", "TEXT_SIZE" }) do
    ns.On(e, function()
        if win and win:IsShown() then W.Refresh() end
        C_Timer.After(0, ns.Timing("MapWindow.Refresh", W.Refresh))
    end)
end
