-- Lock.lua: the items you lock, on every character (Bags.Lock).
local ns = _G.NaowhForever

local B = ns.Bags

local KEY = "bagsLocked"

local listeners = {}

local Lock = {}
B.Lock = Lock

Lock.Is = ns.ItemLocked

local function Pins(account)
    if type(account.bagsPinned) ~= "table" then
        account.bagsPinned = {}
        if type(account[KEY]) == "table" then
            for id, locked in pairs(account[KEY]) do
                if locked == true then account.bagsPinned[id] = true end
            end
        end
    end
    return account.bagsPinned
end

function Lock.Pinned(id)
    return Pins(ns.AccountSettings())[id] == true
end

local function Change(id, protect, pin)
    local account = ns.AccountSettings()
    local pins = Pins(account)
    if protect ~= nil then
        if type(account[KEY]) ~= "table" then account[KEY] = {} end
        account[KEY][id] = protect or nil
    end
    if pin ~= nil then pins[id] = pin or nil end
    if ns.Shared.Settings then ns.Shared.Settings.WarnLockedJunk() end
    for i = 1, #listeners do listeners[i](id) end
    if ns.ScrapMarker then ns.ScrapMarker.Refresh() end
end

function Lock.Set(id, on)
    Change(id, on, on)
end

function Lock.Protect(id, on)
    Change(id, on, nil)
end

function Lock.Pin(id, on)
    Change(id, nil, on)
end

function Lock.Toggle(id)
    Lock.Set(id, not Lock.Is(id))
end

function Lock.OnChange(fn)
    listeners[#listeners + 1] = fn
end
