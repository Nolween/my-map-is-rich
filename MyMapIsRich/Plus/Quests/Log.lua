-- Ton journal de quêtes, lu une fois pour tout l'addon (la liste des quêtes,
-- UI/QuestPanel.lua, et les marqueurs, Layers/QuestMarks.lua), et relié à la
-- base des quêtes (Quests/Db.lua) :
--   Log.NumEntries(), Log.InfoAt(i)     les lignes du journal (l'API moderne, sinon celle de Classic)
--   Log.Objectives(questID, index)      ses objectifs : { text, finished, type, have, need }
--   Log.Quests()                        les quêtes du journal : questID -> { id, index, title, level, complete }
--   Log.Count(), Log.Max()              (3.2.0) combien il y en a, le maximum du jeu (ou nil) ;
--   Log.CountText()                     « 23 / 25 », en or près du maximum, en rouge plein
--   Log.Goals(questID)                  ses objectifs reliés à la base : chacun avec refs (les PNJ > 0
--                                       et objets < 0 à viser), item (l'objet à trouver) ou explore
--                                       (un lieu à explorer)
--   Log.Done(questID)                   la quête est-elle déjà faite (rendue) ? (3.3.2 : une
--                                       répétable, rendue au moins une fois : ns.char.repeatsDone)
--   Log.DoneEpoch()                     (2.6.1) un nombre qui change quand la liste des quêtes
--                                       faites change (arrivée après la connexion, une quête rendue)
--   Log.IsWatched(questID, index)       la quête est-elle suivie (la liste de suivi du jeu) ?
--   Log.Focus(questID), Log.Unfocus     la quête mise en avant pour le jeu (C_SuperTrack), ou plus
-- Un objectif du jeu se relie d'abord par le nom (son texte, dans ta langue,
-- dit celui du monstre ou de l'objet), sinon dans l'ordre de la base, par sorte.
-- Le journal change par rafales : « QUESTS_CHANGED » (ns.Fire) une fois la
-- rafale passée, avec vrai si sa signature a changé (Log.Sig : plus bas) ;
-- faux, seuls des compteurs d'objectifs ont bougé.
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info

ns.Quests = ns.Quests or {}
local Log = {}
ns.Quests.Log = Log

local Db = ns.Quests.Db

local EVERY = 0.5               -- s : une rafale de mises à jour, un seul changement

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local results = { pcall(fn, ...) }
    if not results[1] then return end
    return unpack(results, 2)
end

---------------------------------------------------------------------------
-- Le journal du jeu
---------------------------------------------------------------------------
function Log.NumEntries()
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        return Plain(Call(C_QuestLog.GetNumQuestLogEntries)) or 0
    end
    return Plain(Call(_G.GetNumQuestLogEntries)) or 0
end

function Log.InfoAt(i)
    if C_QuestLog and C_QuestLog.GetInfo then
        local info = Call(C_QuestLog.GetInfo, i)
        if type(info) == "table" then
            return { title = Plain(info.title), level = Plain(info.level), isHeader = Plain(info.isHeader),
                questID = Plain(info.questID), complete = Plain(info.isComplete), isHidden = Plain(info.isHidden) }
        end
    end
    local title, level, _, isHeader, _, complete, _, questID = Call(_G.GetQuestLogTitle, i)
    if title then
        return { title = Plain(title), level = Plain(level), isHeader = Plain(isHeader), questID = Plain(questID),
            complete = Plain(complete) }
    end
end

-- Les objectifs d'une quête du journal (index : sa ligne, pour l'API de Classic)
function Log.Objectives(questID, index)
    local out = {}
    if C_QuestLog and C_QuestLog.GetQuestObjectives and questID then
        local objs = Call(C_QuestLog.GetQuestObjectives, questID)
        for _, o in ipairs(type(objs) == "table" and objs or {}) do
            local text = Plain(o.text)
            if type(text) == "string" and text ~= "" then
                out[#out + 1] = { text = text, finished = Plain(o.finished) and true or false, type = Plain(o.type),
                    have = Plain(o.numFulfilled), need = Plain(o.numRequired) }
            end
        end
    end
    if #out == 0 and index and _G.GetNumQuestLeaderBoards then
        local n = Plain(Call(_G.GetNumQuestLeaderBoards, index)) or 0
        for j = 1, n do
            local text, kind, done = Call(_G.GetQuestLogLeaderBoard, j, index)
            text = Plain(text)
            if type(text) == "string" and text ~= "" then
                out[#out + 1] = { text = text, finished = Plain(done) and true or false, type = Plain(kind) }
            end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Les quêtes du journal, gardées jusqu'au prochain changement
---------------------------------------------------------------------------
local cache, goals = nil, {}

-- (un nom dans le texte d'un objectif, sans tenir compte de la casse)
local function Says(text, name)
    return type(name) == "string" and name ~= "" and text:lower():find(name:lower(), 1, true) ~= nil
end

local function ItemName(itemID)
    local name = GetItemInfo and GetItemInfo(itemID)
    if not name and C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(itemID) end
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
    return Plain(name)
end

-- Relier les objectifs du jeu à ceux de la base : d'abord par le nom (le texte du
-- jeu dit le nom du monstre, de l'objet), sinon dans l'ordre, par sorte
local function Link(g, base)
    local usedGoal, usedItem = {}, {}
    local function Take(list, used, match, want)
        for i, v in ipairs(list) do
            if not used[i] and match(v) then
                used[i] = true
                return v
            end
        end
        for i, v in ipairs(list) do
            if not used[i] and (not want or want(v)) then
                used[i] = true
                return v
            end
        end
    end
    -- (d'abord ceux qu'on reconnaît à leur nom, pour que l'ordre ne serve qu'aux autres)
    for pass = 1, 2 do
        for _, o in ipairs(g) do
            if o.type == "item" and not o.item then
                local it = pass == 1 and Take(base.items, usedItem, function(id) return Says(o.text, ItemName(id)) end, function() return false end)
                    or pass == 2 and Take(base.items, usedItem, function() return false end)
                if it then o.item = it end
            elseif (o.type == "monster" or o.type == "object") and not o.refs then
                local object = o.type == "object"
                local function Named(goal)
                    for _, ref in ipairs(goal) do
                        if Says(o.text, Db.Name(ref)) then return true end
                    end
                end
                local goal = pass == 1 and Take(base.goals, usedGoal, Named, function() return false end)
                    or pass == 2 and Take(base.goals, usedGoal, function(gl) return (gl[1] < 0) == object end)
                if goal then o.refs = goal end
            elseif o.type == "event" and pass == 1 then
                o.explore = true
            end
        end
    end
end

function Log.Quests()
    if cache then return cache end
    cache = {}
    for i = 1, Log.NumEntries() do
        local info = Log.InfoAt(i)
        -- (pas les quêtes cachées du journal : des marques que le jeu tient pour lui)
        if info and not info.isHeader and not info.isHidden and info.questID then
            local complete = info.complete == 1 or info.complete == true
            if info.complete == nil and C_QuestLog and C_QuestLog.IsComplete then
                complete = Plain(Call(C_QuestLog.IsComplete, info.questID)) and true or false
            end
            cache[info.questID] = { id = info.questID, index = i, title = info.title, level = info.level,
                complete = complete }
        end
    end
    return cache
end

-- (3.2.0) Combien de quêtes au journal, et le maximum que le jeu accepte (nil
-- s'il ne le dit pas) ; « 23 / 25 » pour l'afficher partout : en or à
-- ALMOST places du maximum, en rouge plein
local ALMOST = 2
Log.ALMOST = ALMOST

function Log.Count()
    local n = 0
    for _ in pairs(Log.Quests()) do n = n + 1 end
    return n
end

function Log.Max()
    if C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept then
        local n = Plain(Call(C_QuestLog.GetMaxNumQuestsCanAccept))
        if type(n) == "number" and n > 0 then return n end
    end
    return tonumber(_G.MAX_QUESTLOG_QUESTS) or nil
end

function Log.CountText()
    local n, max = Log.Count(), Log.Max()
    if not max then return tostring(n) end
    local text = ns.L.QUESTS_COUNT:format(n, max)
    local UI = ns.UI
    if not UI then return text end
    if n >= max then return UI.Hex("bad") .. text .. "|r" end
    if n >= max - ALMOST then return UI.Hex("gold") .. text .. "|r" end
    return text
end

-- Les objectifs d'une quête reliés à la base : { text, finished, type, have, need, refs | item }
function Log.Goals(questID)
    local g = goals[questID]
    if g then return g end
    local q = Log.Quests()[questID]
    g = Log.Objectives(questID, q and q.index)
    local base = Db.Quest(questID)
    if base then Link(g, base) end
    goals[questID] = g
    return g
end

---------------------------------------------------------------------------
-- La quête mise en avant (celle du jeu : sa flèche, son icône dorée, et ce
-- que suivent WaypointUI et les autres). Depuis la 1.7.1, « Suivre » la met
-- aussi en avant (UI/QuestPanel.lua), comme un clic sur son icône de la carte
---------------------------------------------------------------------------
-- Une quête suivie (la liste de suivi du jeu) : vrai, faux, ou nil si le jeu
-- ne sait pas le dire. Forever (son client moderne) le dit par le type de
-- suivi, 0 compris (« automatique ») : en premier, comme Questie et
-- EllesmereUI. Pas d'abord le global IsQuestWatched : Forever ne l'a pas, et
-- Questie en pose un à lui, qui dit son propre suivi (1.7.2 : « Suivre » ne
-- se voyait pas dans les quêtes suivies)
function Log.IsWatched(questID, index)
    if questID and C_QuestLog and C_QuestLog.GetQuestWatchType then
        local ok, kind = pcall(C_QuestLog.GetQuestWatchType, questID)
        if ok and not (issecretvalue and issecretvalue(kind)) then return kind ~= nil end
    end
    if questID and C_QuestLog and C_QuestLog.IsQuestWatched then
        local ok, yes = pcall(C_QuestLog.IsQuestWatched, questID)
        if ok then return Plain(yes) and true or false end
    end
    local legacy = _G.IsQuestWatched
    if type(legacy) == "function" and index then
        local ok, yes = pcall(legacy, index)
        if ok then return Plain(yes) and true or false end
    end
    return nil
end

-- Suivie (si elle ne l'est pas encore) et mise en avant
function Log.Focus(questID)
    if not (questID and C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID) then return end
    if C_QuestLog and C_QuestLog.AddQuestWatch and not Log.IsWatched(questID) then
        Call(C_QuestLog.AddQuestWatch, questID)
    end
    Call(C_SuperTrack.SetSuperTrackedQuestID, questID)
end

-- Plus en avant, si c'était elle
function Log.Unfocus(questID)
    if not (questID and C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.SetSuperTrackedQuestID) then
        return
    end
    if Plain(Call(C_SuperTrack.GetSuperTrackedQuestID)) == questID then
        Call(C_SuperTrack.SetSuperTrackedQuestID, 0)
    end
end

---------------------------------------------------------------------------
-- Les quêtes faites
---------------------------------------------------------------------------
local done = nil
local turnedIn = {}             -- (les quêtes rendues pendant la partie, avant que le jeu les compte faites)

-- (3.3.2, demandé par le joueur) Les quêtes répétables rendues au moins une
-- fois, par personnage : le jeu ne les compte en général pas faites, et le
-- Guide ne doit plus y renvoyer (refaite, une répétable ne vaut plus le coup)
local function Repeats()
    local char = ns.char
    if not char then return end
    char.repeatsDone = char.repeatsDone or {}
    return char.repeatsDone
end

-- Combien de quêtes le jeu compte faites (sa liste ; nil : il ne la donne pas
-- encore). À la connexion, elle arrive après les premiers calculs : quand ce
-- nombre change, la signature change aussi (2.5.0), et les écrans qui gardent
-- leurs listes (l'objectif Donjon, les « ! », le Guide) les refont.
-- Rend aussi la liste elle-même (all, ou legacy : l'ancienne forme).
local function DoneCount()
    local all = C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs and Call(C_QuestLog.GetAllCompletedQuestIDs)
    if type(all) == "table" and #all > 0 then return #all, all end
    local legacy = Call(_G.GetQuestsCompleted)
    if type(legacy) == "table" and next(legacy) then
        local n = 0
        for _, v in pairs(legacy) do if v then n = n + 1 end end
        return n, nil, legacy
    end
end

-- La table des quêtes faites, depuis une liste déjà lue (DoneCount). n : le
-- nombre que le jeu comptait alors ; sans liste (juste après la connexion),
-- une table vide, et une quête à la fois
local function MakeDone(n, all, legacy)
    done = {}
    if not n then return end
    if all then
        for _, id in ipairs(all) do done[id] = true end
    else
        for id, v in pairs(legacy) do if v then done[id] = true end end
    end
    done.full, done.n = true, n
end

function Log.Done(questID)
    if not done then MakeDone(DoneCount()) end
    if done[questID] or turnedIn[questID] then return true end
    local repeats = ns.char and ns.char.repeatsDone
    if repeats and repeats[questID] then return true end
    if done.full then return false end
    -- (sans la liste : une quête à la fois)
    local flagged = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    local yes = flagged and Plain(Call(flagged, questID)) and true or false
    done[questID] = yes
    return yes
end

---------------------------------------------------------------------------
-- La signature du journal (1.6.1) : ce dont dépendent les marqueurs, la liste
-- des « ! » et le Guide. Ton niveau, les quêtes rendues pendant la partie, et
-- pour chaque quête du journal son id, si elle est finie, et lesquels de ses
-- objectifs le sont (pas leurs compteurs). Un monstre tué qui n'achève pas un
-- objectif ne la change pas : seuls les textes du suivi bougent alors.
--   Log.Sig()          la signature entière
--   Log.QuestSig(id)   la part d'une quête (nil : plus dans le journal)
---------------------------------------------------------------------------
local sig, questSig = nil, {}
local doneEpoch = 0             -- (une quête de plus comptée rendue : les « ! » d'après changent)
local doneSeen                  -- (le nombre de quêtes faites à la dernière signature : DoneCount)
local lastComplete = {}         -- (3.3.2 : les quêtes du journal finies à la dernière signature)

local function MakeSig()
    wipe(questSig)
    wipe(lastComplete)
    local parts = { tostring(UnitLevel and UnitLevel("player") or 0), tostring(doneEpoch) }
    local list = {}
    for id in pairs(Log.Quests()) do list[#list + 1] = id end
    table.sort(list)
    for _, id in ipairs(list) do
        local q = cache[id]
        local flags = {}
        for i, o in ipairs(Log.Goals(id)) do flags[i] = o.finished and "1" or "0" end
        local s = id .. (q.complete and "c" or "") .. table.concat(flags)
        questSig[id] = s
        if q.complete then lastComplete[id] = true end
        parts[#parts + 1] = s
    end
    return table.concat(parts, ";")
end

function Log.Sig()
    if not sig then sig = MakeSig() end
    return sig
end

function Log.QuestSig(id)
    Log.Sig()
    return questSig[id]
end

-- (2.6.1 : la route de zones du Guide se refait quand il change, Plan.lua)
function Log.DoneEpoch() return doneEpoch end

---------------------------------------------------------------------------
-- Les changements : « QUESTS_CHANGED » (signature changée ?) une fois le
-- journal calme depuis EVERY s, au plus tard MOST s après le premier
-- changement d'une rafale
---------------------------------------------------------------------------
local MOST = 1.5
local waiting, due, since = false, 0, 0

-- (3.2.0) Le journal presque plein, puis plein : une ligne dans la discussion
-- quand une quête prise (QUEST_ACCEPTED) y mène. Rien à la connexion, rien
-- quand le compte baisse
local seenCount, accepted
local function WarnFull()
    local ok, n = pcall(Log.Count)
    if not ok then return end
    local before, took = seenCount, accepted
    seenCount, accepted = n, false
    if not took or before == nil or n <= before or ns.Conflict() then return end
    local max = Log.Max()
    if not max then return end
    if n >= max then
        ns.Print(ns.L.QUESTS_LOG_FULL, n, max)
    elseif n >= max - ALMOST then
        ns.Print(ns.L.QUESTS_LOG_ALMOST, n, max)
    end
end

local function Settle()
    local now = GetTime()
    local wait = math.min(due, since + MOST) - now
    if wait > 0.01 then
        C_Timer.After(wait, Settle)
        return
    end
    waiting = false
    cache = nil
    wipe(goals)
    -- (la liste des quêtes faites a changé, arrivée après la connexion ou
    -- complétée par le jeu : tout ce qui en dépend se refait)
    -- (3.6.3 : lue une fois ; la table des quêtes faites n'est refaite que si
    -- le nombre a changé. Sur Forever, QUEST_TURNED_IN arrive parfois tard, ou pas)
    local count, all, legacy = DoneCount()
    if not (count and done and done.full and done.n == count) then MakeDone(count, all, legacy) end
    if count and count ~= doneSeen then
        if doneSeen ~= nil or count > 0 then doneEpoch = doneEpoch + 1 end
        doneSeen = count
    end
    local before = sig
    sig = nil
    local ok, fresh = pcall(Log.Sig)
    if not ok then sig = nil end
    ns.Fire("QUESTS_CHANGED", not ok or fresh ~= before)
    WarnFull()
end

local function Changed()
    cache = nil
    wipe(goals)
    due = GetTime() + EVERY
    if waiting then return end
    waiting = true
    since = GetTime()
    C_Timer.After(EVERY, Settle)
end

local function TurnedIn(id)
    if not turnedIn[id] then
        turnedIn[id] = true
        doneEpoch = doneEpoch + 1
    end
    -- (3.3.2 : une répétable rendue est gardée pour de bon, par personnage)
    local q = Db.Quest(id)
    local repeats = q and q.repeatable and Repeats()
    if repeats then repeats[id] = true end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, arg)
    if event == "UNIT_QUEST_LOG_CHANGED" and arg ~= "player" then return end
    if event == "QUEST_ACCEPTED" then accepted = true end
    if event == "QUEST_TURNED_IN" and type(arg) == "number" then
        TurnedIn(arg)
    elseif event == "QUEST_REMOVED" and type(arg) == "number" then
        -- (sur Forever, QUEST_TURNED_IN arrive parfois tard ou pas : une quête qui
        -- quitte le journal est regardée un peu plus tard, rendue ou abandonnée)
        local id = arg
        -- (3.3.2 : une répétable, que le jeu ne compte pas faite, est rendue si
        -- elle était finie au dernier relevé ; abandonner une quête finie est rare)
        local finished = lastComplete[id]
        C_Timer.After(2, function()
            local flagged = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
            local q = Db.Quest(id)
            if (flagged and Plain(Call(flagged, id))) or (finished and q and q.repeatable) then TurnedIn(id) end
            Changed()
        end)
    end
    if event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED" or event == "QUEST_ACCEPTED" or event == "PLAYER_LEVEL_UP" then
        done = nil
    end
    -- (à l'entrée dans le monde : la liste des quêtes faites se relit un peu
    -- plus tard, quand le jeu l'a reçue)
    if event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(5, Changed)
        C_Timer.After(20, Changed)
        return
    end
    Changed()
end)
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
    "UNIT_QUEST_LOG_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD" }) do
    pcall(events.RegisterEvent, events, e)
end

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(events, "OnEvent", "Quests/Log")
