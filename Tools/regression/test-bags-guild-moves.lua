-- Loads the guild bank window (NaowhForever_Bags/UI/GuildBank.lua) on a stub guild bank, and checks: Take Matches shows
-- while you search, takes what the search finds on the tab a stack at a time, each once the last has left, and stops
-- when a stack stays put, on Stop, on another tab or with the window; it is off with no withdrawals left and while the
-- tab sorts; and Deposit Matches gets a slot with room for the whole stack, on a stack of the same item first, only
-- once the tab's items have come from the server, which for a tab that looks empty can't be told from another tab's
-- late answer at first.
-- Run from the repo root: lua Tools/regression/test-bags-guild-moves.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local GUILD_BANKER = 10
local frames, buttons, timers, said = {}, {}, {}, {}
local function Region()
    local r = setmetatable({ scripts = {}, events = {}, shown = true, enabled = true },
        { __index = function(_, key) return type(key) == "string" and key:find("^%u") and noop or nil end })
    function r:SetScript(name, fn) self.scripts[name] = fn end
    r.HookScript = r.SetScript
    function r:RegisterEvent(event) self.events[event] = true end
    function r:UnregisterAllEvents() self.events = {} end
    function r:Show() self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end
    function r:Hide()
        local was = self.shown
        self.shown = false
        if was and self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function r:SetShown(on) self.shown = on end
    function r:IsShown() return self.shown end
    function r:SetEnabled(on) self.enabled = on end
    function r:SetText(text) self.value = text end
    function r:GetStringWidth() return 10 end
    function r:GetHeight() return 10 end
    function r:SetID(id) self.id = id end
    function r:GetID() return self.id end
    function r:CreateTexture() return Region() end
    frames[#frames + 1] = r
    return r
end
local function Labelled(_, text, _, _, click)
    local b = Region()
    b.label, b.click = Region(), click
    buttons[text] = b
    return b
end

local STACK, avoided = 20, 0
local bank, current, left, canPut, clock, moving, refreshed, cancelled = { {}, {} }, 1, 5, true, 0, nil, 0, nil
local function Id(link) return tonumber(link:match("%d+")) end
local B = {
    C = setmetatable({ PAD = 12, BAR_GAP = 4, TOOL_H = 30, DIM_ALPHA = 0.25 }, { __index = function() return 1 end }),
    Settings = { Get = function() return 1 end },
    Items = { FromLink = function(link, count) return { id = Id(link), link = link, count = count } end },
    Saved = { GuildKey = noop }, Tray = { Avoid = function() avoided = avoided + 1 end }, Themes = { Paint = noop }, Takeover = { Fade = noop },
    Button = setmetatable({}, { __index = function() return noop end }),
    Grid = { Step = function() return 41 end, Width = function() return 100 end, Height = function() return 100 end },
    Mover = { Busy = function() return moving end, Cancel = function(where) cancelled = where end },
    Window = { Refresh = function() refreshed = refreshed + 1 end, Relayout = function() refreshed = refreshed + 1 end },
}
local ns = { Bags = B, L = function(s) return s end, Button = Labelled, Border = noop, Font = Region, THEME = {},
    Print = function(text) said[#said + 1] = text end, UIScale = function() return 1 end,
    Shared = { Style = setmetatable({}, { __index = function() return 1 end }),
        Parts = setmetatable({
            Window = function()
                local w = Region()
                w.shown, w.backdrop, w.subtitle = false, Region(), Region()
                return w
            end,
            TitleBar = Region, Coins = tostring,
            FooterNote = function()
                local n = Region()
                n.text = Region()
                return n
            end,
        }, { __index = function() return noop end }) } }
local env = setmetatable({
    _G = { NaowhForever = ns }, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function() return Region() end, Enum = { PlayerInteractionType = { GuildBanker = GUILD_BANKER } },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    GetTime = function() return clock end, GetMoney = function() return 0 end, InCombatLockdown = function() return false end,
    GetCursorInfo = noop, IsGuildLeader = function() return false end, SetItemButtonCount = noop, SetItemButtonDesaturated = noop,
    GetCurrentGuildBankTab = function() return current end, GetNumGuildBankTabs = function() return 2 end,
    SetCurrentGuildBankTab = function(i) current = i end, QueryGuildBankTab = noop, CloseGuildBankFrame = noop,
    GetGuildBankTabInfo = function(i) return "Tab " .. i, 1, true, canPut, left, left end,
    GetGuildBankMoney = function() return 0 end, GetGuildBankWithdrawMoney = function() return 0 end,
    CanWithdrawGuildBankMoney = function() return false end,
    GetGuildBankItemLink = function(tab, slot) return bank[tab][slot] and bank[tab][slot].link end,
    GetGuildBankItemInfo = function(tab, slot)
        local item = bank[tab][slot]
        if item then return 1, item.count, item.locked, false, 1 end
    end,
    AutoStoreGuildBankItem = function(tab, slot)
        bank[tab][slot].locked, bank[tab][slot].asked = true, (bank[tab][slot].asked or 0) + 1
    end,
    PickupGuildBankItem = noop,
    C_Item = { GetItemInfoInstant = Id, GetItemInfo = function(link) return link, nil, nil, nil, nil, nil, nil, STACK end },
}, { __index = _G })
setfenv(assert(loadfile("NaowhForever_Bags/UI/GuildBank.lua")), env)()
local Guild = B.GuildBank

local function Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end
local function Tick(seconds)
    clock = clock + (seconds or 0.4)
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local function Put(tab, slot, id, count) bank[tab][slot] = { link = "item:" .. id, count = count } end
local function Asked()
    local list = {}
    for slot = 1, 98 do
        local item = bank[current][slot]
        if item and item.asked then list[#list + 1] = slot end
    end
    return table.concat(list, ",")
end
local function Leave(slot) bank[current][slot] = nil end
local take, sort

Put(1, 1, 10, 5) Put(1, 2, 20, 1) Put(1, 4, 10, 18) Put(1, 5, 10, 20)
Guild.Apply(true)
Check("closed, it isn't a place to put items", not Guild.IsOpen())
Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", GUILD_BANKER)
take, sort = buttons["Take Matches"], buttons.Sort
Check("open, the bag window lays out for it", Guild.IsOpen() and refreshed == 1)
Check("and the strip of empty sections keeps clear of it", avoided == 1)
Check("a tab's items have to come first", not Guild.CanPut())
Fire("GUILDBANKBAGSLOTS_CHANGED")
Tick()
Check("then you can put items in it", Guild.CanPut() and Guild.Free() == 94)
canPut = false
Check("if your rank can", not Guild.CanPut())
canPut = true

local cloth = { id = 10, count = 2, stack = STACK }
Check("how much a slot holds", Guild.Count(1) == 5 and Guild.Count(3) == 0)
Check("a stack goes on one of the same item with room for it", Guild.Room(cloth, {}) == 1)
Check("on the next once that is taken", Guild.Room(cloth, { true }) == 4)
cloth.count = 6
Check("in the first empty slot when neither has room", Guild.Room(cloth, { true }) == 3)
bank[1][1].locked = true
Check("a stack on the move is no place for it", Guild.Room({ id = 10, count = 1, stack = STACK }, { [4] = true }) == 3)
bank[1][1].locked = nil
Check("gear gets its own slot", Guild.Room({ id = 20, count = 1, stack = 1 }, {}) == 3)
for slot = 1, 98 do if not bank[1][slot] then Put(1, slot, 30, STACK) end end
Check("a full tab has no slot", Guild.Room({ id = 40, count = 1, stack = 1 }, {}) == nil and Guild.Free() == 0)
for slot = 1, 98 do if bank[1][slot].link == "item:30" then bank[1][slot] = nil end end

Check("without a search there is no Take Matches", not take.shown)
B.matcher = function(f) return f.id == 10 end
Guild.Searched()
Tick()
Check("with one there is", take.shown and take.enabled and take.label.value == "Take Matches")
take.click()
Check("it asks for the first match only", Asked() == "1")
Tick()
Check("the button stops it, and the tab can't sort or be filled", take.label.value == "Stop" and not sort.enabled and not Guild.CanPut())
Check("a stack still on its way holds the next", Asked() == "1")
Leave(1)
Tick()
Check("the next goes once it left", Asked() == "4")
bank[1][4].locked = nil
Tick(1)
Check("one that stays isn't asked for twice", bank[1][4].asked == 1 and Asked() == "4" and #said == 0)
Tick(2)
Tick()
Check("and ends it, saying why", said[1]:find("^Stopped: ") and take.label.value == "Take Matches" and sort.enabled)

bank[1][4].asked = nil
take.click()
Tick()
take.click()
Leave(4)
Tick()
Tick()
Check("Stop leaves the rest", Asked() == "" and bank[1][5] and take.label.value == "Take Matches")
take.click()
Tick()
Check("started again", take.label.value == "Stop")
current = 2
Tick()
Tick()
Check("another tab stops it", Guild.Tab() == 2 and take.label.value == "Take Matches")
current = 1
Put(1, 5, 10, 20)
Tick()

left = 0
Guild.Searched()
Tick()
Check("with no withdrawals left it is off", take.shown and not take.enabled)
left = -1
moving = true
take.click()
Check("and it waits for the bag window's own move", Asked() == "")
moving = nil
Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", GUILD_BANKER)
Check("closing ends a deposit and lays the bag window out again", not Guild.IsOpen() and cancelled == "guild" and refreshed == 2)
Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", GUILD_BANKER)
Check("and the next visit waits for the tab again", not Guild.CanPut())
current = 2
Fire("GUILDBANKBAGSLOTS_CHANGED")
Check("an empty tab shown before the first one answered isn't trusted yet", not Guild.CanPut())
Put(2, 1, 10, 5)
Fire("GUILDBANKBAGSLOTS_CHANGED")
Check("its items coming settles it", Guild.CanPut())
bank[2][1] = nil
Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", GUILD_BANKER)
timers = {}
current = 1
Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", GUILD_BANKER)
current = 2
Fire("GUILDBANKBAGSLOTS_CHANGED")
Tick(2)
Check("and one that stays empty is empty", Guild.CanPut())
Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", GUILD_BANKER)
Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", GUILD_BANKER)
Fire("GUILDBANKBAGSLOTS_CHANGED")
Check("alone, an empty tab is known at once", Guild.CanPut())

print(("PASS bags guild moves: %d checks"):format(checks))
