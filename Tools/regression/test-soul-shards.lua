-- Loads SoulShards.lua against stubbed bag, cursor, item bar and settings APIs and checks the Soul Shards Button (QoL): the
-- card and its rows, which shards are past the number Bag Space keeps (the Soul Bags counted first), and the button:
-- nothing built while it is off, hidden until a shard is past the number, and one click deleting one, never in combat, with a
-- full cursor, at a vendor or for an ignored shard, and what it does when the game balks. The offer in Bag Space is its own,
-- in test-bag-space.lua.
-- Run from the repo root: lua Tools/regression/test-soul-shards.lua
local f = assert(io.open("NaowhForever_QoL/Loot/SoulShards.lua", "rb"))
local source = f:read("*a"); f:close()

local PLAIN = dofile("Tools/regression/qol_constants.lua").PLAIN_BAG
local SOUL_BAG = 4
local ITEMS = { [1] = "Small Egg", [6265] = "Soul Shard" }

local failures = 0
local function Check(label, got, want)
    if got ~= want then
        failures = failures + 1
        print(("FAIL %s\n  got:  %s\n  want: %s"):format(label, tostring(got), tostring(want)))
    end
end

local function Bag(size, items, family)
    local bag = { size = size, family = family }
    for slot, it in pairs(items) do bag[slot] = { id = it[1], count = it[2] } end
    return bag
end

local function Shards(count, ...)
    local items = {}
    for i = 1, count do items[i] = { 6265, 1 } end
    for _, extra in ipairs({ ... }) do items[#items + 1] = extra end
    return items
end

local function NewFrame()
    local frame = { shown = true }
    function frame.SetSize(self, w, h) self.w, self.h = w, h end
    function frame.SetShown(self, on) self.shown = on and true or false end
    function frame.Hide(self) self.shown = false end
    function frame.SetPoint() end
    function frame.SetScript(self, name, fn) self.scripts = self.scripts or {}; self.scripts[name] = fn end
    return frame
end

local function Fixture(opts)
    local defaults = { enabled = true, soulShards = false, bagSpaceShardsKeep = 20, soulShardsButtonSize = 36,
        soulShardsButtonHide = true }
    local settings = {}
    for k, v in pairs(opts.settings or {}) do settings[k] = v end
    local bags, behave = opts.bags or {}, opts.behave or {}
    local cursor, cursorFrom, dialogShown = nil, nil, false
    local printed, changes, applies, cards, hooks = {}, {}, {}, {}, {}
    local rescans, soulReads, page, made, lines = 0, 0, nil, 0, {}
    local frames, buttons, registered, puts = {}, {}, {}, {}

    local S = {}
    function S.Get(k) if settings[k] ~= nil then return settings[k] end return defaults[k] end
    function S.Set(k, v)
        settings[k] = v
        for _, fn in ipairs(changes) do fn(k, v) end
    end
    function S.OnChange(fn) changes[#changes + 1] = fn end

    local ItemBar = {}
    function ItemBar.Frame(name, label, onMoved, pageName, card)
        local frame = NewFrame()
        frame.name, frame.label, frame.page, frame.card, frame.onMoved = name, label, pageName, card, onMoved
        frame.mover = NewFrame()
        frame.mover.shown = false
        frames[#frames + 1] = frame
        return frame
    end
    function ItemBar.Outline(frame) frame.outlined = true end
    function ItemBar.NewButton()
        local button = NewFrame()
        function button.RegisterForClicks(self, ...) self.clicks = table.concat({ ... }, ",") end
        buttons[#buttons + 1] = button
        return button
    end
    function ItemBar.Shape(button, w, h) button.shape = w .. "x" .. h end
    function ItemBar.Fill(button, texture, count, empty)
        button.texture, button.count, button.desaturated = texture, count, empty
    end
    function ItemBar.Put(frame, _, prefix, homeY) puts[#puts + 1] = prefix .. " " .. homeY end

    local ns = {
        L = function(text) return text end,
        Print = function(msg) printed[#printed + 1] = msg end,
        QoLSettings = S,
        QoLConstants = { PLAIN_BAG = PLAIN },
        OnApply = function(fn) applies[#applies + 1] = fn end,
        BagSpace = opts.ignored and { Ignored = function() return opts.ignored end } or nil,
        ItemLocked = opts.locked and function(id) return opts.locked[id] == true end or nil,
        BagSpaceRescan = function() rescans = rescans + 1 end,
        DestroyCheapest = opts.frames and { TRANSFER_FRAMES = opts.frames } or nil,
        Shared = { ItemBar = ItemBar, Parts = { Press = function(button) button.pressed = true end },
            Settings = opts.card and { Page = function(name)
                page = name
                return { Card = function(_, spec) cards[spec.id] = spec end }
            end } or nil },
    }

    local globals = { NaowhForever = ns }
    local function Bags() return bags end
    local env = {
        BACKPACK_CONTAINER = 0, NUM_BAG_SLOTS = #bags,
        ItemLocation = { CreateEmpty = function()
            return { SetBagAndSlot = function(self, bag, slot) self.bag, self.slot = bag, slot end }
        end },
        C_Container = {
            GetContainerNumSlots = function(bag) return Bags()[bag] and Bags()[bag].size or 0 end,
            GetContainerNumFreeSlots = function(bag) return 0, Bags()[bag].family or PLAIN end,
            GetContainerItemID = function(bag, slot)
                if Bags()[bag].family == SOUL_BAG then soulReads = soulReads + 1 end
                local it = Bags()[bag][slot]
                return it and it.id
            end,
            GetContainerItemLink = function(bag, slot) return "[" .. ITEMS[Bags()[bag][slot].id] .. "]" end,
            PickupContainerItem = function(bag, slot)
                if behave.pickupFails then return end
                cursor, Bags()[bag][slot] = Bags()[bag][slot], nil
                cursorFrom = { bag, slot }
            end,
        },
        C_Item = {
            IsLocked = function(at) return behave.locked == at.bag * 100 + at.slot end,
            GetStackCount = function(at) return Bags()[at.bag][at.slot].count end,
            GetItemIconByID = function()
                if behave.noIcon then return nil end
                return 12345
            end,
        },
        GetCursorInfo = function() if cursor then return "item", cursor.id end end,
        ClearCursor = function()
            if cursor and cursorFrom and not Bags()[cursorFrom[1]][cursorFrom[2]] then
                Bags()[cursorFrom[1]][cursorFrom[2]] = cursor
            end
            cursor, cursorFrom = nil, nil
        end,
        DeleteCursorItem = function()
            if behave.deleteBlocked then return end
            if behave.dialog then
                dialogShown = true
                return
            end
            if behave.dialogOnly then
                dialogShown = true
                cursor, cursorFrom = nil, nil
                return
            end
            cursor, cursorFrom = nil, nil
        end,
        StaticPopup_FindVisible = function(name) return dialogShown and name == "DELETE_GOOD_ITEM" or nil end,
        StaticPopup_Hide = function() dialogShown = false end,
        InCombatLockdown = function() return behave.combat == true end,
        GameTooltip = {
            SetOwner = function() lines = {} end,
            SetText = function(_, text) lines[#lines + 1] = text end,
            AddLine = function(_, text) lines[#lines + 1] = text end,
            Show = function() end, Hide = function() lines.hidden = true end,
        },
        hooksecurefunc = function(_, name, fn) hooks[name] = fn end,
        CreateFrame = function()
            made = made + 1
            local frame = NewFrame()
            function frame.RegisterEvent(self, event)
                registered[event] = registered[event] or {}
                registered[event][self] = true
            end
            function frame.UnregisterAllEvents(self)
                for _, set in pairs(registered) do set[self] = nil end
            end
            return frame
        end,
        _G = globals,
    }
    setmetatable(env, { __index = _G })
    local chunk = assert(loadstring(source, "SoulShards")); setfenv(chunk, env)
    chunk()
    for _, fn in ipairs(applies) do fn() end

    local t = { ns = ns, printed = printed, env = env, behave = behave, globals = globals, cards = cards, frames = frames,
        buttons = buttons, puts = puts }
    function t.Set(k, v) S.Set(k, v) end
    function t.Page() return page end
    function t.Rescans() return rescans end
    function t.Reads() return soulReads end
    function t.Made() return made end
    function t.Dialog() return dialogShown end
    function t.Hold(item) cursor = item end
    function t.At(bag, slot) return Bags()[bag][slot] and Bags()[bag][slot].id end
    function t.Count(id, bag)
        local n = 0
        for b = 0, #bags do
            if not bag or b == bag then
                for slot = 1, Bags()[b].size do
                    local it = Bags()[b][slot]
                    if it and it.id == id then n = n + it.count end
                end
            end
        end
        return n
    end
    function t.Registered()
        local n = 0
        for _, set in pairs(registered) do
            for _ in pairs(set) do n = n + 1 end
        end
        return n
    end
    function t.Fire(event)
        for frame in pairs(registered[event] or {}) do frame.scripts.OnEvent(frame, event) end
    end
    function t.Unlock(on)
        hooks[on and "ShowUnlockMode" or "HideUnlockMode"]()
    end
    function t.Click()
        local button = buttons[1]
        button.scripts.OnClick(button, "LeftButton")
    end
    function t.Tip()
        local button = buttons[1]
        button.scripts.OnEnter(button)
        return table.concat(lines, "|")
    end
    function t.Leave()
        buttons[1].scripts.OnLeave(buttons[1])
        return lines.hidden
    end
    return t
end

local ON = { soulShards = true, bagSpaceShardsKeep = 1 }
local function With(extra)
    local out = {}
    for k, v in pairs(ON) do out[k] = v end
    for k, v in pairs(extra) do out[k] = v end
    return out
end

-- The number is Bag Space's: changing it redraws the button, and nothing here asks Bag Space to scan.
do
    local t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), bags = { [0] = Bag(16, Shards(5)) } })
    Check("two past the number to keep", t.buttons[1].count, 2)
    t.Set("bagSpaceShardsKeep", 4)
    Check("the number changed in Bag Space: the button shows the new count", t.buttons[1].count, 1)
    t.Set("bagSpaceShardsKeep", 5)
    Check("and hides when none is past it", t.frames[1].shown, false)
    t.Set("soulShardsButtonSize", 40)
    t.Set("soulShardsButtonPos", { point = "CENTER" })
    t.Set("soulShards", false)
    t.Set("enabled", false)
    t.Set("bagSpaceCount", 3)
    Check("no setting asks Bag Space to scan: it reads its own number", t.Rescans(), 0)
    local soul = Bag(8, Shards(2), SOUL_BAG)
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 4 }), bags = { [0] = Bag(16, Shards(5)), [1] = soul } })
    Check("the Soul Bag's two count first: three of the five are past the number", t.buttons[1].count, 3)
    Check("the Soul Bag was read to count its shards", t.Reads() > 0, true)
end

-- The button: off to start, and nothing is built or listened for until the feature and the button are on.
do
    local bags = { [0] = Bag(16, Shards(3)) }
    local t = Fixture({ bags = bags })
    Check("off to start: no frame, no listener", #t.frames .. " " .. t.Made() .. " " .. t.Registered(), "0 0 0")
    t = Fixture({ settings = { soulShardsButtonHide = false }, bags = bags })
    Check("the feature off, with its other settings changed: nothing is built", #t.frames .. " " .. t.Made() .. " "
        .. t.Registered(), "0 0 0")
    t = Fixture({ settings = With({ enabled = false }), bags = bags })
    Check("with the QoL module off: nothing is built", #t.frames .. " " .. t.Made() .. " " .. t.Registered(), "0 0 0")
    t = Fixture({ settings = ON, bags = bags })
    local bar = t.frames[1]
    Check("on: one bar with a mover in the HUD Editor, named for the card", #t.frames .. " " .. tostring(bar.label) .. " "
        .. tostring(bar.page) .. " " .. tostring(bar.card), "1 Soul Shards QoL/Loot & Items QoL/Loot & Items:soulShards")
    Check("it has an outline like the other bars", bar.outlined, true)
    Check("one button, which a left click presses", #t.buttons .. " " .. tostring(t.buttons[1].clicks) .. " "
        .. tostring(t.buttons[1].pressed), "1 LeftButtonUp true")
    Check("the button is its saved size", t.buttons[1].shape .. " " .. bar.w .. "x" .. bar.h, "36x36 36x36")
    Check("it is put where it was saved, or low on the screen to start", t.puts[1], "soulShardsButton -270")
    Check("it listens for the bags changing and the world loading, and nothing else", t.Registered(), 2)
    Check("its mover is shut until the HUD Editor opens", bar.mover.shown, false)
    t.Set("soulShards", false)
    Check("turned off: it is hidden and listens to nothing", tostring(bar.shown) .. " " .. t.Registered(), "false 0")
    t.Set("soulShards", true)
    Check("and on again: it is the same bar, listening again", #t.frames .. " " .. t.Made() .. " " .. t.Registered(), "1 1 2")
    t.Set("soulShardsButtonSize", 50)
    Check("a new size is applied", t.buttons[1].shape .. " " .. bar.w, "50x50 50")
    local puts = #t.puts
    t.Set("soulShardsButtonPos", { point = "CENTER" })
    Check("moving it does not lay it out again", #t.puts, puts)
    t.Set("bagSpaceCount", 3)
    Check("nor does another setting", #t.puts, puts)
    t.Unlock(true)
    Check("the HUD Editor open: its mover is shown", bar.mover.shown, true)
    t.Set("soulShards", false)
    Check("turned off with the HUD Editor open: the bar and its mover are gone",
        tostring(bar.shown) .. " " .. tostring(bar.mover.shown), "false false")
end

-- What it shows: hidden until a shard is past the number, then how many, dim when none.
do
    local t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), bags = { [0] = Bag(16, Shards(3)) } })
    local bar = t.frames[1]
    Check("nothing past the number: it is hidden", bar.shown, false)
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), bags = { [0] = Bag(16, Shards(5)) } })
    local button
    bar, button = t.frames[1], t.buttons[1]
    Check("two past the number: it is shown with the shard icon and a 2", tostring(bar.shown) .. " " .. tostring(button.texture)
        .. " " .. tostring(button.count) .. " " .. tostring(button.desaturated), "true 12345 2 false")

    t = Fixture({ settings = With({ bagSpaceShardsKeep = 3, soulShardsButtonHide = false }), bags = { [0] = Bag(16, Shards(2)) } })
    bar, button = t.frames[1], t.buttons[1]
    Check("always shown: it is shown, with no number and dim", tostring(bar.shown) .. " " .. tostring(button.count) .. " "
        .. tostring(button.desaturated), "true nil true")

    t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), bags = { [0] = Bag(16, Shards(5)) }, behave = { noIcon = true } })
    Check("a shard icon the game has not loaded yet is the known one", t.buttons[1].texture, "Interface\\Icons\\INV_Misc_Gem_Amethyst_02")

    local soul = Bag(16, Shards(12), SOUL_BAG)
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 10 }), bags = { [0] = Bag(16, Shards(2)), [1] = soul } })
    Check("the Soul Bag's twelve are past the number, but only the two in the plain bags can go", t.buttons[1].count, 2)
    soul = Bag(16, Shards(9), SOUL_BAG)
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 10 }), bags = { [0] = Bag(16, Shards(4)), [1] = soul } })
    Check("with nine in the Soul Bag, three of the four in the plain bags are past the number", t.buttons[1].count, 3)

    local bags = { [0] = Bag(16, Shards(3)) }
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), bags = bags })
    bags[0][4], bags[0][5] = { id = 6265, count = 1 }, { id = 6265, count = 1 }
    t.Fire("BAG_UPDATE_DELAYED")
    Check("the bags change: it shows again, with the new number", tostring(t.frames[1].shown) .. " " .. tostring(t.buttons[1].count),
        "true 2")
    bags[0][4], bags[0][5] = nil, nil
    t.Fire("BAG_UPDATE_DELAYED")
    Check("and hides again when none are past the number", t.frames[1].shown, false)

    t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), bags = { [0] = Bag(16, Shards(3)) } })
    t.Unlock(true)
    Check("the HUD Editor open: it is shown, with its mover, to be moved", tostring(t.frames[1].shown) .. " " .. tostring(t.frames[1].mover.shown),
        "true true")
    t.Unlock(false)
    Check("and shut: hidden again, the mover too", tostring(t.frames[1].shown) .. " " .. tostring(t.frames[1].mover.shown), "false false")
    t = Fixture({ bags = { [0] = Bag(16, Shards(3)) } })
    t.Unlock(true)
    Check("the HUD Editor with the button off: nothing is built", #t.frames .. " " .. t.Made(), "0 0")
end

-- A click deletes the last shard past the number, one for each click.
do
    local t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3, { 1, 3 })) } })
    t.Click()
    Check("the last shard goes", t.Count(6265) .. " " .. tostring(t.At(0, 3)) .. " " .. tostring(t.At(0, 2)), "2 nil 6265")
    Check("and it says so in chat", t.printed[#t.printed], "deleted [Soul Shard]: past the 1 Soul Shards you keep.")
    Check("the egg is not touched", t.Count(1), 3)
    Check("and the cursor is empty", select(2, t.env.GetCursorInfo()), nil)
    t.Click()
    Check("the next click deletes the next", t.Count(6265), 1)
    t.Click()
    Check("none past the number is left: it says so and deletes nothing", t.Count(6265) .. " " .. t.printed[#t.printed],
        "1 no Soul Shard is past the number you keep.")

    local soul = Bag(8, Shards(4), SOUL_BAG)
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 4 }), bags = { [0] = Bag(16, Shards(3)), [1] = soul } })
    t.Click()
    t.Click()
    t.Click()
    t.Click()
    Check("with the Soul Bag holding the number to keep, the plain bags' go and the Soul Bag is not touched",
        t.Count(6265, 0) .. " " .. t.Count(6265, 1), "0 4")

    soul = Bag(8, Shards(2), SOUL_BAG)
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 4 }), bags = { [0] = Bag(16, Shards(5)), [1] = soul } })
    t.Click()
    Check("the Soul Bag's two count, so the plain bags keep two and the last goes first",
        t.Count(6265, 0) .. " " .. tostring(t.At(0, 5)), "4 nil")
end

-- Not in combat, with something on the cursor, with a vendor open; not for an ignored shard; a locked slot is passed over.
do
    local t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3)) } })
    t.behave.combat = true
    t.Click()
    Check("nothing in combat, and it says why", t.Count(6265) .. " " .. t.printed[#t.printed]:sub(1, 8), "3 not now:")
    t.behave.combat = false
    t.Click()
    Check("out of combat it goes", t.Count(6265), 2)

    t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3, { 1, 3 })) } })
    t.Hold({ id = 1, count = 1 })
    t.Click()
    Check("nothing while something is on the cursor", t.Count(6265) .. " " .. t.printed[#t.printed]:sub(1, 8), "3 not now:")

    t = Fixture({ settings = ON, frames = { "MerchantFrame" }, bags = { [0] = Bag(16, Shards(3)) } })
    t.globals.MerchantFrame = { IsShown = function() return true end }
    t.Click()
    Check("nothing with a vendor open", t.Count(6265), 3)
    t.globals.MerchantFrame = { IsShown = function() return false end }
    t.Click()
    Check("and it goes once the vendor is closed", t.Count(6265), 2)

    t = Fixture({ settings = ON, ignored = { [6265] = 1 }, bags = { [0] = Bag(16, Shards(3)) } })
    t.Click()
    Check("a shard on Bag Space's Ignore List is not deleted, and it says why",
        t.Count(6265) .. " " .. t.printed[#t.printed], "3 Soul Shard is on Bag Space's ignore list, so it is not deleted.")

    t = Fixture({ settings = ON, locked = { [6265] = true }, bags = { [0] = Bag(16, Shards(3)) } })
    t.Click()
    Check("a Soul Shard protected in Bags is not deleted, and it says why",
        t.Count(6265) .. " " .. t.printed[#t.printed], "3 Soul Shard is protected in Bags, so it is not deleted.")
    t.env.NaowhForever_DeleteSoulShard()
    Check("the key binding leaves it alone too", t.Count(6265) .. " " .. t.printed[#t.printed],
        "3 Soul Shard is protected in Bags, so it is not deleted.")
    t = Fixture({ settings = ON, locked = { [1] = true }, bags = { [0] = Bag(16, Shards(3, { 1, 3 })) } })
    t.Click()
    Check("another item protected in Bags does not stop a shard", t.Count(6265), 2)

    t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3)) } })
    t.behave.locked = 3
    t.Click()
    Check("a locked slot is passed over for the one before it", t.Count(6265) .. " " .. tostring(t.At(0, 3)) .. " " .. tostring(t.At(0, 2)),
        "2 6265 nil")

    t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3)) } })
    t.behave.pickupFails = true
    local before = #t.printed
    t.Click()
    Check("a pickup that does nothing is not taken for a delete", t.Count(6265) .. " " .. (#t.printed - before), "3 0")
end

-- The key binding is the same click without the button: nothing while the feature is off, one shard for each press.
do
    local t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3, { 1, 3 })) } })
    Check("the binding's function is defined", type(t.env.NaowhForever_DeleteSoulShard), "function")
    t.env.NaowhForever_DeleteSoulShard()
    Check("a press deletes the last shard past the number", t.Count(6265) .. " " .. tostring(t.At(0, 3)) .. " " .. tostring(t.At(0, 2)),
        "2 nil 6265")
    Check("and says so", t.printed[#t.printed], "deleted [Soul Shard]: past the 1 Soul Shards you keep.")
    Check("the egg is not touched", t.Count(1), 3)
    t.env.NaowhForever_DeleteSoulShard()
    Check("the next press deletes the next", t.Count(6265), 1)
    t.env.NaowhForever_DeleteSoulShard()
    Check("none past the number: it says so and deletes nothing", t.Count(6265) .. " " .. t.printed[#t.printed],
        "1 no Soul Shard is past the number you keep.")

    t = Fixture({ bags = { [0] = Bag(16, Shards(3)) } })
    t.env.NaowhForever_DeleteSoulShard()
    Check("with the feature off a press deletes nothing and says nothing", t.Count(6265) .. " " .. #t.printed, "3 0")
    t = Fixture({ settings = { soulShards = true, enabled = false }, bags = { [0] = Bag(16, Shards(3)) } })
    t.env.NaowhForever_DeleteSoulShard()
    Check("nor with the QoL module off", t.Count(6265) .. " " .. #t.printed, "3 0")

    t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3)) } })
    t.behave.combat = true
    t.env.NaowhForever_DeleteSoulShard()
    Check("nothing in combat, and it says why", t.Count(6265) .. " " .. t.printed[#t.printed]:sub(1, 8), "3 not now:")
    t.behave.combat = false
    t.behave.deleteBlocked = true
    t.env.NaowhForever_DeleteSoulShard()
    Check("when the game balks the shard is back, and it says so", t.Count(6265) .. " " .. t.printed[#t.printed],
        "3 the game did not delete that Soul Shard, so it is back in your bags.")
end

-- When the game balks: the shard goes back and it says which way, each time it is clicked.
do
    local t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3)) } })
    t.behave.deleteBlocked = true
    t.Click()
    Check("the game does not delete it: the shard is back in its slot", t.Count(6265) .. " " .. tostring(t.At(0, 3)), "3 6265")
    Check("and it says the game did not do it", t.printed[#t.printed], "the game did not delete that Soul Shard, so it is back in your bags.")
    t.behave.deleteBlocked = false
    t.Click()
    Check("a click later, with the game willing, it goes", t.Count(6265), 2)

    t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3)) } })
    t.behave.dialog = true
    t.Click()
    Check("a delete dialog opens: it is closed and the shard is back", t.Count(6265) .. " " .. tostring(t.Dialog()), "3 false")
    Check("and it says the game asks to confirm", t.printed[#t.printed],
        "the game asks you to confirm deleting a Soul Shard, so it is back in your bags.")

    t = Fixture({ settings = ON, bags = { [0] = Bag(16, Shards(3)) } })
    t.behave.dialogOnly = true
    t.Click()
    Check("a dialog opening with nothing on the cursor is closed and said", tostring(t.Dialog()) .. " "
        .. tostring(t.printed[#t.printed]:find("asks you to confirm", 1, true) ~= nil), "false true")
end

-- Its tooltip.
do
    local t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), bags = { [0] = Bag(16, Shards(5)) } })
    Check("the tooltip says what is carried and what a click does", t.Tip(),
        "Soul Shards|5 carried, keeping 3.|2 past the number. Click to delete one.")
    Check("and goes when the mouse leaves", t.Leave(), true)
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 3, soulShardsButtonHide = false }), bags = { [0] = Bag(16, Shards(2)) } })
    Check("with none past the number it says so", t.Tip(), "Soul Shards|2 carried, keeping 3.|None past the number.")
    local soul = Bag(16, Shards(2), SOUL_BAG)
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), bags = { [0] = Bag(16, Shards(5)), [1] = soul } })
    Check("the Soul Bag's shards are carried too, and four of the seven are past the number", t.Tip(),
        "Soul Shards|7 carried, keeping 3.|4 past the number. Click to delete one.")
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), ignored = { [6265] = 1 }, bags = { [0] = Bag(16, Shards(5)) } })
    Check("an ignored shard is said on it", t.Tip():find("ignore list", 1, true) ~= nil, true)
    t = Fixture({ settings = With({ bagSpaceShardsKeep = 3 }), locked = { [6265] = true }, bags = { [0] = Bag(16, Shards(5)) } })
    Check("a protected shard is said on it", t.Tip():find("protected in Bags", 1, true) ~= nil, true)
end

-- The card: its own, on the Bags & Junk page's source page, with the switch and the rows.
do
    local t = Fixture({ card = true, bags = { [0] = Bag(16, {}) } })
    local card = t.cards.soulShards
    Check("the card is on Loot & Items", t.Page(), "QoL/Loot & Items")
    Check("its own card, switched by soulShards, in the Bags & Junk order",
        card and card.name == "Soul Shards Button" and card.switch == "soulShards" and card.order == 63, true)
    Check("its help is one sentence that says what it does and where the number is", card.help and card.help:find("deletes one Soul Shard", 1, true) ~= nil
        and card.help:find("Bag Space", 1, true) ~= nil and select(2, card.help:gsub("%. ", "")) == 0, true)
    local rows = {}
    for _, row in ipairs(card.rows) do
        if row.key then rows[row.key] = row end
    end
    local sizeRow, hideRow = rows.soulShardsButtonSize, rows.soulShardsButtonHide
    local keepRow = rows.bagSpaceShardsKeep
    Check("no number or switch of its own: a row for Bag Space's number, free of Extra Soul Shards First, and the card's switch",
        keepRow and keepRow.label == "Soul Shards to Keep" and keepRow.needs == nil
        and keepRow.slider[1] .. "," .. keepRow.slider[2] .. "," .. keepRow.slider[3] == "1,60,1"
        and rows.soulShardsKeep == nil and rows.soulShardsButton == nil, true)
    Check("its size", sizeRow and sizeRow.label == "Icon Size" and sizeRow.needs == nil
        and sizeRow.slider[1] .. sizeRow.slider[2] .. sizeRow.slider[3] == "20701", true)
    Check("and whether it hides", hideRow and hideRow.label == "Only When Past the Number"
        and hideRow.toggle == true and hideRow.needs == nil, true)
    local short = true
    for _, row in ipairs(card.rows) do
        if #row.help >= 100 or row.help:find("%. %u") then short = false end
    end
    Check("their help is one short sentence each", short, true)
    local keyRow = card.rows[4]
    Check("and a key binding for the same click", keyRow and keyRow.label == "Delete Extra Soul Shard"
        and keyRow.binding == "NAOWHFOREVER_SOULSHARDS_DELETE" and keyRow.key == nil, true)
    Check("there is nothing else in it", #card.rows, 4)
    local defaults = assert(io.open("Core/Settings.lua", "rb"))
    local defaultText = defaults:read("*a")
    defaults:close()
    Check("off to start, 36 big, hiding, anchored to the screen",
        defaultText:find("soulShards = F.soulShards, soulShardsButtonSize = 36,", 1, true) ~= nil
        and defaultText:find("soulShardsButtonHide = true, soulShardsButtonAnchor = \"UIParent\",", 1, true) ~= nil, true)
    Check("no number or button switch of its own, and no setting to delete by itself",
        defaultText:find("soulShardsKeep", 1, true) == nil and defaultText:find("soulShardsButton = ", 1, true) == nil
        and defaultText:find("soulShardsDelete", 1, true) == nil, true)
    local features = assert(io.open("Core/Features.lua", "rb"))
    local featureText = features:read("*a")
    features:close()
    Check("and the switch is off in the feature table", featureText:find("soulShards = false,", 1, true) ~= nil, true)
    local categories = assert(io.open("Core/Options/Categories.lua", "rb"))
    local categoryText = categories:read("*a")
    categories:close()
    Check("and the card is on the Bags & Junk page", categoryText:find("QoL/Loot & Items:soulShards", 1, true) ~= nil, true)
end

if failures > 0 then
    print(failures .. " failure(s)")
    os.exit(1)
end
print("test-soul-shards: all passed")
