-- Track only readable aura transitions. Hidden charges go directly to the native count label.
local hidden, restricted, aura, blocked, visible, queries = {}, false, nil, false, true, 0
local function secret(v) return v == hidden end
local cd = { IsSecret = secret }
local env = setmetatable({
    NaowhForever = { RaidTools = { Cooldowns = cd } },
    CD = cd, secret = secret, issecrettable = function(t) return t.protected end,
    C_Secrets = {
        ShouldAurasBeSecret = function() return restricted end,
        ShouldSpellAuraBeSecret = function() return blocked end,
    },
    UnitIsVisible = function() return visible end,
    C_UnitAuras = { GetUnitAuraBySpellID = function(unit, id)
        assert(unit == "party1" and id == 740)
        queries = queries + 1
        return aura
    end },
    Roll = function() return false end, Push = function() end, sync = {},
    stats = { reads = 0, edges = 0, secret = 0, groupHidden = 0 },
}, { __index = _G })
env._G = env
setfenv(assert(loadfile("NaowhForever_RaidTools/Cooldowns/Sensor.lua")), env)()
local f = assert(io.open("NaowhForever_RaidTools/Cooldowns/RaidCDs.lua", "rb"))
local src = f:read("*a"):gsub("\r\n", "\n")
f:close()
local function slice(a, b)
    local i = assert(src:find(a, 1, true))
    return src:sub(i, assert(src:find(b, i, true)) - 1)
end
local function run(chunk) return setfenv(assert(loadstring(chunk)), env)() end
local read = run(slice("local function ShowUnknown", "local function PushCell")
    .. slice("local function State(", "charge.Fin =")
    .. slice("local function ReadOne(", "local function ReadSlot") .. "return ReadOne")
local sensor = { on = true, unit = "party1", filters = { includeSpellIDs = { [740] = true } } }
local s = { index = 2, member = {}, sens = { sensor }, dual = {}, any = {} }
local shown, starts = nil, 0
local cell = {
    unknown = { SetShown = function(_, v) shown = v end },
    glow = { SetAlpha = function() end },
}
local t = { cell = cell, def = { id = 740, spell = {} }, slot = { { v = 0 }, { v = 0 } } }
env.StartPlain = function() starts = starts + 1 end
read(s, 1, t, 1)
assert(t.primed and not shown and queries == 1)
restricted = true
read(s, 1, t, 2)
assert(not t.primed and shown and starts == 0 and queries == 1)
restricted, blocked = false, true
assert(cd.SensorLit(sensor) == nil and queries == 1)
blocked, visible = false, false
assert(cd.SensorLit(sensor) == nil and queries == 1)
visible, aura = true, hidden
assert(cd.SensorLit(sensor) == nil)
aura = { protected = true }
assert(cd.SensorLit(sensor) == nil)
aura = {}
read(s, 1, t, 3)
assert(t.primed and not shown and starts == 0)
aura = nil
read(s, 1, t, 4)
aura = {}
read(s, 1, t, 5)
read(s, 1, t, 6)
assert(starts == 1)
restricted, t.slot[1].v = true, 1
read(s, 1, t, 7)
assert(not shown and starts == 1)
t.slot[1].v, t.shared = 0, true
read(s, 1, t, 8)
assert(not shown)
local cast = run(slice("local function OwnCast(", "for i, unit in ipairs(TOKENS)") .. "return OwnCast")
cast(s, hidden, "Cast-1-1-1-1-740-1")
assert(env.stats.groupHidden == 1 and starts == 1)

local count, gray, zero, info = nil, nil, nil, {}
local ch = { maxCharges = 2, currentCharges = hidden }
env.C_Spell = { GetSpellCooldown = function() return info end, GetSpellCharges = function() return ch end }
env.GREY = 0.5
env.exact = { updates = 0, Clock = function() end, Bind = function() end,
    Grey = function(_, _, v) gray = v end, Zero = function(_, _, on) zero = on end }
cell.ex = { cnt = { SetText = function(_, v) count = v end }, cntF = { SetAlpha = function() end } }
t.exact = 740
run(slice("local function ShowUnknown", "local function PushCell")
    .. slice("exact.Update = function(t)", "exact.Hit = function"))
env.exact.Update(t)
assert(count == hidden and gray == 0.5 and zero == nil)
ch.currentCharges = 0
env.exact.Update(t)
assert(zero and count == 0)
ch.currentCharges = 1
env.exact.Update(t)
assert(not zero and count == 1)
info = hidden
env.exact.Update(t)
assert(shown)
print("test-raid-cds-restrictions passed")
