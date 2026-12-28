-- Run with Lua 5.1 from the repository root: Open Containers (NaowhForever_QoL/Loot/OpenContainers.lua).
-- With it on, a container in your bags is opened once nothing else is going on, one at a time, and its loot taken when
-- Auto Loot is off. It never uses an item in combat, in stealth, while casting, looting or holding something, or at a
-- window where a use would sell, mail, trade or bank it, and starts by itself when that ends. Locked boxes, quest items,
-- protected items and junk stay closed, and so does everything while your bags are nearly full. One that won't open is
-- left after two tries without holding up the rest. Off by default, it listens to nothing.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end
local function Noop() end

local PURSE, CLAM, BOX, GIFT, RELIC = 1, 2, 3, 4, 5
local settings = { enabled = true, openContainers = false, openContainersFree = 3 }
local bags, used, taken, timers, frames = {}, {}, {}, {}, {}
local state, windows, talks, locked, junk = {}, {}, {}, {}, {}
local setHook, boot, card
local free, now = 10, 100

local frameMethods = {
    SetScript = function(f, name, fn) f[name] = fn end,
    RegisterEvent = function(f, event)
        f.events[event] = true
        if event == "PLAYER_LOGIN" then boot = f end
    end,
    RegisterUnitEvent = function(f, event, unit) f.events[event] = unit end,
    UnregisterEvent = function(f, event) f.events[event] = nil end,
    UnregisterAllEvents = function(f) f.events = {} end,
}
local function CreateFrame()
    local f = setmetatable({ events = {} }, { __index = function(_, k) return frameMethods[k] or Noop end })
    frames[#frames + 1] = f
    return f
end
local S = { Get = function(k) return settings[k] end, Set = Noop }
local ns = {
    L = function(s) return s end, QoLSettings = S,
    ItemLocked = function(id) return locked[id] == true end,
    ScrapMarker = { IsScrap = function(id) return junk[id] == true end },
    Shared = { Bags = { IsQuest = function(quest, class) return quest.isQuestItem or quest.questID ~= nil or class == 12 end },
        Settings = { Page = function(page)
            return { Card = function(_, spec) spec.page = page; card = spec end }
        end } },
}
function ns.OnApply(fn) ns.Apply = fn end

local Talk = setmetatable({}, { __index = function(_, name) return name end })
local function Is(name) return function() return state[name] or false end end
local env = setmetatable({
    NaowhForever = ns, CreateFrame = CreateFrame, LOCKED = "Locked", NUM_BAG_SLOTS = 4, BACKPACK_CONTAINER = 0,
    Enum = { PlayerInteractionType = Talk },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_PlayerInteractionManager = { IsInteractingWithNpcOfType = function(kind) return talks[kind] == true end },
    C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, id == RELIC and 12 or 15 end,
        GetItemCount = function(id)
        local n = 0
        for _, item in pairs(bags) do if item.itemID == id then n = n + item.stackCount end end
        return n
    end },
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 8 or 0 end,
        GetContainerNumFreeSlots = function(bag)
            if bag == 0 then return free, 0 elseif bag == 1 then return 16, 1 end
            return nil
        end,
        GetContainerItemInfo = function(_, slot) return bags[slot] end,
        GetContainerItemQuestInfo = function(_, slot) return { isQuestItem = bags[slot].quest == true } end,
        UseContainerItem = function(_, slot) used[#used + 1] = slot end,
    },
    C_TooltipInfo = { GetBagItem = function(_, slot)
        return { lines = { { leftText = "Box" }, { leftText = bags[slot].picked == false and "Locked" or "Opens" } } }
    end },
    C_Timer = { NewTimer = function(delay, fn)
        local timer = { delay = delay, fn = fn, Cancel = function(self) self.off = true end }
        timers[#timers + 1] = timer
        return timer
    end },
    GetTime = function() return now end,
    InCombatLockdown = Is("combat"), UnitIsDeadOrGhost = Is("dead"), UnitOnTaxi = Is("taxi"), IsStealthed = Is("stealth"),
    SpellIsTargeting = Is("targeting"), UnitCastingInfo = Is("casting"), UnitChannelInfo = Is("channel"),
    GetCursorInfo = function() return state.cursor end, GetNumLootItems = function() return state.loot or 0 end,
    LootSlot = function(i) taken[#taken + 1] = i end,
    hooksecurefunc = function(target, name, fn) if target == S and name == "Set" then setHook = fn end end,
}, { __index = function(_, k) return windows[k] or _G[k] end })
env._G = env
Load({ "NaowhForever_QoL/Loot/OpenContainers.lua" }, env)
boot.OnEvent(boot, "PLAYER_LOGIN")

local function Watch()
    for _, f in ipairs(frames) do if f ~= boot then return f end end
end
local function Fire(event, ...)
    local f = Watch()
    if f.events[event] then f.OnEvent(f, event, ...) end
end
local function Run()
    local due = timers
    timers = {}
    local ran = false
    for _, timer in ipairs(due) do
        if not timer.off then
            ran = true
            timer.fn()
        end
    end
    return ran
end
local function Item(id, count, more)
    local item = { itemID = id, stackCount = count or 1, hasLoot = true, isLocked = false }
    for k, v in pairs(more or {}) do item[k] = v end
    return item
end
local function Changed()
    Fire("BAG_UPDATE_DELAYED")
    return Run()
end
local function Fresh(list)
    bags, used, taken, state, windows, talks, locked, junk = list, {}, {}, {}, {}, {}, {}, {}
    free = 10
    timers = {}
    ns.Apply()
    Run()
end

check("off, it listens to nothing and opens nothing", Watch() == nil and #timers == 0)
check("its switch and room are on the loot card", card.page == "QoL/Loot & Items" and card.into == "lootTrade"
    and card.rows[1].key == "openContainers" and card.rows[2].needs == "openContainers")

settings.openContainers = true
bags = { Item(PURSE), Item(CLAM, 2) }
setHook("openContainers")
check("switched on, it opens the first one, not both", Run() and #used == 1 and used[1] == 1)

Fire("LOOT_OPENED", false, true)
state.loot = 2
check("with Auto Loot off it takes what is inside", #taken == 0)
Fire("LOOT_OPENED", false, true)
check("every slot of it, last first", taken[1] == 2 and taken[2] == 1)
taken = {}
Fire("LOOT_OPENED", true, true)
Fire("LOOT_OPENED", false, false)
check("but nothing Auto Loot takes, and nothing off a corpse", #taken == 0)
bags[1] = nil
Changed()
check("the next one waits for the loot window", #used == 1)
state.loot = 0
Fire("LOOT_CLOSED")
Run()
check("then opens", #used == 2 and used[2] == 2)
bags[2].stackCount = 1
Changed()
bags[2] = nil
Changed()
check("and so does the rest of its stack, and then it is done", #used == 3 and not Run())
state.loot = 1
Fire("LOOT_OPENED", false, true)
check("a container you open yourself is left to you", #taken == 0)

Fresh({ Item(CLAM, 3) })
bags[1].stackCount = 4
Changed()
bags[1].stackCount = 5
Changed()
check("looting more of a container while one opens doesn't count as one that won't open", #used == 3)

Fresh({ Item(PURSE) })
talks.Merchant, now = true, now + 2
Run()
state.loot = 1
Fire("LOOT_OPENED", false, true)
check("even when the last one it tried never opened and you are busy since", #used == 1 and #taken == 0)

Fresh({ Item(PURSE, 1, { hasLoot = false }), Item(BOX, 1, { picked = false }), Item(GIFT, 1, { quest = true }),
    Item(CLAM, 1, { isLocked = true }), Item(RELIC) })
check("no loot, still locked, a quest item by its slot or its class, or on its way: none is used", #used == 0)
bags[5] = nil
bags[2].picked = nil
Changed()
check("a box opens once it is picked", used[1] == 2)
Fresh({ Item(PURSE), Item(CLAM) })
used, locked[PURSE], junk[CLAM] = {}, true, true
ns.Apply()
Run()
check("nor a protected one or one marked as junk", #used == 0)

for name, wake in pairs({ combat = "PLAYER_REGEN_ENABLED", dead = "PLAYER_UNGHOST", taxi = "PLAYER_CONTROL_GAINED",
    stealth = "UPDATE_STEALTH", targeting = "CURSOR_CHANGED", casting = "UNIT_SPELLCAST_STOP",
    channel = "UNIT_SPELLCAST_CHANNEL_STOP", cursor = "CURSOR_CHANGED" }) do
    Fresh({})
    bags, state[name] = { Item(PURSE) }, name == "cursor" and "item" or true
    Changed()
    check("held by " .. name, #used == 0)
    state[name] = nil
    Fire(wake)
    Run()
    check("and opened when that ends", #used == 1 and not Watch().events.CURSOR_CHANGED)
end
state.combat = true
Fire("BAG_UPDATE_DELAYED")
Fresh({})
bags = { Item(PURSE) }
Fire("BAG_UPDATE_DELAYED")
state.combat = true
Run()
check("nor used when a fight starts just before", #used == 0)
Fresh({})
state.combat, timers = true, {}
Fire("BAG_UPDATE_DELAYED")
check("in combat a bag change costs nothing", #timers == 0)

for _, name in ipairs({ "MerchantFrame", "MailFrame", "TradeFrame", "AuctionHouseFrame", "BankFrame", "GuildBankFrame" }) do
    Fresh({})
    bags, windows[name] = { Item(PURSE) }, { IsShown = function() return true end }
    Changed()
    check("never used with " .. name .. " open", #used == 0)
    windows[name] = { IsShown = function() return false end }
    Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
    Run()
    check("but once it closes", #used == 1)
end
for _, kind in ipairs({ "Merchant", "MailInfo", "TradePartner", "Auctioneer", "Banker", "AccountBanker", "GuildBanker",
    "CharacterBanker", "Gossip", "QuestGiver", "Trainer", "TaxiNode" }) do
    Fresh({})
    bags, talks[kind] = { Item(PURSE) }, true
    Changed()
    check("nor while the game says " .. kind .. ", whatever window shows", #used == 0)
end

Fresh({})
bags, free = { Item(PURSE) }, 2
Changed()
check("with too few free slots it stays closed, whatever a special bag has", #used == 0)
free = 3
Changed()
check("and opens at the number you set", #used == 1)

Fresh({ Item(BOX), Item(CLAM) })
Run()
check("one that doesn't open is tried twice", used[1] == 1 and used[2] == 1)
Run()
check("then left, and the next one opened", used[3] == 2)
bags[2] = nil
Changed()
Changed()
check("and not tried again", #used == 3)

Fresh({ Item(CLAM) })
for _ = 1, 3 do
    bags[1] = nil
    Fire("BAG_UPDATE_DELAYED")
    bags[1] = Item(CLAM)
    Changed()
end
check("one that comes while another opens doesn't count against it", #used == 4)

settings.openContainers = false
setHook("openContainers")
check("switched off, it stops at once", next(Watch().events) == nil and not Run())
settings.openContainers = true
Fresh({ Item(PURSE) })
state.stealth = true
Changed()
settings.openContainers = false
setHook("openContainers")
settings.openContainers = true
setHook("openContainers")
used = {}
Run()
state.stealth = nil
Fire("UPDATE_STEALTH")
Run()
check("switched off and on again while it waits, it still hears the wait end", #used == 1)

print(("test-open-containers: %d checks passed"):format(checks))
