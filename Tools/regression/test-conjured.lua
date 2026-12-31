-- Conjured items: click actions, full stacks, invalid trades, confirmations, resources and announcement consent.
local Load = dofile("Tools/regression/load_files.lua")
local base = "NaowhForever_Combat/AuraBuffs/"
local checks = 0
local function Check(value, label)
    assert(value, label)
    checks = checks + 1
end
local function noop() end
local function Widget()
    local w = { attrs = {}, scripts = {}, events = {} }
    function w:SetAttribute(k, value)
        assert(k:find("type") or k:find("spell"))
        if k:find("type") then assert(not value or value == "spell") end
        self.attrs[k] = value
    end
    function w:RegisterEvent(k) self.events[k] = true end
    w.RegisterUnitEvent = w.RegisterEvent
    function w:UnregisterAllEvents() self.events = {} end
    function w:SetScript(k, v) self.scripts[k] = v end
    function w:SetText(v) self.value = v end
    function w:SetDesaturated(v) self.dim = v end
    function w:SetShown(v) self.visible = v end
    function w:Hide() self.visible = false end
    function w:Show() self.visible = true end
    function w:CreateTexture() return Widget() end
    return setmetatable(w, { __index = function(_, k) if k:find("^%u") then return noop end end })
end

local function Run(class)
    local t = { inventory = {}, offered = {}, incoming = {}, frames = {}, calls = 0, party = true, guid = "friend",
        shards = 8, money = 0, tip = 0, chat = {}, now = 100, scans = 0, hooks = {} }
    local ns = { MEDIA = dofile("Tools/regression/core_media.lua"), L = function(s) return s end, THEME = {}, Shared = { Parts = { Press = noop } },
        HEALTHSTONES = { 9421, 19012, 5512 }, Font = Widget, Border = Widget, ThemeTint = function() return {} end,
        Color = function(c, label) assert(type(c) == "table") return label end,
        Print = function(s) t.last = s end, ItemLocked = function(id) return t.protected == id end }
    ns.OnApply = function(fn) t.apply = fn end
    ns.UI = { AttachMover = Widget, ModuleSettings = function(_, db)
        t.db = db
        return { Get = function(k) return db[k] end, OnChange = function(fn) t.onChange = fn end }
    end }
    function t.set(k, v) t.db[k] = v; t.onChange(k) end
    function t.put(n, id, count) t.inventory[n] = { itemID = id, stackCount = count } end
    function t.fire(k, ...)
        for _, frame in ipairs(t.frames) do
            if frame.events[k] then frame.scripts.OnEvent(frame, k, ...) end
        end
    end
    function t.click(cell, kind, down) cell.scripts.PostClick(cell, kind or "LeftButton", down) end
    local function ItemLink(offer)
        return offer and ("|Hitem:" .. offer.itemID .. ":0|h[x]|h")
    end
    function ns.ContextMenu(_, setup)
        t.menu = {}
        setup(nil, { CreateTitle = noop, CreateButton = function(_, name, fn)
            t.menu[name] = fn
            return { SetEnabled = noop }
        end })
    end
    local env = setmetatable({
        NaowhForever = ns, C_AddOns = { DoesAddOnExist = function() return false end },
        UnitClass = function(unit) local c = unit == "npc" and t.partnerClass or class return c, c end,
        UnitGUID = function(unit) return unit == "player" and "me" or t.guid end,
        CheckInteractDistance = function(_, range) assert(not t.combat and range == 2) return t.near end,
        InitiateTrade = function(unit) assert(unit == "target") t.opened = (t.opened or 0) + 1 end,
        IsShiftKeyDown = function() return t.shift end, UnitInParty = function() return t.party end,
        UnitInRaid = function() return t.raid and 1 end, IsInRaid = function() return t.raid end,
        IsInGroup = function() return t.party or t.raid end,
        InCombatLockdown = function() return t.combat end, issecretvalue = function(v) return v == "secret" end,
        C_SpellBook = { IsSpellKnown = function(id) return not t.unknown and id ~= t.skip end },
        C_Spell = { IsSpellUsable = function() return not t.low, t.low end, GetSpellTexture = noop },
        C_Item = { GetItemMaxStackSizeByID = function() return 20 end, GetItemIconByID = noop,
            GetItemCount = function(id) assert(id == 6265) return t.shards end },
        BACKPACK_CONTAINER = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 0,
        C_Container = {
            GetContainerNumSlots = function() t.scans = t.scans + 1; return 8 end,
            GetContainerItemInfo = function(_, i) return t.inventory[i] end,
            PickupContainerItem = function(_, i)
                assert(not t.cursor)
                t.cursor = t.inventory[i]
                t.picked = i
                if t.duringPickup then t.duringPickup() end
            end,
        },
        GetCursorInfo = function() if t.cursor then return "item", t.cursor.itemID end end,
        GetCursorMoney = function() return 0 end,
        ClearCursor = function() t.cursor = nil end,
        ClickTradeButton = function(i)
            assert(t.cursor and i <= 6 and not t.offered[i])
            if t.reject then error("not permitted") end
            t.calls = t.calls + 1
            if not t.delay then t.offered[i] = t.cursor end
            t.cursor = nil
        end,
        AcceptTrade = function() error("no automatic acceptance") end,
        TradeFrame = { IsShown = function() return not t.closed end },
        GetPlayerTradeMoney = function() return t.money end, GetTargetTradeMoney = function() return t.tip end,
        GetTradeTargetItemInfo = function(i) return t.incoming[i] end,
        GetTradeTargetItemLink = noop,
        GetTradePlayerItemLink = function(i) return ItemLink(t.offered[i]) end,
        GetTradePlayerItemInfo = function(i)
            local item = t.offered[i]
            if item then return "item", 1, item.stackCount end
        end,
        CreateFrame = function(_, name)
            local frame = Widget()
            t.frames[#t.frames + 1] = frame
            if name then t.row = frame end
            return frame
        end,
        GameTooltip_Hide = noop, GetTime = function() return t.now end,
        C_Timer = { After = function(_, fn) fn() end },
        C_ChatInfo = { InChatMessagingLockdown = function() return t.chatLocked end,
            SendChatMessage = function(message, channel) t.chat[#t.chat + 1] = channel .. message end },
        RegisterStateDriver = function(_, _, rule) assert(not t.combat and rule:find("combat")) end,
        UnregisterStateDriver = function() assert(not t.combat) end,
        hooksecurefunc = function(_, k, fn) t.hooks[k] = fn end,
    }, { __index = _G })
    env._G = env
    Load({ "Core/Features.lua", base .. "AuraBuffs.lua", base .. "View/Style.lua", base .. "View/BuffCell.lua" }, env)
    ns.AuraBuffs.Buffs = { DisplayOnly = function(id, spell)
        return (id and id == t.blocked) or (spell and spell == t.blocked)
    end }
    Load({ base .. "Conjured.lua", base .. "UI/Conjured.lua" }, env)
    t.c = ns.AuraBuffs.Conjured
    if t.apply then t.apply() end
    return t
end

local t = Run("MAGE")
Check(not t.db.conjured and #t.frames == 0, "off at login")
t.party = false
t.set("conjured", true)
Check(not t.row, "hidden while solo")
t.set("conjuredSolo", true)
Check(t.row.visible, "solo prep")
t.set("conjuredSolo", false)
Check(not t.row.visible, "solo prep off")
t.party = true
t.fire("GROUP_ROSTER_UPDATE")
local water, food = t.c.types[1].cell, t.c.types[2].cell
Check(water.attrs.spell1 == 468766 and food.attrs.spell1 == 28612, "highest ranks")
t.skip = 468766
t.fire("SPELLS_CHANGED")
Check(water.attrs.spell1 == 10140, "lower rank")
local scans = t.scans
t.low = true
t.fire("UNIT_POWER_UPDATE")
Check(not water.attrs.type1 and water.icon.dim and scans == t.scans, "low mana does not rescan")
t.low = false
t.fire("UNIT_POWER_UPDATE")
Check(water.attrs.type1 == "spell", "mana recovered")
t.put(1, 8079, 20)
t.put(2, 22895, 10)
t.fire("BAG_UPDATE_DELAYED")
Check(not water.attrs.type1 and water.attrs["shift-spell1"] == 10140, "stock never binds item use")
t.fire("TRADE_SHOW")
Check(water.offer and not water.attrs["shift-spell1"] and not food.offer, "only whole stacks")
t.click(water, "LeftButton", true)
t.click(water, "RightButton")
Check(t.calls == 0 and #t.chat == 0, "right-click and mouse down never offer or send")
t.click(water)
Check(t.calls == 1 and t.offered[1].itemID == 8079 and not water.offer, "one click, one stack")
t.click(water)
Check(t.calls == 1, "quota stops second click")
t.set("conjuredWater", 2)
t.click(water)
Check(t.calls == 2 and t.offered[2], "higher quota adds to next slot")
t.set("conjuredItems", "food")
Check(not water.visible and food.visible and not food.offer, "unselected items are not accepted in the offer")
t.fire("TRADE_CLOSED")
t.set("conjuredItems", "both")
t.set("conjuredStock", 1)
t.set("conjuredAnnounce", true)
t.click(water, "RightButton")
Check(t.menu and #t.chat == 0, "announcements require a second click")
t.menu.Raid()
Check(#t.chat == 0, "not in raid")
t.menu.Say()
t.menu.Say()
Check(#t.chat == 1 and t.chat[1]:find("1 full"), "verified count and repeat guard")
t.now, t.raid, t.inventory[1] = 140, true, nil
t.menu.Raid()
Check(#t.chat == 1, "stale stock cannot be announced")
t.set("conjured", false)
Check(not t.row.visible and not next(t.frames[1].events), "disable tears down events")

local function Attempt(change, name)
    local g = Run("MAGE")
    g.set("conjured", true)
    g.put(2, 8079, 20)
    g.fire("TRADE_SHOW")
    local cell = g.c.types[1].cell
    assert(cell.offer)
    change(g)
    g.click(cell)
    Check(g.calls == 0, name)
    return g
end
Attempt(function(g) g.guid = "different" end, "partner changed")
Attempt(function(g) g.guid = "secret" end, "partner unreadable")
Attempt(function(g) g.party = false end, "left group")
Attempt(function(g) g.combat = true end, "combat")
Attempt(function(g) g.money = 1 end, "outgoing gold")
Attempt(function(g) g.tip = 1 end, "incoming gold")
Attempt(function(g) g.money = "secret" end, "money hidden")
Attempt(function(g) g.incoming[1] = "item" end, "incoming item")
Attempt(function(g) g.incoming[7] = "item" end, "incoming enchant")
Attempt(function(g) g.offered[1] = { itemID = 42, stackCount = 20 } end, "unrelated item")
Attempt(function(g) g.offered[7] = g.inventory[2] end, "outgoing enchant slot")
Attempt(function(g) g.protected = 8079 end, "protected")
Attempt(function(g) g.blocked = 8079 end, "display only item")
Attempt(function(g) g.blocked = 468766 end, "display only spell")
Attempt(function(g) g.inventory[2].isLocked = true end, "busy slot")
Attempt(function(g) g.inventory[2].stackCount = 19 end, "stack changed")
Attempt(function(g) g.inventory[2] = nil end, "item removed")
Attempt(function(g) g.closed = true end, "window closed")
Attempt(function(g) g.db.conjuredManual = true end, "manual placement")
Attempt(function(g) g.fire("TRADE_ACCEPT_UPDATE", 1, 0) end, "accepted")
local rejected = Attempt(function(g) g.reject = true end, "placement refused")
Check(not rejected.cursor, "return the failed pickup")
Check(rejected.c.Manual() and not rejected.c.types[1].cell.offer, "client refusal forces manual placement")
rejected.fire("TRADE_CLOSED")
rejected.fire("TRADE_SHOW")
Check(not rejected.c.Manual() and rejected.c.types[1].cell.offer, "next trade resets the fallback")
local changed = Attempt(function(g) g.duringPickup = function() g.tip = 1 end end, "money changed during pickup")
Check(not changed.cursor and changed.c.Manual(), "return cursor on late trade changes")
local held = Attempt(function(g) g.cursor = { itemID = 1 } end, "occupied cursor")
Check(held.cursor.itemID == 1, "keep existing cursor item")
local lag = Run("MAGE")
lag.set("conjured", true)
lag.put(1, 8079, 20)
lag.delay = true
lag.fire("TRADE_SHOW")
lag.click(lag.c.types[1].cell)
lag.click(lag.c.types[1].cell)
Check(lag.calls == 1, "delayed trade update cannot double place")
local back = Run("MAGE")
back.set("conjured", true)
back.put(1, 8079, 20)
back.inventory[1].isLocked = true
back.fire("TRADE_SHOW")
Check(not back.c.types[1].cell.offer, "a stack on the cursor is not offered")
back.inventory[1].isLocked = nil
back.fire("ITEM_LOCK_CHANGED", 0, 1)
Check(back.c.types[1].cell.offer == 8079, "a stack put back in the bag is offered again")

local function Auto(class, setup)
    local g = Run(class)
    g.set("conjured", true)
    g.set("conjuredAuto", true)
    if setup then setup(g) end
    g.fire("TRADE_SHOW")
    return g
end
local function Stone(g) g.put(1, 5512, 1) end
local a = Auto("WARLOCK", Stone)
Check(a.calls == 1 and a.offered[1].itemID == 5512, "a stone goes in as the trade opens")
a.fire("TRADE_PLAYER_ITEM_CHANGED", 1)
Check(a.calls == 1, "one stone per trade")
a.offered[1] = nil
a.fire("TRADE_PLAYER_ITEM_CHANGED", 1)
Check(a.calls == 1 and a.c.stone.cell.offer == 5512, "a stone taken back out stays out, a click still adds it")
a.fire("TRADE_CLOSED")
a.fire("TRADE_SHOW")
Check(a.calls == 2, "the next trade is filled again")
Check(Auto("WARLOCK").calls == 0, "no stone, nothing added")
local one = Auto("MAGE", function(g) g.put(1, 8079, 20); g.set("conjuredWater", 2) end)
Check(one.calls == 1, "one stack carried, two allowed")
one.offered[1] = nil
one.fire("TRADE_PLAYER_ITEM_CHANGED", 1)
one.fire("BAG_UPDATE_DELAYED")
Check(one.calls == 1, "a stack taken back out stays out with stacks left to add")
local stop = Auto("MAGE", function(g) g.put(1, 8079, 20); g.set("conjuredWater", 2) end)
stop.set("conjuredAuto", false)
stop.put(2, 8079, 20)
stop.fire("BAG_UPDATE_DELAYED")
Check(stop.calls == 1, "switching it off stops the open trade too")
local late = Auto("MAGE", function(g)
    g.put(1, 8079, 20)
    g.put(2, 8079, 20)
    g.set("conjuredWater", 2)
end)
late.delay = true
late.fire("TRADE_PLAYER_ITEM_CHANGED", 1)
late.offered[1], late.offered[2] = nil, late.inventory[2]
late.fire("TRADE_PLAYER_ITEM_CHANGED", 1)
Check(late.calls == 2 and late.c.types[1].cell.offer == 8079, "taking out a stack while the next lands leaves the helper working")
Check(Auto("WARLOCK", function(g) Stone(g); g.set("conjuredAuto", false) end).calls == 0, "off by choice")
Check(Auto("WARLOCK", function(g) Stone(g); g.set("conjuredManual", true) end).calls == 0, "manual placement wins")
Check(Auto("WARLOCK", function(g) Stone(g); g.combat = true end).calls == 0, "not in combat")
Check(Auto("WARLOCK", function(g) Stone(g); g.set("conjuredSolo", true); g.party = false end).calls == 0, "not for a stranger")
Check(Auto("WARLOCK", function(g) Stone(g); g.incoming[1] = "item" end).calls == 0, "not into someone else's offer")
Check(Auto("WARLOCK", function(g) Stone(g); g.cursor = { itemID = 1 } end).calls == 0, "not over a held item")
local function Drinks(g)
    g.put(1, 8079, 20)
    g.put(2, 22895, 20)
    g.set("conjuredWater", 2)
end
local m = Auto("MAGE", Drinks)
for _ = 1, 5 do m.fire("TRADE_PLAYER_ITEM_CHANGED", 1) end
Check(m.calls == 3 and m.offered[1].itemID == 8079 and m.offered[2].itemID == 8079 and m.offered[3].itemID == 22895,
    "water and food up to their limits")
local r = Auto("MAGE", function(g) Drinks(g); g.partnerClass = "ROGUE" end)
for _ = 1, 5 do r.fire("TRADE_PLAYER_ITEM_CHANGED", 1) end
Check(r.calls == 1 and r.offered[1].itemID == 22895, "no water for a class without mana")
Check(Auto("MAGE", function(g) Drinks(g); g.partnerClass = "secret" end).offered[1].itemID == 8079, "an unreadable class still gets water")

local o = Run("WARLOCK")
o.set("conjured", true)
o.click(o.c.stone.cell)
Check(not o.opened, "a click that conjures opens nothing")
Stone(o)
o.fire("BAG_UPDATE_DELAYED")
o.click(o.c.stone.cell)
Check(not o.opened and o.last == "Move closer to trade", "too far")
o.near = true
o.click(o.c.stone.cell, "LeftButton", true)
Check(not o.opened, "mouse down opens nothing")
o.click(o.c.stone.cell)
Check(o.opened == 1 and o.calls == 0, "a stocked icon opens the trade")
o.guid = "me"
o.click(o.c.stone.cell)
Check(o.opened == 1 and o.last == "Target a group member first", "not with yourself")
o.guid = "secret"
o.click(o.c.stone.cell)
Check(o.opened == 1, "not with an unreadable target")
o.guid, o.shift = "friend", true
o.click(o.c.stone.cell)
Check(o.opened == 1, "Shift is for conjuring more")

local w = Run("WARLOCK")
w.shards = 4
w.set("conjured", true)
local stone = w.c.stone.cell
Check(stone.icon.dim and not stone.attrs.type1 and stone.title.value == "Shards: 4", "low shard reserve")
w.shards = 5
w.fire("BAG_UPDATE_DELAYED")
Check(stone.attrs.spell1 == 11730, "at threshold")
w.put(1, 19012, 1)
w.shards = 1
w.fire("TRADE_SHOW")
Check(stone.offer == 19012 and not stone.attrs.type1, "improved Healthstone still tradable on low shards")
w.click(stone)
Check(w.calls == 1 and not stone.offer, "one stone")
w.combat = true
w.set("conjured", false)
w.combat = false
w.fire("PLAYER_REGEN_ENABLED")
Check(not w.row.visible and not next(w.frames[1].events), "combat deferral cleans up")
Check(#Run("DRUID").frames == 0, "other classes")
print("Conjured items: " .. checks .. " checks passed")
