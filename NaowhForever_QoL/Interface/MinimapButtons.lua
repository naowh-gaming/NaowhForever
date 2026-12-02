-- MinimapButtons.lua: Minimap Buttons, other addons' LibDBIcon minimap buttons gathered into one flyout beside the minimap.
local ns = _G.NaowhForever

local S = ns.QoLSettings
local T = ns.THEME
local St = ns.Shared.Style
local Parts = ns.Shared.Parts

local ICON = LibStub("LibDBIcon-1.0")
local TOGGLE = 22
local SIZE, GAP, PAD = 28, 4, 4
local COLUMNS = 6
local CLOSE_RANGE = { 1, 30, 1 }
local CARD_ORDER = 27
local CREATED = "LibDBIcon_IconCreated"
local TIP_ANCHOR = "ANCHOR_BOTTOMLEFT"
local DEFAULT_COORDS = { 0, 1, 0, 1 }
local TEXT_TITLE = ns.L("Minimap Buttons")
local TEXT_TIP = ns.L("Your addons' minimap buttons.")

local toggle, bar, timer
local gathered
local proxies, names, hooked, taken = {}, {}, {}, {}
local listener = {}
local events = CreateFrame("Frame")

local function On()
    return S.Get("enabled") and S.Get("minimapButtons")
end

local function Collectable(name)
    local button = ICON:GetMinimapButton(name)
    return button and not button:IsProtected() and not (button.db and button.db.hide)
end

local function KeepHidden(button)
    if gathered then button:Hide() end
end

local function Take(name)
    local button = ICON:GetMinimapButton(name)
    if not (Collectable(name) and button:IsShown()) then return end
    if not hooked[button] then
        hooked[button] = true
        button:HookScript("OnShow", KeepHidden)
    end
    taken[name] = true
    ICON:Hide(name)
end

local function Gather()
    gathered = true
    for _, name in ipairs(ICON:GetButtonList()) do Take(name) end
end

local function Release()
    gathered = false
    for name in pairs(taken) do
        if Collectable(name) then ICON:Show(name) end
    end
    wipe(taken)
end

local function OnIconCreated(_, _, name)
    if gathered then Take(name) end
end

local function Stop()
    if not timer then return end
    timer:Cancel()
    timer = nil
end

local function Close()
    Stop()
    if bar then bar:Hide() end
end

local function Start()
    Stop()
    if bar and bar:IsShown() then timer = C_Timer.NewTimer(S.Get("minimapButtonsClose"), Close) end
end

local function ProxyClick(self, mouse)
    if self.object.OnClick then self.object.OnClick(self, mouse) end
end

local function ProxyEnter(self)
    Stop()
    local object = self.object
    if object.OnTooltipShow then
        ICON.tooltip:SetOwner(self, TIP_ANCHOR)
        object.OnTooltipShow(ICON.tooltip)
        ICON.tooltip:Show()
    elseif object.OnEnter then
        object.OnEnter(self)
    end
end

local function ProxyLeave(self)
    Start()
    ICON.tooltip:Hide()
    if self.object.OnLeave then self.object.OnLeave(self) end
end

local function Proxy(i)
    local proxy = proxies[i]
    if proxy then return proxy end
    proxy = CreateFrame("Button", nil, bar)
    proxy:SetSize(SIZE, SIZE)
    proxy:RegisterForClicks("AnyUp")
    proxy.icon = proxy:CreateTexture(nil, "ARTWORK")
    proxy.icon:SetAllPoints()
    ns.Border(proxy, St.BORDER_RGB)
    proxy:SetScript("OnClick", ProxyClick)
    proxy:SetScript("OnEnter", ProxyEnter)
    proxy:SetScript("OnLeave", ProxyLeave)
    proxies[i] = proxy
    return proxy
end

local function Paint(proxy, object)
    proxy.object = object
    proxy.icon:SetTexture(object.icon)
    proxy.icon:SetTexCoord(unpack(object.iconCoords or DEFAULT_COORDS))
    proxy.icon:SetVertexColor(object.iconR or 1, object.iconG or 1, object.iconB or 1)
end

local function Fill()
    wipe(names)
    for name in pairs(taken) do
        if Collectable(name) then names[#names + 1] = name end
    end
    if #names == 0 then return end
    table.sort(names)
    for i, name in ipairs(names) do
        local proxy = Proxy(i)
        Paint(proxy, ICON:GetMinimapButton(name).dataObject)
        local col, row = (i - 1) % COLUMNS, math.floor((i - 1) / COLUMNS)
        proxy:ClearAllPoints()
        proxy:SetPoint("TOPLEFT", PAD + col * (SIZE + GAP), -(PAD + row * (SIZE + GAP)))
        proxy:Show()
    end
    for i = #names + 1, #proxies do proxies[i]:Hide() end
    local cols, rows = math.min(#names, COLUMNS), math.ceil(#names / COLUMNS)
    bar:SetSize(2 * PAD + cols * SIZE + (cols - 1) * GAP, 2 * PAD + rows * SIZE + (rows - 1) * GAP)
end

local function OnToggleClick()
    if bar:IsShown() then return Close() end
    Fill()
    if names[1] then bar:Show() end
end

local function Build()
    toggle = Parts.LogoButton(UIParent, OnToggleClick)
    toggle:SetSize(TOGGLE, TOGGLE)
    toggle:SetFrameStrata("MEDIUM")
    toggle:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT")
    toggle:HookScript("OnEnter", Stop)
    toggle:HookScript("OnLeave", Start)
    ns.Tooltip(toggle, TEXT_TITLE, TEXT_TIP)
    bar = CreateFrame("Frame", nil, toggle)
    bar:SetPoint("BOTTOMRIGHT", toggle, "BOTTOMLEFT", -GAP, 0)
    bar:SetClampedToScreen(true)
    bar:EnableMouse(true)
    ns.Solid(bar, "BACKGROUND", T.bg, St.BACKDROP_ALPHA):SetAllPoints()
    ns.Border(bar, St.BORDER_RGB)
    bar:SetScript("OnEnter", Stop)
    bar:SetScript("OnLeave", Start)
    bar:Hide()
    ICON.RegisterCallback(listener, CREATED, OnIconCreated)
end

local function Apply()
    if InCombatLockdown() then return events:RegisterEvent("PLAYER_REGEN_ENABLED") end
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if On() then
        if not toggle then Build() end
        Gather()
        toggle:Show()
    elseif gathered then
        Release()
        Close()
        toggle:Hide()
    end
end

events:SetScript("OnEvent", Apply)

hooksecurefunc(S, "Set", function(key)
    if key == "enabled" or key:find("^minimapButtons") then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)

ns.Shared.Settings.Page("QoL/Interface", S):Card({
    id = "minimapButtons", name = "Minimap Buttons", order = CARD_ORDER, switch = "minimapButtons",
    help = "Gathers your addons' minimap buttons into one button beside the minimap.",
    rows = {
        { key = "minimapButtonsClose", label = "Close After", slider = CLOSE_RANGE, unit = "s",
          help = "How long the buttons stay open after your mouse leaves them." },
    },
})
