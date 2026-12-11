-- Bags.lua: the Bags module's settings, its table (ns.Bags), and whether its window runs or steps aside.
local ns = _G.NaowhForever
local F = ns.FEATURES.bags

local S = ns.UI.ModuleSettings("bags", {
    enabled = F.enabled,
    columns = 10,
    categories = true,
    reagentSection = true,
    keyringSection = true,
    bank = true,
})
ns.BagsSettings = S

local B = { Settings = S }
ns.Bags = B

function B.Other()
    return ns.Shared.Bags.OtherAddon()
end

function B.On()
    return S.Get("enabled") == true and B.Other() == nil
end
