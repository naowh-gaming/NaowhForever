-- Exercise recycled slot visuals at both size limits without a client.
local function noop() end
local settings = { squareIcons = false, slotSize = 28, markSize = 12, stackSize = 0, font = "", freeSize = 14, cooldownSize = 12,
    reagentColor = { r = 1 }, soulColor = { r = 2 }, ammoColor = { r = 3 }, otherColor = { r = 4 } }
local function Region()
    local r = setmetatable({}, { __index = function(_, key) if key:find("^%u") then return noop end end })
    function r:GetFrameLevel() return 1 end
    function r:GetFont() return "original", 13, "OUTLINE" end
    function r:SetFont(font, size) self.font, self.size = font, size end
    function r:SetSize(size) self.size = size end
    function r:SetAllPoints(p) self.target = p end
    function r:SetPoint(point, x, y) self.point, self.x, self.y = point, x, y end
    function r:SetCountdownFont(name) self.countdown = name end
    function r:SetText(text) self.text = text end
    function r:SetTextColor(red, green) self.red, self.green = red, green end
    function r:SetVertexColor(red, green) self.red, self.green = red, green end
    function r:SetAlpha(a) self.alpha = a end
    function r:Show() self.hidden = false end
    function r:Hide() self.hidden = true end
    function r:SetTexCoord(c) self.crop = c end
    function r:AddMaskTexture() self.masked = true end
    function r:RemoveMaskTexture() self.masked = false end
    function r:CreateTexture() return Region() end
    return r
end
local family, bag, color, empty, quest = 0, 5, nil, false, { isQuestItem = false }
local cooldownFont = Region()
local class, classID, level = "PRIEST", 5, 39
local itemID, kind, sub, required, loc = 1, 7, 0, 0, ""
local red = { r = 0.97, g = 0.44, b = 0.44 }
local B = { C = { TOOLS = {}, FISHING_POLE = 20, SLOT = 37, MARK_IN = 2, ICON_ZOOM = 0.08, DIM_ALPHA = 0.25, REAGENT_BAG = 5 }, Themes = { Slot = function() return {} end, Dim = noop },
    Settings = { Get = function(key) return settings[key] end }, Lock = { Is = noop } }
local env = setmetatable({
    NaowhForever = { Bags = B, THEME = {}, L = tostring, Font = Region,
        UI = { FontPath = tostring }, Shared = { Items = {}, ClassLocks = {}, Style = { RED_RGB = red, FOREVER_GOLD_RGB = { r = 6 } }, Parts = { HudFont = function(fs, _, size) fs.size = size end } },
        Border = function() return { SetColor = function(_, value) color = value end } end },
    UnitClass = function() return class, class, classID end, UnitLevel = function() return level end,
    Enum = { ItemQuality = { Poor = 0 }, ItemClass = { Armor = 4, Weapon = 2 } },
    C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, loc, nil, kind, sub end,
        GetItemInfo = function() return "Item", nil, 3, 68, required end, GetDetailedItemLevelInfo = function() return 68 end },
    C_NewItems = { IsNewItem = noop }, C_EquipmentSet = { GetEquipmentSetIDs = function() return {} end },
    wipe = function(t) for key in pairs(t) do t[key] = nil end end,
    C_Container = { GetContainerNumFreeSlots = function() return 1, family end,
        GetContainerItemInfo = function() return not empty and { quality = 3, iconFileID = 10, itemID = itemID, hyperlink = "item:" .. itemID, stackCount = 1 } or nil end,
        GetContainerItemQuestInfo = function() return quest end },
    bit = { band = function(value) return value % 4 end }, ITEM_QUALITY_COLORS = { [3] = { r = 5 } },
    SetItemButtonCount = noop, SetItemButtonDesaturated = noop,
    SetItemButtonTexture = function(button) button.icon:SetTexCoord(0) end,
    CreateFont = function(name) cooldownFont.name = name return cooldownFont end,
    CreateFrame = function()
        local button = Region()
        function button:GetID() return 1 end
        function button:HasItem() return not empty end
        function button:UpdateCooldown(hasItem)
            if hasItem then self.icon:SetVertexColor(1, 1, 1) end
        end
        button.GetParent = function() return { GetID = function() return bag end } end
        button.icon, button.Count, button.Mask = Region(), Region(), Region()
        button.NormalTexture, button.PushedTexture, button.IconBorder = Region(), Region(), Region()
        button.IconQuestTexture, button.IconOverlay, button.Cooldown = Region(), Region(), Region()
        button.IconOverlay2, button.Highlight, button.HighlightTexture = Region(), Region(), Region()
        button.NewItemTexture, button.flash, button.rim = Region(), Region(), false
        -- The game's item button shows its border with the quality, and its SetAlpha sets the border's alpha.
        function button:SetItemButtonQuality(quality) if quality then self.IconBorder:Show() else self.IconBorder:Hide() end end
        function button:SetAlpha(a) self.IconBorder:SetAlpha(a) end
        local frame = setmetatable({ SetAlpha = function(self, a) self.faded = a end }, getmetatable(button))
        return setmetatable(button, { __index = frame })
    end,
}, { __index = _G })
env._G = env
setfenv(assert(loadfile("Shared/Game/Bags.lua")), env)()
setfenv(assert(loadfile("Shared/Game/Gear.lua")), env)()
setfenv(assert(loadfile("NaowhForever_Bags/Rules/Items.lua")), env)()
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
B.Button.Dim(b, false)
assert(b.size == 56 and b.icon.masked == false and b.icon.crop == 0.08 and b.IconQuestTexture.crop == 0.08)
assert(b.IconBorder.hidden)
B.Button.Dim(b, true)
assert(b.IconBorder.hidden and b.faded == 0.25, "dimming fades the whole button, its marks included")
assert(b.Count.font == "custom" and b.Count.size == 17 and color == 5)

-- The crop takes the quest border's frame off, so a square quest item's own border is gold.
for _, info in ipairs({ { isQuestItem = true }, { isQuestItem = false, questID = 7 } }) do
    quest = info
    B.Button.Draw(b)
    assert(color == 6)
end
settings.squareIcons = false
B.Button.Draw(b)
assert(color == 0)
settings.squareIcons, quest = true, { isQuestItem = false }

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
B.Button.Dim(b, false)
assert(b.icon.masked and not b.IconBorder.hidden and b.faded == 1 and color == 0)
assert(b.icon.crop == 0 and b.IconQuestTexture.crop == 0)

-- An empty slot's art has the same rounded corners, so it is cropped too.
settings.squareIcons, empty = true, true
B.Button.Size(b)
B.Button.Draw(b)
assert(b.icon.crop == 0.08 and b.IconBorder.hidden)
settings.squareIcons, empty = false, false

-- Wearability uses required level, while the number stays the actual item level.
local function Gear(itemClass, subclass, minLevel, equip)
    itemID = itemID + 1
    kind, sub, required, loc = itemClass, subclass, minLevel, equip or "INVTYPE_CHEST"
end
local function CheckGear(blocked)
    B.Button.Draw(b)
    local detail = class .. " " .. level .. " " .. loc .. " subclass " .. sub .. " requires " .. required
    assert(b.marks.level.text == 68, detail)
    assert(b.marks.level.red == (blocked and red.r or 5), "level color " .. detail)
    assert((b.icon.red > b.icon.green) == blocked, "icon color " .. detail)
end
settings.markLevel = true
Gear(4, 1, 40)
CheckGear(true)
B.Button.Cooldown(b)
assert(b.icon.red > b.icon.green)
local bis = Region()
B.Button.LevelFont(bis, b)
assert(bis.red == red.r)
level = 40
CheckGear(false)
for token, limits in pairs({ PRIEST = {1, 1}, MAGE = {1, 1}, WARLOCK = {1, 1}, DRUID = {2, 2}, ROGUE = {2, 2},
    HUNTER = {2, 3}, SHAMAN = {2, 3}, WARRIOR = {3, 4}, PALADIN = {3, 4} }) do
    class = token
    for index, heaviest in ipairs(limits) do
        level = 38 + index
        for armor = 1, 4 do
            Gear(4, armor, 1)
            CheckGear(armor > heaviest)
        end
    end
end
class = "PRIEST"
Gear(4, 0, 41, "INVTYPE_FINGER")
CheckGear(true)
Gear(4, 4, 1, "INVTYPE_CLOAK")
CheckGear(false)
Gear(4, 6, 1, "INVTYPE_SHIELD")
CheckGear(true)
class = "SHAMAN"
CheckGear(false)
class = "PRIEST"
Gear(4, 1, 1)
env.NaowhForever.Shared.ClassLocks[itemID] = 128
CheckGear(true)
env.NaowhForever.Shared.ClassLocks[itemID] = 16
CheckGear(false)
Gear(2, 20, 1, "INVTYPE_2HWEAPON")
CheckGear(false)
Gear(2, 0, 1, "INVTYPE_WEAPON")
CheckGear(true)
settings.markLevel = false
B.Button.Draw(b)
assert(b.marks.level.text == "" and b.icon.red > b.icon.green)
empty = true
B.Button.Draw(b)
assert(b.icon.green == 1)
empty = false
Gear(7, 0, 60, "")
B.Button.Draw(b)
assert(b.icon.green == 1 and b.marks.level.text == "")

-- A guild bank slot has no marks or cooldown, but takes the same look.
local guild = env.CreateFrame()
guild.marks = false
B.Button.Dress(guild)
settings.squareIcons = true
B.Button.Size(guild)
B.Button.Texture(guild, 10)
B.Button.Edge(guild, 3)
assert(guild.size == 56 and guild.icon.crop == 0.08 and guild.icon.masked == false and color == 5)
print("PASS bag slot visuals")
