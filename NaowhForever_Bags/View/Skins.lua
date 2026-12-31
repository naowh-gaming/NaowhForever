-- Skins.lua: Masque's skins on the item buttons, while Masque is installed and Masque Skins is on.
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings

local LIB, KIND = "Masque", "Item"
local TEXT_RELOAD = ns.L("Reload to give your bags their own look back.")

local group, crop, worn, asked
local sizes = {}

local Skins = {}
B.Skins = Skins

function Skins.On()
    return group ~= nil and not group.db.Disabled
end

local function KeepCrop(button)
    crop = { button.icon:GetTexCoord() }
end

function Skins.Fit(button, size)
    if sizes[button] == size then return end
    local known = sizes[button]
    sizes[button] = size
    if known then return group:ReSkin(button) end
    group:AddButton(button, nil, KIND)
    KeepCrop(button)
end

local function PutOn()
    if worn or not Skins.On() then return end
    worn = true
    B.Grid.Resize()
    B.Window.Relayout()
    B.BankWindow.Relayout()
    B.GuildBank.Searched()
end

local function TakeOff()
    worn = false
    for button in pairs(sizes) do button.icon:SetAlpha(1) end
    ns.ConfirmReload(TEXT_RELOAD)
end

function Skins.Crop(icon, texture)
    if Skins.On() then
        if texture then icon:SetTexCoord(unpack(crop)) end
    elseif worn then
        TakeOff()
    end
end

local function OnReSkin(_, button)
    button = button or next(sizes)
    if button and Skins.On() then KeepCrop(button) end
    PutOn()
end

local function Changed(_, option, value)
    if option == "Disabled" and value and worn then TakeOff() end
end

local function Start()
    local wanted = S.Get("masque")
    if group then
        if worn and not wanted and not asked then ns.ConfirmReload(TEXT_RELOAD) end
        asked = not wanted
        return
    end
    local masque = wanted and B.On() and LibStub(LIB, true)
    if not masque then return end
    group = masque:Group("Naowh Forever", "Bags")
    group:RegisterCallback(Changed)
    hooksecurefunc(group, "ReSkin", OnReSkin)
    PutOn()
end

S.OnChange(function(key)
    if key == "masque" or key == "enabled" then Start() end
end)
ns.OnApply(Start)
