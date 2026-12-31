-- Which items the bags mark as unusable by their tooltips, and when they are read again.
-- Run from the repo root: lua5.1 Tools/regression/test-bags-unusable.lua
local RECIPE, CONSUMABLE, ARMOR, BOOK, TAILORING, MADE_ITEM = 9, 0, 4, 0, 2, 19
local RED, WHITE, ORANGE, GREEN = { r = 1, g = 0.125, b = 0.125 }, { r = 1, g = 1, b = 1 },
    { r = 1, g = 0.5, b = 0.25 }, { r = 0, g = 1, b = 0 }
local settings = { enabled = true, markUnusable = true }
local tips, classes, kinds, reads, frames, timers, remarks, now = {}, {}, {}, 0, {}, {}, 0, 100

local function Line(text, color) return { leftText = text, leftColor = color } end

local B = { Settings = { Get = function(key) return settings[key] end },
    Grid = { Remark = function() remarks = remarks + 1 end } }
local env = setmetatable({
    NaowhForever = { Bags = B },
    Enum = { ItemClass = { Recipe = RECIPE, Weapon = 2, Armor = ARMOR }, ItemRecipeSubclass = { Book = BOOK },
        TooltipDataLineType = { NestedBlock = MADE_ITEM } },
    ITEM_SPELL_KNOWN = "Already known", ITEM_SPELL_TRIGGER_ONUSE = "Use:", LOCKED = "Locked",
    ITEM_MIN_SKILL = "Requires %s (%d)", RETRIEVING_ITEM_INFO = "Retrieving item information",
    C_TooltipInfo = { GetHyperlink = function(link)
        reads = reads + 1
        return tips[link] and { dataInstanceID = reads, lines = tips[link] }
    end },
    C_Item = { GetItemInfoInstant = function(link)
        return 1, nil, nil, nil, nil, classes[link], kinds[link] or TAILORING
    end },
    C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end },
    GetTime = function() return now end,
    CreateFrame = function()
        local f = { events = {} }
        function f:SetScript(_, fn) self.fn = fn end
        function f:RegisterEvent(name) self.events[name] = true end
        function f:UnregisterEvent(name) self.events[name] = nil end
        function f:UnregisterAllEvents() self.events = {} end
        function f:Fire(name, ...) if self.events[name] then self.fn(self, name, ...) end end
        frames[#frames + 1] = f
        return f
    end,
    wipe = function(t) for key in pairs(t) do t[key] = nil end return t end,
}, { __index = _G })
env._G = env
setfenv(assert(loadfile("NaowhForever_Bags/Rules/Unusable.lua")), env)()

local function Wait(seconds)
    now = now + seconds
    local due = timers
    timers = {}
    for _, timer in ipairs(due) do
        if timer.at <= now then timer.fn() else timers[#timers + 1] = timer end
    end
end
local Is = B.Unusable.Is
local made = 0
local function Item(class, ...)
    made = made + 1
    local link = "item:" .. made
    tips[link], classes[link] = { ... }, class
    return { link = link, complete = true }
end

assert(#frames == 0, "nothing is made as it loads")
assert(not Is({ link = "item:0" }) and reads == 0 and #frames == 0, "an item still loading is never read")

local bandage = Item(CONSUMABLE, Line("Heavy Bandage", WHITE), Line("Requires First Aid (150)", RED), Line("Use: Heals.", GREEN))
assert(Is(bandage), "a skill too low")
assert(Is(Item(CONSUMABLE, Line("Use: Restores mana.", GREEN), Line("Requires Level 45", RED))), "a level too low, after the Use line too")
assert(not Is(Item(CONSUMABLE, Line("Requires Level 5", WHITE), Line("Conjured Item", WHITE))), "what it needs is met")
assert(not Is(Item(CONSUMABLE, Line("Rare drop", ORANGE), Line("No color"), { leftColor = WHITE })), "orange isn't red")
assert(not Is(Item(CONSUMABLE, Line("Lockbox", WHITE), Line("Locked", RED), Line("Requires Lockpicking (225)", RED))), "lockboxes are left alone")
assert(Is(Item(CONSUMABLE, Line("Reins", WHITE), Line("Already known", RED))), "a mount you have")

local made_robe = { Line("Pattern: Robe", WHITE), Line("Classes: Priest", RED), Line("Requires Level 57", RED), Line("Use: Heals its wearer.", GREEN) }
local function Pattern(...)
    local lines = {}
    for _, line in ipairs(made_robe) do lines[#lines + 1] = line end
    for _, line in ipairs({ ... }) do lines[#lines + 1] = line end
    return Item(RECIPE, unpack(lines))
end
assert(not Is(Pattern(Line("Use: Teaches you how to sew it.", GREEN), Line("Requires Tailoring (300)", WHITE))),
    "a recipe you can learn, for an item you can't wear")
assert(Is(Pattern(Line("Use: Teaches you how to sew it.", GREEN), Line("Requires Tailoring (300)", RED))), "one you can't learn")
local known = Item(RECIPE, Line("Already known", RED), Line("Use: Teaches you.", GREEN), Line("Requires Tailoring (300)", WHITE))
assert(Is(known), "one you know, wherever the line is")
assert(Is(Item(RECIPE, Line("Requires Cooking (225)", RED))), "one with no Use line")

-- A schematic for a pet you have: its own line comes after the one of the pet it makes.
local function Schematic(...)
    return Item(RECIPE, Line("Schematic: Squirrel", WHITE), { leftText = "", type = MADE_ITEM }, Line("Squirrel", WHITE),
        Line("Already known", RED), Line("Use: Teaches you to summon it.", GREEN), Line("Use: Teaches you to make it.", GREEN), ...)
end
assert(not Is(Schematic(Line("Requires Engineering (75)", WHITE))), "the pet is known, the recipe isn't")
assert(Is(Schematic(Line("Requires Engineering (75)", WHITE), Line("Already known", RED))), "both are known")

local book = Item(RECIPE, Line("Classes: Druid", RED), Line("Requires Level 60", WHITE), Line("Use: Teaches Gift of the Wild.", GREEN))
kinds[book.link] = BOOK
assert(Is(book), "a book makes nothing, so what it needs is its own")

assert(Is(Item(ARMOR, Line("Goggles", WHITE), Line("Durability 0 / 40", RED), Line("Requires Engineering (205)", RED))), "gear that needs a skill")
assert(not Is(Item(ARMOR, Line("Helm", WHITE), Line("Durability 0 / 40", RED), { leftColor = RED })), "broken gear")
assert(not Is(Item(ARMOR, Line("Goggles", WHITE), Line("Requires Engineering (205)", WHITE))), "a skill you have")

-- Each item is read once, until something that could change the answer.
local before, frame = reads, frames[1]
assert(Is(bandage) and Is({ link = bandage.link, complete = true }) and reads == before, "stacks of one item share one read")
assert(#frames == 1)
Wait(2)
assert(#timers == 0 and not frame.events.TOOLTIP_DATA_UPDATE, "loading tooltips are watched for a moment only")
for _, name in ipairs({ "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "PLAYER_LEVEL_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE",
    "NEW_MOUNT_ADDED", "NEW_PET_ADDED" }) do
    for _, color in ipairs({ WHITE, RED }) do
        tips[bandage.link][2].leftColor = color
        frame:Fire(name)
        frame:Fire(name)
        assert(#timers == 1 and remarks == 0, "a burst draws once: " .. name)
        before = reads
        Wait(0.2)
        assert(remarks == 1 and Is(bandage) == (color == RED) and reads == before + 1, name)
        remarks = 0
        Wait(2)
    end
end

-- Reputation comes with every kill, so only the red ones are read again.
frame:Fire("SKILL_LINES_CHANGED")
Wait(0.2)
frame:Fire("UPDATE_FACTION")
assert(#timers == 0, "nothing is red")
local crest = Item(CONSUMABLE, Line("Crest", WHITE), Line("Requires Argent Dawn - Honored", RED))
local bread = Item(CONSUMABLE, Line("Bread", WHITE))
assert(Is(crest) and not Is(bread))
Wait(2)
before, remarks = reads, 0
frame:Fire("UPDATE_FACTION")
frame:Fire("UPDATE_FACTION")
Wait(0.2)
assert(reads == before + 1 and remarks == 0 and Is(crest), "still too low")
tips[crest.link][2].leftColor = WHITE
frame:Fire("UPDATE_FACTION")
Wait(0.2)
assert(reads == before + 2 and remarks == 1 and not Is(crest) and not Is(bread) and reads == before + 2, "high enough")
remarks = 0
Wait(2)

-- A tooltip still loading as it was read, by its own update and by one that names none.
for _, named in ipairs({ true, false }) do
    local late = Item(RECIPE, Line("Retrieving item information", WHITE))
    assert(not Is(late) and frame.events.TOOLTIP_DATA_UPDATE)
    local id = reads
    frame:Fire("TOOLTIP_DATA_UPDATE", 100000)
    assert(#timers == 1, "someone else's tooltip")
    frame:Fire("TOOLTIP_DATA_UPDATE", named and id or nil)
    Wait(0.2)
    assert(reads == id + 1 and remarks == 0, "the same answer draws nothing")
    tips[late.link] = { Line("Use: Teaches you.", GREEN), Line("Requires Alchemy (250)", RED) }
    frame:Fire("TOOLTIP_DATA_UPDATE", named and id or 100000)
    assert(#timers == 1, "an old one is forgotten")
    frame:Fire("TOOLTIP_DATA_UPDATE", named and id + 1 or nil)
    frame:Fire("TOOLTIP_DATA_UPDATE", named and id + 1 or nil)
    Wait(0.2)
    assert(remarks == 1 and reads == id + 2 and Is(late), "loaded, it is marked")
    remarks = 0
    Wait(1.5)
    local later = Item(RECIPE, Line("Retrieving item information", WHITE))
    assert(not Is(later))
    Wait(0.1)
    assert(frame.events.TOOLTIP_DATA_UPDATE, "one read as the watch ends gets its own")
    Wait(1.9)
    assert(#timers == 0 and not frame.events.TOOLTIP_DATA_UPDATE)
    before = reads
    tips[later.link] = nil
    assert(not Is(later) and reads == before + 1, "one that never loaded is read again as it is next drawn")
    tips[later.link] = { Line("Requires Alchemy (250)", RED) }
    assert(Is(later) and reads == before + 2 and Is(later) and reads == before + 2, "so is one with no tooltip at all")
    Wait(2)
end

-- Off: the next event drops them all, and on again starts afresh.
for _, key in ipairs({ "markUnusable", "enabled" }) do
    settings[key] = false
    frame:Fire("SKILL_LINES_CHANGED")
    assert(next(frame.events) == nil and #timers == 0, "off, it listens to nothing: " .. key)
    settings[key], before = true, reads
    assert(Is(bandage) and reads == before + 1 and frame.events.SKILL_LINES_CHANGED and frame.events.TOOLTIP_DATA_UPDATE)
    Wait(2)
end

print("Bags unusable items: OK")
