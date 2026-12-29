-- Diagnostic : /mmir etat (où en est l'addon) et /mmir sonde (à lancer carte
-- ouverte : ce que chaque bouton de la manette fait sur la carte du jeu, sans
-- les raccourcis de l'addon, et les fenêtres de l'addon ouvertes).
local _, root = ...
local ns = root.Plus
local L = ns.L
local P = ns.Pad
local F = ns.Focus

local Diag = {}
ns.Diag = Diag

local function YesNo(v) return v and ("|cff40ff40" .. L.YES .. "|r") or ("|cffff7060" .. L.NO .. "|r") end

local function Meta(addon, field)
    local get = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if not get then return nil end
    local ok, v = pcall(get, addon, field)
    return ok and v or nil
end

function Diag.Status()
    ns.Print(L.STATUS_HEAD, ns.VERSION, "0.8.11")
    ns.Print(L.STATUS_OPENMAP, YesNo(ns.Ready()), ns.Why() or "")
    ns.Print(L.STATUS_PADUI, YesNo(ns.PadUI()))
    ns.Print(L.STATUS_PADVIEW, YesNo(ns.Map.Waits()), YesNo(ns.ViewReady()),
        YesNo(ns.MapShown() and ns.ViewOn()))
    ns.Print(L.STATUS_CONTEXT, P.current or L.NONE)
    if not P.current then
        local why = P.WhyNone()
        if why then ns.Print("  -> %s", L[why]) end
    end
    if P.current then
        local lost = P.Lost()
        if #lost > 0 then ns.Print(L.PROBE_LOSES, table.concat(lost, ", ")) end
    end
    if P.gaveUp then ns.Print(L.STATUS_GAVE_UP) end
    local mgir = _G.MyGamepadIsRich
    if type(mgir) == "table" then
        local steps = type(mgir.Focus) == "table" and type(mgir.Focus.InGame) == "function"
        ns.Print(L.STATUS_MGIR, YesNo(true), YesNo(steps))
    end
    if ns.Map.Waits() and not ns.ViewReady() then ns.Print(L.STATUS_RELOAD) end
    -- (les maîtres de vol retenus pour ce personnage, et s'ils sont écoutés : ns.Map.Flights)
    local learned, count = ns.Map.Flights.Known(), 0
    if type(learned) == "table" then
        for _ in pairs(learned) do count = count + 1 end
    end
    ns.Print(L.STATUS_FLIGHTS, count, YesNo(ns.FlightsTracked()))
    -- (les vibrations d'un itinéraire : le jeu les permet-il ? Pad/Rumble.lua)
    local RB = ns.Rumble
    ns.Print(L.STATUS_RUMBLE, YesNo(RB and RB.Available()), YesNo(ns.db.options.travelRumble ~= false))
    -- (les icônes de Questie se lisent-elles ? Map/Hbd.lua, 3.6.4)
    local reads, icons = ns.Map.Hbd.QuestieState()
    if reads ~= nil then ns.Print(L.STATUS_QUESTIE, YesNo(reads), icons) end
    -- (l'objectif et le chemin, 1.9.0 : Goals/Goals.lua, Path/Path.lua)
    if ns.Goals and ns.Path then
        ns.Print(L.STATUS_GOAL, ns.Goals.Name())
        local first = ns.Path.Steps()[1]
        ns.Print(L.STATUS_PATH, ns.Path.Count(), first and first.label or L.NONE)
    end
end

-- (les noms longs raccourcis : « forever: », « addon: », « mgir: »)
local function Short(action)
    return (action:gsub("^CLICK InputFunctionBindingButton_", "forever:")
        :gsub("^CLICK MyMapIsRichPlusPad", "addon:")
        :gsub("^CLICK MyGamepadIsRich", "mgir:")
        :gsub(":LeftButton$", ""))
end

-- /mmir focus : à qui la manette appartient sur la carte (le curseur du jeu,
-- le focus de la carte, l'état de l'interface manette), et les fonctions que
-- le jeu donne pour ça (pour comprendre ce que fait l'interface manette)
local function Try(obj, method, ...)
    if type(obj) ~= "table" or type(obj[method]) ~= "function" then return "-" end
    local ok, a = pcall(obj[method], obj, ...)
    if not ok then return "err" end
    return tostring(a)
end

local function Names(t, pattern)
    local out = {}
    if type(t) ~= "table" then return "-" end
    local seen = {}
    local function Add(k)
        if type(k) == "string" and not seen[k] and (not pattern or k:find(pattern)) then
            seen[k] = true
            out[#out + 1] = k
        end
    end
    for k, v in pairs(t) do if type(v) == "function" then Add(k) end end
    local mt = getmetatable(t)
    if type(mt) == "table" and type(mt.__index) == "table" then
        for k, v in pairs(mt.__index) do if type(v) == "function" then Add(k) end end
    end
    table.sort(out)
    return #out > 0 and table.concat(out, ", ") or "-"
end

function Diag.Focus(withApi)
    local map = _G.WorldMapFrame
    local soft = _G.SoftCursor
    local manager = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    ns.Print(L.FOCUS_HEAD)
    ns.Print("  carte ouverte : %s · vue manette My Map Is Rich : %s · contexte : %s%s", tostring(ns.MapShown()),
        tostring(ns.ViewOn()), P.current or L.NONE, P.gaveUp and " (abandon)" or "")
    ns.Print("  SoftCursor : %s · affiché : %s", tostring(soft ~= nil), tostring(soft and soft:IsShown() or false))
    ns.Print("  carte IsCanvasGamepadFocus : %s", Try(map, "IsCanvasGamepadFocus"))
    -- (où la carte du jeu met la manette : la carte ou son journal ; le journal ouvert ou non)
    ns.Print("  carte IsMapFocused : %s · IsQuestFocused : %s · IsSidePanelShown : %s", Try(map, "IsMapFocused"),
        Try(map, "IsQuestFocused"), Try(map, "IsSidePanelShown"))
    -- (la fiche d'une quête : les fonctions de lecture du journal trouvées, et
    -- ce qu'elles disent de la quête choisie, UI/QuestPanel.lua)
    if ns.QuestPanel and ns.QuestPanel.Probe then
        local ok, line = pcall(ns.QuestPanel.Probe)
        ns.Print("  journal : %s", ok and line or tostring(line))
    end
    ns.Print("  InputBindingManager : %s · IsOnlyCoreBindingSetActive : %s", tostring(manager ~= nil),
        Try(manager, "IsOnlyCoreBindingSetActive"))
    local x, y = ns.Map.Cursor.XY()
    ns.Print("  curseur My Map Is Rich : %s", x and ("%.0f, %.0f"):format(x, y) or L.NONE)
    for _, key in ipairs({ "PAD1", "PAD2", "PADDRIGHT", "PADLSHOULDER" }) do
        local ok, action = pcall(GetBindingAction, key, true)
        ns.Print("  %s : %s", key, (ok and action and action ~= "") and Short(action) or L.NONE)
    end
    ns.Print("  pile de l'interface manette (PeekName) : %s", Try(manager, "PeekName"))
    -- (la manette lue pour les icônes, UI/Glyphs.lua : son nom, son fabricant
    -- (Sony : 1356), le style choisi, et l'icône trouvée pour View et Menu)
    if ns.UI and ns.UI.PadDevice then
        local name, vendor, style = ns.UI.PadDevice()
        ns.Print("  manette : %s · fabricant %s · lue %s · icônes %s · View %s · Menu %s", tostring(name),
            tostring(vendor), tostring(style), ns.UI.GlyphStyle(), tostring(ns.UI.GlyphAtlas("PADBACK")),
            tostring(ns.UI.GlyphAtlas("PADFORWARD")))
    end
    -- (le bouton qui a le focus de la manette, et la quête qu'il porte :
    -- R3 sur une quête de la liste, Travel/Quests.lua)
    local nav = _G.SmartNavigation
    local okB, button = false, nil
    if nav and type(nav.GetCurrentButton) == "function" then okB, button = pcall(nav.GetCurrentButton, nav) end
    local bName = L.NONE
    if okB and type(button) == "table" then
        bName = (button.GetName and button:GetName()) or (button.GetDebugName and button:GetDebugName()) or tostring(button)
    end
    local quest = ns.TravelQuests and ns.TravelQuests.Focused()
    ns.Print("  SmartNavigation : %s · quête : %s · curseur sur la carte : %s", tostring(bName),
        quest and tostring(quest) or L.NONE, tostring(ns.MapNav and ns.MapNav.CursorOnMap() or false))
    if withApi then
        ns.Print("  carte, Gamepad : %s", Names(map, "[Gg]amepad"))
        ns.Print("  carte, Focus : %s", Names(map, "Focus"))
        ns.Print("  carte, Canvas : %s", Names(map, "Canvas"))
        ns.Print("  GamepadSharedUtility : %s", Names(GamepadSharedUtility))
        local footer = map and map.worldMapFooter
        ns.Print("  pied de la carte : %s", Names(footer))
    end
end

-- /mmir focus ouverture : le même relevé, pris tout seul à la prochaine
-- ouverture de la carte (une demi-seconde, puis deux secondes après), sans
-- rien taper : taper la commande met la manette dans la discussion
local armed = false

function Diag.ArmOpenFocus()
    armed = true
    ns.Print(L.FOCUS_ARMED)
end

ns.On("MAP_SHOW", function()
    if not armed then return end
    armed = false
    C_Timer.After(0.5, function() Diag.Focus(true) end)
    C_Timer.After(2, function() Diag.Focus(false) end)
end)

-- Les boutons de la manette sur la carte : l'action du jeu (ou d'un addon)
local PROBE_KEYS = {
    "PAD1", "PAD2", "PAD3", "PAD4", "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT",
    "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER",
    "PADLSTICK", "PADRSTICK", "PADBACK", "PADFORWARD", "PADSOCIAL",
}

function Diag.Probe()
    if not ns.MapShown() then
        ns.Print(L.PROBE_OPEN_MAP)
        return
    end
    if InCombatLockdown() then
        ns.Print(L.PROBE_COMBAT)
        return
    end
    -- (sans nos raccourcis le temps de lire : ceux du jeu ; reposés juste après)
    local had = P.current
    if P.Release then P.Release() end
    ns.Print(L.PROBE_HEAD)
    for _, key in ipairs(PROBE_KEYS) do
        local ok, action = pcall(GetBindingAction, key, true)
        ns.Print("  %s : %s", key, (ok and action and action ~= "") and Short(action) or ("|cff8a8070" .. L.NONE .. "|r"))
    end
    for _, cvar in ipairs({ "GamePadEmulateShift", "GamePadEmulateCtrl", "GamePadEmulateAlt", "GamePadCursorLeftClick", "GamePadCursorRightClick" }) do
        local get = (C_CVar and C_CVar.GetCVar) or GetCVar
        local okV, value = pcall(get, cvar)
        ns.Print("  %s = %s", cvar, okV and tostring(value) or "?")
    end
    local top = F and F.Top()
    ns.Print(L.PROBE_WINDOW, top and (top:GetName() or tostring(top)) or L.NONE)
    if had then ns.Print(L.PROBE_HAD, had) end
    P.Dirty()
    -- (une demi-seconde après : nos raccourcis sont-ils repassés devant ceux
    -- de l'interface manette ?)
    C_Timer.After(0.5, function()
        if not P.current then
            ns.Print(L.PROBE_NOT_BOUND)
            return
        end
        local lost = P.Lost()
        if #lost == 0 then
            ns.Print(L.PROBE_WINS, P.current)
        else
            ns.Print(L.PROBE_LOSES, table.concat(lost, ", "))
        end
    end)
end

---------------------------------------------------------------------------
-- /mmir test : carte ouverte, quels boutons de la manette font perdre son
-- curseur à la carte quand un addon y pose un raccourci. Pour chaque groupe,
-- un raccourci factice (vers un bouton qui ne fait rien) est posé, le focus
-- de la carte lu 0,6 s après, le raccourci retiré, et le focus relu 0,6 s
-- après. L'addon ne prend rien pendant le test (P.suspended). Ne touche pas
-- la manette pendant les quelques secondes du test.
---------------------------------------------------------------------------
local TEST_GROUPS = {
    { "A B X", { "PAD1", "PAD2", "PAD3" } },
    { "+", { "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT" } },
    { "Y", { "PAD4" } },
    { "LB RB", { "PADLSHOULDER", "PADRSHOULDER" } },
    { "LT RT", { "PADLTRIGGER", "PADRTRIGGER" } },
    { "View", { "PADBACK" } },
}
local TEST_WAIT = 0.6

local testOwner = CreateFrame("Frame")
local testButton = CreateFrame("Button", "MyMapIsRichPlusTestButton", UIParent)
testButton:SetSize(1, 1)
testButton:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
local testing = false

local function HasCursor()
    local soft = _G.SoftCursor
    if soft and soft:IsShown() then return true end
    local map = _G.WorldMapFrame
    if map and map.IsCanvasGamepadFocus then
        local ok, on = pcall(map.IsCanvasGamepadFocus, map)
        return ok and on and true or false
    end
    return false
end

local pendingClear = false     -- (nos raccourcis du test pas rendus : en combat, ils le sont à sa fin)

local function EndTest(msg)
    testing = false
    if InCombatLockdown() then
        pendingClear = true
    else
        ClearOverrideBindings(testOwner)
        pendingClear = false
    end
    P.suspended = false
    P.Dirty()
    if msg then ns.Print(msg) end
end

-- (un combat pendant le test : le test s'arrête juste avant que le jeu verrouille
-- les raccourcis, et ce qui n'a pas pu être rendu l'est à la fin du combat ;
-- sinon A, B, X ou la croix restaient sans effet jusqu'au /reload)
testOwner:RegisterEvent("PLAYER_REGEN_DISABLED")
testOwner:RegisterEvent("PLAYER_REGEN_ENABLED")
testOwner:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if testing then EndTest(L.TEST_ABORT) end
    elseif pendingClear then
        ClearOverrideBindings(testOwner)
        pendingClear = false
    end
end)

function Diag.Test()
    if testing then return end
    if not ns.MapShown() then
        ns.Print(L.PROBE_OPEN_MAP)
        return
    end
    if InCombatLockdown() then
        ns.Print(L.PROBE_COMBAT)
        return
    end
    testing = true
    P.suspended = true
    if P.Release then P.Release() end
    ns.Print(L.TEST_RUNNING)
    local results, i = {}, 0
    local function Next()
        i = i + 1
        local g = TEST_GROUPS[i]
        if not g then
            ns.Print(L.TEST_HEAD)
            for _, r in ipairs(results) do
                ns.Print("  %s : %s, %s", r[1], r[2] and L.TEST_KEPT or L.TEST_LOST,
                    r[3] and L.TEST_BACK or L.TEST_STILL_LOST)
            end
            EndTest(L.TEST_DONE)
            return
        end
        if InCombatLockdown() or not ns.MapShown() then return EndTest(L.TEST_ABORT) end
        for _, key in ipairs(g[2]) do
            SetOverrideBindingClick(testOwner, true, key, testButton:GetName(), "LeftButton")
        end
        C_Timer.After(TEST_WAIT, function()
            if not testing then return end      -- (arrêté entre-temps : un combat)
            local during = HasCursor()
            if InCombatLockdown() or not ns.MapShown() then return EndTest(L.TEST_ABORT) end
            ClearOverrideBindings(testOwner)
            C_Timer.After(TEST_WAIT, function()
                if not testing then return end
                results[#results + 1] = { g[1], during, HasCursor() }
                Next()
            end)
        end)
    end
    -- (d'abord : la carte a-t-elle son curseur sans rien de l'addon ?)
    C_Timer.After(TEST_WAIT, function()
        if not testing then return end
        if not HasCursor() then return EndTest(L.TEST_NO_FOCUS) end
        Next()
    end)
end

---------------------------------------------------------------------------
-- /mmir sonde memoire (1.6.1) : la mémoire après un nettoyage complet (ce que
-- la liste des AddOns montre compte aussi les déchets pas encore ramassés),
-- celle du cœur et de ses modules (3.0.0 : chacun, s'il est chargé), puis ce
-- que gardent leurs caches
---------------------------------------------------------------------------
local function AddonMemory(name)
    local get = GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
    if not get then return end
    local ok, kb = pcall(get, name)
    if ok and type(kb) == "number" and kb > 0 then return kb end
end

function Diag.ProbeMemory()
    local before = collectgarbage("count")
    collectgarbage("collect")
    local freed = math.max(0, before - collectgarbage("count"))
    local update = UpdateAddOnMemoryUsage or (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage)
    if update then pcall(update) end
    local function Mb(kb) return kb and ("%.1f"):format(kb / 1024) or "-" end
    local total, parts = 0, {}
    for _, m in ipairs(ns.Modules and ns.Modules.ORDER or {}) do
        local kb = ns.Modules.Enabled(m.key) and AddonMemory(m.folder)
        if kb then
            total = total + kb
            parts[#parts + 1] = ("%s %s"):format(L[m.label] or m.key, Mb(kb))
        end
    end
    ns.Print(L.PROBE_MEMORY, Mb(AddonMemory("MyMapIsRich")), Mb(total), Mb(freed))
    if #parts > 0 then ns.Print(L.PROBE_MEMORY_MODULES, table.concat(parts, ", ")) end
    local nq, np = 0, 0
    if ns.Quests and ns.Quests.Db and ns.Quests.Db.Stats then nq, np = ns.Quests.Db.Stats() end
    local grid = ns.TravelNav and ns.TravelNav.Stats and ns.TravelNav.Stats() or "-"
    ns.Print(L.PROBE_MEMORY_CACHES, nq, np, grid)
end

---------------------------------------------------------------------------
-- /mmir sonde processeur (1.7.0) : pendant MEASURE_SECS secondes, le temps de
-- chaque morceau de l'addon qui tourne souvent (ns.MeterScript : « Tick » ses
-- OnUpdate, « Event » ses événements du jeu ; « Job » les longs travaux ; un
-- nom d'avis et un fichier : un écouteur de ns.Fire). Puis le total, par
-- seconde, et les plus gros. Le chiffre du jeu en plus, s'il le donne.
---------------------------------------------------------------------------
local MEASURE_SECS, MEASURE_MOST = 60, 10
local measuring = false

local function SnapSpans()
    local t = {}
    for name, s in pairs(ns.spans) do t[name] = { s.total or 0, s.n, s.top or 0 } end
    return t
end

-- (les recherches de chemin à pied, par qui les lance : Travel/Nav.lua)
local function SnapSearches()
    local t = {}
    local Nav = ns.TravelNav
    for who, s in pairs(Nav and Nav.searches or {}) do
        local ends = {}
        for how, n in pairs(s.ends) do ends[how] = n end
        t[who] = { n = s.n, ms = s.ms, nodes = s.nodes, ends = ends }
    end
    return t
end

-- « Guide.lua:620 3x 812 ms 95000 (ok 2, toofar 1) ; ... » : celles de la mesure
local function SearchLine(before)
    local list = {}
    for who, a in pairs(SnapSearches()) do
        local b = before[who] or { n = 0, ms = 0, nodes = 0, ends = {} }
        if a.n > b.n then
            local ends = {}
            for how, n in pairs(a.ends) do
                local d = n - (b.ends[how] or 0)
                if d > 0 then ends[#ends + 1] = how .. " " .. d end
            end
            table.sort(ends)
            list[#list + 1] = { a.ms - b.ms, ("%s %dx %.0f ms %d (%s)"):format(who, a.n - b.n, a.ms - b.ms,
                a.nodes - b.nodes, table.concat(ends, ", ")) }
        end
    end
    table.sort(list, function(x, y) return x[1] > y[1] end)
    local parts = {}
    for i, e in ipairs(list) do parts[i] = e[2] end
    return #parts > 0 and table.concat(parts, " ; ") or nil
end

-- (le chiffre du jeu, C_AddOnProfiler, s'il existe sur ce client : ms par image)
local function GameMeasure()
    local P, E = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if not (P and P.GetAddOnMetric and E) then return end
    local function Get(metric)
        if not metric then return end
        local ok, v = pcall(P.GetAddOnMetric, "MyMapIsRich", metric)
        return ok and type(v) == "number" and v or nil
    end
    local avg, peak = Get(E.RecentAverageTime), Get(E.PeakTime)
    if avg then return ("%.2f"):format(avg), peak and ("%.1f"):format(peak) or "-" end
end

function Diag.ProbeCpu()
    if measuring then
        ns.Print(L.PROBE_CPU_BUSY)
        return
    end
    measuring = true
    local before, t0, searchesBefore = SnapSpans(), GetTime(), SnapSearches()
    ns.metering = true
    ns.Print(L.PROBE_CPU_START, MEASURE_SECS)
    C_Timer.After(MEASURE_SECS, function()
        ns.metering, measuring = false, false
        local secs = math.max(1, GetTime() - t0)
        local list, total = {}, 0
        for name, a in pairs(SnapSpans()) do
            local b = before[name] or { 0, 0, 0 }
            local ms, n = a[1] - b[1], a[2] - b[2]
            total = total + (a[3] - b[3])
            if n > 0 and ms > 0 then list[#list + 1] = { name, ms, n } end
        end
        table.sort(list, function(x, y) return x[2] > y[2] end)
        local parts = {}
        for i = 1, math.min(MEASURE_MOST, #list) do
            parts[i] = ("%s %.0f (%dx)"):format(list[i][1], list[i][2], list[i][3])
        end
        ns.Print(L.PROBE_CPU_RESULT, secs, ("%.0f"):format(total), ("%.1f"):format(total / secs),
            #parts > 0 and table.concat(parts, " ; ") or "-")
        local searches = SearchLine(searchesBefore)
        if searches then ns.Print(L.PROBE_CPU_SEARCHES, searches) end
        local avg, peak = GameMeasure()
        if avg then ns.Print(L.PROBE_CPU_GAME, avg, peak) end
    end)
end

---------------------------------------------------------------------------
-- /mmir sonde carte : les coordonnées de My Map Is Rich (Map/Coords.lua)
-- comparées à celles du dessin de la carte (Map/Art.lua), sur toutes les
-- cartes du jeu et sur chaque maître de vol. Un écart : l'un des deux se trompe
---------------------------------------------------------------------------
local GAP = 1e-6          -- (plus petit : le même point)

function Diag.ProbeCoords()
    local S = ns.Map.ArtTable()
    if not (S and S.Rect and S.FromYards) then
        ns.Print(L.PROBE_NO_OLD)
        return
    end
    local K = ns.Map.Coords
    local ok, maps = pcall(C_Map.GetMapChildrenInfo, K.World(), nil, true)
    if not ok or type(maps) ~= "table" then maps = {} end
    local n, bad, worst, first = 0, 0, 0, nil
    local function Gap(a, b)
        if a == nil and b == nil then return 0 end
        if a == nil or b == nil then return 1 end
        return math.abs(a - b)
    end
    for _, info in ipairs(maps) do
        local id = info.mapID
        local l1, r1, t1, b1 = K.Rect(id)
        local l2, r2, t2, b2 = S.Rect(id)
        local g = math.max(Gap(l1, l2), Gap(r1, r2), Gap(t1, t2), Gap(b1, b2))
        if l1 and l2 then
            -- (les cartes sous le milieu de la carte, du monde à la plus petite)
            local cu, cv = (l1 + r1) / 2, (t1 + b1) / 2
            local c1, c2 = K.ChainAt(cu, cv), S.ChainAt(cu, cv)
            if #c1 ~= #c2 or c1[#c1] ~= c2[#c2] then g = math.max(g, 1) end
        end
        n = n + 1
        if g > GAP then
            bad = bad + 1
            first = first or id
        end
        worst = math.max(worst, g)
    end
    ns.Print(L.PROBE_COORDS, n, bad, worst, first and tostring(first) or "-")
    -- (les yards : chaque maître de vol, et le retour en yards)
    local flights = ns.Map.Data.Flights()
    local pts, badY, worstY = 0, 0, 0
    for _, node in pairs(flights and flights.nodes or {}) do
        if type(node) == "table" and node[3] and node[4] then
            local u1, v1 = K.FromYards(node[2], node[3], node[4])
            local u2, v2 = S.FromYards(node[2], node[3], node[4])
            local g = math.max(Gap(u1, u2), Gap(v1, v2))
            if u1 then
                local x, y = K.ToYards(node[2], u1, v1)
                if x then g = math.max(g, math.abs(x - node[3]) / 1e4, math.abs(y - node[4]) / 1e4) end
            end
            pts = pts + 1
            if g > GAP then badY = badY + 1 end
            worstY = math.max(worstY, g)
        end
    end
    ns.Print(L.PROBE_YARDS, pts, badY, worstY)
end

---------------------------------------------------------------------------
-- /mmir sonde terrain : le terrain de la case où tu es, tel que la grille de
-- marche le lit (Travel/Nav.lua : Nav.Terrain), et ce qu'un yard y coûte dans
-- chaque style de marche ; pour régler les pentes et l'intérieur
-- (tools/nav/build_nav.py)
---------------------------------------------------------------------------
local GROUND = { [0] = "TRAVEL_GROUND_NORMAL", [2] = "TRAVEL_GROUND_GENTLE", [3] = "TRAVEL_GROUND_STEEP",
    [4] = "TRAVEL_GROUND_INDOOR", [5] = "TRAVEL_GROUND_CITY" }

function Diag.ProbeTerrain()
    local Pl, Nav = ns.TravelPlanner, ns.TravelNav
    local here = Pl and Pl.PlayerPoint()
    local cell = here and Nav and Nav.Available() and Nav.Terrain(here.cont, here.x, here.y)
    if not cell or #cell == 0 then
        ns.Print(L.PROBE_TERRAIN_NONE)
        return
    end
    ns.Print(L.PROBE_TERRAIN_HEAD, cell.gx, cell.gy)
    for _, s in ipairs(cell) do
        local what = s.kind == 2 and L.TRAVEL_GROUND_WATER or L[GROUND[s.class] or "TRAVEL_GROUND_NORMAL"]
        if s.road then what = L.PROBE_TERRAIN_ROAD:format(what) end
        -- (une autre surface de la case au-dessus : une grotte, le dessous d'un pont)
        if s.covered then what = L.PROBE_TERRAIN_COVERED:format(what) end
        -- (le prix d'un yard : la route compte hors de l'intérieur, l'eau à part)
        local prices = {}
        for i, name in ipairs(Nav.STYLE_ORDER) do
            local mult = Nav.STYLES[name].mult
            local class = s.class
            if s.road and class < 4 then class = 1 end
            prices[i] = s.kind == 2 and 3 or (mult[class] or 1)
        end
        ns.Print(L.PROBE_TERRAIN_LINE, s.layer, what, prices[1], prices[2], prices[3])
    end
end

---------------------------------------------------------------------------
-- /mmir carte temps etapes (2.7.1) : la première vue montrée couche par
-- couche, pour savoir laquelle fige l'image. À la prochaine ouverture (le
-- drapeau est gardé : la première après avoir relancé le jeu), le dessin et
-- les cadres de la vue sont cachés avant sa première image, puis chacun
-- revient seul, quelques images après le précédent ; l'image la plus longue
-- qui suit est notée. Rangé dans MyMapIsRichPlusDB.openTimes.stages, une
-- ligne par étape : « nom | image la plus longue | total | images » (ms).
-- Le nom : « vue » (rien du dessin), « dessin » (ses propres textures : la
-- mer, le fond), c = une couche du dessin (son rang, dans l'ordre de leur
-- création : Map/Art.lua), s = un enfant de la couche, k = un autre cadre du
-- canevas, v = un autre cadre de la vue ; puis n son niveau, e ses enfants,
-- r ses régions. Un cadre qui a un script OnShow ou OnHide n'est pas caché :
-- il compte dans « vue »
---------------------------------------------------------------------------
local stages = { quiet = 1, top = 10, sub = 5, keep = 20 }

local function ShownKids(frame, skip)
    local out = {}
    for i, kid in ipairs({ frame:GetChildren() }) do
        if kid ~= skip and kid:IsShown() and not kid:GetScript("OnShow") and not kid:GetScript("OnHide") then
            out[#out + 1] = { kid, i }
        end
    end
    return out
end

local function StageName(prefix, i, f)
    return ("%s%d n%d e%d r%d"):format(prefix, i, f:GetFrameLevel() or 0, f:GetNumChildren() or 0, f:GetNumRegions() or 0)
end

-- (la fin, ou la carte fermée en route : tout ce qui est encore caché revient)
local function StagesEnd(stopped)
    local run = stages.run
    if not run then return end
    stages.run = nil
    for i = run.at + 1, #run.steps do run.steps[i].frame:Show() end
    if stages.driver then stages.driver:Hide() end
    if stopped then
        ns.Print(L.VIEW_STAGES_STOPPED)
        return
    end
    local kept, worst = {}, nil
    for _, rec in ipairs(run.out) do
        if rec[5] or rec[2] >= stages.keep then
            kept[#kept + 1] = ("%s | %.0f | %.0f | %d"):format(rec[1], rec[2], rec[3], rec[4])
        end
        if not worst or rec[2] > worst[2] then worst = rec end
    end
    if ns.db then
        local saved = type(ns.db.openTimes) == "table" and ns.db.openTimes or {}
        saved.stages, saved.stagesN = kept, #run.out
        ns.db.openTimes = saved
    end
    ns.Print(L.VIEW_STAGES_DONE, #run.out, ("%.0f"):format(worst and worst[2] or 0), worst and worst[1] or "-")
end

local function StagesTick(self, elapsed)
    local run = stages.run
    if not run then
        self:Hide()
        return
    end
    local step, rec = run.steps[run.at], run.rec
    local ms = elapsed * 1000
    rec[3], rec[4] = rec[3] + ms, rec[4] + 1
    if ms > rec[2] then rec[2] = ms end
    -- (l'étape dure son temps, ou ses images : l'image qui paie un cadre montré est comptée deux images après)
    if step.secs then
        if GetTime() - run.t0 < step.secs then return end
    elseif rec[4] < step.n then
        return
    end
    run.at = run.at + 1
    local nxt = run.steps[run.at]
    if not nxt then return StagesEnd() end
    nxt.frame:Show()
    run.rec = { nxt.name, 0, 0, 0, nxt.top }
    run.out[#run.out + 1] = run.rec
end

-- (appelé par la vue, sa première vue posée, avant sa première image : Map/View.lua)
local function StagesBegin()
    if stages.run or not (ns.db and ns.db.openStages) then return end
    local view, art = ns.Map.View.Frame(), ns.Map.Art.Root()
    if not (view and art and view:IsVisible()) then return end
    ns.db.openStages = nil
    local canvas = art:GetParent()
    local steps = { { name = "vue", secs = stages.quiet } }
    steps[#steps + 1] = { name = StageName("dessin", 0, art), frame = art, n = stages.top, top = true }
    for _, l in ipairs(ShownKids(art)) do
        local layer, i = l[1], l[2]
        steps[#steps + 1] = { name = StageName("c", i, layer), frame = layer, n = stages.top, top = true }
        for _, k in ipairs(ShownKids(layer)) do
            steps[#steps + 1] = { name = StageName("c" .. i .. " s", k[2], k[1]), frame = k[1], n = stages.sub }
        end
    end
    if canvas and canvas ~= view then
        for _, k in ipairs(ShownKids(canvas, art)) do
            steps[#steps + 1] = { name = StageName("k", k[2], k[1]), frame = k[1], n = stages.top, top = true }
        end
    end
    for _, k in ipairs(ShownKids(view, canvas)) do
        steps[#steps + 1] = { name = StageName("v", k[2], k[1]), frame = k[1], n = stages.top, top = true }
    end
    for i = 2, #steps do steps[i].frame:Hide() end
    local rec = { "vue", 0, 0, 0, true }
    stages.run = { steps = steps, at = 1, out = { rec }, rec = rec, t0 = GetTime() }
    if ns.OpenTag then ns.OpenTag("stages", #steps) end
    if not stages.driver then
        stages.driver = CreateFrame("Frame")
        stages.driver:SetScript("OnUpdate", StagesTick)
    end
    stages.driver:Show()
    ns.Print(L.VIEW_STAGES_RUN)
end

ns.On("MAP_SHOW", function()
    if ns.db and ns.db.openStages and ns.Map.View then ns.Map.View.FirstApplied = StagesBegin end
end)
ns.On("MAP_HIDE", function() StagesEnd(true) end)

function Diag.OpenStages()
    if not ns.db then return end
    if ns.db.openStages then
        ns.db.openStages = nil
        ns.Print(L.VIEW_STAGES_OFF)
    else
        ns.db.openStages = true
        ns.Print(L.VIEW_STAGES_ARMED)
    end
end
