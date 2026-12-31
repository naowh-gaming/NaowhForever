-- Loads the Bags module's Lock and Guard (NaowhForever_Bags/Rules) and its item button (View/Button.lua) against stub
-- frames, and checks: a locked item takes no right-click while a vendor, trade, mailbox or auction house is open, and no
-- click while Disenchant waits for its target; an unlocked item always takes both; Ctrl-right-click locks and unlocks,
-- and Alt-right-click opens the menu, on a blocked button too; deleting a locked item is stopped; Sell All Junk is
-- covered only while a locked grey item is in the bags, and sells the rest; and nothing is watched while Bags is off.
-- Run from the repo root: lua Tools/regression/test-bags-lock-guard.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local GREY, SWORD, CLOTH = 1, 2, 3
local slots = { { id = GREY, quality = 0 }, { id = SWORD, quality = 3 }, { id = CLOTH, quality = 1 } }

local made, timers, prints, sold, menus, hidden = {}, {}, {}, {}, 0, 0
local function Region()
    local r = setmetatable({ scripts = {}, events = {} }, { __index = function(_, key)
        if type(key) == "string" and key:find("^%u") then return noop end
    end })
    function r:SetScript(name, fn) self.scripts[name] = fn end
    function r:HookScript(name, fn) self.scripts[name] = fn end
    function r:RegisterEvent(event) self.events[event] = true end
    function r:UnregisterEvent(event) self.events[event] = nil end
    function r:UnregisterAllEvents() self.events = {} end
    function r:RegisterForClicks(...) self.clicks = { ... } end
    function r:RegisterForDrag(...) self.drag = ... end
    function r:SetShown(on) self.shown = on end
    function r:GetFrameLevel() return 1 end
    function r:GetFont() return "font", 12, "" end
    function r:CreateTexture() return Region() end
    function r:IsMouseOver() return true end
    return r
end

local alt, ctrl, cursor, targeting, current, gamepad = false, false, nil, false, nil, false
local account = {}
local keeps, combat, skipped = false, false, false
local B = {
    C = { BAGS = { 0 }, REAGENT_BAG = 5, SLOT = 37, MARK_IN = 2, MARK_SIZE = 10, MARK_ICON = 12, ICON_ZOOM = 0.08 },
    Settings = { Get = function(key) return key == "markSize" and 12 or key == "slotSize" and 37 or key == "stackSize" and 0
        or key == "font" and "" or false end },
    Themes = { Slot = function() return {} end, Dim = noop },
    Items = { Unwearable = noop }, Skins = { On = noop, Crop = noop },
    Mover = { Cancel = noop, Run = function(where, bags, test)
        for _, item in ipairs(slots) do
            if bags[1] == 0 and test(item) and not account.bagsLocked[item.id] then sold[#sold + 1] = item.id end
        end
        return where, bags
    end },
    Window = { Bags = function() return { 0, 5 } end },
}
local ns = {
    Bags = B, THEME = {}, L = tostring, Font = Region, Border = Region, Tooltip = noop,
    AccountSettings = function() return account end,
    Print = function(text) prints[#prints + 1] = text end,
    Confirm = function(_, yes) yes() end,
    UI = { FontPath = tostring },
    Shared = { Style = { RED_RGB = {} }, Parts = { HudFont = noop } },
}
local env = setmetatable({
    Enum = { BagIndex = { ReagentBag = 5 }, ItemQuality = { Poor = 0 }, BagSlotFlags = { ExcludeJunkSell = 32 } }, BACKPACK_CONTAINER = 0, ITEM_QUALITY_COLORS = {},
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and #slots or 0 end,
        GetContainerItemInfo = function(bag, slot)
            local item = bag == 0 and slots[slot]
            return item and { itemID = item.id, quality = item.quality, hyperlink = "item:" .. item.id } or nil
        end,
        GetContainerItemQuestInfo = noop,
        GetBackpackSellJunkDisabled = function() return keeps end, GetBagSlotFlag = function() return false end,
    },
    C_Item = { GetItemIDByGUID = function(guid) return tonumber(guid) end },
    C_Spell = { IsCurrentSpell = function(spell) return spell == current end },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    InputUtil = { IsGamepadUIEnabled = function() return gamepad end },
    InCombatLockdown = function() return combat end,
    SmartNavigation_MarkFrameIgnored = function(_, only) assert(only and not combat); skipped = true end,
    SmartNavigation_ClearIgnoreStatus = function() assert(not combat); skipped = false end,
    StaticPopup_Hide = function() hidden = hidden + 1 end,
    SpellIsTargeting = function() return targeting end,
    IsAltKeyDown = function() return alt end, IsControlKeyDown = function() return ctrl end, IsModifierKeyDown = noop,
    GetCursorInfo = function() if cursor then return "item", cursor end end, ClearCursor = function() cursor = nil end,
    SetItemButtonTexture = noop, SetItemButtonCount = noop, SetItemButtonDesaturated = noop,
    CreateFont = Region, MerchantSellAllJunkButton = Region(),
    CreateFrame = function(kind, _, parent)
        local f = Region()
        f.kind, f.parent = kind, parent
        if kind == "ItemButton" then
            for _, key in ipairs({ "icon", "Count", "Mask", "NormalTexture", "PushedTexture", "IconBorder",
                "IconOverlay",
                "IconOverlay2", "IconQuestTexture", "Highlight", "HighlightTexture", "NewItemTexture", "flash", "Cooldown" }) do f[key] = Region() end
            function f:SetID(id) self.id = id end
            function f:GetID() return self.id end
            function f:GetParent() return { GetID = function() return 0 end } end
        end
        made[#made + 1] = f
        return f
    end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G })
env._G = env
env.NaowhForever = ns
function B.Items.Facts(_, slot)
    local item = slots[slot]
    return { id = item.id, link = "item:" .. item.id, quality = item.quality }
end
setfenv(assert(loadfile("Shared/Game/Bags.lua")), env)()
account.bagsLocked = { [GREY] = true }
Check("saved locks work before Bags loads", ns.ItemLocked(GREY) and not ns.ItemLocked(CLOTH) and ns.LockedJunk())
slots[1].quality = nil
Check("a locked item awaiting quality blocks bulk sale", ns.LockedJunk())
slots[1].quality = 0
do
    local f = assert(io.open("NaowhForever_QoL/Loot/Restock.lua", "rb"))
    local body = assert(f:read("*a"):match("(local function SellJunk%(%)%s+.-)local function Bundles"))
    f:close()
    local bulk, selective = 0, 0
    local merchant = {
        IsSellAllJunkEnabled = function() return true end, GetNumJunkItems = function() return 1 end,
        SellAllJunkItems = function() bulk = bulk + 1 end,
    }
    local sell = setfenv(assert(loadstring(body .. "return SellJunk")), {
        ns = ns, C_MerchantFrame = merchant, S = { Get = function(key) return key == "sellJunk" end },
    })()
    sell()
    Check("no bulk sale when selective selling is unavailable", bulk == 0)
    ns.BankMarker = { On = function() return false end, SellGreys = function() selective = selective + 1 end }
    sell()
    Check("locked grey routes to selective sale with Bags unloaded", bulk == 0 and selective == 1)
    account.bagsLocked = nil
    sell()
    Check("bulk sale remains available without locks", bulk == 1)
    ns.BankMarker = nil
end
Check("no locks allow bulk sale", not ns.LockedJunk())
for _, path in ipairs({ "Rules/Lock.lua", "Rules/Guard.lua", "View/Button.lua" }) do
    setfenv(assert(loadfile("NaowhForever_Bags/" .. path)), env)()
end
local buttons = {}
B.Grid = { Guard = function() for _, button in ipairs(buttons) do B.Button.Guard(button) end end }
for slot = 1, #slots do
    buttons[slot] = B.Button.New({}, 0, slot)
    buttons[slot]:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    B.Button.Draw(buttons[slot])
end
B.Button.OnMenu(function() menus = menus + 1 end)
local grey, sword, cloth = unpack(buttons)

local function RunTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local function Takes(button, click)
    for _, name in ipairs(button.clicks) do if name == click .. "Up" then return true end end
    return false
end
-- A release runs OnMouseUp, then OnClick when the button takes that click by then.
local function Click(button, click)
    button.scripts.OnMouseUp(button, click)
    if Takes(button, click) then button.scripts.OnClick(button, click) end
    RunTimers()
end
local events
local function Fire(event, ...)
    local service = { MERCHANT = "MerchantFrame", TRADE = "TradeFrame", MAIL = "MailFrame", AUCTION_HOUSE = "AuctionHouseFrame" }
    local frame = service[event:match("^(.*)_SHOW$") or event:match("^(.*)_CLOSED$")]
    if frame then env[frame] = { IsShown = function() return event:find("_SHOW$") ~= nil end } end
    if events.events[event] then events.scripts.OnEvent(events, event, ...) end
end

local before = #made
B.Guard.Apply(false)
Check("off, nothing is made or watched", #made == before)
B.Guard.Apply(true)
events = made[#made]

ctrl = true
Click(sword, "RightButton")
Check("Ctrl-right-click locks an item", B.Lock.Is(SWORD))
Click(sword, "RightButton")
Check("and unlocks it", not B.Lock.Is(SWORD))
Click(sword, "RightButton")
ctrl = false
Check("away from any window a locked item takes both clicks", Takes(sword, "LeftButton") and Takes(sword, "RightButton"))

for _, place in ipairs({ "MERCHANT", "TRADE", "MAIL", "AUCTION_HOUSE" }) do
    Fire(place .. "_SHOW")
    Check(place .. " open: a locked item takes no right-click", not Takes(sword, "RightButton") and Takes(sword, "LeftButton"))
    Check(place .. " open: other items do", Takes(cloth, "RightButton"))
    B.Guard.Apply(false)
    B.Guard.Apply(true)
    Check(place .. " open after re-enable", not Takes(sword, "RightButton"))
    Fire(place .. "_CLOSED")
    Check(place .. " closed: it takes right-clicks again", Takes(sword, "RightButton"))
end

Fire("MERCHANT_SHOW")
prints = {}
Click(sword, "RightButton")
Check("a blocked right-click says why", #prints == 1 and prints[1]:find("item:2", 1, true))
Click(sword, "LeftButton")
Click(cloth, "RightButton")
Check("no other click does", #prints == 1)
alt = true
Click(sword, "RightButton")
alt = false
Check("Alt-right-click still opens the menu, once", menus == 1 and #prints == 1)
ctrl = true
Click(sword, "RightButton")
Check("Ctrl-right-click unlocks a blocked item and doesn't lock it back", not B.Lock.Is(SWORD) and Takes(sword, "RightButton"))
Click(sword, "RightButton")
ctrl = false
Check("and locking at the vendor blocks it at once", B.Lock.Is(SWORD) and not Takes(sword, "RightButton"))

local function Cover()
    for _, f in ipairs(made) do if f.parent == env.MerchantSellAllJunkButton then return f end end
end
Check("no locked grey item, so Sell All Junk is the game's", Cover() == nil)
slots[4] = { id = 4, quality = 0 }
B.Lock.Set(GREY, true)
Check("locking a grey item covers it", Cover() and Cover().shown == true)
B.Guard.Apply(false)
B.Guard.Apply(true)
Check("re-enabling at an open merchant restores both guards", Cover().shown and not Takes(sword, "RightButton"))
Cover().scripts.OnClick()
Check("and the cover sells only the other grey items", #sold == 1 and sold[1] == 4)
Check("without the Gamepad UI its buttons are left alone", not skipped)
keeps = true
Cover().scripts.OnClick()
Check("a bag the game leaves out of Sell All Junk is left out too", #sold == 1 and not ns.LockedJunk())
keeps = false
gamepad = true
Fire("BAG_UPDATE_DELAYED")
Check("in the Gamepad UI the button under the cover can't be picked", skipped)
combat = true
B.Lock.Set(GREY, false)
Check("nothing is changed in combat", skipped)
combat = false
Fire("PLAYER_REGEN_ENABLED")
Check("restored on combat exit without a bag change", not skipped and not events.events.PLAYER_REGEN_ENABLED)
gamepad = false
B.Lock.Set(GREY, true)
B.Lock.Set(GREY, false)
Check("unlocking it uncovers the game's button", Cover().shown == false)
B.Lock.Set(GREY, true)
local bought = table.remove(slots, 1)
Fire("BAG_UPDATE_DELAYED")
Check("so does selling it by hand", Cover().shown == false)
table.insert(slots, 1, bought)
Fire("BAG_UPDATE_DELAYED")
Check("and buying it back covers it again", Cover().shown == true)
Fire("MERCHANT_CLOSED")
Check("so does leaving", Cover().shown == false and Takes(grey, "RightButton"))

targeting, current = true, 13262
Fire("CURRENT_SPELL_CAST_CHANGED")
Check("Disenchant waiting for its target: a locked item takes no click", #sword.clicks == 0 and Takes(cloth, "LeftButton"))
Check("nor a drag, which the game runs as a click", sword.drag == nil)
prints = {}
Click(sword, "LeftButton")
Check("and says why", #prints == 1)
current = 7418
Fire("CURRENT_SPELL_CAST_CHANGED")
Check("another spell may target it", Takes(sword, "LeftButton") and sword.drag == "LeftButton")
targeting = false

cursor, prints = SWORD, {}
Fire("DELETE_ITEM_CONFIRM", "Sword", 3, 0, 0, tostring(SWORD))
RunTimers()
Check("deleting a locked item lets go of it and says why", cursor == nil and #prints == 1 and hidden == 0)
cursor = CLOTH
Fire("DELETE_ITEM_CONFIRM", "Cloth", 1, 0, 0, tostring(CLOTH))
Check("other items may be deleted", cursor == CLOTH and #prints == 1)
gamepad = true
Fire("DELETE_ITEM_CONFIRM", "Sword", 3, 0, 0, tostring(SWORD))
Check("in the Gamepad UI the dialog is hidden", hidden == 0)
RunTimers()
Check("a frame later", hidden > 0)

Fire("MAIL_SHOW")
B.Guard.Apply(false)
Check("turned off, the buttons take every click and nothing is watched", Takes(sword, "RightButton") and next(events.events) == nil)
print(("PASS bags lock guard (%d checks)"):format(checks))
