-- L'Atelier (2.3.4, demandé par le joueur le 5 décembre 2026 : « une véritable
-- aide pour monter ce métier ») : un petit panneau à droite de la fenêtre de
-- ton métier, quand Métiers est ton objectif et que ce métier est celui que tu
-- vises. Il dit quoi faire maintenant (MyMapIsRich_Crafts/Crafts.lua, CG.Now) :
--   « Fais celle-ci »  la recette de la tranche en cours, combien de fois, ce
--                      que tu peux en faire avec tes sacs, jusqu'à quel niveau ;
--                      ou ce qui manque, la recette à apprendre, la suite
--   Fabriquer          fabrique la recette conseillée, au nombre dit, sur ton
--                      clic (C_TradeSkillUI.CraftRecipe, s'il existe ; sinon le
--                      panneau est à lire). Le Guide ne choisit rien à ta place
--                      (règle de la 1.5.0) : rien ne part sans ton geste, et la
--                      fenêtre du jeu n'est pas touchée (rien n'y est écrit,
--                      aucune recette n'y est choisie)
--   à la manette       tant que l'Atelier est là, hors combat, Y (PAD4) mène à
--                      Fabriquer par un raccourci prioritaire (SetOverrideBindingClick,
--                      comme UI/Compass.lua), rendu à la fermeture ; sa pastille
--                      est sur le bouton. Jamais EnableGamePadButton. B reste à
--                      la fenêtre du jeu
-- Le panneau est le nôtre, posé contre la fenêtre du jeu à son ouverture
-- (TRADE_SKILL_SHOW / TRADE_SKILL_CLOSE) ; caché en combat ; rien dans
-- UISpecialFrames.
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local GetItemCount = ns.Item.Count
local GetItemIcon = ns.Item.Icon
local L = ns.L
local UI = ns.UI

local WB = {}
ns.Workbench = WB

local W = 270
local PADDING = 12
local ICON = 36
local PAD_KEY = "PAD4"
local HOSTS = { "ProfessionsFrame", "TradeSkillFrame" }

local f                                  -- le panneau, fait à la première ouverture
local open = false                       -- la fenêtre du métier est ouverte
local keysOn = false
local keyOwner = CreateFrame("Frame")
local makeKey = CreateFrame("Button", "MyMapIsRichWorkbenchMake", UIParent)
makeKey:Hide()

local function CG() return ns.CraftGoal end

local function CanCraft()
    return C_TradeSkillUI ~= nil and type(C_TradeSkillUI.CraftRecipe) == "function"
end

-- La fenêtre du métier du jeu (son nom change d'un client à l'autre)
local function Host()
    for _, name in ipairs(HOSTS) do
        local fr = _G[name]
        if fr and fr.IsShown and fr:IsShown() then return fr end
    end
end

-- L'Atelier a-t-il lieu d'être : Métiers est ton objectif, et le métier ouvert
-- est celui que tu vises
local function Wanted()
    if not (open and ns.db and CG() and ns.Goals) or ns.Conflict() or InCombatLockdown() then return false end
    if ns.Goals.Active() ~= "craft" then return false end
    local id = CG().Chosen()
    return id ~= nil and CG().OpenProfession ~= nil and CG().OpenProfession() == id
end

---------------------------------------------------------------------------
-- Fabriquer
---------------------------------------------------------------------------
local function MakeNow()
    local now = CG() and CG().Now()
    if now and now.kind == "make" then return now end
end

function WB.Make()
    if InCombatLockdown() or not CanCraft() then return end
    local now = MakeNow()
    if not now then return end
    -- (le numéro de la recette pour le jeu : celui que sa fenêtre a donné, 2.3.4)
    local _, p = CG().Chosen()
    local mine = p and p.recipes and p.recipes[now.x.id]
    local ok = pcall(C_TradeSkillUI.CraftRecipe, mine and mine.rid or now.x.id, now.n)
    if not ok then ns.Print(L.WORKBENCH_FAILED) end
end
makeKey:SetScript("OnClick", WB.Make)

-- Y à la manette : seulement l'Atelier montré, Fabriquer possible, hors combat
local function SetKeys(on)
    on = on and true or false
    if on == keysOn or InCombatLockdown() then return end
    keysOn = on
    ClearOverrideBindings(keyOwner)
    if on then SetOverrideBindingClick(keyOwner, true, PAD_KEY, makeKey:GetName(), "LeftButton") end
end

---------------------------------------------------------------------------
-- Le panneau
---------------------------------------------------------------------------
local function Build()
    if f then return end
    f = UI.Inset(UIParent)
    -- (2.3.6 : la fenêtre grossit d'un bloc avec la taille du texte)
    UI.Zoom(f)
    f:SetFrameStrata("HIGH")
    f:SetWidth(W)
    f:Hide()
    f.title = UI.Text(f, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", PADDING, -PADDING)
    f.title:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
    f.title:SetJustifyH("LEFT")
    f.title:SetTextColor(1, 0.82, 0)
    f.label = UI.DimText(f, "", "GameFontNormalSmall")
    f.label:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -10)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(ICON, ICON)
    f.icon:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -6)
    f.line = UI.Text(f, "GameFontHighlight")
    f.line:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, 0)
    f.line:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
    f.line:SetJustifyH("LEFT")
    f.sub = UI.DimText(f, "")
    f.sub:SetPoint("TOPLEFT", f.line, "BOTTOMLEFT", 0, -3)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
    f.sub:SetJustifyH("LEFT")
    f.missing = UI.Text(f, "GameFontHighlightSmall")
    f.missing:SetJustifyH("LEFT")
    f.missing:SetTextColor(1, 0.38, 0.38)
    f.after = UI.DimText(f, "")
    f.after:SetJustifyH("LEFT")
    f.make = UI.Button(f, L.WORKBENCH_MAKE, W - 2 * PADDING, 30, "red")
    f.make:SetScript("OnClick", WB.Make)
    f.make.glyph = UI.CreateGlyph(f.make, 18)
    f.make.glyph:SetPoint("LEFT", 6, 0)
    f.make.glyph:SetKey(PAD_KEY)
end

local function Hgt(fs) return fs:IsShown() and math.ceil(fs:GetStringHeight() or 0) or 0 end

-- (une ligne de texte posée à y du haut, sur toute la largeur ; rend le y d'après)
local function Below(fs, y, gap, text)
    fs:ClearAllPoints()
    if not text or text == "" then
        fs:Hide()
        return y
    end
    fs:SetText(text)
    fs:SetPoint("TOPLEFT", f, "TOPLEFT", PADDING, -(y + gap))
    fs:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
    fs:Show()
    return y + gap + Hgt(fs)
end

-- Ce qui manque à la tranche en cours, de tes sacs : « Fil runique × 40, … »
local function Missing(x)
    if not (x and x.rec) then return end
    local parts = {}
    for _, r in ipairs(x.rec.r or {}) do
        local need = r[2] * (x.crafts or 1)
        local have = GetItemCount and GetItemCount(r[1], false) or 0
        if have < need then parts[#parts + 1] = ("%s × %d"):format(GetItemInfo(r[1]) or ("#" .. r[1]), need - have) end
    end
    if #parts > 0 then return L.WORKBENCH_MISSING:format(table.concat(parts, ", ")) end
end

local function Fill()
    local cg = CG()
    local _, p = cg.Chosen()
    f.title:SetText(L.WORKBENCH_TITLE:format(p and p.name or "?", p and p.skill or 0, cg.Target() or 0))
    local now = cg.Now()
    local line, sub, after = cg.NowText(now)
    local kind = now and now.kind
    local x = now and now.x
    f.label:SetText(UI.Upper(kind == "make" and L.WORKBENCH_DO or L.WORKBENCH_NOW))
    local icon = x and x.rec and x.rec.i
    if kind == "use" and GetItemIcon then icon = GetItemIcon(now.item) or icon end
    f.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.line:SetText(line or L.CRAFT_NO_RECIPE)
    f.sub:SetText(sub or "")
    -- (dessous, sur toute la largeur : ce qui manque à la tranche, puis la suite ;
    -- les hauteurs comptées, le jeu ne place les textes qu'à l'image suivante)
    local y = PADDING + Hgt(f.title) + 10 + Hgt(f.label) + 6 + math.max(ICON, Hgt(f.line) + 3 + Hgt(f.sub))
    local miss = (kind == "make" and now.can < (x.crafts or 0)) and Missing(x)
        or (kind == "get" or kind == "wait") and Missing(x) or nil
    y = Below(f.missing, y, 10, miss)
    y = Below(f.after, y, 8, after)
    f.make:ClearAllPoints()
    f.make:SetPoint("TOPLEFT", f, "TOPLEFT", PADDING, -(y + 12))
    local canMake = kind == "make" and CanCraft()
    f.make:SetShown(CanCraft())
    f.make:SetEnabled(canMake and true or false)
    f.make:SetText(canMake and L.WORKBENCH_MAKE_N:format(now.n) or L.WORKBENCH_MAKE)
    local pad = ns.PadUI() and canMake
    f.make.glyph:SetShown(pad and true or false)
    local fs = f.make:GetFontString()
    if fs then
        fs:ClearAllPoints()
        if pad then fs:SetPoint("LEFT", 28, 0) else fs:SetPoint("CENTER") end
    end
    if f.make:IsShown() then y = y + 12 + 30 end
    f:SetHeight(y + PADDING)
    SetKeys(pad and true or false)
end

local function Update()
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
WB.Update = Update

local soon = false
local function Soon()
    if soon then return end
    soon = true
    C_Timer.After(0.2, function()
        soon = false
        Update()
    end)
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "GAME_PAD_ACTIVE_CHANGED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event)
    if event == "TRADE_SKILL_SHOW" then
        open = true
        -- (le jeu lit le métier un instant après : MyMapIsRich_Crafts/Crafts.lua aussi)
        C_Timer.After(0.6, Update)
    elseif event == "TRADE_SKILL_CLOSE" then
        open = false
        Update()
    elseif event == "PLAYER_REGEN_DISABLED" then
        if f then f:Hide() end
        SetKeys(false)
    else
        Soon()
    end
end)
for _, e in ipairs({ "CRAFTS", "GOAL", "GOAL_STEPS", "THEME" }) do
    ns.On(e, function() if open then Soon() end end)
end
