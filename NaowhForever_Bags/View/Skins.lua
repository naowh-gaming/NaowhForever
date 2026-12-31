-- Skins.lua: Masque's skins on the item buttons, while Masque is installed and Masque Skins is on.
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings

local LIB, KIND = "Masque", "Item"
local TEXT_RELOAD = ns.L("Reload to give your bags their own look back.")

local group
local sizes = {}

local Skins = {}
B.Skins = Skins

function Skins.On()
    return group ~= nil and not group.db.Disabled
end

local function KeepCrop(button)
    button.crop = { button.icon:GetTexCoord() }
end

function Skins.Fit(button, size)
    if sizes[button] == size then return end
    if sizes[button] then group:ReSkin(button) else group:AddButton(button, nil, KIND) end
    sizes[button] = size
    KeepCrop(button)
end

local function Dress()
    B.Grid.Resize()
    B.Window.Relayout()
    B.BankWindow.Relayout()
end

local function Changed(_, option, value)
    if option == "Disabled" then
        if value then return ns.ConfirmReload(TEXT_RELOAD) end
        Dress()
    end
    for button in pairs(sizes) do KeepCrop(button) end
end

local function Start()
    if group or not (B.On() and S.Get("masque")) then return end
    local masque = LibStub(LIB, true)
    if not masque then return end
    group = masque:Group("Naowh Forever", "Bags")
    group:RegisterCallback(Changed)
    if Skins.On() then Dress() end
end

S.OnChange(function(key)
    if key == "masque" and group and not S.Get("masque") then return ns.ConfirmReload(TEXT_RELOAD) end
    if key == "masque" or key == "enabled" then Start() end
end)
ns.OnApply(Start)
