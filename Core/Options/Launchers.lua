-- Launchers.lua: the Naowh Forever launcher, and one per module and registered feature while it is on, for the minimap, the Top Bar and broker displays.
local ns = _G.NaowhForever
local O = ns.Options

local MODULES, Loaded, OpenModule, MinimapButtonOn = O.MODULES, O.Loaded, O.OpenModule, O.MinimapButtonOn
local DisplayName, ModuleOn, Store = O.DisplayName, O.ModuleOn, O.Store

local LOGO = ns.MEDIA .. "LogoAddon.tga"
local LAUNCHER_NAME = "NaowhForever"
local LAUNCHER_LABEL = "Naowh Forever"
local MINIMAP_POS = 220
local TIP_TITLE = { r = 1, g = 0.82, b = 0 }
local TIP_TEXT = { r = 1, g = 1, b = 1 }
local TEXT_CLICK = ns.L("Click to open settings.")
local TEXT_DRAG = ns.L("Drag to move the minimap button.")
local TEXT_MODULE_CLICK = ns.L("Click to open or close it on its own.")
local TEXT_SETTINGS_CLICK = ns.L("Click to open or close its settings.")
local TEXT_MENU_CLICK = ns.L("Right-click for a quick menu.")

local launcherEvents = CreateFrame("Frame")
local function TipTitle(tooltip, text)
    local c = ns.ThemeTint("accent", TIP_TITLE)
    tooltip:AddLine(text, c.r, c.g, c.b)
end
local function TipLine(tooltip, text)
    local c = ns.ThemeTint("fg", TIP_TEXT)
    tooltip:AddLine(text, c.r, c.g, c.b)
end

local function MainLauncher(account)
    if type(account.minimap) ~= "table" then
        account.minimap = { minimapPos = MINIMAP_POS }
    end
    local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(LAUNCHER_NAME, {
        type = "launcher",
        label = LAUNCHER_LABEL,
        icon = LOGO,
        OnClick = function() ns.ToggleOptionsWindow() end,
        OnTooltipShow = function(tooltip)
            TipTitle(tooltip, LAUNCHER_LABEL)
            TipLine(tooltip, ns.L(TEXT_CLICK))
            TipLine(tooltip, ns.L(TEXT_DRAG))
        end,
    })
    LibStub("LibDBIcon-1.0"):Register(LAUNCHER_NAME, launcher, account.minimap)
end

local modules, off = {}, {}
ns.LaunchersOff = off

local function ModuleLive(mod)
    return Loaded(mod) and ModuleOn(mod) == true
end

local function ModuleLauncher(account, mod)
    local db = account.moduleButtons[mod.name] or { minimapPos = MINIMAP_POS }
    account.moduleButtons[mod.name] = db
    db.hide = not MinimapButtonOn(mod)
    local obj = LibStub("LibDataBroker-1.1"):NewDataObject(LAUNCHER_NAME .. mod.short, {
        type = "launcher",
        label = DisplayName(mod),
        icon = mod.icon,
        OnClick = function(frame, button)
            if button == "RightButton" and mod.menu and ns[mod.menu] then return ns[mod.menu](frame) end
            OpenModule(mod)
        end,
        OnTooltipShow = function(tooltip)
            TipTitle(tooltip, DisplayName(mod))
            TipLine(tooltip, ns.L(mod.open and TEXT_MODULE_CLICK or TEXT_SETTINGS_CLICK))
            if mod.menu then TipLine(tooltip, TEXT_MENU_CLICK) end
        end,
    })
    LibStub("LibDBIcon-1.0"):Register(LAUNCHER_NAME .. mod.short, obj, db)
    modules[mod.name] = true
end

local features, launchers, made = {}, {}, {}
ns.MinimapFeatures = features

function ns.RegisterMinimapFeature(feature)
    features[#features + 1] = feature
end

local dataTexts = {}
ns.DataTexts = dataTexts

function ns.RegisterDataText(text)
    dataTexts[#dataTexts + 1] = text
end

local function FeatureLauncher(feature)
    launchers[feature.id] = LibStub("LibDataBroker-1.1"):NewDataObject(LAUNCHER_NAME .. feature.id, {
        type = "launcher",
        label = ns.L(feature.name),
        icon = feature.icon,
        OnClick = feature.open,
        OnTooltipShow = function(tooltip)
            TipTitle(tooltip, ns.L(feature.name))
            if feature.detail then TipLine(tooltip, feature.detail()) end
            if feature.lines then feature.lines(tooltip) end
            TipLine(tooltip, ns.L(feature.tooltip))
        end,
    })
end

local function FeatureIcon(feature, db)
    LibStub("LibDBIcon-1.0"):Register(LAUNCHER_NAME .. feature.id, launchers[feature.id], db)
    made[feature.id] = true
end

local function Owner(feature)
    for _, mod in ipairs(MODULES) do
        if mod.addon == feature.module then return mod end
    end
end

function ns.MinimapFeatureLive(feature)
    local mod = Owner(feature)
    if not (mod and ModuleLive(mod)) then return false end
    return not feature.switch or Store(mod).Get(feature.switch) == true
end

function ns.MinimapFeatureOn(feature)
    local buttons = ns.AccountSettings().featureButtons
    return buttons ~= nil and buttons[feature.id] ~= nil and buttons[feature.id].hide == false
end

function ns.SetMinimapFeature(feature, on)
    local account = ns.AccountSettings()
    account.featureButtons = account.featureButtons or {}
    local db = account.featureButtons[feature.id] or { minimapPos = MINIMAP_POS }
    account.featureButtons[feature.id] = db
    db.hide = not on
    local icon = LibStub("LibDBIcon-1.0")
    if on and launchers[feature.id] then
        if not made[feature.id] then FeatureIcon(feature, db) end
        icon:Show(LAUNCHER_NAME .. feature.id)
    elseif made[feature.id] then
        icon:Hide(LAUNCHER_NAME .. feature.id)
    end
end

local function SyncModule(account, mod)
    local name = LAUNCHER_NAME .. mod.short
    local live = ModuleLive(mod)
    off[name] = not live or nil
    if not live then
        if modules[mod.name] then LibStub("LibDBIcon-1.0"):Hide(name) end
        return false
    end
    if not modules[mod.name] then
        ModuleLauncher(account, mod)
        return true
    end
    if MinimapButtonOn(mod) then LibStub("LibDBIcon-1.0"):Show(name) end
    return false
end

local function SyncFeature(account, feature)
    local name = LAUNCHER_NAME .. feature.id
    local live = ns.MinimapFeatureLive(feature)
    off[name] = not live or nil
    if not live then
        if made[feature.id] then LibStub("LibDBIcon-1.0"):Hide(name) end
        return false
    end
    local new = not launchers[feature.id]
    if new then FeatureLauncher(feature) end
    if ns.MinimapFeatureOn(feature) then
        if not made[feature.id] then
            FeatureIcon(feature, account.featureButtons[feature.id])
        else
            LibStub("LibDBIcon-1.0"):Show(name)
        end
    end
    return new
end

local function Sync()
    local account = ns.AccountSettings()
    local new = false
    for _, mod in ipairs(MODULES) do
        if mod.command then new = SyncModule(account, mod) or new end
    end
    for _, feature in ipairs(features) do new = SyncFeature(account, feature) or new end
    return new
end

local function Resync()
    if Sync() and ns.RefreshTopBar then ns.RefreshTopBar() end
end

local function Watch()
    local watched = {}
    local function Add(mod, key)
        local store = mod and Store(mod)
        if not store then return end
        if not watched[store] then
            local keys = {}
            watched[store] = keys
            store.OnChange(function(changed) if keys[changed] then Resync() end end)
        end
        watched[store][key] = true
    end
    for _, mod in ipairs(MODULES) do
        if mod.command then Add(mod, mod.enabledKey or "enabled") end
    end
    for _, feature in ipairs(features) do
        local mod = Owner(feature)
        if mod then
            Add(mod, mod.enabledKey or "enabled")
            if feature.switch then Add(mod, feature.switch) end
        end
    end
end

local function OnLogin(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    ns.SaveModuleDefaults()
    local account = ns.AccountSettings()
    MainLauncher(account)
    account.moduleButtons = account.moduleButtons or {}
    Sync()
    Watch()
    ns.OnApply(Resync)
end

launcherEvents:SetScript("OnEvent", OnLogin)
launcherEvents:RegisterEvent("PLAYER_LOGIN")
