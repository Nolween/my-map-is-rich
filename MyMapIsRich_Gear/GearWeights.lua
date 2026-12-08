-- L'objectif Équipement (2.1.0) : ce que chaque classe peut porter, et le poids
-- de chaque caractéristique pour chaque spécialisation (décidé par le joueur le
-- 5 décembre 2026 : notre propre table, simple, rien à installer).
--
-- Les poids sont relatifs : la caractéristique principale de la
-- spécialisation vaut 1 par point ; un pour cent de critique ou de toucher
-- (les « Équipé : » des objets de 1.12) vaut ce qu'il rapporte à peu près en
-- points de cette caractéristique. Les clés sont celles de GetItemStats (les
-- noms ITEM_MOD_…_SHORT du jeu). Le score d'un objet est la somme de ses
-- caractéristiques par leur poids (MyMapIsRich_Gear/Gear.lua) ; il sert à classer, pas à
-- dire une vérité de théorie : ▲▲ / ▲ / = / ▼.
--   DPS   les dégâts par seconde d'une arme, en main droite (ou à deux mains)
--   ODPS  ceux d'une arme en main gauche
--   RDPS  ceux d'une arme à distance
local _, root = ...
local ns = root.Plus

local W = {}
ns.GearWeights = W

-- Les clés de GetItemStats, par un nom court
local K = {
    STR = "ITEM_MOD_STRENGTH_SHORT", AGI = "ITEM_MOD_AGILITY_SHORT", STA = "ITEM_MOD_STAMINA_SHORT",
    INT = "ITEM_MOD_INTELLECT_SHORT", SPI = "ITEM_MOD_SPIRIT_SHORT", ARMOR = "RESISTANCE0_NAME",
    AP = "ITEM_MOD_ATTACK_POWER_SHORT", RAP = "ITEM_MOD_RANGED_ATTACK_POWER_SHORT",
    SP = "ITEM_MOD_SPELL_POWER_SHORT", SDMG = "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", HEAL = "ITEM_MOD_SPELL_HEALING_DONE_SHORT",
    CRIT = "ITEM_MOD_CRIT_RATING_SHORT", HIT = "ITEM_MOD_HIT_RATING_SHORT",
    SCRIT = "ITEM_MOD_CRIT_SPELL_RATING_SHORT", SHIT = "ITEM_MOD_HIT_SPELL_RATING_SHORT",
    MP5 = "ITEM_MOD_MANA_REGENERATION_SHORT", HP5 = "ITEM_MOD_HEALTH_REGEN_SHORT",
    DEF = "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", DODGE = "ITEM_MOD_DODGE_RATING_SHORT",
    PARRY = "ITEM_MOD_PARRY_RATING_SHORT", BLOCK = "ITEM_MOD_BLOCK_RATING_SHORT", BLOCKVAL = "ITEM_MOD_BLOCK_VALUE_SHORT",
}
W.KEYS = K
W.DPS_KEY = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT"

-- Un jeu de poids : { STR = 1, ... } -> { [clé du jeu] = poids }, plus DPS, ODPS, RDPS
local function Set(t)
    local out = { DPS = t.DPS or 0, ODPS = t.ODPS or 0, RDPS = t.RDPS or 0 }
    for short, w in pairs(t) do
        if K[short] then out[K[short]] = w end
    end
    -- (la puissance des sorts « dégâts et soins » compte comme les dégâts, ou les soins)
    if t.SDMG and not t.SP then out[K.SP] = t.SDMG end
    if t.HEAL and not t.SP then out[K.SP] = math.max(out[K.SP] or 0, t.HEAL) end
    return out
end

local MELEE = { STR = 1, AGI = 0.7, STA = 0.2, AP = 0.45, CRIT = 14, HIT = 16, ARMOR = 0.01, DPS = 6, ODPS = 2, RDPS = 0.5 }
local CASTER = { SDMG = 1, INT = 0.45, SPI = 0.2, STA = 0.2, SCRIT = 10, SHIT = 12, MP5 = 1, ARMOR = 0.002 }
local HEALER = { HEAL = 0.8, SP = 0.8, INT = 1, SPI = 0.6, MP5 = 2, STA = 0.25, SCRIT = 8, ARMOR = 0.002 }
local TANK = { STA = 1, ARMOR = 0.08, DEF = 1.4, DODGE = 12, PARRY = 11, BLOCK = 6, BLOCKVAL = 0.4, STR = 0.5, AGI = 0.6,
    HIT = 6, DPS = 2 }

-- [classe] = { arbre 1, arbre 2, arbre 3 } (l'ordre des onglets de talents du jeu)
W.SPECS = {
    WARRIOR = { Set(MELEE), Set(MELEE), Set(TANK) },
    PALADIN = { Set(HEALER), Set({ STA = 1, ARMOR = 0.07, DEF = 1.4, BLOCKVAL = 0.4, SP = 0.5, INT = 0.4, STR = 0.4,
        DODGE = 10, PARRY = 10, BLOCK = 5, DPS = 2 }),
        Set({ STR = 1, AGI = 0.6, AP = 0.45, CRIT = 12, HIT = 14, INT = 0.2, STA = 0.2, DPS = 6 }) },
    HUNTER = {
        Set({ AGI = 1, RAP = 0.45, AP = 0.3, CRIT = 13, HIT = 15, INT = 0.3, STA = 0.2, RDPS = 8, DPS = 0.5 }),
        Set({ AGI = 1, RAP = 0.45, AP = 0.3, CRIT = 13, HIT = 15, INT = 0.4, STA = 0.2, RDPS = 8, DPS = 0.5 }),
        Set({ AGI = 1, RAP = 0.45, AP = 0.3, CRIT = 13, HIT = 15, INT = 0.3, STA = 0.3, RDPS = 8, DPS = 1 }) },
    ROGUE = {
        Set({ AGI = 1, STR = 0.5, AP = 0.45, CRIT = 13, HIT = 16, STA = 0.2, DPS = 6, ODPS = 3, RDPS = 0.5 }),
        Set({ AGI = 1, STR = 0.5, AP = 0.45, CRIT = 13, HIT = 18, STA = 0.2, DPS = 7, ODPS = 3.5, RDPS = 0.5 }),
        Set({ AGI = 1, STR = 0.5, AP = 0.45, CRIT = 12, HIT = 15, STA = 0.2, DPS = 6, ODPS = 3, RDPS = 0.5 }) },
    PRIEST = { Set(HEALER), Set(HEALER), Set({ SDMG = 1, INT = 0.4, SPI = 0.4, STA = 0.3, SHIT = 12, SCRIT = 8, MP5 = 1 }) },
    SHAMAN = {
        Set({ SDMG = 1, INT = 0.5, SCRIT = 10, SHIT = 10, MP5 = 1.5, STA = 0.2 }),
        Set({ STR = 1, AGI = 0.8, AP = 0.45, CRIT = 13, HIT = 14, INT = 0.2, STA = 0.2, DPS = 6 }),
        Set({ HEAL = 0.8, SP = 0.8, INT = 1, MP5 = 2.5, SPI = 0.3, STA = 0.2, SCRIT = 7 }) },
    MAGE = { Set(CASTER), Set(CASTER), Set(CASTER) },
    WARLOCK = {
        Set({ SDMG = 1, STA = 0.4, INT = 0.3, SPI = 0.1, SHIT = 12, SCRIT = 6 }),
        Set({ SDMG = 1, STA = 0.5, INT = 0.3, SPI = 0.1, SHIT = 12, SCRIT = 6 }),
        Set({ SDMG = 1, STA = 0.35, INT = 0.35, SPI = 0.1, SHIT = 12, SCRIT = 9 }) },
    DRUID = {
        Set({ SDMG = 1, INT = 0.5, SCRIT = 9, SHIT = 10, SPI = 0.2, MP5 = 1, STA = 0.2 }),
        -- (farouche : les dégâts de l'arme ne comptent pas en forme)
        Set({ STR = 1, AGI = 1, AP = 0.45, CRIT = 12, HIT = 14, STA = 0.5, ARMOR = 0.02 }),
        Set({ HEAL = 0.8, SP = 0.8, INT = 1, SPI = 0.7, MP5 = 2, STA = 0.2 }) },
}

-- L'arbre qu'on suppose avant d'avoir des talents (en montant de niveau)
W.DEFAULT_TREE = { WARRIOR = 1, PALADIN = 3, HUNTER = 2, ROGUE = 2, PRIEST = 3, SHAMAN = 2, MAGE = 3, WARLOCK = 1, DRUID = 2 }

---------------------------------------------------------------------------
-- Ce que chaque classe peut porter (les sous-classes d'objet du jeu)
---------------------------------------------------------------------------
-- Armures (classe 4) : 0 divers (cou, doigts, bijoux, tenu en main gauche),
-- 1 tissu, 2 cuir, 3 mailles, 4 plaques, 6 bouclier, 7 libram, 8 idole, 9 totem.
-- { [sous-classe] = niveau où elle s'apprend } (mailles et plaques à 40)
W.ARMOR = {
    WARRIOR = { [0] = 1, 1, 1, 1, 40, [6] = 1 },
    PALADIN = { [0] = 1, 1, 1, 1, 40, [6] = 1, [7] = 1 },
    HUNTER = { [0] = 1, 1, 1, 40 },
    ROGUE = { [0] = 1, 1, 1 },
    PRIEST = { [0] = 1, 1 },
    SHAMAN = { [0] = 1, 1, 1, 40, [6] = 1, [9] = 1 },
    MAGE = { [0] = 1, 1 },
    WARLOCK = { [0] = 1, 1 },
    DRUID = { [0] = 1, 1, 1, [8] = 1 },
}
-- Armes (classe 2) : 0 hache, 1 hache à deux mains, 2 arc, 3 fusil, 4 masse,
-- 5 masse à deux mains, 6 arme d'hast, 7 épée, 8 épée à deux mains, 10 bâton,
-- 13 arme de pugilat, 15 dague, 16 armes de jet, 18 arbalète, 19 baguette
local function Of(list)
    local t = {}
    for _, s in ipairs(list) do t[s] = true end
    return t
end
W.WEAPONS = {
    WARRIOR = Of({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }),
    PALADIN = Of({ 0, 1, 4, 5, 6, 7, 8 }),
    HUNTER = Of({ 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 }),
    ROGUE = Of({ 2, 3, 4, 7, 13, 15, 16, 18 }),
    PRIEST = Of({ 4, 10, 15, 19 }),
    SHAMAN = Of({ 0, 1, 4, 5, 10, 13, 15 }),
    MAGE = Of({ 7, 10, 15, 19 }),
    WARLOCK = Of({ 7, 10, 15, 19 }),
    DRUID = Of({ 4, 5, 10, 13, 15 }),
}

-- Peut-elle porter cet objet (sa classe, sa sous-classe, à ce niveau) ?
function W.CanWear(class, itemClass, subClass, level)
    if itemClass == 4 then
        local lvl = W.ARMOR[class] and W.ARMOR[class][subClass]
        return lvl ~= nil and (level or 60) >= lvl
    elseif itemClass == 2 then
        return W.WEAPONS[class] ~= nil and W.WEAPONS[class][subClass] == true
    end
    return false
end
