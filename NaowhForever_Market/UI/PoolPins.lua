-- PoolPins.lua: the fishing pools you have fished from, on the world map and the minimap.
local ns = _G.NaowhForever

local T = ns.THEME
local Market = ns.Market
local C = Market.C
local S = Market.Settings
local St = Market.Style
local Farm, Mode, Runs = Market.Farm, Market.FarmMode, Market.Runs
local OpenMap = ns.Shared.OpenMap
local SameMap = ns.Shared.Places.SameMap

local TEMPLATE = "NaowhForeverPoolPinTemplate"
local ICON = "Interface\\Icons\\Trade_Fishing"
local PIN_SCALE = 0.5
local PERCENT = 100
local MINI_PIN, MINI_BORDER = 12, 1
local FADED_ALPHA = 0.3
local MAP_EVENTS = { "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD" }
local OWN_KEYS = { enabled = true, poolPins = true, poolMinimap = true, poolPinSize = true, farmMode = true }
local TEXT_FISHED = ns.L("Last fished %s.")
local TEXT_WAYPOINT = ns.L("Click for a waypoint (again to remove it).")

local provider = CreateFromMixins(MapCanvasDataProviderMixin)
local added, events, layer, wake

NaowhForeverPoolPinMixin = CreateFromMixins(MapCanvasPinMixin)

local function OnMap()
    return Market.On() and S.Get("poolPins")
end

local function OnMinimap()
    return Market.On() and S.Get("poolMinimap")
end

local function Faded(pool)
    return time() - pool.last < C.PICKED_FADE
end

local function Tip(frame, pool)
    local m = T.muted
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetText(Farm.SpotName({ kind = "fish" }), 1, 1, 1)
    GameTooltip:AddLine(TEXT_FISHED:format(ns.Shared.Ago(pool.last)), m.r, m.g, m.b)
end

function NaowhForeverPoolPinMixin:ApplyCurrentScale()
    ns.Shared.ScalePin(self, PIN_SCALE)
end

function NaowhForeverPoolPinMixin:OnLoad()
    self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI")
    self.Icon:SetTexture(ICON)
    self.Icon:SetTexCoord(St.ICON_CROP, St.ICON_CROP_HIGH, St.ICON_CROP, St.ICON_CROP_HIGH)
end

function NaowhForeverPoolPinMixin:CheckMouseButtonPassthrough() end

function NaowhForeverPoolPinMixin:OnAcquired(pool, mapID, x, y)
    ns.Shared.PinClicks(self)
    self.pool, self.mapID = pool, mapID
    local size = S.Get("poolPinSize")
    self:SetSize(size, size)
    self:SetAlpha(Faded(pool) and FADED_ALPHA or 1)
    self:SetPosition(x, y)
    self:ApplyCurrentScale()
end

function NaowhForeverPoolPinMixin:OnMouseEnter()
    local soft = T.accentSoft
    Tip(self, self.pool)
    GameTooltip:AddLine(TEXT_WAYPOINT, soft.r, soft.g, soft.b)
    GameTooltip:Show()
end

function NaowhForeverPoolPinMixin:OnMouseLeave()
    GameTooltip:Hide()
end

function NaowhForeverPoolPinMixin:OnClick(button)
    if button ~= "LeftButton" then return end
    ns.ToggleWaypoint(Farm.SpotName({ kind = "fish" }), self.mapID, self.pool.x * PERCENT, self.pool.y * PERCENT)
end

function provider:RemoveAllData()
    OpenMap.ForgetPins(self)
    self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
end

function provider:RefreshAllData(_, entering)
    if not entering then self:RemoveAllData() end
    if not OnMap() then return end
    local map = self:GetMap()
    for _, mapID in ipairs(OpenMap.PinMaps(self, entering)) do
        for _, pool in ipairs(Runs.Pools(SameMap(mapID))) do
            local x, y = OpenMap.Spot(map, mapID, pool.x, pool.y)
            if x then OpenMap.PlacePin(self, map, mapID, x, y, TEMPLATE, pool, mapID, x, y) end
        end
    end
end

local function MiniEnter(pin)
    Tip(pin, pin.pool)
    GameTooltip:Show()
end

local function NewMiniPin()
    local pin = CreateFrame("Frame", nil, Minimap)
    pin:SetSize(MINI_PIN, MINI_PIN)
    ns.Solid(pin, "BACKGROUND", St.BORDER_RGB, 1):SetAllPoints()
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetPoint("TOPLEFT", MINI_BORDER, -MINI_BORDER)
    pin.icon:SetPoint("BOTTOMRIGHT", -MINI_BORDER, MINI_BORDER)
    pin.icon:SetTexture(ICON)
    pin.icon:SetTexCoord(St.ICON_CROP, St.ICON_CROP_HIGH, St.ICON_CROP, St.ICON_CROP_HIGH)
    pin:SetScript("OnEnter", MiniEnter)
    pin:SetScript("OnLeave", GameTooltip_Hide)
    pin:SetMouseMotionEnabled(true)
    pin:SetMouseClickEnabled(false)
    return pin
end

local function PaintMini(pin, pools, i)
    pin.pool = pools[i]
    pin:SetAlpha(Faded(pin.pool) and FADED_ALPHA or 1)
end

local function XY(pools, i)
    return pools[i].x, pools[i].y
end

local function RefreshMinimap()
    if wake then wake:Cancel() end
    wake = nil
    local map = OnMinimap() and SameMap(C_Map.GetBestMapForUnit("player"))
    local loop = Mode.Loop()
    if not map or loop and loop.kind == "fish" and loop.map == map then
        if layer then layer:Set(nil) end
        return
    end
    local pools = Runs.Pools(map)
    local first
    for _, pool in ipairs(pools) do
        if Faded(pool) then first = math.min(first or pool.last, pool.last) end
    end
    if first then wake = C_Timer.NewTimer(first + C.PICKED_FADE - time() + 1, RefreshMinimap) end
    layer = layer or ns.Shared.Parts.MinimapLayer({ max = C.POOLS_PER_MAP, new = NewMiniPin, paint = PaintMini, xy = XY })
    layer:Set(map, pools, #pools)
end

local function Refresh()
    RefreshMinimap()
    if added and WorldMapFrame:IsShown() then provider:RefreshAllData() end
end

local function Apply()
    if OnMap() and not added then
        OpenMap.AddPinProvider(WorldMapFrame, provider, OnMap)
        added = true
    end
    if OnMinimap() and not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", RefreshMinimap)
    end
    if events then
        events:UnregisterAllEvents()
        for _, event in ipairs(OnMinimap() and MAP_EVENTS or {}) do events:RegisterEvent(event) end
    end
    Refresh()
end

Runs.onPool = Refresh
ns.OnWaypointRouteChange(RefreshMinimap)
S.OnChange(function(key)
    if OWN_KEYS[key] then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
