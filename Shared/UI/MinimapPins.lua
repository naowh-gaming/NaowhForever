-- MinimapPins.lua: pins on the minimap for spots on a world map, kept in place while you move (Parts.MinimapLayer).
local ns = _G.NaowhForever
local Parts = ns.Shared.Parts

local INTERVAL = 0.05
local NEAR_FACTOR = 2
local REFRESH_YARDS = 40
-- How near the game draws its own minimap mark for a quest giver or hand-in.
local GAME_MARK_YARDS = 90
local MOVE_EVENTS = { "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "MINIMAP_UPDATE_ZOOM" }
local ROTATE_CVAR = "rotateMinimap"
local SQUARE = "SQUARE"
local EDGE_INSET = 6

local Layer = {}
Layer.__index = Layer

local function Fit(self, mapID)
    local cont, o = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(0, 0))
    local _, u = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(1, 0))
    local _, v = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(0, 1))
    if not (o and u and v) then return false end
    self.cont, self.ox, self.oy = cont, o:GetXY()
    local ux, uy = u:GetXY()
    local vx, vy = v:GetXY()
    self.ux, self.uy, self.vx, self.vy = ux - self.ox, uy - self.oy, vx - self.ox, vy - self.oy
    self.det = self.ux * self.vy - self.uy * self.vx
    self.width, self.height = C_Map.GetMapWorldSize(mapID)
    return self.det ~= 0
end

local function Inside(dx, dy, radius, square)
    if square then return math.abs(dx) <= radius and math.abs(dy) <= radius end
    return dx * dx + dy * dy <= radius * radius
end

local function HideFrom(pins, first)
    for i = first, #pins do
        local pin = pins[i]
        pin:Hide()
        pin.spot = nil
    end
end

local function HideAll(self)
    HideFrom(self.pins, 1)
    HideFrom(self.arrows, 1)
end

local function Unpaint(self)
    for _, pin in ipairs(self.pins) do pin.spot = nil end
    for _, arrow in ipairs(self.arrows) do arrow.spot = nil end
end

local function Here(self)
    local wx, wy, _, cont = UnitPosition("player")
    if not wx or cont ~= self.cont then return end
    local rx, ry = wx - self.ox, wy - self.oy
    return (rx * self.vy - ry * self.vx) / self.det, (self.ux * ry - self.uy * rx) / self.det, wx, wy
end

local function Gather(self, px, py, radius)
    local near, reach, xy = self.near, radius * NEAR_FACTOR, self.opts.xy
    wipe(near)
    for i = 1, self.count do
        local x, y = xy(self.spots, i)
        local dx, dy = (x - px) * self.width, (py - y) * self.height
        if dx * dx + dy * dy <= reach * reach then near[#near + 1] = i end
    end
end

local function Outside(self, i, d)
    local outside, away = self.outside, self.away
    local at = #outside + 1
    while at > 1 and d < away[at - 1] do at = at - 1 end
    if at > self.opts.edge.max then return end
    table.insert(outside, at, i)
    table.insert(away, at, d)
    outside[self.opts.edge.max + 1], away[self.opts.edge.max + 1] = nil, nil
end

local function PlaceArrow(self, n, i, dx, dy, square)
    local edge, arrow = self.opts.edge, self.arrows[n]
    if not arrow then
        arrow = edge.new(n)
        self.arrows[n] = arrow
    end
    if arrow.spot ~= i then
        arrow.spot = i
        edge.paint(arrow, self.spots, i)
    end
    local far = square and math.max(math.abs(dx), math.abs(dy)) or math.sqrt(dx * dx + dy * dy)
    edge.turn(arrow, math.atan2(dy, dx))
    arrow:ClearAllPoints()
    arrow:SetPoint("CENTER", Minimap, "CENTER", dx / far * (Minimap:GetWidth() / 2 - EDGE_INSET),
        dy / far * (Minimap:GetHeight() / 2 - EDGE_INSET))
    arrow:Show()
end

local function PlaceArrows(self, px, py, sin, cos, radius, square)
    local n = 0
    for k = self.always and 0 or 1, #self.outside do
        local i = k == 0 and self.always or self.outside[k]
        local x, y = self.opts.xy(self.spots, i)
        local dx, dy = (x - px) * self.width, (py - y) * self.height
        dx, dy = dx * cos + dy * sin, dy * cos - dx * sin
        if not Inside(dx, dy, radius, square) then
            n = n + 1
            PlaceArrow(self, n, i, dx, dy, square)
        end
    end
    HideFrom(self.arrows, n + 1)
end

function Layer:Place()
    local px, py, wx, wy = Here(self)
    if not px then
        self.wx = nil
        return HideAll(self)
    end
    local radius = C_Minimap.GetViewRadius()
    local facing = C_CVar.GetCVarBool(ROTATE_CVAR) and GetPlayerFacing() or 0
    if wx == self.wx and wy == self.wy and facing == self.facing and radius == self.radius then return end
    self.wx, self.wy, self.facing = wx, wy, facing
    if not self.at or radius ~= self.radius
        or (wx - self.at[1]) ^ 2 + (wy - self.at[2]) ^ 2 > REFRESH_YARDS * REFRESH_YARDS then
        self.at, self.radius = { wx, wy }, radius
        Gather(self, px, py, radius)
    end
    local sin, cos = math.sin(facing), math.cos(facing)
    local square = GetMinimapShape and GetMinimapShape() == SQUARE
    local scaleX, scaleY = Minimap:GetWidth() / 2 / radius, Minimap:GetHeight() / 2 / radius
    local xy, opts, n = self.opts.xy, self.opts, 0
    local edge = opts.edge
    wipe(self.outside)
    wipe(self.away)
    for _, i in ipairs(self.near) do
        if n >= opts.max and not edge then break end
        local x, y = xy(self.spots, i)
        local dx, dy = (x - px) * self.width, (py - y) * self.height
        local marked = opts.gameMarks and dx * dx + dy * dy <= GAME_MARK_YARDS * GAME_MARK_YARDS
            and opts.gameMarks(self.spots, i)
        dx, dy = dx * cos + dy * sin, dy * cos - dx * sin
        local inside = Inside(dx, dy, radius, square)
        if edge and not inside and i ~= self.always and not edge.skip(self.spots, i) then
            Outside(self, i, dx * dx + dy * dy)
        elseif not marked and inside and (n < opts.max or i == self.always) then
            n = n + 1
            local pin = self.pins[n] or opts.new(n)
            self.pins[n] = pin
            if pin.spot ~= i then
                pin.spot = i
                opts.paint(pin, self.spots, i)
            end
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", Minimap, "CENTER", dx * scaleX, dy * scaleY)
            pin:Show()
        end
    end
    HideFrom(self.pins, n + 1)
    if edge then PlaceArrows(self, px, py, sin, cos, radius, square) end
end

local function Tick(frame, elapsed)
    frame.since = frame.since + elapsed
    if frame.since < INTERVAL then return end
    frame.since = 0
    frame.layer:Place()
end

local function Live(self)
    local live = self.count > 0 and (self.moving or C_CVar.GetCVarBool(ROTATE_CVAR))
    self.frame:SetScript("OnUpdate", live and Tick or nil)
end

local function OnEvent(frame, event)
    local self = frame.layer
    if event ~= "MINIMAP_UPDATE_ZOOM" then self.moving = event == "PLAYER_STARTED_MOVING" end
    self:Place()
    Live(self)
end

function Parts.MinimapLayer(opts)
    local self = setmetatable({ opts = opts, pins = {}, arrows = {}, near = {}, outside = {}, away = {}, count = 0 }, Layer)
    self.frame = CreateFrame("Frame")
    self.frame.layer, self.frame.since = self, 0
    self.frame:SetScript("OnEvent", OnEvent)
    return self
end

function Layer:Set(mapID, spots, count, always)
    self.spots, self.count, self.always, self.at, self.wx = spots, 0, always, nil, nil
    if mapID and spots and count > 0 and Fit(self, mapID) then self.count = count end
    Unpaint(self)
    for _, event in ipairs(MOVE_EVENTS) do
        if self.count > 0 then self.frame:RegisterEvent(event) else self.frame:UnregisterEvent(event) end
    end
    if self.count > 0 then
        self.moving = IsPlayerMoving()
        self:Place()
    else
        HideAll(self)
    end
    Live(self)
end

function Layer:Repaint()
    Unpaint(self)
    self.wx = nil
    if self.count > 0 then self:Place() end
end
