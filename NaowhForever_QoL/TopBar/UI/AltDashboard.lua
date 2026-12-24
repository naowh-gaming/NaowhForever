-- AltDashboard.lua: the optional Top Bar launcher and its saved character columns.
local ns = _G.NaowhForever

local S = ns.TopBar.Settings
local TEXT_RESTED = ns.L("Rested XP")
local TEXT_GOLD = ns.L("Gold")
local TEXT_MAX = ns.L("Max Level")
local TEXT_LEVEL = ns.L("Item Level")
local TEXT_EMPTY = ns.L("No saved characters")
local JOIN = "   /   "
local LIMIT = 20

local function Lines(tip)
    if ns.Characters and not ns.Characters.On() then
        return tip:AddLine(ns.L("Turn on Characters under Bags, Loot & Mail to track your alts."))
    end
    local list = ns.Characters and ns.Characters.List()
    if not list or #list == 0 then return tip:AddLine(TEXT_EMPTY) end
    local rested, gold, level = S.Get("altRested"), S.Get("altGold"), S.Get("altIlvl")
    local fields, now = {}, time()
    if rested then fields[#fields + 1] = TEXT_RESTED end
    if gold then fields[#fields + 1] = TEXT_GOLD end
    if level then fields[#fields + 1] = TEXT_LEVEL end
    if #fields > 0 then tip:AddLine(table.concat(fields, JOIN)) end
    for i = 1, math.min(#list, LIMIT) do
        local c = list[i]
        local name = c.realm and (c.name .. " - " .. c.realm) or c.name
        wipe(fields)
        if rested then
            local value = ns.Characters.Rested(c, now)
            fields[#fields + 1] = value and ("%d%%"):format(math.floor(value * 100)) or (c.maxed and TEXT_MAX or "-")
        end
        if gold then fields[#fields + 1] = c.money and ns.Shared.Parts.Coins(c.money) or "-" end
        if level then fields[#fields + 1] = c.ilvl and tostring(c.ilvl) or "-" end
        if #fields > 0 then tip:AddDoubleLine(name, table.concat(fields, JOIN)) else tip:AddLine(name) end
    end
    if #list > LIMIT then tip:AddLine(("... +%d"):format(#list - LIMIT)) end
end

ns.RegisterMinimapFeature({
    id = "AltDashboard", module = "NaowhForever_QoL",
    name = "Alt Dashboard", icon = "Interface\\Icons\\INV_Misc_GroupLooking",
    open = function() ns.OpenAltDashboard() end, lines = Lines,
    tooltip = "Click to open the Alt Dashboard.",
})
