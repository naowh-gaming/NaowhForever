-- Run with Lua 5.1 from the repository root: Upgrade Marks on quest rewards (NaowhForever_BiS/StatWeights/UI/Marks.lua).
-- The game sets each reward button's quality before filling it in and again once its item data loads, after it is
-- shown. The coin goes on the choice that sells for most, among two or more, drawn with the game's coin-gold atlas:
-- Forever has no coin-gold-20x20, so the badge showed only its dark backing.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Noop() end
local hooks = {}
local settings = { upgradeMarks = false }
local listeners = {}
local S = { Get = function(k) return settings[k] end, OnChange = function(fn) listeners[#listeners + 1] = fn end }
local applies = {}

local made = {}
local function Region()
    return { SetShown = function(self, on) self.shown = on end, SetText = function(self, text) self.text = text end, SetTextColor = Noop,
        SetSize = Noop, SetFont = Noop, ClearAllPoints = Noop, SetPoint = Noop }
end
local Parts = {
    ItemMarks = function(owner)
        local set = { level = Region(), shade = Region(), up = Region(), ClearAllPoints = Noop, SetAllPoints = Noop,
            Show = function(self) self.shown = true end, Hide = function(self) self.shown = false end }
        made[owner] = set
        return set
    end,
    ItemBadge = function(_, _, atlas) local badge = Region(); badge.atlas = atlas; return badge end,
    PaintItemMarks = function(set, _, _, _, up) set.arrow = up end,
}

local fills, event, evaluate, writeTip, listening, notice
local auction, dialogue = "Blizzard_AuctionHouseUI", "DialogueUI"
local loaded, installed, enabled = {}, { [auction] = true }, { [auction] = 2, [dialogue] = 0 }
local ns = {
    Print = function(message) notice = message end, L = tostring,
    StatWeights = { Settings = S, FillsEmpty = function(id) return id == fills end },
    Shared = { Parts = Parts, Items = { SlotsFor = function() return nil end },
        Style = { UPGRADE_RGB = { r = 0, g = 1, b = 0 } } },
    OnApply = function(fn) applies[#applies + 1] = fn end,
    GamepadStandDown = function() return false end,
}

local ROD, BOOTS = 2950, 2949
local prices = { ["link:" .. ROD] = 3476, ["link:" .. BOOTS] = 1200 }
local rewardsFrame = { RewardButtons = {} }
local env = setmetatable({
    NaowhForever = ns,
    GetTime = function() return 1 end,
    C_Item = {
        GetItemInfo = function(link) if link == "link:999" then return nil end return "Item", link, 2, 1, 1, "", "", 1, "", 1, prices[link] end,
        GetItemInfoInstant = function(link) return tonumber(tostring(link):match("%d+")) end,
    },
    UnitName = function() return "Tester" end,
    C_AddOns = {
        IsAddOnLoaded = function(name) return loaded[name] end,
        DoesAddOnExist = function(name) return installed[name] end,
        GetAddOnEnableState = function(name, who) assert(who == "Tester") return enabled[name] end,
    },
    CreateFrame = function() return {
        RegisterEvent = function(_, name) listening = name end,
        UnregisterAllEvents = function() listening = nil end,
        SetScript = function(_, _, fn) event = fn end,
    } end,
    hooksecurefunc = function(target, name, fn)
        if type(target) == "string" then hooks[target] = name else hooks[name] = fn end
    end,
    QuestInfoFrame = { rewardsFrame = rewardsFrame },
    GetQuestItemLink = function(kind, index)
        local button = rewardsFrame.RewardButtons[index]
        return button and button.item and ("link:" .. button.item) or nil
    end,
}, { __index = _G })
env._G = env

Load({ "NaowhForever_BiS/StatWeights/UI/Marks.lua" }, env)

local function Button(index)
    local button = { index = index, Icon = { GetHeight = function() return 37 end } }
    function button.IsShown(self) return self.shown == true end
    function button.GetID(self) return self.id end
    function button.GetParent() return rewardsFrame end
    rewardsFrame.RewardButtons[index] = button
    return button
end

-- What QuestInfo_ShowRewards does: a button's quality is set before it is filled in and shown, then again from its
-- item-load callback, which runs at once for an item already loaded.
local function FirstOpen(items)
    for i = 1, #rewardsFrame.RewardButtons do rewardsFrame.RewardButtons[i].shown = false end
    for i, item in ipairs(items) do
        local button = rewardsFrame.RewardButtons[i] or Button(i)
        if hooks.SetItemButtonQuality then hooks.SetItemButtonQuality(button) end
        button.item, button.objectType, button.type, button.id, button.shown = item, "item", "choice", i, true
        if hooks.SetItemButtonQuality then hooks.SetItemButtonQuality(button) end
    end
end

local function Coin(index)
    local set = made[rewardsFrame.RewardButtons[index]]
    return set ~= nil and set.shown == true and set.coin.shown == true
end

for _, fn in ipairs(applies) do fn() end
check("off by its switch, it hooks nothing", next(hooks) == nil)

settings.upgradeMarks = true
for _, fn in ipairs(listeners) do fn("upgradeMarks") end
check("switching it on hooks the quest reward painters",
    hooks.QuestInfo_ShowRewards ~= nil and hooks.SetItemButtonQuality ~= nil)

FirstOpen({ ROD, BOOTS })
check("on first open the coin goes on the choice that sells for most", Coin(1))
check("and not on the other one", not Coin(2))
check("drawn with the coin-gold atlas the game's money frames use",
    made[rewardsFrame.RewardButtons[1]].coin.atlas == "coin-gold")

FirstOpen({ BOOTS, ROD })
check("the next quest moves the coin to its own best seller", Coin(2) and not Coin(1))

FirstOpen({ ROD })
check("a single choice gets no coin", not Coin(1))

fills = BOOTS
FirstOpen({ ROD, BOOTS })
local boots, rod = made[rewardsFrame.RewardButtons[2]], made[rewardsFrame.RewardButtons[1]]
check("a reward for an empty slot gets the arrow", boots.shown and boots.arrow == true)
check("with no percent, as the weights give it no worth", boots.level.text == "")
check("the other choice gets none", rod.arrow == false)
check("wait for enabled auction addon", listening == "ADDON_LOADED")
env.AuctionHouseTableCellItemDisplayMixin = {}
loaded[auction] = true
event(nil, "ADDON_LOADED", auction)
check("absent Dialogue UI does not keep listener", not listening and hooks.UpdateDisplay)
installed[dialogue] = true
for _, fn in ipairs(applies) do fn() end
check("disabled Dialogue UI does not keep listener", not listening)
enabled[dialogue] = 2
for _, fn in ipairs(applies) do fn() end
check("enabled but unloaded Dialogue UI", listening == "ADDON_LOADED")
settings.upgradeMarks = false
for _, fn in ipairs(listeners) do fn("upgradeMarks") end
check("off unregisters while awaiting Dialogue UI", not listening)
settings.upgradeMarks = true
for _, fn in ipairs(listeners) do fn("upgradeMarks") end
check("re-enable restores listener", listening == "ADDON_LOADED")
loaded[dialogue] = true
env.DialogueUIAPI = { AddItemEvaluator = function(name, evaluateItem, write)
    assert(name == "NaowhForever" and not evaluate)
    evaluate, writeTip = evaluateItem, write
    return true
end }
event(nil, "ADDON_LOADED", "DialogueUI")
event(nil, "ADDON_LOADED", "DialogueUI")
check("late Dialogue UI registration, empty slot", evaluate("link:" .. BOOTS) and not evaluate("link:" .. ROD))
check("registration ends listening", not listening)
local up, ready = evaluate(nil)
check("missing link requests retry", not up and ready == false)
check("retry can show the upgrade", evaluate("link:" .. BOOTS))
up, ready = evaluate("link:999")
check("uncached items request a retry", not up and ready == false)
ns.Shared.Items.SlotsFor = function() return { 1 } end
ns.StatWeights.ActiveSpec = function() return nil end
ns.StatWeights.BestGain = function(id) if id == ROD then return 12.7 end end
local text
local tip = { AddLine = function(_, line) text = line end }
check("Dialogue UI uses NF gain", evaluate("link:" .. ROD) and writeTip(tip, "link:" .. ROD) and text == "NF +13%")
check("no fabricated percent", not writeTip(tip, "link:" .. BOOTS))
settings.upgradeMarks = false
check("Dialogue UI callbacks disabled", not evaluate("link:" .. BOOTS) and not writeTip(tip, "link:" .. ROD))
for _, fn in ipairs(listeners) do fn("upgradeMarks") end
check("switching it off hides the coin", not Coin(1))
check("reload notice after accepted registration", notice and notice:find("Reload", 1, true))
up, ready = evaluate(nil)
check("disabled does not request retries", not up and ready and not listening)
settings.upgradeMarks = true
for _, fn in ipairs(listeners) do fn("upgradeMarks") end
check("re-enable reuses evaluator", not listening and evaluate("link:" .. ROD))

print(("test-upgrade-marks-quest: %d checks passed"):format(checks))
