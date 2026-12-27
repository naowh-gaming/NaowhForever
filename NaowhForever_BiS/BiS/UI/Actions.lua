-- Actions.lua: what you can do with your lists, from the window and the settings page (B.Actions).
local ns = _G.NaowhForever

local B = ns.BiS
local L = B.Lists

local NAME_MAX = B.C.NAME_MAX
local ANY_LENGTH = 0
local TEXT_NOT_SAVED = ns.L("BiS list not saved: %s.")
local TEXT_RENAME = ns.L("Rename this BiS list")
local TEXT_DELETE = ns.L("Delete the BiS list %s? Every character of your class using it moves to another list.")
local TEXT_PASTE = ns.L("Paste a Naowh BiS list")
local TEXT_COPY = ns.L("Copy this to share your list")
local TEXT_SIM_COPY = ns.L("Copy this, then paste it at mythicsim.com/wow-forever/sim")
local TEXT_SIM_LATER = ns.L("Your stats are hidden in combat: export for MythicSim once it ends.")
local TEXT_PICK_FIRST = ns.L("Pick your BiS first: the test plays with your list's first one.")
local TEXT_MENU_TITLE = ns.L("Your class's BiS lists")
local TEXT_MENU_NEW, TEXT_MENU_RENAME, TEXT_MENU_DELETE = ns.L("New List"), ns.L("Rename This List"), ns.L("Delete This List")
local TEXT_SECOND = ns.L("Second List")
local TEXT_COMPARE_WITH = ns.L("Compare %s with")
local TEXT_NOTHING_TO_COMPARE = ns.L("Pick gear on another list or spec first")
local TEXT_STOP_COMPARING = ns.L("Stop Comparing")
local TEXT_SPEC_ONLY = ns.L("%s only")

local function NamePrompt(title, text, save)
    ns.PromptText(title, text, NAME_MAX, function(name)
        local ok, err = save(name)
        if not ok then ns.Print(TEXT_NOT_SAVED:format(err)) end
    end)
end

local function ShownName()
    return (L.List().name:gsub("||", "|"))
end

local function Import(text)
    ns.ImportBisList(text)
end

local A = {}
B.Actions = A

function A.New()
    B.OpenNewList()
end

function A.Rename()
    NamePrompt(TEXT_RENAME, ShownName(), ns.RenameBisList)
end

function A.Delete()
    ns.Confirm(TEXT_DELETE:format(L.List().name), ns.DeleteBisList)
end

function A.Import()
    ns.PromptText(TEXT_PASTE, "", ANY_LENGTH, Import)
end

function A.StatWeights()
    ns.OpenStatWeightsWindow()
end

function A.Export()
    ns.ShowCopyBox(TEXT_COPY, ns.ExportBisList())
end

function A.Sim()
    if not B.MythicSim.Available() then
        ns.Print(TEXT_SIM_LATER)
        return
    end
    ns.ShowCopyBox(TEXT_SIM_COPY, B.MythicSim.Export())
end

function A.TestAlert()
    if not B.Alerts.Test() then ns.Print(TEXT_PICK_FIRST) end
end

local function SecondMenu(root)
    local values, order, current = ns.BisSecondChoices()
    local menu = root:CreateButton(TEXT_SECOND)
    menu:SetFlyout()
    for _, key in ipairs(order) do
        menu:CreateRadio(values[key], function() return key == current end, function() ns.SelectBisSecond(key) end)
    end
end

function A.CompareMenu(owner)
    local values, order, current = ns.BisSecondChoices()
    local comparing = B.Second.Comparing()
    ns.ContextMenu(owner, function(_, root)
        root:CreateTitle(#order > 1 and TEXT_COMPARE_WITH:format(L.List().name) or TEXT_NOTHING_TO_COMPARE)
        for i = 2, #order do
            local key = order[i]
            root:CreateRadio(values[key], function() return comparing and key == current end,
                function() B.Second.CompareWith(key) end)
        end
        if not comparing then return end
        root:CreateDivider()
        root:CreateButton(TEXT_STOP_COMPARING, B.Second.StopComparing)
    end, true)
end

function A.ListMenu(owner)
    local values, order, active, shared = ns.BisListChoices()
    local spec = L.CurrentSpec()
    ns.ContextMenu(owner, function(_, root)
        root:CreateTitle(TEXT_MENU_TITLE)
        for i, id in ipairs(order) do
            if i == shared + 1 then root:CreateTitle(TEXT_SPEC_ONLY:format(L.SpecShort(spec))) end
            root:CreateRadio(values[id], function() return id == active end, function() ns.SelectBisList(id) end)
        end
        root:CreateDivider()
        SecondMenu(root)
        root:CreateButton(ns.L("Upgrade Planner"), ns.OpenUpgradePlanner)
        root:CreateButton(TEXT_MENU_NEW, A.New)
        root:CreateButton(TEXT_MENU_RENAME, A.Rename)
        root:CreateButton(TEXT_MENU_DELETE, A.Delete)
    end)
end
