-- ProfileUpdates.lua: account-wide choices for settings to keep across profile updates.
local ns = _G.NaowhForever
local Profiles = ns.Profiles
local MENU_HEIGHT = 420
local STORES = {
    completo = "discovery", statWeights = "bis", raidCooldowns = "raidTools", raidPowerInfusion = "raidTools",
    raidInnervate = "raidTools", raidTaunts = "raidTools", raidInterrupts = "raidTools",
}
local PREFIXES = {
    characterPanel = "bis", inspectPanel = "bis", naowhScore = "bis",
    bless = "blessings", gear = "gearSets", trinket = "gearSets", bis = "bis",
    groupInspect = "groupInspect", consumableBar = "consumableBar",
}
local EXTRA = {
    { id = "glimmer", name = ns.L("Glimmer") }, { id = "topBar", name = ns.L("Top Bar") },
    { id = "unlockMode", name = ns.L("Unlock") },
}

function Profiles.Skipped()
    local skip = ns.AccountSettings().profileUpdateSkip
    if type(skip) == "table" and next(skip) then return skip end
end

local function Modules(manual)
    local modules = {}
    for _, item in ipairs(ns.Setup.Modules()) do
        if not (manual and item.id == "macros") then modules[#modules + 1] = item end
    end
    for _, item in ipairs(EXTRA) do modules[#modules + 1] = item end
    return modules
end

function Profiles.ModuleSkips(manual, skip)
    skip = skip or Profiles.Skipped()
    if not skip then return end
    local kept = {}
    for id in pairs(ns.Setup.ITEMS) do
        if not (manual and id == "macros") then kept[id] = skip[id] end
    end
    for _, item in ipairs(EXTRA) do kept[item.id] = skip[item.id] end
    if next(kept) then return kept end
end

local function Owner(db, key)
    if db ~= "qol" then return STORES[db] or db end
    if key == "questRewards" then return "questRewards" end
    if type(key) == "string" then
        if key:find("^gearReminder") then return "qol" end
        for prefix, id in pairs(PREFIXES) do
            if key:sub(1, #prefix) == prefix then return id end
        end
    end
    return "qol"
end
Profiles.UpdateOwner = Owner

local function Transfer(source, target, skip, clear)
    for db, values in pairs(source) do
        if db == "qol" and type(values) == "table" then
            target.qol = target.qol or {}
            for key, value in pairs(values) do
                if skip[Owner(db, key)] then
                    if clear then target.qol[key] = nil
                    else target.qol[key] = type(value) == "table" and CopyTable(value) or value end
                end
            end
        elseif db ~= "tankReminder" and skip[Owner(db)] then
            if clear then target[db] = nil
            else target[db] = type(values) == "table" and CopyTable(values) or values end
        end
    end
end

function Profiles.RequiredSwitches(source, skip)
    local needed, switches = {}, {}
    for id, item in pairs(ns.Setup.ITEMS) do
        if skip[id] and ns.Setup.SwitchOn(item, source) then
            for _, addon in ipairs(ns.LinkedAddons(item.addon, true)) do needed[addon] = true end
        end
    end
    for id, item in pairs(ns.Setup.ITEMS) do
        if not skip[id] and needed[item.addon] and ns.Setup.SwitchOn(item, source) then
            switches[item.db] = switches[item.db] or {}
            switches[item.db][item.key] = true
        end
    end
    return switches
end

function Profiles.KeepModules(source, skip)
    local required = Profiles.RequiredSwitches(source, skip)
    local mixed = Profiles.ModuleSkips(false, skip) ~= nil
    local kept = {}
    Transfer(source, kept, skip, false)
    local sr = source.tankReminder
    local utility = skip.macros and type(sr) == "table" and sr.utilityReminders
    local macros = type(utility) == "table" and utility.classMacros
    return function(root)
        Transfer(root, root, skip, true)
        for db, values in pairs(kept) do
            if db == "qol" then
                root.qol = root.qol or {}
                for key, value in pairs(values) do root.qol[key] = value end
            else root[db] = values end
        end
        for db, keys in pairs(required) do
            root[db] = root[db] or {}
            for key in pairs(keys) do root[db][key] = true end
        end
        if mixed and root.qol and root.qol.preset then root.qol.preset = "custom" end
        if type(macros) == "table" and root.tankReminder ~= sr then
            local reminders = root.tankReminder
            reminders.utilityReminders = reminders.utilityReminders or {}
            reminders.utilityReminders.classMacros = CopyTable(macros)
        end
    end
end

local function Selected(id)
    local skip = Profiles.Skipped()
    return not (skip and skip[id])
end

local function Toggle(id)
    local skip = Profiles.Skipped() or {}
    skip[id] = not skip[id] or nil
    ns.AccountSettings().profileUpdateSkip = next(skip) and skip or nil
end

local function ByName(a, b) return a.name < b.name end

function Profiles.ChooseUpdates(owner, manual)
    ns.ContextMenu(owner, function(_, root)
        local modules = Modules(manual)
        table.sort(modules, ByName)
        local function All()
            for _, item in ipairs(modules) do
                if not Selected(item.id) then return false end
            end
            return true
        end
        local function ToggleAll()
            local all = All()
            for _, item in ipairs(modules) do
                if Selected(item.id) == all then Toggle(item.id) end
            end
        end
        root:SetScrollMode(MENU_HEIGHT)
        root:CreateTitle(ns.L("Update on this account"))
        root:CreateCheckbox(ns.L("All modules"), All, ToggleAll)
        root:CreateDivider()
        for _, item in ipairs(modules) do
            root:CreateCheckbox(item.name, Selected, Toggle, item.id)
        end
        if manual then return end
        root:CreateDivider()
        root:CreateTitle(ns.L("Also import from the installer"))
        for _, part in ipairs(Profiles.PARTS) do
            if part.key ~= "settings" and part.key ~= "macros" and part.key ~= "actionBars" then
                root:CreateCheckbox(ns.L(part.label), Selected, Toggle, part.key)
            end
        end
    end)
end
