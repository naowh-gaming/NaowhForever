-- Sounds.lua: Rare Alerts' sound, the Gruntling Horn unless another is picked (Completo.Sounds).
local ns = _G.NaowhForever

local Completo = ns.Completo
local Shared = ns.Shared.Sounds

local DEFAULT_SOUND = "file:gruntlinghorn"

local Sounds = { DEFAULT = DEFAULT_SOUND, Choices = Shared.Choices }
Completo.Sounds = Sounds

function Sounds.Play(key)
    Shared.Play(key, DEFAULT_SOUND)
end

function Sounds.Picked(key)
    if key == nil or key == "none" then return DEFAULT_SOUND end
    return key
end
