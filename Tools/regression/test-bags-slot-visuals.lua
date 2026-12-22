-- Exercise recycled slot visuals at both size limits without a client.
local function noop() end
local settings = { squareIcons = false, slotSize = 28, markSize = 12, stackSize = 0, font = "", freeSize = 14, cooldownSize = 12,
    reagentColor = { r = 1 }, soulColor = { r = 2 }, ammoColor = { r = 3 }, otherColor = { r = 4 } }
local function Region()
    local r = setmetatable({}, { __index = function() return noop end })
    function r:GetFrameLevel() return 1 end
    function r:GetFont() return "original", 13, "OUTLINE" end
    function r:SetFont(font, size) self.font, self.size = font, size end
    function r:SetSize(size) self.size = size end
    function r:SetAllPoints(p) self.target = p end
    function r:SetPoint(point, x, y) self.point, self.x, self.y = point, x, y end
    function r:SetCountdownFont(name) self.countdown = name end
    function r:SetAlpha(a) self.alpha = a end
    function r:SetTexCoord(c) self.crop = c end
    function r:AddMaskTexture() self.masked = true end
    function r:RemoveMaskTexture() self.masked = false end
    function r:CreateTexture() return Region() end
    return r
end
local family, bag, color = 0, 5
local cooldownFont = Region()
local B = { C = { SLOT = 37, MARK_IN = 2, ICON_ZOOM = 0.12, REAGENT_BAG = 5 }, Themes = { Slot = function() return {} end },
    Settings = { Get = function(key) return settings[key] end }, Items = { Facts = noop } }
local env = setmetatable({
    NaowhForever = { Bags = B, THEME = {}, L = tostring, Font = Region,
        UI = { FontPath = tostring }, Shared = { Style = {}, Parts = { HudFont = function(fs, _, size) fs.size = size end } },
        Border = function() return { SetColor = function(_, red) color = red end } end },
    C_Container = { GetContainerNumFreeSlots = function() return 1, family end,
        GetContainerItemInfo = function() return { quality = 3, iconFileID = 10 } end,
        GetContainerItemQuestInfo = noop },
    bit = { band = function(value) return value % 4 end }, ITEM_QUALITY_COLORS = { [3] = { r = 5 } },
    SetItemButtonCount = noop, SetItemButtonDesaturated = noop,
    SetItemButtonTexture = function(button) button.icon:SetTexCoord(0) end,
    CreateFont = function(name) cooldownFont.name = name return cooldownFont end,
    CreateFrame = function()
        local button = Region()
        button.GetParent = function() return { GetID = function() return bag end } end
        button.icon, button.Count, button.Mask = Region(), Region(), Region()
        button.NormalTexture, button.PushedTexture, button.IconBorder = Region(), Region(), Region()
        button.IconQuestTexture, button.IconOverlay, button.Cooldown = Region(), Region(), Region()
        button.IconOverlay2, button.Highlight, button.HighlightTexture = Region(), Region(), Region()
        button.NewItemTexture, button.flash, button.rim = Region(), Region(), false
        return button
    end,
}, { __index = _G })
env._G = env
setfenv(assert(loadfile("NaowhForever_Bags/View/Button.lua")), env)()
local b = B.Button.New({}, bag, 1)
assert(b.size == 28 and b.IconBorder.target == b and b.IconQuestTexture.target == b and b.IconOverlay.target == b)
assert(b.Count.font == "original" and b.Count.size == 13)
assert(b.Count.point == "BOTTOMRIGHT" and b.Count.x == -2 and b.Count.y == 2)
assert(b.marks.level.size == 12 and b.marks.bind.size == 12)
assert(cooldownFont.size == 12 and b.Cooldown.countdown == cooldownFont.name)
settings.cooldownSize, settings.markSize = 9, 16
B.Button.Size(b)
assert(cooldownFont.size == 9 and b.marks.level.size == 16)
settings.squareIcons, settings.slotSize, settings.stackSize, settings.font = true, 56, 17, "custom"
B.Button.Size(b)
B.Button.Draw(b)
assert(b.size == 56 and b.icon.masked == false and b.icon.crop == 0.12 and b.IconBorder.alpha == 0)
assert(b.Count.font == "custom" and b.Count.size == 17 and color == 5)
settings.specialtyColors = true
B.Button.Draw(b)
assert(color == 1)
bag = 1
for mask, expected in pairs({ [1] = 3, [2] = 3, [4] = 2, [8] = 4 }) do
    family = mask
    B.Button.Draw(b)
    assert(color == expected)
end
settings.squareIcons, settings.specialtyColors = false, false
B.Button.Size(b)
B.Button.Draw(b)
assert(b.icon.masked and b.IconBorder.alpha == 1 and color == 0)

-- A guild bank slot has no marks or cooldown, but takes the same look.
local guild = env.CreateFrame()
guild.marks = false
B.Button.Dress(guild)
settings.squareIcons = true
B.Button.Size(guild)
B.Button.Texture(guild, 10)
B.Button.Edge(guild, 3)
assert(guild.size == 56 and guild.icon.crop == 0.12 and guild.icon.masked == false and color == 5)
print("PASS bag slot visuals")
