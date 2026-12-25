-- Items.lua: the mana gems, mana runes and bandages the Smart Macros use, by item ID, best first (ns.Macros.Items).
local ns = _G.NaowhForever

ns.Macros.Items = {
    MANA_GEMS = { 8008, 8007, 5513, 5514 },
    MANA_GEMS_AND_RUNES = { 8008, 12662, 20520, 8007, 5513, 5514 },
    RUNES_AND_MANA_GEMS = { 12662, 20520, 8008, 8007, 5513, 5514 },
    BANDAGE_RANK = { [1251] = 1, [2581] = 20, [3530] = 50, [3531] = 75, [6450] = 100,
        [6451] = 125, [8544] = 150, [8545] = 175, [14529] = 200, [14530] = 225 },
    BANDAGES = { 14530, 14529, 8545, 8544, 6451, 6450, 3531, 3530, 2581, 1251 },
}
