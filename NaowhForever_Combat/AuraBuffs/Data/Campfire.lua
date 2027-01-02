-- Campfire.lua: Forever's camp auras and each camp feature's bonus, by spell ID, for the Campfire reminder.
local ns = _G.NaowhForever

local D = {
    CAMP_BENEFITS = 1229741,
    CAMPFIRE_NEARBY = 1283391,
    WELCOMING_CAMPFIRE = 1229739,
    WELCOMING_CAMPFIRE_CRAFT = 1289723,
    WELL_RESTED = 429959,
}
ns.AuraBuffs.CampData = D

D.FEATURES = {
    { id = 1229451, tag = "+Rested", short = "Rested", name = "Camp Tent", stat = "Rested experience", points = 0,
      aliases = { "Tent", "Camp Tent", "Tanning Rack", "Sewing Machine" } },
    { id = 1230172, tag = "+STR", short = "Str", name = "Sharpening Wheel", stat = "Strength",
      amount = "+%s Strength", craft = 1230171, aliases = { "Sharpening Wheel", "Anvil", "Master Forge" } },
    { id = 1230124, tag = "+STA", short = "Sta", name = "First Aid Kit", stat = "Stamina", amount = "+%s Stamina",
      craft = 1230117, aliases = { "First Aid Kit", "Toxin Study", "Plague Doctor's Laboratory",
          "Sanit\195\164tskasten", "\230\128\165\230\149\145\229\140\133" } },
    { id = 1229513, tag = "+INT", short = "Int", name = "Incense Candle", stat = "Intellect",
      amount = "+%s Intellect", craft = 1229705, aliases = { "Incense Candle", "Greenhouse", "Seed Hybridizer" } },
    { id = 1229718, tag = "+Spirit", short = "Spi", name = "Faction Banner", stat = "Spirit", amount = "+%s Spirit",
      craft = 1229504, aliases = { "Faction Banner", "Spinning Wheel", "Loom" } },
    { id = 1230098, tag = "+Stats", short = "Stats", unit = "%", name = "Fish Bowl", stat = "All stats",
      amount = "+%s%% all stats", craft = 1229745, aliases = { "Fish Bowl", "Fishing Rack", "Fishing Hut" } },
    { id = 1230653, tag = "+MotW", short = "Armor", name = "Enchanted Lute", stat = "Armor, all stats and resistances",
      amount = "+%s Armor, +%s all stats, +%s resistances", points = 3, craft = 1230643, aliases = { "Enchanted Lute" } },
    { id = 1230164, tag = "+ATK", short = "AP", name = "Lodestone", stat = "Melee Attack Power",
      amount = "+%s Melee Attack Power", craft = 1230161, aliases = { "Lodestone", "Rock Garden", "Molten Foundry" } },
    { id = 1230552, tag = "+Spell", short = "SP", stat = "Spell damage and healing",
      amount = "+%s spell damage, +%s healing", points = 2 },
    { id = 1229519, tag = "+Crit", short = "Crit", unit = "%", name = "Camp Chair", stat = "Critical Strike",
      amount = "+%s%% Critical Strike", craft = 1229517, aliases = { "Camp Chair", "Trapper's Workbench", "Field Guide" } },
    { id = 1230587, tag = "+MP5", short = "MP5", name = "Mana Well", stat = "Mana every 5 sec",
      amount = "+%s Mana every %s sec", numbers = 2, period = 5, craft = 1230564,
      aliases = { "Mana Well", "Fermenter", "Alchemy Laboratory" } },
    { id = 1283701, tag = "+Disenchant", short = "Disenchant", name = "Arcane Salvager", stat = "Better disenchanting",
      points = 0 },
}

D.SAMPLE_BONUSES = { { D.FEATURES[1] }, { D.FEATURES[3], 56 }, { D.FEATURES[4], 25 }, { D.FEATURES[10], 2 } }

D.EFFECT_TAGS = {
    { "rested", "+Rested" }, { "rest experience", "+Rested" }, { "disenchant", "+Disenchant" },
    { "critical strike", "+Crit" }, { "spell damage", "+Spell" }, { "spell power", "+Spell" },
    { "armor", "+MotW" }, { "attack power", "+ATK" }, { "strength", "+STR" }, { "stamina", "+STA" },
    { "intellect", "+INT" }, { "spirit", "+Spirit" }, { "mana", "+MP5" }, { "mp5", "+MP5" },
    { "stats", "+Stats" },
}

D.TIPS = {
    tent = { lines = { ns.L("Rested experience, up to 5% of a level") } },
    wheel = { lines = { ns.L("+%s Strength") }, blockers = { 8075 },
        steps = { { 1, 6 }, { 24, 11 }, { 38, 20 }, { 52, 34 } } },
    kit = { lines = { ns.L("+%s Stamina") }, blockers = { 1243 },
        steps = { { 1, 3 }, { 12, 8 }, { 24, 21 }, { 36, 34 }, { 48, 45 }, { 60, 56 } } },
    candle = { lines = { ns.L("+%s Intellect") }, blockers = { 1459 },
        steps = { { 1, 2 }, { 14, 6 }, { 28, 12 }, { 42, 18 }, { 56, 25 } } },
    banner = { lines = { ns.L("+%s Spirit") }, blockers = { 14752 },
        steps = { { 1, 14 }, { 40, 19 }, { 50, 27 }, { 60, 32 } } },
    bowl = { lines = { ns.L("+%s%% all stats") }, blockers = { 20217 }, steps = { { 1, 8 } } },
    lute = { lines = { ns.L("+%s Armor"), ns.L("+%s all stats"), ns.L("+%s all resistances") }, blockers = { 1126 },
        steps = { { 1, 28 }, { 10, 71, 2 }, { 20, 114, 4 }, { 30, 163, 7, 6 }, { 40, 211, 9, 12 },
            { 50, 260, 12, 16 }, { 60, 308, 13, 22 } } },
    lodestone = { lines = { ns.L("+%s melee Attack Power") }, blockers = { 19740 },
        steps = { { 1, 12 }, { 12, 20 }, { 22, 32 }, { 32, 49 }, { 42, 67 }, { 52, 90 } } },
    chair = { lines = { ns.L("+%s%% critical strike chance") }, blockers = { 24907, 24932 }, steps = { { 1, 2 } } },
    well = { lines = { ns.L("+%s Mana every 5 sec") }, blockers = { 19742 },
        steps = { { 1, 10 }, { 24, 15 }, { 34, 20 }, { 44, 24 }, { 54, 29 } } },
}

D.OBJECTS = {
    [528996] = "tent", [706458] = "tent", [612122] = "tent", [612140] = "tent",
    [651950] = "wheel", [612125] = "wheel", [612136] = "wheel",
    [651953] = "kit", [612091] = "kit", [612110] = "kit",
    [651955] = "candle", [612087] = "candle",
    [612350] = "banner", [612351] = "banner", [612123] = "banner", [612142] = "banner",
    [651954] = "bowl", [612090] = "bowl", [612092] = "bowl",
    [651952] = "lute", [612130] = "lute", [612143] = "lute",
    [651956] = "lodestone", [573385] = "lodestone", [654285] = "lodestone", [612134] = "lodestone",
    [612275] = "chair", [612082] = "chair", [612088] = "chair",
    [651948] = "well", [612120] = "well", [612139] = "well",
}
D.PLACED_BY = {
    [1307230] = 528996, [1307395] = 612122, [1307391] = 612140, [1307392] = 651950, [1307175] = 612125,
    [1307261] = 612136, [1307244] = 651953, [1307396] = 612091, [1307265] = 612110, [1307251] = 651955,
    [1307248] = 612087, [1307239] = 612123, [1307393] = 612123, [1307255] = 612142, [1307245] = 651954,
    [1307247] = 612090, [1307246] = 612092, [1307234] = 651952, [1307223] = 612130, [1307176] = 612143,
    [1307254] = 651956, [1307386] = 654285, [1307264] = 612134, [1307229] = 612275, [1307397] = 612082,
    [1307243] = 612088, [1307259] = 651948, [1307242] = 612120, [1307172] = 612139,
}
D.OBJECT_NAMES = {
    ["Chair"] = 612275,
    ["Stuhl"] = 612275,
    ["Silla"] = 612275,
    ["Chaise"] = 612275,
    ["Cadeira"] = 612275,
    ["\208\161\209\130\209\131\208\187"] = 612275,
    ["\236\157\152\236\158\144"] = 612275,
    ["\230\164\133\229\173\144"] = 612275,
    ["Sanit\195\164tskasten"] = 651953,
    ["\230\128\165\230\149\145\229\140\133"] = 651953,
}
D.CREATURES = { [259224] = "lodestone", [260078] = "candle", [260105] = "candle" }
D.EXTRAS = { [612130] = ns.L("Better disenchanting") }
D.BANNER_FACTION = { [612350] = "Horde", [612351] = "Alliance" }
