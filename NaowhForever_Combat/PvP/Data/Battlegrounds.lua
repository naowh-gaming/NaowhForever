-- Battlegrounds.lua: Forever's battleground maps, each side's faction there and the map icons of an objective under attack or held, from build 1.60.1.71091's UiMap, AreaPOI, AreaPOIState and UiWidget tables.
local ns = _G.NaowhForever

ns.PvPBattlegrounds = {
    maps = {
        [30] = { uiMap = 1459 },
        [529] = { uiMap = 1461, resources = 7467 },
        [2997] = { uiMap = 2524 },
    },
    factions = {
        [30] = { Alliance = 730, Horde = 729 },
        [489] = { Alliance = 890, Horde = 889 },
        [529] = { Alliance = 509, Horde = 510 },
        [2996] = { Alliance = 890, Horde = 889 },
        [2997] = { Alliance = 2799, Horde = 2798 },
    },
    contested = {
        [17] = "base", [19] = "base", [22] = "base", [24] = "base", [27] = "base",
        [29] = "base", [32] = "base", [34] = "base", [37] = "base", [39] = "base",
        [147] = "base", [149] = "base", [152] = "base", [154] = "base", [218] = "base", [219] = "base",
        [4] = "graveyard", [14] = "graveyard",
        [9] = "tower", [12] = "tower",
    },
    held = {
        [18] = "Alliance", [23] = "Alliance", [28] = "Alliance", [33] = "Alliance", [38] = "Alliance",
        [20] = "Horde", [25] = "Horde", [30] = "Horde", [35] = "Horde", [40] = "Horde",
    },
}
