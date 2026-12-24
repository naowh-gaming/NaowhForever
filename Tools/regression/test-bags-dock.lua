-- test-bags-dock.lua: check the keyring and Bag Space card against scaled screen edges.
local checks = 0
local function Check(label, ok)
    assert(ok, label)
    checks = checks + 1
end

local docked = true
local B = { Settings = { Get = function(k) return k == "dock" and docked end } }
local function Region(w, h, scale)
    local r = { w = w, h = h, scale = scale, shown = true }
    function r:IsShown() return self.shown end
    function r:GetEffectiveScale() return self.scale end
    function r:GetWidth() return self.w end
    function r:GetHeight() return self.h end
    function r:GetLeft() return self.left end
    function r:GetBottom() return self.bottom end
    function r:GetTop() return self.bottom + self.h end
    function r:GetRight() return self.left + self.w end
    function r:GetNumPoints() return self.point and 1 or 0 end
    function r:GetPoint() return unpack(self.point) end
    function r:SetPoint(...) self.point = { ... } end
    function r:ClearAllPoints() self.point = nil end
    return r
end

local root = Region(1600, 1000, 0.8)
local window = Region(400, 360, 1)
local flyout = Region(184, 120, 1)
local space = Region(36, 36, 0.8)
space.cardW, space.cardH, space.cardX, space.cardY = 250, 110, 82, -31
space:SetPoint("CENTER", root, "CENTER", 19, 22)
local env = setmetatable({ NaowhForever = { Bags = B }, UIParent = root, NaowhForeverBagSpace = space },
    { __index = _G })
env._G = env
setfenv(assert(loadfile("NaowhForever_Bags/UI/Dock.lua")), env)()
local Dock = B.Dock

for _, scale in ipairs({ 0.8, 1.25 }) do
    window.scale, flyout.scale = scale, scale
    for _, left in ipairs({ true, false }) do
        for _, top in ipairs({ true, false }) do
            window.left = left and 0 or root.w * root.scale / scale - window.w
            window.bottom = top and root.h * root.scale / scale - window.h or 0
            Dock.Attach(window, flyout)
            local key, anchor, side, gap = flyout:GetPoint()
            Check("keyring opens inward", anchor == window and key == (left and "TOPLEFT" or "TOPRIGHT")
                and side == (left and "TOPRIGHT" or "TOPLEFT") and (left and gap > 0 or not left and gap < 0))
            local point, owner, edge, x, y = space:GetPoint()
            Check("card uses free edge", owner == window and point == "CENTER"
                and edge == ((top and "BOTTOM" or "TOP") .. (left and "LEFT" or "RIGHT")))
            Check("use card bounds rather than icon size", x + space.cardX == (left and 125 or -125)
                and y + space.cardY == (top and -59 or 59))
        end
    end
end
flyout.shown = false
window.left, window.bottom, window.h = 0, 10, 620
Dock.Attach(window, flyout)
Check("tall window uses free side", space.point[3] == "RIGHT" and space.point[4] + space.cardX > space.cardW / 2)
flyout.shown = true
Dock.Attach(window, flyout)
Check("tall window leaves room for keyring", space.point[3] == "RIGHT"
    and (space.point[4] + space.cardX - space.cardW / 2) * space.scale > flyout.w * flyout.scale)
docked = false
Dock.Attach(window, flyout)
Check("undocking restores saved position", space.point[2] == root and space.point[4] == 19 and space.point[5] == 22)
Check("keyring still fits with docking disabled", flyout.point[3] == "TOPRIGHT")
docked = true
window.left, window.bottom, window.h = 90, 0, 310
Dock.Attach(window, flyout)
Check("left inset too narrow for keyring", flyout.point[3] == "TOPRIGHT")
Dock.Detach()
Check("closing restores original position", space.point[2] == root and space.point[4] == 19)
env.NaowhForeverBagSpace = nil
window.left = 500
Dock.Attach(window, flyout)
Check("keyring works without the QoL addon", flyout.point[3] == "TOPLEFT")
print(("PASS bag docking: %d checks"):format(checks))
