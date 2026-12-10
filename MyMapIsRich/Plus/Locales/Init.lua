-- Toutes les langues sont lues : la table de la langue du client devient ns.L
local _, root = ...
local ns = root.Plus
ns.FinishLocales()

-- Les signes que la police du jeu n'a pas (3.0.3). En russe, coréen et
-- chinois, la police du jeu reste (UI.Font, Widgets.lua) ; celle du russe n'a
-- ni le point médian (·), ni « environ » (≈), ni la puce (•) : ils
-- s'affichaient en carrés. Pour ces langues, chaque signe a sa doublure, dans
-- les textes (ns.L, une fois ici) comme dans ceux que le code bâtit : le code
-- écrit ns.SEP (« A · B »), ns.DOT (« · » seul), ns.ABOUT (« ≈ 3 min ») et
-- ns.BULLET (« • ligne »), jamais ces signes en dur
local SUBST = {
    ruRU = { ["·"] = "-", ["≈"] = "~", ["•"] = "-" },
}
local subst = SUBST[ns.LOCALE]

local function Safe(s)
    if not subst or type(s) ~= "string" then return s end
    for from, to in pairs(subst) do
        if s:find(from, 1, true) then s = s:gsub(from, to) end
    end
    return s
end
ns.SafeText = Safe

ns.SEP = Safe(" · ")
ns.DOT = Safe("·")
ns.ABOUT = Safe("≈ ")
ns.BULLET = Safe("• ")
-- (le séparateur dans un motif de string.match : « - » y est un signe ;
-- seulement ces signes-là, %p couperait les octets de « · »)
ns.SEP_PATTERN = ns.SEP:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")

if subst then
    local L = ns.L
    for k, v in pairs(L) do
        if type(v) == "string" then L[k] = Safe(v) end
    end
    -- (une clé absente vient de l'anglais : doublée aussi)
    local mt = getmetatable(L)
    local index = mt and mt.__index
    if type(index) == "function" then
        mt.__index = function(t, k) return Safe(index(t, k)) end
    end
end
