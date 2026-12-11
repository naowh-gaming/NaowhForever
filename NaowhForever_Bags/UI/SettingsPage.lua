-- SettingsPage.lua: the Bags module's settings page, declared as cards.
local ns = _G.NaowhForever
local B = ns.Bags
local S = B.Settings

local Settings = ns.Shared and ns.Shared.Settings
if not Settings then return end

local OFF = ns.L("Turn on Bags")
local TEXT_OPEN = "Open Bags"
local TEXT_STEPPED = ns.L("Stepping aside for %s")
local TEXT_STEPPED_DETAIL = ns.L("Turn it off to use the Bags window.")
local TEXT_OFF = ns.L("Bags is off")
local TEXT_OFF_DETAIL = ns.L("Turn it on to use the Bags window.")
local TEXT_ON = ns.L("Opens on your bag keys")
local TEXT_ON_DETAIL = ns.L("Your bags, reagent bag and keyring in one window.")
local TEXT_COLUMNS = ns.L("%d columns")

local function Enabled()
    return B.On()
end

local function Headline()
    local other = B.Other()
    if other then return TEXT_STEPPED:format(other) end
    if not S.Get("enabled") then return TEXT_OFF end
    return TEXT_ON
end

local function Detail()
    if B.Other() then return TEXT_STEPPED_DETAIL end
    if not S.Get("enabled") then return TEXT_OFF_DETAIL end
    return TEXT_ON_DETAIL
end

local function Summary()
    return TEXT_COLUMNS:format(S.Get("columns"))
end

local page = Settings.Page("Bags/Settings", S)

page:Window({
    text = TEXT_OPEN,
    open = function() ns.ToggleBagsWindow() end,
    headline = Headline,
    detail = Detail,
})

page:Card({
    id = "window", name = "Bag Window", order = 10,
    help = "How the bag window is laid out.",
    summary = Summary,
    rows = {
        { key = "columns", label = "Columns", slider = { B.C.MIN_COLUMNS, B.C.MAX_COLUMNS, 1 }, needs = Enabled, why = OFF,
          help = "Sets how many slots fit in a row." },
        { key = "reagentSection", label = "Show Reagent Bag", toggle = true, needs = Enabled, why = OFF,
          help = "Shows your reagent bag below your bags." },
        { key = "keyringSection", label = "Show Keyring", toggle = true, needs = Enabled, why = OFF,
          help = "Shows your keyring below your bags." },
    },
})
