-- Which items that aren't gear the bags mark as unusable, read from their tooltips, and when they are read again.
-- Run from the repo root: lua5.1 Tools/regression/test-bags-unusable.lua
local RECIPE, CONSUMABLE = 9, 0
local RED, WHITE, ORANGE, GREEN = { r = 1, g = 0.125, b = 0.125 }, { r = 1, g = 1, b = 1 },
    { r = 1, g = 0.5, b = 0.25 }, { r = 0, g = 1, b = 0 }
local settings = { enabled = true, markUnusable = true }
local tips, classes, reads, frames, timers, remarks, now = {}, {}, 0, {}, {}, 0, 100

local function Line(text, color) return { leftText = text, leftColor = color } end

local B = { Settings = { Get = function(key) return settings[key] end },
    Button = { Remark = "remark" },
    Grid = { Each = function(fn, bags)
        assert(fn == "remark" and bags == nil, "the marks of both windows are drawn again")
        remarks = remarks + 1
    end } }
local env = setmetatable({
    NaowhForever = { Bags = B },
    Enum = { ItemClass = { Recipe = RECIPE } },
    ITEM_SPELL_KNOWN = "Already known", ITEM_SPELL_TRIGGER_ONUSE = "Use:", LOCKED = "Locked",
    C_TooltipInfo = { GetHyperlink = function(link)
        reads = reads + 1
        return tips[link] and { dataInstanceID = reads, lines = tips[link] }
    end },
    C_Item = { GetItemInfoInstant = function(link) return 1, nil, nil, nil, nil, classes[link] end },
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
assert(not Is({ link = "item:0", complete = true, gear = true }) and not Is({ link = "item:0" }))
assert(reads == 0 and #frames == 0, "gear and an item still loading are never read")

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

-- Each item is read once, until something that could change the answer.
local before, frame = reads, frames[1]
assert(Is(bandage) and Is({ link = bandage.link, complete = true }) and reads == before, "stacks of one item share one read")
assert(#frames == 1)
Wait(2)
assert(#timers == 0 and not frame.events.TOOLTIP_DATA_UPDATE, "loading tooltips are watched for a moment only")
for _, name in ipairs({ "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "PLAYER_LEVEL_CHANGED" }) do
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
