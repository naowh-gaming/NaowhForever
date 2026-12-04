-- Run with Lua 5.1 from the repository root: Bulk Buy takes over the game's split popup on a vendor
-- Shift-click, offers what the bags, gold and stock allow, and buys it in purchases of one stack at most.

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local settings = { enabled = true, bulkBuy = false }
local hooks, bought, printed = {}, {}, {}
local prompt, gamepad
local money = 1000000
local bags = {}
local merchant = {}

local S = {
    Get = function(key) return settings[key] end,
    Set = function(key, value) settings[key] = value end,
}

local split = { shown = false, owner = nil }
function split:IsShown() return self.shown end
function split:Hide() self.shown = false end

local ns = {
    QoLSettings = S,
    L = function(text) return text end,
    GamepadStandDown = function() return gamepad end,
    Print = function(text) printed[#printed + 1] = text end,
    OnApply = function() end,
    PromptText = function(title, text, _, onAccept, _, _, onType)
        prompt = { title = title, text = text, accept = onAccept, type = onType }
    end,
}

local function Hook(target, name, fn)
    if type(target) == "string" then target, name, fn = "global", target, name end
    hooks[#hooks + 1] = { target = target, name = name, fn = fn }
end

local env = setmetatable({
    NaowhForever = ns,
    hooksecurefunc = Hook,
    CreateFrame = function()
        return { RegisterEvent = function() end, SetScript = function() end }
    end,
    StackSplitFrame = split,
    BACKPACK_CONTAINER = 0,
    NUM_BAG_SLOTS = 1,
    bit = { band = function(a, b) return (a % (b * 2) >= b) and b or 0 end },
    GetMoney = function() return money end,
    GetMerchantItemID = function(index) return merchant[index] and merchant[index].itemID end,
    GetMerchantItemLink = function(index) return "[" .. merchant[index].name .. "]" end,
    GetMerchantItemMaxStack = function(index) return merchant[index].maxStack end,
    BuyMerchantItem = function(index, count) bought[#bought + 1] = { index, count } end,
    C_MerchantFrame = { GetItemInfo = function(index) return merchant[index].info end },
    C_Item = {
        GetItemFamily = function() return 0 end,
        GetItemMaxStackSizeByID = function(itemID) return itemID == 2512 and 200 or 20 end,
    },
    C_Container = {
        GetContainerNumFreeSlots = function(bag) return 0, bags[bag].family end,
        GetContainerNumSlots = function(bag) return #bags[bag].slots end,
        GetContainerItemInfo = function(bag, slot) return bags[bag].slots[slot] or nil end,
    },
    C_CurrencyInfo = { GetCoinTextureString = function(copper) return copper .. "c" end },
}, { __index = _G })
env._G = env

local chunk = assert(loadstring(Read("NaowhForever_QoL/Loot/BulkBuy.lua"), "BulkBuy"))
setfenv(chunk, env)
chunk()

local count = 0
local function Expect(name, ok)
    assert(ok, name)
    count = count + 1
    print("PASS " .. name)
end

local function SetHook()
    for _, hook in ipairs(hooks) do
        if hook.target == S and hook.name == "Set" then return hook.fn end
    end
end

local function ClickHook()
    for _, hook in ipairs(hooks) do
        if hook.name == "MerchantItemButton_OnModifiedClick" then return hook.fn end
    end
end

local function Open(button)
    split.shown, split.owner, split.down = true, button, nil
    for _, hook in ipairs(hooks) do
        if hook.target == split and hook.name == "OpenStackSplitFrame" then hook.fn(split, 20, button) end
    end
end

local function EmptyBags(slots)
    bags[0] = { family = 0, slots = {} }
    bags[1] = { family = 0, slots = {} }
    for i = 1, slots do bags[0].slots[i] = false end
end

local function Button(index)
    return { GetID = function() return index end }
end

local function Click(index)
    local button = Button(index)
    Open(button)
    prompt = nil
    local hook = ClickHook()
    if hook then hook(button) end
end

Expect("nothing is hooked while it is off", ClickHook() == nil)
settings.bulkBuy = true
SetHook()("bulkBuy")
Expect("turning it on hooks the merchant Shift-click", ClickHook() ~= nil)

merchant[1] = { itemID = 4540, name = "Tough Hunk of Bread", maxStack = 20,
    info = { name = "Tough Hunk of Bread", price = 25, stackCount = 1, numAvailable = -1 } }
EmptyBags(4)
Click(1)
Expect("the game's popup is taken away", not split.shown)
Expect("it asks up to what fits in the bags", prompt and prompt.title == "Buy how many Tough Hunk of Bread? Up to 80.")
Expect("starting at one stack", prompt.text == "20")
Expect("the total follows what is typed", prompt.type("50") == "Total 1250c")
Expect("too many says the most", prompt.type("81") == "You can buy up to 80.")
prompt.accept("50")
Expect("50 is bought as 20, 20 and 10", #bought == 3 and bought[1][2] == 20 and bought[2][2] == 20
    and bought[3][2] == 10)
Expect("and the purchase is printed", printed[1] == "Bought 50x [Tough Hunk of Bread] for 1250c.")

bought = {}
prompt.accept("81")
Expect("more than it allows buys nothing", #bought == 0)

bags[0].slots[1] = { itemID = 4540, stackCount = 15 }
Click(1)
Expect("a partial stack counts only its room", prompt.title == "Buy how many Tough Hunk of Bread? Up to 65.")

merchant[2] = { itemID = 2512, name = "Rough Arrow", maxStack = 200,
    info = { name = "Rough Arrow", price = 10, stackCount = 200, numAvailable = -1 } }
EmptyBags(3)
money = 15
Click(2)
Expect("one purchase is all the gold allows: the game's popup stays", split.shown and prompt == nil)
money = 1000000
Click(2)
bought = {}
prompt.accept("450")
Expect("arrows sold by 200 buy whole bundles", #bought == 2 and bought[1][2] == 200 and bought[2][2] == 200)

merchant[3] = { itemID = 4540, name = "Tough Hunk of Bread", maxStack = 20,
    info = { name = "Tough Hunk of Bread", price = 25, stackCount = 1, numAvailable = 30 } }
EmptyBags(4)
Click(3)
Expect("a limited stock caps it", prompt.title == "Buy how many Tough Hunk of Bread? Up to 30.")

merchant[4] = { itemID = 4540, name = "Token Bread", maxStack = 20,
    info = { name = "Token Bread", price = 0, stackCount = 1, numAvailable = -1, hasExtendedCost = true } }
Click(4)
Expect("an item paid in tokens keeps the game's popup", split.shown and prompt == nil)

local button = Button(1)
Open(button)
split.down, prompt = { SHIFT = true }, nil
ClickHook()(button)
Expect("a key held in the popup leaves it up", split.shown and prompt == nil)

Open(Button(1))
prompt = nil
ClickHook()(Button(1))
Expect("a popup open on another button is not taken", split.shown and prompt == nil)

Click(1)
prompt = nil
split.shown = true
ClickHook()(split.owner)
Expect("a popup left open from an earlier click is not taken", split.shown and prompt == nil)

gamepad = true
Click(1)
Expect("the Gamepad interface style keeps the game's popup", split.shown and prompt == nil)
gamepad = false

settings.bulkBuy = false
Click(1)
Expect("turned off, the hook does nothing", split.shown and prompt == nil)

print(count .. " bulk buy checks passed")
