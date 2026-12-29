-- Run with Lua 5.1 from the repository root: the pages SkillUp Forever and its sister addons add to Blizzard's
-- profession window through ForeverCore. Ours steps aside while one is picked and through a page's own hand-back
-- to Blizzard's list, until a profession tab, another profession or closing the window brings it back.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local f = assert(io.open("NaowhForever_Professions/UI/Takeover.lua", "rb"))
local source = f:read("*a"):gsub("\r\n", "\n"); f:close()

local function Slice(from, to)
    local first = assert(source:find(from, 1, true), from)
    local last = assert(source:find("\nend\n", assert(source:find(to, first, true), to), true))
    return source:sub(first, last + 4)
end

local calls = {}
local selected, book, combat, handed = nil, false, false, 0
local profession = { id = 171 }
local win = { shown = true, IsShown = function(self) return self.shown end }
local env = setmetatable({
    TSM_UI = "CRAFTING", win = win,
    InCombatLockdown = function() return combat end,
    On = function() return true end,
    Deactivate = function() win.shown = false; calls[#calls + 1] = "off" end,
    Activate = function(mode) win.shown = true; calls[#calls + 1] = mode end,
    Queue = function() calls[#calls + 1] = "queue" end,
    Drag = { FitBlizzard = function() calls[#calls + 1] = "fit" end },
    BookOpen = function() return book end,
    Links = { Viewing = function() return false end, End = function() end },
    C_TradeSkillUI = { IsTradeSkillGuild = function() return false end },
    R = { Linked = function() return false end, Own = function() return true end,
        Profession = function() return profession end },
    ProfessionsFrame = { IsShown = function() return true end },
}, { __index = _G })
local Update, OnBlizzardHide, OnNativeTab = setfenv(assert(loadstring(
    assert(source:match("\n(local aside, asideFrom = [^\n]+)\n")) .. "\n"
    .. Slice("local function TsmShown()", "local function Update()")
    .. Slice("local function OnBlizzardHide()", "local function OnNativeTab()")
    .. "return Update, OnBlizzardHide, OnNativeTab")), env)()

local function Shows()
    calls = {}
    Update()
    return table.concat(calls, " ")
end

check("without ForeverCore ours opens as before", Shows() == "craft")
env.ForeverCore = {}
check("a ForeverCore without profession tabs changes nothing", Shows() == "craft")
env.ForeverCore.ProfessionTabs = {
    Selected = function() return selected end,
    ShowNative = function() selected, handed = nil, handed + 1 end,
}
check("with no page picked ours still opens", Shows() == "craft")
calls = {}
OnNativeTab()
check("a tab click with ours open does nothing", #calls == 0)

selected = "skillup"
check("a picked page takes ours down and fits Blizzard's window", Shows() == "off fit")
check("which is fitted once", Shows() == "off")
selected = nil
check("a page handing back to Blizzard's list keeps ours down", Shows() == "off")
selected = "skillup"
check("and so does going back to it", Shows() == "off")
selected, calls = nil, {}
OnNativeTab()
check("a click on a profession tab redraws ours", calls[1] == "queue")
check("and brings it back", Shows() == "craft")

selected = "tradewind"
Update()
profession = { id = 164 }
check("another profession brings ours back", Shows() == "craft")
check("and the page that stayed selected is handed back", handed == 1 and selected == nil)

profession = { id = 0 }
selected = "tradewind"
Update()
profession = { id = 171 }
check("a profession still loading is not another one", Shows() == "off" and handed == 1)
selected = nil
OnBlizzardHide()
check("closing the window ends it", Shows() == "craft")

book, selected = true, "skillup"
Update()
book, selected = false, nil
check("a profession opened from the overview is ours", Shows() == "craft")

combat, selected = true, "skillup"
check("a page picked in combat waits, so ours stays", Shows() == "craft")
combat = false
check("until combat ends", Shows() == "off fit")
combat = true
check("a page open as combat starts stays open", Shows() == "off")
combat = false

check("ForeverCore resizing Blizzard's window is noticed",
    source:find('ProfessionsFrame:HookScript("OnSizeChanged", Queue)', 1, true))
check("the overview tab is hooked", source:find('head:HookScript("OnMouseUp", OnNativeTab)', 1, true))
check("the profession tabs are hooked", source:find('    tab:HookScript("OnMouseUp", OnNativeTab)', 1, true))

print(checks .. " profession ForeverCore checks passed")
