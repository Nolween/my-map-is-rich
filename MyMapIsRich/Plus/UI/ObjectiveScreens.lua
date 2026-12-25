-- Les écrans d'objectif (3.0.0 : sortis de MyMapIsRich_Dungeons/DungeonScreen.lua, parti dans le
-- module MyMapIsRich_Dungeons) : le cadre commun des écrans Niveau (le Guide),
-- Métiers, Donjon, Raid et Équipement, qui sont tous dans des modules. Il reste
-- au cœur : chaque écran s'y inscrit en se chargeant (OS.Register), et la
-- fenêtre de l'addon (UI/MainFrame.lua) ne montre que les inscrits.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

---------------------------------------------------------------------------
-- Les écrans d'objectif (Niveau dans le Guide, Métiers, Donjon, Raid,
-- Équipement). Depuis la 2.7.0, des pages de la fenêtre de l'addon
-- (UI/MainFrame.lua) : sa colonne de gauche passe de l'un à l'autre
-- (LB / RB à la manette) ; le nom de l'objectif et sa phrase sont écrits
-- au-dessus par la fenêtre ; chacun a en bas la même barre d'action (OS.Bar).
---------------------------------------------------------------------------
local OS = { list = {}, bars = {} }
ns.ObjectiveScreens = OS
OS.W = 1248                      -- (le contenu de la fenêtre)
OS.H = 614
OS.BAR_H = 50                    -- (la barre d'action, en bas)
OS.COL_H = OS.H - OS.BAR_H - 6   -- (les colonnes au-dessus : 558)

-- s = { key, label (clé L), order, Open(arg), Close(), Shown() }
function OS.Register(s)
    for i, o in ipairs(OS.list) do
        if o.key == s.key then
            OS.list[i] = s
            return
        end
    end
    OS.list[#OS.list + 1] = s
    table.sort(OS.list, function(a, b) return (a.order or 9) < (b.order or 9) end)
end

-- La page de l'écran dans la fenêtre : son cadre s'y pose, à sa taille
function OS.Host(key) return UI.Page("goals", key) end

-- La fenêtre sur cet écran (depuis son Open, une fois ce qu'il montre choisi)
function OS.Show(key) UI.ShowPage("goals", key) end

-- La fenêtre est-elle ouverte sur lui ?
function OS.Shown(key) return UI.Shown ~= nil and UI.Shown("goals", key) or false end

-- Le fermer : la fenêtre se ferme (la carte, derrière, se voit)
function OS.Close(key) if OS.Shown(key) then UI.Hide() end end

-- À la manette : la fenêtre devant, sur lui
function OS.Active(key) return UI.ScreenActive ~= nil and UI.ScreenActive(key) or false end

-- À la manette : voir sur la carte (onY, son libellé yHint ; sur X depuis la
-- 3.6.0, les noms viennent d'avant), l'élément choisi d'abord (first), et ses
-- volets de gauche à droite (panes, 3.6.2) : { { frame, at }, ... }, at() rend
-- l'élément choisi du volet ; la croix passe de l'un à l'autre (UI/MainFrame.lua)
function OS.Pad(key, opts)
    local host = OS.Host(key)
    host.screenPad = opts
    host.pad = { first = opts and opts.first, panes = opts and opts.panes }
end

-- (3.6.2) La ligne choisie d'une liste aux lignes réutilisées (rows, items,
-- offset, SetOffset), ramenée à l'écran si elle a défilé ; sinon la première
function OS.RowOf(list, chosen)
    for i, item in ipairs(list.items) do
        if chosen(item, i) then
            if i <= list.offset then
                list:SetOffset(i - 1)
            elseif i > list.offset + list.numRows then
                list:SetOffset(i - list.numRows)
            end
            return list.rows[i - list.offset]
        end
    end
    return list.rows[1]
end

-- (3.6.0) Les deux boutons communs aux écrans d'objectif, comme sur la carte :
-- Y y aller (l'écran montre ton objectif suivi), X voir sur la carte.
-- context : celui de l'écran ; key() ou key : son objectif ; win() : son cadre
function OS.PadKeys(context, key, win)
    local function Opts()
        local k = type(key) == "function" and key() or key
        return k and OS.Host(k).screenPad or {}
    end
    P.SetAction(context, "PAD4", function() OS.GoIf(win()) end,
        function() return OS.CanGo(win()) and (OS.Held() and "LEVEL_GO_RESUME" or "SHARE_GO") or nil end)
    P.SetAction(context, "PAD3", function()
        local o = Opts()
        if o.onY then o.onY() end
    end, function()
        local o = Opts()
        return o.onY and o.yHint or nil
    end)
end

-- (2.7.2) Le chemin de ton objectif vidé : il reste choisi, « Reprendre le chemin »
function OS.Held() return ns.Goals ~= nil and ns.Goals.Emptied ~= nil and ns.Goals.Emptied() == true end

-- Y aller : le trajet vers l'étape en cours de ton objectif (ou tes étapes
-- à toi, d'abord) ; la fenêtre se ferme pour qu'on parte
function OS.Go()
    if OS.Held() and ns.Path and ns.Path.Resume then
        ns.Path.Resume()
    elseif ns.Path and ns.Path.Drive then
        ns.Path.Drive(true)
    end
    UI.Hide()
end

-- Arrêter : l'objectif Aucun (ton chemin se vide ; Annuler le remet 10 s)
function OS.Stop()
    if not ns.Goals then return end
    ns.Goals.Set("none")
    if UI.Flash then UI.Flash(L.WIN_STOPPED) end
end

---------------------------------------------------------------------------
-- La barre d'action (2.7.0, maquette « Donjon : une barre d'action fixe ») :
-- 1248 × 50 en bas de chaque écran, toujours les mêmes boutons au même endroit.
--   suivi      « ◆ Ton objectif : X », son étape ; Y aller (Y à la manette ;
--              « Reprendre le chemin » si tu l'as vidé), la carte (X), Arrêter
--   pas suivi  « Tu regardes X. Ton objectif reste Y tant que tu ne choisis
--              pas. » et Suivre : X (Suivre plutôt : X, le même objectif)
--   Annuler    les 10 s après un changement d'objectif, ton chemin d'avant
-- spec = { goal, Subject() (ce que l'écran montre, ou nil), Followed() (vrai :
-- c'est ton objectif, ce choix-là), Follow(), yLabel (clé L), onY(),
-- FollowLabel() (le texte du bouton rouge, que Y
-- presse alors ; 3.6.0), still (vrai : rien à faire une fois suivi,
-- Classique) }
---------------------------------------------------------------------------
local function BarButton(bar, text, style, key, h)
    local b = UI.Button(bar, text, 120, h or 30, style)
    b.noGamepad = nil
    if key then
        b.glyph = UI.CreateGlyph(b, 18)
        b.glyph:SetPoint("LEFT", 8, 0)
        b.glyph:SetKey(key)
    end
    function b:Fit(label)
        self:SetText(label or "")
        local fs = self:GetFontString()
        local pad = self.glyph and self.glyph:IsShown()
        fs:ClearAllPoints()
        if pad then fs:SetPoint("LEFT", 32, 0) else fs:SetPoint("CENTER") end
        self:SetWidth(math.ceil(fs:GetStringWidth() or 60) + (pad and 46 or 28))
    end
    return b
end

function OS.Bar(win, spec)
    local bar = CreateFrame("Frame", nil, win)
    bar:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 0)
    bar:SetHeight(OS.BAR_H)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    UI.Fade(bar.bg, "VERTICAL", "headerBottom", 0.97, "headerTop", 0.97)
    UI.Border(bar, "panelEdge", 1)
    local shine = bar:CreateTexture(nil, "BORDER")
    shine:SetPoint("TOPLEFT", 1, -1)
    shine:SetPoint("TOPRIGHT", -1, -1)
    shine:SetHeight(1)
    shine:SetColorTexture(1, 0.82, 0, 0.35)
    bar.dia = UI.Diamond(bar, 7)
    bar.dia:SetPoint("LEFT", 17, 0)
    bar.title = UI.Text(bar, "GameFontNormal")
    bar.title:SetPoint("LEFT", 30, 0)
    bar.title:SetWordWrap(false)
    bar.text = UI.DimText(bar, "")
    bar.text:SetJustifyH("LEFT")
    bar.text:SetWordWrap(false)
    bar.go = BarButton(bar, L.SHARE_GO, "red", "PAD4")
    bar.go:SetScript("OnClick", function() OS.Go() end)
    bar.y = BarButton(bar, "", "grey", "PAD3")
    bar.y:SetScript("OnClick", function() if spec.onY then spec.onY() end end)
    bar.stop = BarButton(bar, L.WIN_STOP, "grey")
    bar.stop:SetScript("OnClick", function() OS.Stop() end)
    UI.Tip(bar.stop, L.WIN_STOP, L.WIN_STOP_TIP)
    bar.follow = BarButton(bar, "", "red", "PAD4", 34)
    bar.follow:SetScript("OnClick", function()
        if spec.Follow then spec.Follow() end
        -- (rien à suivre encore, un métier pas choisi : ne pas dire que c'est fait)
        if UI.Flash and ns.Goals and ns.Goals.Active() == spec.goal then UI.Flash(L.WIN_FOLLOWED:format(UI.GoalName(ns.Goals.Active()))) end
        bar:Refresh()
    end)
    bar.undo = BarButton(bar, "", "grey")
    bar.undo:SetScript("OnClick", function() if ns.Path then ns.Path.Undo() end end)

    function bar:Refresh()
        local G = ns.Goals
        if not (G and self:IsVisible()) then return end
        local subject = spec.Subject and spec.Subject() or nil
        local followed = spec.Followed and spec.Followed() or false
        local pad = ns.PadUI()
        local name = subject or G.Name(spec.goal)
        self.go.glyph:SetShown(pad)
        self.y.glyph:SetShown(pad)
        local shown = {}
        local Pa = ns.Path
        local cleared = Pa and Pa.Cleared and Pa.Cleared()
        if cleared and cleared.n > 0 then
            self.undo:Fit(L.PATH_UNDO_N:format(cleared.n))
            shown[#shown + 1] = self.undo
        end
        self.dia:SetShown(followed)
        if followed then
            self.title:SetText(L.WIN_BAR_FOLLOWING:format(name))
            local GP = ns.GoalPicker
            self.text:SetText(GP and GP.Line(G.Active()) or "")
            self.go:Fit(OS.Held() and L.LEVEL_GO_RESUME or L.SHARE_GO)
            if not spec.still then shown[#shown + 1] = self.go end
            if spec.onY and spec.yLabel then
                self.y:Fit(L[spec.yLabel])
                shown[#shown + 1] = self.y
            end
            self.stop:Fit(L.WIN_STOP)
            if not spec.still then shown[#shown + 1] = self.stop end
        else
            self.title:SetText("")
            local same = G.Active() == spec.goal
            self.text:SetText(L.WIN_BAR_LOOKING:format(name, UI.FollowShort and UI.FollowShort() or G.Name()))
            -- (l'écran Donjon a deux façons de suivre : il dit laquelle, 3.6.0)
            local pick = spec.FollowLabel and spec.FollowLabel()
            self.follow.glyph:SetShown(pad and pick ~= nil)
            self.follow:Fit(pick or (same and L.WIN_FOLLOW_INSTEAD or L.WIN_FOLLOW):format(name))
            shown[#shown + 1] = self.follow
        end
        -- (à droite, de droite à gauche ; le texte prend ce qui reste)
        for _, b in ipairs({ self.go, self.y, self.stop, self.follow, self.undo }) do b:Hide() end
        local prev
        for i = #shown, 1, -1 do
            local b = shown[i]
            b:ClearAllPoints()
            if prev then b:SetPoint("RIGHT", prev, "LEFT", -8, 0) else b:SetPoint("RIGHT", self, "RIGHT", -10, 0) end
            b:Show()
            prev = b
        end
        self.text:ClearAllPoints()
        if followed then
            self.text:SetPoint("LEFT", self.title, "RIGHT", 12, 0)
        else
            self.text:SetPoint("LEFT", self, "LEFT", 16, 0)
        end
        self.text:SetPoint("RIGHT", prev or self, prev and "LEFT" or "RIGHT", -12, 0)
    end
    bar:SetScript("OnShow", function(self) self:Refresh() end)
    bar.spec = spec
    OS.bars[#OS.bars + 1] = bar
    win.bar = bar
    return bar
end

-- Y à la manette : y aller, quand l'écran montre ton objectif suivi
function OS.CanGo(win)
    local bar = win and win.bar
    return bar ~= nil and bar.spec.Followed ~= nil and bar.spec.Followed() == true
end
function OS.GoIf(win) if OS.CanGo(win) then OS.Go() end end

-- (l'objectif, ses étapes, ton chemin changés : les barres montrées suivent)
for _, e in ipairs({ "GOAL", "GOAL_STEPS", "PATH", "PATH_CLEARED", "DUNGEON_GOAL", "CRAFTS", "RAID" }) do
    ns.On(e, function()
        for _, bar in ipairs(OS.bars) do if bar:IsVisible() then bar:Refresh() end end
    end)
end
