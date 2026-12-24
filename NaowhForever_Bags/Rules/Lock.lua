-- Lock.lua: the items you lock, on every character (Bags.Lock).
local ns = _G.NaowhForever

local B = ns.Bags

local KEY = "bagsLocked"

local listeners = {}

local Lock = {}
B.Lock = Lock

Lock.Is = ns.ItemLocked

function Lock.Set(id, on)
    local account = ns.AccountSettings()
    if type(account[KEY]) ~= "table" then account[KEY] = {} end
    account[KEY][id] = on or nil
    if ns.Shared.Settings then ns.Shared.Settings.WarnLockedJunk() end
    for i = 1, #listeners do listeners[i](id) end
    if ns.ScrapMarker then ns.ScrapMarker.Refresh() end
end

function Lock.Toggle(id)
    Lock.Set(id, not Lock.Is(id))
end

function Lock.OnChange(fn)
    listeners[#listeners + 1] = fn
end
