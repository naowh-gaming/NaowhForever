-- Run with Lua 5.1 from the repository root: the pages SkillUp Forever and its sister addons add to Blizzard's
-- profession window through ForeverCore. Ours steps aside while one is picked, and comes back after.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local f = assert(io.open("NaowhForever_Professions/UI/Takeover.lua", "rb"))
local source = f:read("*a"):gsub("\r\n", "\n"); f:close()

local first = assert(source:find("local function TsmShown()", 1, true))
local last = assert(source:find("\nend\n", source:find("local function Update()", first, true), true))

local calls = {}
local on, selected = true, nil
local env = setmetatable({
    TSM_UI = "CRAFTING",
    InCombatLockdown = function() return false end,
    On = function() return on end,
    Deactivate = function() calls[#calls + 1] = "off" end,
    Activate = function(mode) calls[#calls + 1] = mode end,
    BookOpen = function() return false end,
    Links = { Viewing = function() return false end },
    R = { Linked = function() return false end, Own = function() return true end,
        Profession = function() return {} end },
    ProfessionsFrame = { IsShown = function() return true end },
}, { __index = _G })
local Update = setfenv(assert(loadstring(source:sub(first, last + 4) .. "return Update")), env)()

Update()
check("without ForeverCore ours opens as before", calls[#calls] == "craft")
env.ForeverCore = {}
Update()
check("a ForeverCore without profession tabs changes nothing", calls[#calls] == "craft")
env.ForeverCore.ProfessionTabs = { Selected = function() return selected end }
Update()
check("with no page picked ours still opens", calls[#calls] == "craft")
selected = "skillup"
Update()
check("with SkillUp's page picked ours steps aside", calls[#calls] == "off")
selected = nil
Update()
check("picking a profession again brings ours back", calls[#calls] == "craft")
check("ForeverCore resizing Blizzard's window redraws ours",
    source:find('ProfessionsFrame:HookScript("OnSizeChanged", Queue)', 1, true))

print(checks .. " profession ForeverCore checks passed")
