-- Run with Lua 5.1 from the repository root: Shift- or Ctrl-click on a recipe, a reagent or the
-- made item in the Professions window. With the auction house open and Shift-Click Searches AH on,
-- Shift-click searches the auction house; while you type in chat, or otherwise, it goes to
-- HandleModifiedItemClick, which links it in chat or, on Ctrl-click, opens the Dressing Room.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local source = Read("NaowhForever_Professions/AuctionHouse.lua")
local first = assert(source:find("local function TypingInChat()", 1, true))
local shift = assert(source:find("local function ModifiedClick(itemID, link)", first, true))
local last = assert(source:find("\nend\n", shift, true))
local chunk = source:sub(first, last + 4) .. "return ModifiedClick"

local settings, ahOpen, typing, names = {}, false, false, { [2840] = "Copper Bar" }
local modifier = "CHATLINK"
local searched, linked
local env = {
    S = { Get = function(k) return settings[k] end },
    AuctionHouseOpen = function() return ahOpen end,
    ItemName = function(id) return id and names[id] end,
    SearchAuctionHouse = function(name) searched = name end,
    ChatFrameUtil = {
        -- As with some chat settings: there is always an active chat box, typing or not.
        GetActiveWindow = function() return { HasFocus = function() return typing end } end,
    },
    IsModifiedClick = function(action) return action == nil or action == modifier end,
    HandleModifiedItemClick = function(link) linked = link end,
}
local fn = assert(loadstring(chunk))
setfenv(fn, setmetatable(env, { __index = _G }))
local ModifiedClick = fn()

local function Click(id, link)
    searched, linked = nil, nil
    ModifiedClick(id, link)
end

Click(2840, "[Copper Bar]")
check("switch off: it links", linked == "[Copper Bar]" and not searched)

settings.ahShiftClick = true
Click(2840, "[Copper Bar]")
check("auction house closed: it links", linked == "[Copper Bar]" and not searched)

ahOpen = true
Click(2840, "[Copper Bar]")
check("auction house open, chat box there but not typing: it searches",
    searched == "Copper Bar" and not linked)

typing = true
Click(2840, "[Copper Bar]")
check("typing in chat: it links", linked == "[Copper Bar]" and not searched)
typing = false

Click(9999, "[Not Loaded]")
check("a name not loaded yet: it links", linked == "[Not Loaded]" and not searched)

Click(nil, "[Enchant Bracer]")
check("a recipe that makes no item: it links", linked == "[Enchant Bracer]" and not searched)

modifier = "DRESSUP"
Click(2840, "[Copper Bar]")
check("Ctrl-click with the auction house open: no search, handed on for the Dressing Room",
    linked == "[Copper Bar]" and not searched)

local deprecated = false
for line in source:gmatch("[^\n]+") do
    if not line:match("^%s*%-%-") and line:find("ChatEdit_", 1, true) then deprecated = true end
end
check("no deprecated ChatEdit_ calls in the Professions window", not deprecated)

print(("test-profession-modified-click: %d checks passed"):format(checks))
