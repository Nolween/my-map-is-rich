-- L'objectif « Donjon » (1.15.0, maquettes « Donjon », « Carte-Objectifs »,
-- « Suivi ») : préparer un donjon choisi. Dans le cœur : il marche le module
-- Guide décoché (les donjons et leurs quêtes : Goals/DungeonData.lua).
--   le donjon choisi   ns.char.goalDungeon (le mapID de son instance), dans
--                      l'écran Donjon (MyMapIsRich_Dungeons/DungeonScreen.lua) par « Préparer ce
--                      donjon » ou « Tout ajouter au chemin »
--   ses étapes         dans l'ordre de la maquette : la chaîne d'abord (les
--                      quêtes à faire avant une quête du donjon), puis les
--                      quêtes à prendre, puis l'entrée. Le chemin (Path/Path.lua)
--                      les suit après tes étapes ; elles se refont quand le
--                      journal change
--   juste l'entrée     (2.8.1) DG.Direct / DG.SetDirect, gardé par donjon
--                      (ns.char.dungeonDirect) : une seule étape, l'entrée ;
--                      les quêtes ne comptent plus avant d'entrer
--   avant d'entrer     DG.Ready(d, entrance) : le niveau conseillé, la chaîne,
--                      les quêtes à prendre, le groupe de 5, et l'entrée pour
--                      le panneau et le suivi (1.15.1) ; « 2 sur 6 prêts »
--   le temps           DG.Remaining() : de toi d'étape en étape jusqu'à l'entrée,
--                      à vol d'oiseau avec le détour (DungeonData.lua, D.Secs)
-- Rien n'est pris ni rendu à ta place ; l'addon ne monte pas ton groupe.
local _, root = ...
local ns = root.Plus
local L = ns.L

local DG = {}
ns.DungeonGoal = DG

local COLOR = { 0.75, 0.54, 1 }          -- #c08aff, la couleur de l'objectif Donjon (maquette « Carte-Objectifs »)
local MAX_STEPS = 25
local AT_ENTRANCE = 120                  -- yd : « tu y es »
local cache                              -- (les étapes, gardées jusqu'à ce qui les change)

local function D() return ns.DungeonPlan end

-- Le donjon choisi, ou nil
function DG.Chosen()
    local id = ns.char and ns.char.goalDungeon
    return id and D() and D().Find(id) or nil
end

-- « Juste l'entrée » (2.8.1) : ce donjon se suit sans sa chaîne ni ses
-- quêtes à prendre ; le choix est gardé par donjon (ns.char.dungeonDirect)
function DG.Direct(d)
    local id = d and d.mapID
    return id ~= nil and ns.char ~= nil and ns.char.dungeonDirect ~= nil and ns.char.dungeonDirect[id] == true
end

local function StoreDirect(mapID, on)
    if not (ns.char and mapID) then return end
    ns.char.dungeonDirect = ns.char.dungeonDirect or {}
    ns.char.dungeonDirect[mapID] = on and true or nil
end

-- Choisir un donjon (et, s'il le faut, en faire l'objectif) ; direct (non
-- nil) : avec ses quêtes (false) ou juste l'entrée (true)
function DG.Choose(mapID, makeGoal, direct)
    if not ns.char then return end
    ns.char.goalDungeon = mapID
    ns.char.dungeonSkip = {}
    if direct ~= nil then StoreDirect(mapID, direct) end
    cache = nil
    if makeGoal and ns.Goals and ns.Goals.Active() ~= "dungeon" then
        ns.Goals.Set("dungeon")
    elseif ns.Goals then
        -- (déjà l'objectif, un autre donjon suivi exprès : un chemin vidé se
        -- remplit, comme quand on suit un autre objectif, 2.7.2)
        if makeGoal and ns.Goals.Emptied and ns.Goals.Emptied() then ns.Goals.Empty(false) end
        ns.Goals.Changed()
        -- (choisir, c'est partir : comme un nouvel objectif, Path/Path.lua)
        if makeGoal and ns.Path then ns.Path.Drive() end
    end
    ns.Fire("DUNGEON_GOAL", mapID)
end

-- Le point du donneur d'une quête (le plus proche de toi)
local function GiverPoint(e)
    local DN = ns.Dungeons
    return DN and DN.GiverPoint and DN.GiverPoint(e) or nil
end

local function Skipped(key) return ns.char and ns.char.dungeonSkip and ns.char.dungeonSkip[key] end

-- Une étape : { kind, label, point, index, quests, key, giver (le nom du PNJ),
-- quest (le titre de sa quête) }
local function Step(kind, label, point, quests, key)
    return { kind = kind, label = label, point = point, quests = quests, key = key }
end

local function GiverName(id)
    local Db = ns.Quests.Db
    return id and Db.Name and Db.Name(id) or nil
end

local function Forget() cache = nil end

-- Les étapes du donjon choisi : la chaîne, les quêtes à prendre, l'entrée
function DG.Steps()
    if cache then return cache end
    local out = {}
    local d = DG.Chosen()
    local Db = ns.Quests.Db
    if d and D() then
        -- (juste l'entrée : ni la chaîne ni les quêtes à prendre)
        local list = DG.Direct(d) and {} or D().Quests(d).list
        local seen = {}
        -- (la chaîne : les quêtes à faire avant une quête du donjon qu'on n'a pas encore)
        for _, e in ipairs(list) do
            if e.status == "lock" then
                local road = D().Road(e.id)
                if road.status == "lock" and not road.item then
                    for _, x in ipairs(road.quests) do
                        if not x.inLog and not seen[x.id] and not Skipped(x.id) then
                            seen[x.id] = true
                            local q = Db.Quest(x.id)
                            local giver = q and q.starts and q.starts[1]
                            local point = giver and GiverPoint({ giver = giver })
                            if point then
                                local st = Step("take", L.GUIDE_STEP_TAKE .. ns.SEP .. Db.Title(x.id), point, { x.id }, x.id)
                                st.giver, st.quest, st.chain = GiverName(giver), Db.Title(x.id), e.name
                                out[#out + 1] = st
                            end
                        end
                    end
                end
            end
        end
        -- (les quêtes du donjon à prendre)
        for _, e in ipairs(list) do
            if e.status == "offer" and not seen[e.id] and not Skipped(e.id) then
                seen[e.id] = true
                local point = GiverPoint(e)
                if point then
                    local st = Step("take", L.GUIDE_STEP_TAKE .. ns.SEP .. e.name, point, { e.id }, e.id)
                    st.giver, st.quest = GiverName(e.giver), e.name
                    out[#out + 1] = st
                end
            end
        end
        -- (puis l'entrée)
        local _, _, entrance = D().Entrance(d)
        if entrance and not Skipped("entrance") then
            local st = Step("go", L.GUIDE_STEP_GO .. ns.SEP .. d.name, entrance, nil, "entrance")
            st.entrance = true
            out[#out + 1] = st
        end
    end
    for i, st in ipairs(out) do
        if i > MAX_STEPS then out[i] = nil else st.index, st.current = i, i == 1 end
    end
    cache = out
    return out
end

-- Tu es à l'entrée du donjon, ou dedans
function DG.AtEntrance(d)
    if not d then return false end
    local DN = ns.Dungeons
    if DN and DN.Inside and DN.Inside(d.inst) then return true end
    local _, _, p = D().Entrance(d)
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    return p ~= nil and here ~= nil and here.cont == p.cont
        and math.sqrt((here.x - p.x) ^ 2 + (here.y - p.y) ^ 2) <= AT_ENTRANCE
end

-- Avant d'entrer : { { ok, text, state, kind }, ... }, le nombre de prêts ;
-- entrance : l'entrée en dernier (le panneau, le suivi, l'état)
function DG.Ready(d, entrance)
    d = d or DG.Chosen()
    local out = {}
    if not (d and D()) then return out, 0 end
    local level = UnitLevel("player") or 1
    local lo = d.lo or level
    out[#out + 1] = { kind = "level", ok = level >= lo, text = L.DG_PRE_LEVEL:format(lo),
        state = level >= lo and L.DG_STATE_OK or L.DG_STATE_LEVEL:format(level) }
    -- (juste l'entrée : les quêtes ne comptent pas)
    local list = DG.Direct(d) and {} or D().Quests(d).list
    for _, e in ipairs(list) do
        if e.status == "lock" then
            local road = D().Road(e.id)
            if road.status == "lock" and #road.quests > 0 then
                out[#out + 1] = { kind = "chain", id = e.id, ok = false, text = L.DG_PRE_CHAIN:format(e.name),
                    state = L.DG_STATE_STEPS:format(#road.quests) }
            end
        elseif e.status == "offer" then
            out[#out + 1] = { kind = "take", id = e.id, ok = false, text = L.DG_PRE_TAKE:format(e.name), state = L.DG_STATE_TODO }
        elseif e.status == "log" then
            out[#out + 1] = { kind = "take", id = e.id, ok = true, text = L.DG_PRE_TAKE:format(e.name), state = L.DG_STATE_TAKEN }
        end
    end
    local n = (IsInGroup and IsInGroup() and GetNumGroupMembers and GetNumGroupMembers()) or 1
    out[#out + 1] = { kind = "group", ok = n >= 5, text = L.DG_PRE_GROUP, state = n >= 5 and L.DG_STATE_FULL or L.DG_STATE_GROUP:format(n) }
    if entrance then
        local secs, zone = D().Away(d)
        local here = DG.AtEntrance(d)
        local text = zone and L.DG_PRE_ENTRANCE:format(zone) or L.DG_PRE_ENTRANCE_ANY
        local state = here and L.DG_STATE_HERE or (secs and ns.RouteHud and ns.RouteHud.Duration(secs)) or ""
        out[#out + 1] = { kind = "entrance", ok = here, text = text, state = state }
    end
    local ready = 0
    for _, p in ipairs(out) do if p.ok then ready = ready + 1 end end
    return out, ready
end

-- Le temps qui reste : de toi d'étape en étape jusqu'à l'entrée (s), ou nil
function DG.Remaining()
    local steps = DG.Steps()
    if #steps == 0 or not D().Secs then return nil end
    local at = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local secs = 0
    for _, st in ipairs(steps) do
        if st.point then
            if at then secs = secs + D().Secs(at, st.point) end
            at = st.point
        end
    end
    return secs
end

-- Avec ses quêtes, ou juste l'entrée (le bouton de la barre d'action de l'écran Donjon)
function DG.SetDirect(mapID, on)
    StoreDirect(mapID, on)
    Forget()
    if ns.Goals then ns.Goals.Changed() end
    ns.Fire("DUNGEON_GOAL", mapID)
end

-- Passer une étape (View dans le panneau) : mise de côté pour ce donjon
function DG.SkipKey(key)
    if not (key and ns.char) then return end
    ns.char.dungeonSkip = ns.char.dungeonSkip or {}
    ns.char.dungeonSkip[key] = true
    Forget()
    if ns.Goals then ns.Goals.Changed() end
end

-- Le fournisseur (Goals/Goals.lua)
local Provider = {
    label = "GOAL_DUNGEON",
    color = COLOR,
    glyph = "diamond",
    Available = function() return ns.DungeonPlan ~= nil end,
    Steps = function() return DG.Steps() end,
    Current = function() return DG.Steps()[1] end,
    -- (passer l'étape en cours : elle est mise de côté pour ce donjon)
    Skip = function()
        local st = DG.Steps()[1]
        if st then DG.SkipKey(st.key) end
    end,
    Remaining = function() return DG.Remaining() end,
    Place = function()
        local n = #DG.Steps()
        if n > 0 then return 1, n end
    end,
    Title = function()
        local d = DG.Chosen()
        return d and L.DG_TITLE:format(d.name) or L.DG_CHOOSE
    end,
    -- (2.3.5 : fini quand tout est prêt, l'entrée comprise)
    Done = function()
        local d = DG.Chosen()
        if not d then return false end
        local list, ready = DG.Ready(d, true)
        return #list > 0 and ready >= #list
    end,
    Status = function()
        local d = DG.Chosen()
        if not d then return L.DG_ST_NONE end
        local list, ready = DG.Ready(d, true)
        return L.DG_ST:format(d.name, ready, #list)
    end,
    OpenSettings = function()
        if ns.DungeonScreen then ns.DungeonScreen.Open() else error("no screen") end
    end,
}

ns.Goals.Register("dungeon", Provider)

-- (le journal, ton niveau, ton groupe changent : les étapes se refont)
local function Changed()
    Forget()
    if ns.Goals and ns.Goals.Active() == "dungeon" then ns.Goals.Changed() end
end
ns.On("QUESTS_CHANGED", function(sigChanged)
    if sigChanged == false then return end
    Changed()
end)
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEVEL_UP", "GROUP_ROSTER_UPDATE" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", Changed)
ns.On("DUNGEON_GOAL", Forget)
