-- Loads what counts as new in the bags (NaowhForever_Bags/Rules/News.lua) on stub bags and a stub clock, and checks:
-- an item stays new when you point at it, though the game then forgets it, and when it moves to another slot; closing
-- the bags ends it for what you saw, at once or after the time you picked, counted from when they closed; Until You Clear
-- Them lasts through a reload; Clear takes every new item or only the ones it is given; what left your bags is
-- forgotten; nothing is new in the bank; and with nothing new no item is looked up.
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
        C_Item = { GetItemGUID = function(spot)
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

mine = nil
Reload()
Loot(0, 2, 2, "cloth")
Check("before the character's record is there, the game's own mark counts", News.Is(0, 2) and News.Any(BAGS))

print(("PASS bags news: %d checks"):format(checks))
