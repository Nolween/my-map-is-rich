-- Le progrès du groupe : chacun de ceux qui ont My Map Is Rich envoie au
-- groupe l'avancée de ses quêtes ; le suivi des quêtes (UI/Tracker.lua) la
-- montre sous les quêtes que vous avez en commun (« Pam : 3/8 · 0/1 »).
-- Les messages (préfixe MMIRQuest, à lui seul : ceux d'OpenMap et d'OpenMap
-- On Gamepad ne changent pas ; champs séparés par des tabulations) :
--   P1 questID fini parts   l'avancée d'une quête : fini 1 ou 0, parts
--                           « a/b,a/b » (un objectif sans compte : 1/1 ou 0/1)
--   X1 questID              la quête a quitté son journal
--   R1                      « envoyez-moi tout » (à l'arrivée dans un groupe)
--   D1 id,id,...            des quêtes de donjon et de raid qu'il a faites
--                           (1.6.0, l'onglet Donjons du Guide), par paquets ;
--                           vide, il dit seulement « j'ai My Map Is Rich ».
--                           Les versions d'avant l'ignorent (pas d'id seul).
-- Une quête n'est envoyée que quand elle change, un message toutes les
-- 0,2 s au plus. Aussi dans un donjon (c'est là que le groupe en a besoin).
-- Rien n'est envoyé en veille (ns.Conflict), ni le réglage « Progrès du
-- groupe » coupé.
--   Party.Of(questID)   { { name, colored, done, parts = { { have, need } } } }
--   Party.Roster()      le groupe sans toi : { { name, class, colored, known } } ;
--                       known : il a My Map Is Rich (on a reçu de ses nouvelles)
--   Party.StateOf(name, questID)  "log" (et prête à rendre ?), "done", ou nil
local _, root = ...
local ns = root.Plus

ns.Quests = ns.Quests or {}
local Party = {}
ns.Quests.Party = Party

local Log = ns.Quests.Log

local PREFIX = "MMIRQuest"
local SEND_EVERY = 0.2          -- s entre deux messages
local RESEND_GAP = 5            -- s : plusieurs « envoyez-moi tout » rapprochés, un seul envoi
local OTHERS_MAX = 35           -- quêtes gardées par joueur (la taille du journal du jeu)

local sent = {}                 -- questID -> ce qui a été envoyé (P1 sans son questID)
local outbox = {}               -- les messages à envoyer, dans l'ordre
local others = {}               -- nom court -> { [questID] = { done, parts } }
local doneSent = {}             -- questID -> true : une quête de donjon faite, déjà dite (D1)
local doneBy = {}               -- nom court -> { [questID] = true } : ses quêtes de donjon faites
local known = {}                -- nom court -> true : il a My Map Is Rich
local D1_MAX = 230              -- caractères d'ids dans un D1 (un message en a 255 au plus)
local resentAt = -100
local wasGrouped = false

local function On()
    return ns.db and ns.db.options.trackerParty ~= false and not ns.Conflict()
end

---------------------------------------------------------------------------
-- Le groupe
---------------------------------------------------------------------------
local function Channel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
end

-- Le prénom seul (Core.lua : sur Forever, un prénom et un nom)
local Short = ns.ShortName

-- Les membres du groupe (sans toi) : nom court -> sa classe
local function Members()
    local out = {}
    local raid = IsInRaid and IsInRaid()
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    for i = 1, n do
        local unit = raid and ("raid" .. i) or ("party" .. i)
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then
            local name = UnitName(unit)
            if name then out[Short(name)] = select(2, UnitClass(unit)) or false end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Envoyer
---------------------------------------------------------------------------
local function Push(kind, id, ...)
    -- (la même quête attend encore : seul son dernier état part)
    if kind ~= "D1" then
        for i = #outbox, 1, -1 do
            local k, q = strsplit("\t", outbox[i])
            if (k == "P1" or k == "X1") and q == tostring(id) then table.remove(outbox, i) end
        end
    end
    outbox[#outbox + 1] = table.concat({ kind, id, ... }, "\t")
end

-- Le jeu a-t-il refusé ce message pour l'instant (trop d'affilée, un combat de
-- boss) ? Il rend un code (0 : envoyé), en dernier ; un ancien jeu, vrai ou rien
local RETRY = { [3] = 1, [8] = 1, [11] = 5 }    -- code -> s avant de réessayer
local function Refused(...)
    local code = select("#", ...) > 1 and select(select("#", ...), ...) or nil
    if issecretvalue and issecretvalue(code) then return nil end
    return type(code) == "number" and RETRY[code] or nil
end

-- L'avancée d'une quête : fini, et « a/b,a/b »
local function State(q)
    local parts = {}
    for _, o in ipairs(Log.Objectives(q.id, q.index)) do
        local have, need = tonumber(o.have), tonumber(o.need)
        if not (have and need and need > 0) then
            have, need = o.finished and 1 or 0, 1
        end
        parts[#parts + 1] = math.floor(have) .. "/" .. math.floor(need)
    end
    return (q.complete and "1" or "0") .. "\t" .. table.concat(parts, ",")
end

-- Les quêtes de donjon et de raid de la base, une fois
local dungeonIDs
local function DungeonIDs()
    if dungeonIDs then return dungeonIDs end
    dungeonIDs = {}
    local Db = ns.Quests.Db
    Db.EachQuest(function(id)
        if Db.Instance(id) then dungeonIDs[#dungeonIDs + 1] = id end
    end)
    table.sort(dungeonIDs)
    return dungeonIDs
end

-- Les quêtes de donjon faites depuis le dernier envoi (D1, par paquets) ;
-- force : un D1 même vide (« j'ai My Map Is Rich »)
local function DiffDone(force)
    local new = {}
    for _, id in ipairs(DungeonIDs()) do
        if not doneSent[id] and Log.Done(id) then
            doneSent[id] = true
            new[#new + 1] = tostring(id)
        end
    end
    local chunk, len = {}, 0
    for _, s in ipairs(new) do
        if len + #s + 1 > D1_MAX and #chunk > 0 then
            Push("D1", table.concat(chunk, ","))
            chunk, len = {}, 0
        end
        chunk[#chunk + 1] = s
        len = len + #s + 1
    end
    if #chunk > 0 or (force and #new == 0) then Push("D1", table.concat(chunk, ",")) end
end

-- Ce qui a changé depuis le dernier envoi
local function Diff(force)
    if not (On() and Channel()) then return end
    DiffDone(force)
    local log = Log.Quests()
    for id, q in pairs(log) do
        local state = State(q)
        if sent[id] ~= state then
            sent[id] = state
            Push("P1", id, state)
        end
    end
    for id in pairs(sent) do
        if not log[id] then
            sent[id] = nil
            Push("X1", id)
        end
    end
end

-- Tout, de nouveau (quelqu'un arrive dans le groupe)
local function ResendAll()
    local now = GetTime()
    if now - resentAt < RESEND_GAP then return end
    resentAt = now
    -- (ce qui attendait encore est redit par le renvoi complet : la file ne
    -- garde que les quêtes retirées, X1, et ta propre demande, R1, pour ne
    -- pas grossir à chaque demande)
    local keep = {}
    for _, msg in ipairs(outbox) do
        local kind = msg:sub(1, 2)
        if kind == "X1" or kind == "R1" then keep[#keep + 1] = msg end
    end
    wipe(outbox)
    for i, msg in ipairs(keep) do outbox[i] = msg end
    wipe(sent)
    wipe(doneSent)
    Diff(true)
end

local ticker = CreateFrame("Frame")
local wait = 0
ticker:SetScript("OnUpdate", function(self, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = SEND_EVERY
    local msg = table.remove(outbox, 1)
    if not msg then
        self:Hide()
        return
    end
    local channel = Channel()
    if not (channel and C_ChatInfo and C_ChatInfo.SendAddonMessage) then
        wipe(outbox)
        return
    end
    local again = Refused(pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, channel))
    if again then
        table.insert(outbox, 1, msg)
        wait = again
    end
end)
ticker:Hide()

local function Flush()
    if #outbox > 0 then ticker:Show() end
end

---------------------------------------------------------------------------
-- Recevoir
---------------------------------------------------------------------------
-- (seulement de ton groupe, Core.lua ns.FromGroup : un chuchotement ou un
-- inconnu ne remplit rien et ne fait rien renvoyer)
local function OnMessage(text, sender, channel)
    if not ns.FromGroup(channel, sender) or ns.IsMe(sender) then return end
    local who = Short(sender)
    local f = { strsplit("\t", text) }
    local kind = f[1]
    known[who] = true
    if kind == "R1" then
        ResendAll()
        Flush()
        return
    end
    if kind == "D1" then
        doneBy[who] = doneBy[who] or {}
        for id in (f[2] or ""):gmatch("%d+") do doneBy[who][tonumber(id)] = true end
        ns.Fire("QUESTS_PARTY")
        return
    end
    local id = tonumber(f[2])
    if not id then return end
    others[who] = others[who] or {}
    if kind == "P1" then
        -- (au plus OTHERS_MAX quêtes par joueur : une de plus est ignorée)
        if not others[who][id] then
            local n = 0
            for _ in pairs(others[who]) do n = n + 1 end
            if n >= OTHERS_MAX then return end
        end
        local parts = {}
        for have, need in (f[4] or ""):gmatch("(%d+)/(%d+)") do parts[#parts + 1] = { tonumber(have), tonumber(need) } end
        others[who][id] = { done = f[3] == "1", parts = parts }
    elseif kind == "X1" then
        others[who][id] = nil
    else
        return
    end
    ns.Fire("QUESTS_PARTY")
end

-- Ceux du groupe qui ont cette quête : { { name, colored, done, parts } },
-- par nom
function Party.Of(questID)
    local out = {}
    if not (On() and Channel()) then return out end
    local members = Members()
    for name, quests in pairs(others) do
        local q = quests[questID]
        if q and members[name] ~= nil then
            out[#out + 1] = { name = name, colored = ns.UI.ClassColored(name, members[name] or nil),
                done = q.done, parts = q.parts }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function Party.Roster()
    local out = {}
    if not (On() and Channel()) then return out end
    for name, class in pairs(Members()) do
        out[#out + 1] = { name = name, class = class or nil, colored = ns.UI.ClassColored(name, class or nil),
            known = known[name] or false }
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function Party.StateOf(name, questID)
    local q = others[name] and others[name][questID]
    if q then return "log", q.done end
    if doneBy[name] and doneBy[name][questID] then return "done" end
end

---------------------------------------------------------------------------
-- Les événements
---------------------------------------------------------------------------
local function Roster()
    local grouped = Channel() ~= nil
    if grouped and not wasGrouped then
        -- (arrivé dans un groupe : on demande tout, et on envoie tout)
        wasGrouped = true
        if On() then
            Push("R1")
            ResendAll()
            Flush()
        end
    elseif not grouped and wasGrouped then
        wasGrouped = false
        wipe(sent)
        wipe(outbox)
        wipe(others)
        wipe(doneSent)
        wipe(doneBy)
        wipe(known)
        ns.Fire("QUESTS_PARTY")
        return
    end
    -- (ceux qui sont partis : oubliés)
    local members, gone = Members(), false
    for _, t in ipairs({ others, doneBy, known }) do
        for name in pairs(t) do
            if members[name] == nil then
                t[name] = nil
                gone = true
            end
        end
    end
    if gone then ns.Fire("QUESTS_PARTY") end
end

ns.On("QUESTS_CHANGED", function()
    Diff()
    Flush()
end)
-- (le réglage remis : tout est renvoyé)
ns.On("OPTIONS", function()
    if On() and Channel() and next(sent) == nil then
        ResendAll()
        Flush()
    end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event, prefix, text, channel, sender)
    if ns.Conflict() then return end
    if event == "PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
        end
        -- (un /reload dans un groupe : comme une arrivée)
        C_Timer.After(3, Roster)
        return
    elseif event == "GROUP_ROSTER_UPDATE" then
        Roster()
        return
    end
    if prefix ~= PREFIX or type(text) ~= "string" or not On() then return end
    local ok, err = pcall(OnMessage, text, sender, channel)
    if not ok and geterrorhandler then geterrorhandler()(err) end
end)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(ticker, "OnUpdate", "Quests/Party")
