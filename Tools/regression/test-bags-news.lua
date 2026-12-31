-- Loads what counts as new in the bags (NaowhForever_Bags/Rules/News.lua) on stub bags and a stub clock, and checks:
-- an item stays new when you point at it, though the game then forgets it, and when it moves to another slot; closing
-- the bags ends it for what you saw, at once or after the time you picked, counted from when they closed; Until You Clear
-- Them lasts through a reload; Clear takes every new item or only the ones it is given; what left your bags is
-- forgotten; nothing is new in the bank; and with nothing new no item is looked up. With Only New Kinds, more of what
-- you carried when the bags last closed isn't new, on its own stack or another, but gear is.
-- Run from the repo root: lua Tools/regression/test-bags-news.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local BAGS = { [0] = true, [1] = true }
local settings, mine, now, lookups = { newKeep = "close" }, {}, 1000, 0
local slots, flagged = {}, {}
local function At(bag, slot) return slots[bag .. ":" .. slot] end
local function Loot(bag, slot, id, guid)
    slots[bag .. ":" .. slot] = { id = id, guid = guid }
    flagged[guid] = true
end

local News, told
local function Reload()
    local B = { Settings = { Get = function(key) return settings[key] end }, C = { BANK_BAGS = { 6 }, ACCOUNT_BAGS = { 12 } } }
    local ns = { Bags = B, Shared = { Inventory = { Mine = function() return mine end } } }
    local env = setmetatable({
        _G = { NaowhForever = ns },
        time = function() return now end,
        ItemLocation = { CreateEmpty = function()
            return { SetBagAndSlot = function(self, bag, slot) self.bag, self.slot = bag, slot end }
        end },
        C_Container = { GetContainerNumSlots = function() return 4 end,
            GetContainerItemID = function(bag, slot) return At(bag, slot) and At(bag, slot).id end },
        C_NewItems = {
            IsNewItem = function(bag, slot) return At(bag, slot) ~= nil and flagged[At(bag, slot).guid] == true end,
            RemoveNewItem = function(bag, slot) flagged[At(bag, slot).guid] = nil end },
        Enum = { ItemClass = { Weapon = 2, Armor = 4 } },
        C_Item = { GetItemInfoInstant = function(id) return id, "", "", "", 1, id >= 200 and 2 or id >= 100 and 4 or 7 end, GetItemGUID = function(spot)
            lookups = lookups + 1
            return assert(At(spot.bag, spot.slot), "looked up an empty slot").guid
        end },
    }, { __index = _G })
    setfenv(assert(loadfile("NaowhForever_Bags/Rules/News.lua")), env)()
    News, told = B.News, 0
    News.OnChange(function() told = told + 1 end)
end
local function Close(...)
    for _, key in ipairs({ ... }) do
        local bag, slot = key:match("(%d):(%d)")
        News.Closed(tonumber(bag), tonumber(slot))
    end
end

Reload()
slots["0:1"] = { id = 1, guid = "old" }
Check("an item you had isn't new", not News.Is(0, 1) and not News.Any(BAGS))
Check("and with nothing new nothing is looked up", lookups == 0)

Loot(0, 2, 2, "cloth")
Loot(0, 3, 3, "herb")
Check("what you pick up is", News.Is(0, 2) and News.Is(0, 3) and News.Any(BAGS))
flagged.cloth = nil
Check("and stays new after you point at it", News.Is(0, 2) and not News.Is(0, 1))
slots["6:1"], slots["12:1"] = slots["0:2"], slots["0:3"]
Check("but not once it is in the bank, whatever the game says", not News.Is(6, 1) and not News.Is(12, 1)
    and not News.Any({ [6] = true, [12] = true }))
slots["6:1"], slots["12:1"] = nil, nil
slots["1:1"], slots["0:2"] = slots["0:2"], nil
Check("and after a sort moves it", News.Is(1, 1))
Close("0:1", "0:2", "1:1")
Check("closing the bags ends it for what they showed", not News.Is(1, 1) and News.Is(0, 3) and flagged.herb)
News.Age(BAGS)
Check("one in a folded section is still new next time", News.Is(0, 3))
Close("0:3")
Check("until you have seen it", not News.Is(0, 3) and not flagged.herb and next(mine.newItems) == nil)

slots["1:1"] = nil
settings.newKeep = "ten"
Loot(0, 3, 3, "herb")
Check("picking up more of it makes it new again", News.Is(0, 3))
now = now + 900
News.Age(BAGS)
Check("the time doesn't count until you've seen it", News.Is(0, 3))
Close("0:3")
now = now + 599
News.Age(BAGS)
Close("0:3")
Check("kept for ten minutes, it is new nine minutes on", News.Is(0, 3) and flagged.herb)
now = now + 1
Check("and doesn't move while the bags are open", News.Is(0, 3))
News.Age(BAGS)
Check("then it isn't, from when the bags first closed on it", not News.Is(0, 3) and not flagged.herb)

settings.newKeep = "clear"
Loot(0, 2, 2, "cloth")
Loot(0, 4, 2, "cloth2")
Loot(0, 3, 3, "herb")
News.Any(BAGS)
Check("each is new", News.Is(0, 2) and News.Is(0, 4) and News.Is(0, 3))
Close("0:2", "0:3", "0:4")
flagged, now = {}, now + 1000000
Reload()
News.Age(BAGS)
Check("until you clear them lasts through a logout", News.Is(0, 2) and News.Is(0, 3) and News.Is(0, 4))
News.Clear(BAGS, { [2] = true })
Check("clearing one item takes every stack of it", not News.Is(0, 2) and not News.Is(0, 4) and News.Is(0, 3) and told == 1)
flagged.herb = true
News.Clear(BAGS)
Check("clearing them all takes the rest", not News.Any(BAGS) and not flagged.herb and told == 2)

Loot(0, 2, 2, "cloth")
News.Is(0, 2)
slots["0:2"] = nil
News.Age(BAGS)
Check("a sold item is forgotten", next(mine.newItems) == nil)

Loot(0, 2, 2, "cloth")
News.Is(0, 2)
Close("0:2")
settings.newKeep = "close"
now = now + 1
News.Age(BAGS)
Check("going back to until the bags close ends what you'd seen", not News.Is(0, 2) and not flagged.cloth)

local ARMOR, WEAPON, SHARD = 100, 200, 5
local function Shut()
    for _, slot in ipairs({ 1, 2, 3, 4 }) do News.Closed(0, slot) News.Closed(1, slot) end
    News.Remember(BAGS)
end
local function Restart(only)
    slots, flagged, mine, settings.newKeep, settings.newKinds = {}, {}, {}, "close", only
    slots["0:1"], slots["0:2"] = { id = 2, guid = "cloth" }, { id = ARMOR, guid = "helm" }
    slots["0:3"] = { id = SHARD, guid = "shard1" }
    Reload()
    Shut()
end
Restart(false)
flagged.cloth = true
Check("off, a stack that grew is new, as before, and nothing is noted", News.Is(0, 1) and mine.carried == nil)
Restart(true)
flagged.cloth = true
Loot(1, 1, 2, "cloth2")
Loot(1, 2, SHARD, "shard2")
Check("on, a stack that grew isn't new", not News.Is(0, 1))
Check("nor is a second stack, or another soul shard", not News.Is(1, 1) and not News.Is(1, 2) and not News.Any(BAGS))
Loot(1, 3, 3, "herb")
Loot(1, 4, ARMOR, "helm2")
slots["0:4"], mine.carried[WEAPON] = nil, true
Loot(0, 4, WEAPON, "sword2")
Check("a weapon you have the same of is new too", News.Is(0, 4))
slots["0:4"] = nil
Check("something you had none of is", News.Is(1, 3))
Check("and so is gear, though you have the same", News.Is(1, 4) and not News.Is(0, 2))
flagged = {}
Check("both stay new when pointed at", News.Is(1, 3) and News.Is(1, 4))
flagged.herb = true
Check("and when more of it comes before you closed the bags", News.Is(1, 3))
flagged.cloth = true
Shut()
Check("closing the bags ends the game's mark on the ones that weren't", not flagged.cloth and not flagged.herb)
flagged.herb = true
Check("and from then on you carry it", not News.Is(1, 3))
slots["1:3"], flagged = nil, {}
Shut()
Loot(1, 3, 3, "herb2")
Check("used up and gone when the bags closed, it is new again", News.Is(1, 3))
News.Clear(BAGS)
flagged.herb2 = true
Check("cleared by hand, more of it isn't new, even before the bags close", not News.Is(1, 3))

Restart(true)
settings.newKeep = "clear"
Loot(1, 3, 3, "herb")
News.Is(1, 3)
Shut()
Loot(1, 4, 3, "herb2")
Check("while the first is kept as new, more of it is new beside it", News.Is(1, 3) and News.Is(1, 4))
Reload()
flagged.cloth = true
settings.newKinds = false
Check("turned off, what was noted counts for nothing", News.Is(0, 1))
settings.newKinds, mine.newItems.cloth = true, nil
Check("what you carry is remembered through a reload", not News.Is(0, 1) and News.Is(1, 3))
mine.carried = "broken"
Check("a damaged record doesn't break it", News.Is(0, 1))
mine.carried, settings.newKinds = nil, true
Reload()
Loot(0, 4, 2, "cloth3")
Check("just turned on, nothing is known yet and all is new as before", News.Is(0, 4))
slots["6:1"], flagged.vault = { id = 9, guid = "vault" }, true
News.Closed(6, 1)
Check("the bank's items are left alone", flagged.vault)
slots, flagged, mine, settings.newKeep, settings.newKinds = {}, {}, nil, "close", nil

mine = nil
Reload()
Loot(0, 2, 2, "cloth")
Check("before the character's record is there, the game's own mark counts", News.Is(0, 2) and News.Any(BAGS))

print(("PASS bags news: %d checks"):format(checks))
