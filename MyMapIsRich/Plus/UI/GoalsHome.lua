-- Objectifs › Tes objectifs (2.7.0, maquette « Tes objectifs : regarder, puis
-- suivre », page 2 du canevas « Une seule fenêtre ») : la première page de la
-- fenêtre de l'addon (UI/MainFrame.lua). Un seul objectif suivi à la fois.
--   en haut     la bande « Maintenant » : ◆ ton objectif, son étape ; Y aller
--               (X), Voir sur la carte, Ton chemin · 6 étapes. À la toute
--               première ouverture, « Bienvenue ! » et La visite en 1 minute
--   à gauche    les objectifs (Goals.ORDER) : leur icône, leur nom, « suivi »
--               sur le tien, où il t'emmène (GP.Line). La croix ou un clic en
--               montre un : rien ne change tant que tu n'as pas choisi
--   à droite    l'objectif montré : son nom, sa phrase ; « Ce qui change quand
--               tu le suis » (la carte, sous la minimap, ton chemin) ; son
--               choix sur place (ton rythme, le tri de tes quêtes, quel métier,
--               quel donjon, quel raid ; la liste défile) et ses premières étapes ; en bas
--               Suivre : X (A), ou Suivre plutôt : Y (le même objectif, un autre
--               choix), ou « ◆ C'est ton objectif. » ; Tout l'écran X › (Y)
--               ouvre son écran ; ce que Suivre remplace (Annuler 10 s)
-- Suivre vide ton chemin et y met ses étapes (Goals.Set, Path/Path.lua) ;
-- Annuler les remet pendant 10 secondes (la barre d'état et le bouton du bas).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

local GH = {}
ns.GoalsHome = GH

local BAND_H = 52
local LIST_W = 300
local GAP = 6
local ROW_H = 66
local CHOICE_H = 30
local CHOICE_GAP = 3
local STEP_H = 30
local I = "Interface\\Icons\\"
local ICONS = {
    level = I .. "Spell_Holy_HolyBolt", free = I .. "INV_Misc_Note_01", craft = I .. "Trade_BlackSmithing",
    dungeon = I .. "INV_Misc_Bone_HumanSkull_01", raid = I .. "INV_Misc_Head_Dragon_01", gear = I .. "INV_Chest_Plate06",
    none = I .. "INV_Misc_Book_09",   -- (3.2.0 : Classique, le journal du jeu)
}
local DESC = { level = "GOAL_LEVEL_DESC", free = "GOAL_FREE_DESC", dungeon = "GOAL_DUNGEON_DESC", gear = "GOAL_GEAR_DESC",
    craft = "GOAL_CRAFT_DESC", raid = "GOAL_RAID_DESC", none = "GOAL_NONE_DESC" }
local SEEN = {
    { "HOME_ON_MAP", I .. "INV_Misc_Map_01", "MAP" },
    { "HOME_ON_TRACKER", I .. "INV_Misc_Book_08", "TRACKER" },
    { "HOME_ON_PATH", I .. "Ability_Rogue_Sprint", "PATH" },
}
local PACES = { "fast", "balanced", "all" }

local page
local sel                    -- l'objectif montré à droite
local wanted                 -- celui à montrer à la prochaine ouverture (GH.Show)
local picked = {}            -- objectif -> le choix montré (son id)
local rows, choiceRows, stepRows = {}, {}, {}

local function G() return ns.Goals end

---------------------------------------------------------------------------
-- Les choix de chaque objectif : { label (clé L), List() -> { { id, name,
-- note } }, Current() -> id, Apply(id) (le choix pris, sans suivre) }
---------------------------------------------------------------------------
local CHOICES = {
    level = {
        label = "HOME_CHOICE_LEVEL",
        List = function()
            local out = {}
            for _, k in ipairs(PACES) do out[#out + 1] = { k, L["GUIDE_PACE_" .. k:upper()] or k } end
            return out
        end,
        Current = function() return ns.db and ns.db.options.guidePace or "balanced" end,
        Apply = function(id)
            if not ns.db then return end
            ns.db.options.guidePace = id
            ns.Fire("OPTIONS")
        end,
    },
    free = {
        label = "HOME_CHOICE_FREE",
        List = function()
            local QP = ns.QuestPanel
            -- (deux valeurs : pas de « a and b() », qui n'en garde qu'une)
            local keys, labels
            if QP and QP.SortKeys then keys, labels = QP.SortKeys() end
            local out = {}
            for _, k in ipairs(keys or {}) do out[#out + 1] = { k, L[labels[k]] or k } end
            return out
        end,
        Current = function()
            local QP = ns.QuestPanel
            return QP and QP.SortBy and QP.SortBy() or (ns.db and ns.db.options.questsSort) or "zone"
        end,
        Apply = function(id) if ns.QuestPanel and ns.QuestPanel.SetSort then ns.QuestPanel.SetSort(id) end end,
    },
    craft = {
        label = "HOME_CHOICE_CRAFT",
        empty = "CRAFT_EMPTY_PROFS",
        List = function()
            local out = {}
            local CG = ns.CraftGoal
            for _, p in ipairs(CG and CG.Professions() or {}) do
                out[#out + 1] = { p.id, p.name, ("%d / %d"):format(p.skill or 0, p.max or 0) }
            end
            return out
        end,
        Current = function()
            local CG = ns.CraftGoal
            local id = CG and CG.Chosen()
            return id
        end,
        Apply = function(id) if ns.CraftGoal then ns.CraftGoal.Choose(id) end end,
    },
    dungeon = {
        label = "HOME_CHOICE_DUNGEON",
        empty = "DG_NONE_IN_REACH",
        List = function()
            local D = ns.DungeonPlan
            local out = {}
            if not D then return out end
            local level = UnitLevel("player") or 1
            local chosen = ns.DungeonGoal and ns.DungeonGoal.Chosen()
            if chosen then out[1] = { chosen.mapID, chosen.name, (chosen.lo or "?") .. "-" .. (chosen.hi or chosen.lo or "?") } end
            -- (3.5.3 : tous ceux à ta portée, le plus proche de ton niveau d'abord ;
            -- avant, les quatre premiers par niveau, donc les plus bas)
            for _, d in ipairs(D.Near(level)) do
                if not (chosen and chosen.mapID == d.mapID) then
                    out[#out + 1] = { d.mapID, d.name, d.lo .. "-" .. (d.hi or d.lo) }
                end
            end
            return out
        end,
        Current = function()
            local d = ns.DungeonGoal and ns.DungeonGoal.Chosen()
            return d and d.mapID
        end,
        -- (Choose : le donjon pris ; suivre le fait passer en objectif, plus bas)
        Apply = function(id) if ns.DungeonGoal then ns.DungeonGoal.Choose(id, false) end end,
    },
    raid = {
        label = "HOME_CHOICE_RAID",
        List = function()
            local RG = ns.RaidGoal
            local out = {}
            for _, d in ipairs(RG and RG.Raids() or {}) do
                out[#out + 1] = { d.mapID, d.name, tostring(d.lo or 60) }
            end
            return out
        end,
        Current = function()
            local d = ns.RaidGoal and ns.RaidGoal.Chosen()
            return d and d.mapID
        end,
        Apply = function(id) if ns.RaidGoal then ns.RaidGoal.Choose(id) end end,
    },
}

-- Le choix montré pour un objectif : celui pris par le joueur ici, sinon le sien
local function Shown(key)
    local c = CHOICES[key]
    if not c then return nil end
    if picked[key] ~= nil then return picked[key] end
    local ok, id = pcall(c.Current)
    return ok and id or nil
end

local function ChoiceName(key, id)
    local c = CHOICES[key]
    if not (c and id ~= nil) then return nil end
    local ok, list = pcall(c.List)
    for _, x in ipairs(ok and list or {}) do if x[1] == id then return x[2] end end
end

-- Le choix montré est-il celui de l'objectif suivi ? (2.7.2 : son chemin
-- vidé, non, sauf raw : le bouton du bas dit alors « Reprendre le chemin »)
local function IsOn(key, raw)
    local Gl = G()
    if not (Gl and Gl.Active() == key) then return false end
    if not raw and Gl.Emptied and Gl.Emptied() then return false end
    local c = CHOICES[key]
    if not c then return true end
    local ok, cur = pcall(c.Current)
    return not ok or Shown(key) == cur
end

-- Suivre l'objectif montré, avec son choix (déjà suivi, son chemin vidé : il reprend)
local function Follow(key)
    local Gl = G()
    if not Gl then return end
    if IsOn(key, true) and Gl.Emptied and Gl.Emptied() then
        if ns.Path and ns.Path.Resume then ns.Path.Resume() end
        GH.Refresh()
        return
    end
    local c = CHOICES[key]
    local id = Shown(key)
    if c and id ~= nil then
        local ok, err = pcall(c.Apply, id)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
    if key == "dungeon" and id then
        ns.DungeonGoal.Choose(id, true)
    elseif key == "craft" and ns.CraftGoal and Gl.Active() ~= "craft" then
        ns.CraftGoal.MakeGoal()
    elseif key == "raid" and ns.RaidGoal and Gl.Active() ~= "raid" then
        ns.RaidGoal.MakeGoal()
    elseif key == "gear" and ns.GearGoal and Gl.Active() ~= "gear" then
        ns.GearGoal.MakeGoal()
    elseif Gl.Active() ~= key then
        Gl.Set(key)
    end
    picked[key] = nil
    if UI.Flash then UI.Flash(L.WIN_FOLLOWED:format(Gl.Name(key))) end
    GH.Refresh()
end
GH.Follow = Follow

-- L'écran de l'objectif (Tout l'écran X ›)
local function OpenScreen(key)
    local sub = UI.SCREEN_OF and UI.SCREEN_OF[key]
    if key == "free" then sub = "level" end
    -- (3.0.0 : l'écran d'un module décoché n'est pas là ; Tes objectifs restent)
    local OS = ns.ObjectiveScreens
    local there = false
    for _, o in ipairs(OS and OS.list or {}) do if o.key == sub then there = true end end
    if sub and there then UI.Show("goals", sub) end
end

local function ScreenName(key)
    local sub = (key == "free") and "level" or (UI.SCREEN_OF and UI.SCREEN_OF[key])
    local OS = ns.ObjectiveScreens
    for _, o in ipairs(OS and OS.list or {}) do
        if o.key == sub then return L[o.label] or o.label end
    end
end

---------------------------------------------------------------------------
-- La bande du haut
---------------------------------------------------------------------------
local function FillBand()
    local b = page.band
    local Gl = G()
    local first = ns.db and not ns.db.goalsHomeSeen
    b.welcome:SetShown(first)
    b.now:SetShown(not first)
    if first or not Gl then return end
    local key = Gl.Active()
    local name = Gl.Name(key)
    local short = UI.FollowShort and UI.FollowShort() or name
    if short ~= name and key ~= "level" and key ~= "free" then name = name .. ns.SEP .. short end
    b.goal:SetText(name)
    local GP = ns.GoalPicker
    b.step:SetText(GP and GP.Line(key) or Gl.Status(key))
    local n = ns.Path and ns.Path.Count and ns.Path.Count() or 0
    b.path:Fit(n == 1 and L.HOME_PATH_1 or L.HOME_PATH_N:format(n))
    b.path:SetEnabled(n > 0)
    local step = Gl.Call("Current")
    local has = type(step) == "table" and step.point ~= nil
    b.go:SetEnabled(has or n > 0)
    b.show:SetEnabled(has)
    b.go.glyph:SetShown(ns.PadUI())
    b.go:Fit(L.SHARE_GO)
    b.show:Fit(L.LEVEL_SHOW)
end

---------------------------------------------------------------------------
-- La liste
---------------------------------------------------------------------------
local function FillList()
    local Gl = G()
    local GP = ns.GoalPicker
    local keys = GP and GP.Keys() or {}
    local active = Gl and Gl.Active()
    if not sel or not Gl.Get(sel) then sel = active end
    local list = page.list
    for i, key in ipairs(keys) do
        local r = rows[i]
        r.key = key
        r.icon:SetTexture(ICONS[key] or ICONS.none)
        r.name:SetText(Gl.Name(key))
        local on = key == active
        r.tag:SetShown(on)
        r.status:SetText(GP.Line(key))
        r:SetSelected(key == sel)
        r:Show()
    end
    for i = #keys + 1, #rows do rows[i]:Hide() end
    -- (3.0.0 : des modules d'objectif décochés, leurs objectifs ne sont pas là :
    -- on le dit, et un bouton mène à Réglages › Objectifs, qui les remet. La
    -- Récolte n'est pas un objectif : la liste a alors toutes ses lignes)
    local names = {}
    for _, m in ipairs(ns.Modules and ns.Modules.Off() or {}) do
        if m.goal then names[#names + 1] = L[m.label] or m.key end
    end
    local off = #names > 0
    list.noGuide:SetText(off and L.GOAL_MODULES_OFF:format(table.concat(names, ", ")) or "")
    list.noGuide:SetShown(off)
    list.modules:SetShown(off)
end

---------------------------------------------------------------------------
-- Le détail
---------------------------------------------------------------------------
-- Une étape : où (la distance, sinon la zone)
local function Where(point)
    local Pl = ns.TravelPlanner
    local here = Pl and Pl.PlayerPoint()
    if not point then return "" end
    if here and point.cont == here.cont and point.x and ns.RouteHud then
        local d = math.sqrt((here.x - point.x) ^ 2 + (here.y - point.y) ^ 2)
        return ns.RouteHud.Yards(d)
    end
    return Pl and Pl.ZoneName(point) or ""
end

-- La ligne n° i des choix (créée à la demande : la liste n'a pas de limite, elle défile)
local function ChoiceRow(i)
    local r = choiceRows[i]
    if r then return r end
    local list = page.detail.choices
    r = UI.NavButton(list.child, CHOICE_H)
    r:SetPoint("TOPLEFT", list.child, "TOPLEFT", 0, -(i - 1) * (CHOICE_H + CHOICE_GAP))
    r:SetWidth(list.child:GetWidth())
    r:SetLevel(2)
    -- (un rond d'or, plein ou vide : la police n'a pas « ● »)
    r.ring = UI.Disc(r, 11, "ARTWORK", 2)
    r.ring:ClearAllPoints()
    r.ring:SetPoint("LEFT", 12, 0)
    r.ring:SetColorTexture(1, 0.82, 0, 1)
    r.hole = UI.Disc(r, 8, "ARTWORK", 3)
    r.hole:ClearAllPoints()
    r.hole:SetPoint("CENTER", r.ring, "CENTER")
    UI.Fill(r.hole, "well", 1)
    r.text:Hide()
    r.note = UI.DimText(r, "")
    r.note:SetPoint("RIGHT", -10, 0)
    r.name = UI.Text(r, "GameFontHighlight")
    r.name:SetPoint("LEFT", 30, 0)
    r.name:SetPoint("RIGHT", r.note, "LEFT", -8, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    -- (montrer ce choix : rien ne change tant que tu ne suis pas)
    r:SetScript("OnClick", function(self)
        if sel then picked[sel] = self.id end
        GH.Refresh()
    end)
    r:Hide()
    choiceRows[i] = r
    return r
end

local choicesOf              -- l'objectif dont les choix sont montrés (un autre : la liste repart du haut)

local function FillDetail()
    local d = page.detail
    local Gl = G()
    local key = sel
    if not (Gl and key) then return end
    d.icon:SetTexture(ICONS[key] or ICONS.none)
    d.name:SetText(Gl.Name(key))
    d.desc:SetText(L[DESC[key] or ""] or "")
    local K = key:upper()
    for i, s in ipairs(SEEN) do
        d.seen[i].text:SetText(L["HOME_" .. K .. "_" .. s[3]] or "")
    end
    -- (le choix, sur place)
    local c = CHOICES[key]
    local list = {}
    if c then
        local ok, l = pcall(c.List)
        list = ok and l or {}
    end
    local shownId = Shown(key)
    d.choiceLabel:SetText(UI.Upper(c and L[c.label] or L.HOME_CHOICE_NONE))
    for i = 1, math.max(#list, #choiceRows) do
        local row, x = ChoiceRow(i), list[i]
        row:SetShown(x ~= nil)
        if x then
            row.id = x[1]
            -- (le rond plein : le choix montré ; vide : les autres)
            row.hole:SetShown(x[1] ~= shownId)
            row.name:SetText(x[2] or "")
            row.note:SetText(x[3] or "")
            row:SetSelected(x[1] == shownId)
        end
    end
    d.choices.child:SetHeight(math.max(1, #list * (CHOICE_H + CHOICE_GAP) - CHOICE_GAP))
    if choicesOf ~= key then
        choicesOf = key
        d.choices:ToTop()
    end
    d.noChoice:SetShown(#list == 0)
    d.noChoice:SetText(c and c.empty and L[c.empty] or L.HOME_NO_CHOICE)
    -- (ses premières étapes : celles de son fournisseur, pour le choix qu'il a)
    local steps = {}
    local cur = c and select(2, pcall(c.Current))
    if not c or shownId == cur then
        local p = Gl.Get(key)
        if p and type(p.Steps) == "function" then
            local ok, all = pcall(p.Steps)
            for _, s in ipairs(ok and type(all) == "table" and all or {}) do
                if type(s) == "table" and not s.done and s.label then steps[#steps + 1] = s end
                if #steps >= #stepRows then break end
            end
        end
        if #steps == 0 then
            local label, point = Gl.Preview(key)
            if label then steps[1] = { label = label, point = point } end
        end
    end
    for i, r in ipairs(stepRows) do
        local s = steps[i]
        r:SetShown(s ~= nil)
        if s then
            r.text:SetText(s.label)
            r.where:SetText(Where(s.point))
        end
    end
    d.stepsWell:SetShown(#steps > 0)
    d.stepsLater:SetShown(#steps == 0)
    -- (en bas : suivre, ou c'est ton objectif ; son écran)
    local on = IsOn(key)
    local same = Gl.Active() == key
    local what = c and ChoiceName(key, shownId) or nil
    d.follow:SetShown(not on)
    d.isOn:SetShown(on)
    d.isOnDia:SetShown(on)
    local resume = not on and IsOn(key, true)
    if not on then
        local label
        if resume then
            label = L.LEVEL_GO_RESUME
        elseif key == "none" then
            label = L.HOME_BACK_TO_GAME
        elseif same then
            label = L.WIN_FOLLOW_INSTEAD:format(what or Gl.Name(key))
        else
            label = what and L.WIN_FOLLOW:format(what) or L.HOME_FOLLOW
        end
        d.follow:Fit(label)
    end
    d.follow.glyph:SetShown(ns.PadUI())
    d.follow:Fit(d.follow:GetText())
    local screen = ScreenName(key)
    d.screen:SetShown(screen ~= nil)
    if screen then
        d.screen.glyph:SetShown(ns.PadUI())
        d.screen:Fit(L.HOME_SCREEN:format(screen))
    end
    d.screen:ClearAllPoints()
    if on then
        d.screen:SetPoint("LEFT", d.isOn, "RIGHT", 14, 0)
    else
        d.screen:SetPoint("LEFT", d.follow, "RIGHT", 8, 0)
    end
    -- (ce que Suivre remplace)
    local prev = UI.FollowShort and UI.FollowShort() or Gl.Name()
    if resume then
        d.foot:SetText(L.PATH_EMPTY_LINE)
    elseif on then
        d.foot:SetText("")
    elseif same then
        d.foot:SetText(L.HOME_REPLACES_SAME:format(prev))
    else
        d.foot:SetText(L.HOME_REPLACES:format(prev))
    end
    -- (Annuler : les 10 s après un changement d'objectif)
    local Pa = ns.Path
    local cleared = Pa and Pa.Cleared and Pa.Cleared()
    d.undo:SetShown(cleared ~= nil and cleared.n > 0)
    if cleared and cleared.n > 0 then d.undo:Fit(L.PATH_UNDO_N:format(cleared.n)) end
end

function GH.Refresh()
    if not (page and page:IsVisible()) then return end
    FillBand()
    FillList()
    FillDetail()
end

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
-- Un bouton qui prend la largeur de son texte (glyph : le bouton de la manette)
local function FitButton(parent, text, style, h, key)
    local b = UI.Button(parent, text, 120, h or 28, style)
    if key then
        b.glyph = UI.CreateGlyph(b, 18)
        b.glyph:SetPoint("LEFT", 8, 0)
        b.glyph:SetKey(key)
        b.glyph:Hide()
    end
    function b:Fit(label)
        self:SetText(label or "")
        local fs = self:GetFontString()
        local pad = self.glyph and self.glyph:IsShown()
        fs:ClearAllPoints()
        if pad then fs:SetPoint("LEFT", 32, 0) else fs:SetPoint("CENTER") end
        self:SetWidth(math.ceil(fs:GetStringWidth() or 60) + (pad and 46 or 28))
    end
    b:Fit(text)
    return b
end

local function Pick(key)
    if sel == key then return end
    sel = key
    GH.Refresh()
end

local function BuildBand(p, w)
    local b = UI.Well(p)
    b:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    b:SetSize(w, BAND_H)
    local bar = b:CreateTexture(nil, "ARTWORK")
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("BOTTOMLEFT")
    bar:SetWidth(3)
    bar:SetColorTexture(1, 0.82, 0, 1)
    -- (Maintenant)
    local now = CreateFrame("Frame", nil, b)
    now:SetAllPoints()
    local label = UI.Label(now, L.HOME_NOW)
    label:SetPoint("LEFT", 14, 0)
    local dia = UI.Diamond(now, 7)
    dia:SetPoint("LEFT", label, "RIGHT", 14, 0)
    b.goal = UI.Text(now, "GameFontNormal")
    b.goal:SetPoint("LEFT", dia, "RIGHT", 8, 0)
    b.goal:SetWordWrap(false)
    b.path = FitButton(now, "", "grey", 28)
    b.path:SetPoint("RIGHT", -12, 0)
    b.path:SetScript("OnClick", function()
        UI.OnMap(function() if ns.QuestPanel and ns.QuestPanel.ShowPath then ns.QuestPanel.ShowPath(false) end end)
    end)
    b.show = FitButton(now, L.LEVEL_SHOW, "grey", 28)
    b.show:SetPoint("RIGHT", b.path, "LEFT", -8, 0)
    b.show:SetScript("OnClick", function()
        local step = G() and G().Call("Current")
        local pt = type(step) == "table" and step.point
        UI.OnMap(function()
            local Pl, mv = ns.TravelPlanner, ns.Map and ns.Map.View
            if not (pt and Pl and Pl.UV and mv and mv.Glide) then return end
            local u, v = Pl.UV(pt)
            if not u then return end
            if ns.MapNav then ns.MapNav.SetFollow(false) end
            local _, _, zoom = mv.Now()
            mv.Glide(u, v, math.max(14, zoom or 1))
        end)
    end)
    -- (la carte fermée, c'est le jeu qui l'ouvre au clic : UI/MapOpener.lua)
    if ns.MapOpener then
        ns.MapOpener.Attach(b.path)
        ns.MapOpener.Attach(b.show)
    end
    b.go = FitButton(now, L.SHARE_GO, "red", 28, "PAD3")
    b.go:SetPoint("RIGHT", b.show, "LEFT", -8, 0)
    b.go:SetScript("OnClick", function()
        local OS = ns.ObjectiveScreens
        if OS then OS.Go() end
    end)
    b.step = UI.DimText(now, "")
    b.step:SetPoint("LEFT", b.goal, "RIGHT", 12, 0)
    b.step:SetPoint("RIGHT", b.go, "LEFT", -12, 0)
    b.step:SetJustifyH("LEFT")
    b.step:SetWordWrap(false)
    b.now = now
    -- (Bienvenue, à la toute première ouverture)
    local welcome = CreateFrame("Frame", nil, b)
    welcome:SetAllPoints()
    local hello = UI.Text(welcome, "GameFontNormalLarge", L.HOME_WELCOME)
    hello:SetPoint("LEFT", 16, 0)
    local tour = FitButton(welcome, L.HOME_TOUR, "grey", 28)
    tour:SetPoint("RIGHT", -12, 0)
    tour:SetScript("OnClick", function()
        if ns.db then ns.db.goalsHomeSeen = true end
        UI.Hide()
        if ns.Tour then ns.Tour.Open("TOUR", 1) end
    end)
    local text = UI.Text(welcome, "GameFontHighlight", L.HOME_WELCOME_TEXT)
    text:SetPoint("LEFT", hello, "RIGHT", 14, 0)
    text:SetPoint("RIGHT", tour, "LEFT", -14, 0)
    text:SetJustifyH("LEFT")
    if text.SetMaxLines then text:SetMaxLines(2) end
    b.welcome = welcome
    p.band = b
end

local function BuildList(p, h)
    local list = UI.Inset(p)
    list:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -(BAND_H + GAP))
    list:SetSize(LIST_W, h - BAND_H - GAP)
    for i = 1, #(G() and G().ORDER or {}) do
        local r = UI.NavButton(list, ROW_H)
        r:SetPoint("TOPLEFT", list, "TOPLEFT", 8, -8 - (i - 1) * (ROW_H + 4))
        r:SetPoint("RIGHT", list, "RIGHT", -8, 0)
        r:SetLevel(1)
        r.text:Hide()
        local box = r:CreateTexture(nil, "ARTWORK")
        box:SetSize(40, 40)
        box:SetPoint("LEFT", 10, 0)
        UI.Fill(box, "well", 1)
        r.icon:ClearAllPoints()
        r.icon:SetSize(36, 36)
        r.icon:SetPoint("CENTER", box, "CENTER")
        r.icon:SetDrawLayer("OVERLAY")
        r.icon:Show()
        r.name = UI.Text(r, "GameFontNormal")
        r.name:SetPoint("BOTTOMLEFT", box, "RIGHT", 10, 2)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.tag = UI.Tag(r, L.HOME_TAG_ON)
        r.tag:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
        r.status = UI.DimText(r, "")
        r.status:SetPoint("TOPLEFT", box, "RIGHT", 10, -3)
        r.status:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r.status:SetJustifyH("LEFT")
        r.status:SetWordWrap(false)
        r.name:SetPoint("RIGHT", r, "RIGHT", -60, 0)
        r:SetScript("OnClick", function(self) Pick(self.key) end)
        -- (la croix montre l'objectif, sans le suivre)
        r:SetScript("OnEnter", function(self)
            if F and F.PadEnter and F.PadEnter(self) then Pick(self.key) end
        end)
        r:Hide()
        rows[i] = r
    end
    list.foot = UI.Text(list, "GameFontDisableSmall", L.HOME_LIST_FOOT)
    list.foot:SetPoint("BOTTOMLEFT", 12, 10)
    list.foot:SetPoint("RIGHT", list, "RIGHT", -12, 0)
    list.foot:SetJustifyH("LEFT")
    list.noGuide = UI.Text(list, "GameFontDisableSmall", "")
    list.noGuide:SetPoint("BOTTOMLEFT", list.foot, "TOPLEFT", 0, 8)
    list.noGuide:SetPoint("RIGHT", list, "RIGHT", -12, 0)
    list.noGuide:SetJustifyH("LEFT")
    -- (les modules décochés : Réglages › Objectifs les remet)
    list.modules = UI.Button(list, L.GOAL_MODULES_BUTTON, LIST_W - 24, 24, "grey")
    list.modules:SetPoint("BOTTOMLEFT", list.noGuide, "TOPLEFT", 0, 6)
    list.modules:SetScript("OnClick", function() if UI.SelectRubric then UI.SelectRubric("goals") end end)
    list.modules:Hide()
    p.list = list
end

local function BuildDetail(p, w, h)
    local d = UI.Inset(p)
    local dw = w - LIST_W - GAP
    d:SetPoint("TOPLEFT", p, "TOPLEFT", LIST_W + GAP, -(BAND_H + GAP))
    d:SetSize(dw, h - BAND_H - GAP)
    local iw = dw - 32
    -- (son nom, sa phrase)
    local box = d:CreateTexture(nil, "ARTWORK")
    box:SetSize(54, 54)
    box:SetPoint("TOPLEFT", 16, -14)
    UI.Fill(box, "well", 1)
    d.icon = d:CreateTexture(nil, "OVERLAY")
    d.icon:SetSize(50, 50)
    d.icon:SetPoint("CENTER", box, "CENTER")
    d.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    d.name = UI.Text(d, "GameFontNormalHuge")
    d.name:SetPoint("BOTTOMLEFT", box, "RIGHT", 14, 2)
    d.desc = UI.DimText(d, "")
    d.desc:SetPoint("TOPLEFT", box, "RIGHT", 14, -4)
    d.desc:SetPoint("RIGHT", d, "RIGHT", -16, 0)
    d.desc:SetJustifyH("LEFT")
    if d.desc.SetMaxLines then d.desc:SetMaxLines(2) end
    -- (ce qui change quand tu le suis)
    local y = -14 - 54 - 16
    local seenLabel = UI.Label(d, L.HOME_SEEN)
    seenLabel:SetPoint("TOPLEFT", 16, y)
    y = y - 18
    local sw = math.floor((iw - 2 * 6) / 3)
    d.seen = {}
    for i, s in ipairs(SEEN) do
        local well = UI.Well(d)
        well:SetPoint("TOPLEFT", d, "TOPLEFT", 16 + (i - 1) * (sw + 6), y)
        well:SetSize(sw, 84)
        local ic = well:CreateTexture(nil, "ARTWORK")
        ic:SetSize(26, 26)
        ic:SetPoint("TOPLEFT", 10, -10)
        ic:SetTexture(s[2])
        ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local where = UI.Text(well, "GameFontNormal", L[s[1]])
        where:SetPoint("TOPLEFT", ic, "TOPRIGHT", 10, 0)
        well.text = UI.Text(well, "GameFontHighlightSmall")
        well.text:SetPoint("TOPLEFT", where, "BOTTOMLEFT", 0, -4)
        well.text:SetPoint("RIGHT", well, "RIGHT", -10, 0)
        well.text:SetJustifyH("LEFT")
        if well.text.SetSpacing then well.text:SetSpacing(2) end
        if well.text.SetMaxLines then well.text:SetMaxLines(3) end
        d.seen[i] = well
    end
    y = y - 84 - 16
    -- (deux colonnes : le choix, tes premières étapes)
    local cw = math.floor((iw - 16) / 2)
    d.choiceLabel = UI.Label(d, "")
    d.choiceLabel:SetPoint("TOPLEFT", 16, y)
    local stepsLabel = UI.Label(d, L.HOME_STEPS)
    stepsLabel:SetPoint("TOPLEFT", 16 + cw + 16, y)
    y = y - 18
    -- (jusqu'au-dessus du bouton Suivre ; sa barre tient entre les deux colonnes)
    d.choices = UI.Scroll(d, nil, CHOICE_H + CHOICE_GAP)
    d.choices:SetPoint("TOPLEFT", d, "TOPLEFT", 16, y)
    d.choices:SetSize(cw, h - BAND_H - GAP + y - 58)
    d.choices.child:SetWidth(cw)
    d.noChoice = UI.DimText(d, "")
    d.noChoice:SetPoint("TOPLEFT", 18, y - 4)
    d.noChoice:SetWidth(cw - 4)
    d.noChoice:SetJustifyH("LEFT")
    d.stepsWell = UI.Well(d)
    d.stepsWell:SetPoint("TOPLEFT", d, "TOPLEFT", 16 + cw + 16, y)
    d.stepsWell:SetSize(cw, 8 + 3 * (STEP_H + 2))
    for i = 1, 3 do
        local r = CreateFrame("Frame", nil, d.stepsWell)
        r:SetHeight(STEP_H)
        r:SetPoint("TOPLEFT", d.stepsWell, "TOPLEFT", 6, -4 - (i - 1) * (STEP_H + 2))
        r:SetPoint("RIGHT", d.stepsWell, "RIGHT", -6, 0)
        r.n = UI.Text(r, "GameFontNormal", tostring(i))
        r.n:SetPoint("LEFT", 6, 0)
        r.n:SetWidth(16)
        r.where = UI.DimText(r, "")
        r.where:SetPoint("RIGHT", -6, 0)
        r.text = UI.Text(r, "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", 30, 0)
        r.text:SetPoint("RIGHT", r.where, "LEFT", -8, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        stepRows[i] = r
    end
    d.stepsLater = UI.DimText(d, L.HOME_STEPS_LATER)
    d.stepsLater:SetPoint("TOPLEFT", 18 + cw + 16, y - 4)
    d.stepsLater:SetWidth(cw - 4)
    d.stepsLater:SetJustifyH("LEFT")
    -- (en bas : Suivre, ou c'est ton objectif ; son écran ; ce que Suivre remplace)
    d.follow = FitButton(d, L.HOME_FOLLOW, "red", 34, "PAD1")
    d.follow:SetPoint("BOTTOMLEFT", 16, 14)
    d.follow:SetScript("OnClick", function() if sel then Follow(sel) end end)
    d.isOnDia = UI.Diamond(d, 8)
    d.isOnDia:SetPoint("BOTTOMLEFT", 22, 27)
    d.isOn = UI.Text(d, "GameFontNormal", L.HOME_IS_ON)
    d.isOn:SetPoint("LEFT", d.isOnDia, "RIGHT", 8, 0)
    d.screen = FitButton(d, "", "grey", 34, "PAD4")
    d.screen:SetScript("OnClick", function() if sel then OpenScreen(sel) end end)
    d.undo = FitButton(d, "", "grey", 34)
    d.undo:SetPoint("BOTTOMRIGHT", -16, 14)
    d.undo:SetScript("OnClick", function() if ns.Path then ns.Path.Undo() end end)
    d.foot = UI.Text(d, "GameFontDisableSmall")
    d.foot:SetPoint("BOTTOMRIGHT", -16, 24)
    d.foot:SetPoint("LEFT", d.screen, "RIGHT", 16, 0)
    d.foot:SetJustifyH("RIGHT")
    if d.foot.SetMaxLines then d.foot:SetMaxLines(2) end
    p.detail = d
end

-- Tes objectifs, montrés sur un objectif (« Régler › » des quêtes libres
-- sans le Guide : leur tri)
-- Le bouton « Objectif » du suivi et la touche Objectif, carte fermée
-- (2.7.0) : Tes objectifs, ou la fenêtre refermée si elle y est déjà
function GH.Toggle()
    if UI.Shown("goals", "home") then
        UI.Hide()
        return
    end
    UI.ShowPage("goals", "home")
end

function GH.Show(key)
    wanted = key
    UI.ShowPage("goals", "home")
    if wanted and page and page:IsVisible() then
        sel, wanted = wanted, nil
        GH.Refresh()
    end
end

-- La page (UI/MainFrame.lua la construit à sa première ouverture)
function UI.BuildGoalsHome(p, w, h)
    page = p
    BuildBand(p, w)
    BuildList(p, h)
    BuildDetail(p, w, h)
    p:SetScript("OnShow", function()
        sel = wanted
        wanted = nil
        wipe(picked)
        GH.Refresh()
    end)
    -- (à la manette : Y ouvre l'écran de l'objectif montré ; la croix part de lui)
    p.pad = {
        onY = function() if sel then OpenScreen(sel) end end,
        yHint = "HOME_HINT_SCREEN",
        first = function()
            for _, r in ipairs(rows) do if r:IsShown() and r.key == sel then return r end end
            return rows[1]
        end,
    }
    GH.Refresh()
end

-- À la manette, sur Tes objectifs : A sur une ligne suit l'objectif montré ;
-- X y aller (l'étape de ton objectif)
local function OnRow()
    local cur = F and F.Current and F.Current()
    if not cur then return false end
    for _, r in ipairs(rows) do if r == cur and r:IsShown() then return true end end
    return false
end

P.DefineContext("goalshome", 58, function()
    return UI.ScreenActive ~= nil and UI.ScreenActive("home") and page ~= nil and page:IsVisible()
end, "window")
P.SetAction("goalshome", "PAD1", function()
    if OnRow() and sel and not IsOn(sel) then Follow(sel) else F.Activate("LeftButton") end
end, function()
    if OnRow() and sel and not IsOn(sel) then return IsOn(sel, true) and "LEVEL_GO_RESUME" or "GOAL_HINT_FOLLOW" end
    return "HINT_SELECT"
end)
P.SetAction("goalshome", "PAD3", function()
    local OS = ns.ObjectiveScreens
    if OS then OS.Go() end
end, "SHARE_GO")
F.WINDOW_CONTEXTS.goalshome = true

for _, e in ipairs({ "GOAL", "GOAL_STEPS", "PATH", "PATH_CLEARED", "MODULES", "QUESTS_CHANGED", "OPTIONS", "DUNGEON_GOAL", "CRAFTS", "RAID" }) do
    ns.On(e, function() GH.Refresh() end)
end
