-- Raid cooldown sync, interrupt lifecycle and shared aura reads. Run from the repo root.
local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n")
    f:close()
    return s
end
local function slice(file, a, b)
    local s = read(file)
    local i = assert(s:find(a, 1, true), a)
    return s:sub(i, assert(s:find(b, i + 1, true), b) - 1)
end
local function run(code, env) return setfenv(assert(loadstring(code)), setmetatable(env or {}, { __index = _G }))() end
local function noop() end
local function yes() return true end
local function no() return false end
do
    -- Actual cooldown send + event block in a minimal one-spell group.
    local cdPath = "NaowhForever_RaidTools/Cooldowns/RaidCDs.lua"
    local handler, timer, msg, calls, log = nil, nil, nil, 0, {}
    local off = { enabled = true }
    local registered, listeners = {}, {}
    local function wipe(t)
        for k in pairs(t) do
            t[k] = nil
        end
        return t
    end
    local function register(_, event) registered[event] = true end
    local hidden = {}
    local env = {
        wipe = wipe,
        CD = {
            Listen = function(name, fn) listeners[name] = fn end,
            Settings = function() return { taunt = { enabled = false } } end,
            DB = function() return log end,
            SpecID = function() return 1 end,
            ReadableTable = function(x) return x ~= hidden and type(x) == "table" end,
            IsSecret = function(x) return x == hidden end,
            OnReady = function(f) f() end,
            Ask = function(f, id) return f(id) end,
            TauntAlert = noop,
        },
        ns = { RaidTools = { On = yes } },
        GetCfg = function() return off end,
        Live = function() return off.enabled end,
        SPECS = { { 740 } },
        SPELLS = { [740] = { casts = { [740] = true }, cd = 300 } },
        C_SpellBook = { IsSpellKnown = yes },
        C_Spell = {
            GetSpellName = function() return "Tranquility" end,
            GetSpellCooldown = function()
                calls = calls + 1
                return hidden
            end,
        },
        C_ChatInfo = {
            RegisterAddonMessagePrefix = noop,
            InChatMessagingLockdown = no,
            SendAddonMessage = function(_, text)
                msg = text
                return 0
            end,
        },
        C_InstanceEncounter = { IsEncounterInProgress = no },
        GetBuildInfo = function() return "test" end,
        date = function() return "now" end,
        C_Timer = {
            NewTimer = function(_, fn)
                local job = { fn = fn, Cancel = function(self) self.cancelled = true end }
                timer = job
                return job
            end,
        },
        CreateFrame = function()
            return {
                UnregisterAllEvents = function() wipe(registered) end,
                RegisterUnitEvent = register,
                RegisterEvent = register,
                SetScript = function(_, _, fn) handler = fn end,
            }
        end,
        floor = math.floor,
        ceil = math.ceil,
        format = string.format,
        mmax = math.max,
        tconcat = table.concat,
        stats = { syncSent = 0 },
        slots = { {} },
        sync = {},
        IsInGroup = yes,
        IsInRaid = no,
        GetTime = function() return 110 end,
    }
    env.secret = env.CD.IsSecret
    env.InCombatLockdown = yes
    run(slice(cdPath, 'do\n    local PREFIX, PROTOCOL = "ProgressRT"', "\ndo\n    local listeners = {}"), env)
    assert(registered.GROUP_ROSTER_UPDATE and registered.CHAT_MSG_ADDON)
    local send, ask = env.sync.timer, env.sync.askTimer
    off.enabled = false
    listeners.SettingsChanged("cds", "enabled")
    assert(send.cancelled and ask.cancelled and not next(registered))
    handler(nil, "GROUP_ROSTER_UPDATE")
    send.fn()
    assert(calls == 0 and not msg and not log.cdLog)
    off.enabled = true
    listeners.SettingsChanged("cds", "enabled")
    env.sync.timer.fn()
    assert(calls == 1 and not msg, "hidden cooldown was advertised as ready")
    env.SPECS[1][2] = 800
    env.SPELLS[800] = { casts = { [800] = true }, cd = 30 }
    env.C_Spell.GetSpellCooldown = function(id)
        if id == 740 then return hidden end
        return { startTime = 0, duration = 0, isOnGCD = false }
    end
    handler(nil, "GROUP_ROSTER_UPDATE")
    timer.fn()
    assert(msg == "C2;800:0", "a hidden spell must not suppress readable cooldowns")
    env.sync.mine.cast[740] = 100
    handler(nil, "GROUP_ROSTER_UPDATE")
    timer.fn()
    assert(msg == "C2;740:290,800:0", "a known cast can supply a running estimate")
    env.ns.RaidTools.On = no
    listeners.Reapply()
    assert(not next(registered) and not env.sync.askTimer and not env.sync.timer)
end
do
    local cfg = { enabled = true, note = "intstart\nBoss1: Anna\nintend", watch = "note" }
    local handlers, watch, handler, enabled, painted = {}, {}, nil, true, 0
    local CD = {
        Ask = function(fn) return fn() end,
        Settings = function() return { interrupt = cfg } end,
        IsSecret = no,
        Media = {},
        OnReady = function(fn) fn() end,
        Listen = function(k, fn) handlers[k] = fn end,
        IsUnlocked = no,
    }
    local env = {
        NaowhForever = { RaidTools = { Cooldowns = CD, On = function() return enabled end } },
        CreateFrame = function()
            return {
                RegisterEvent = function(_, e) watch[e] = true end,
                RegisterUnitEvent = function(_, e) watch[e] = true end,
                UnregisterEvent = function(_, e) watch[e] = nil end,
                SetScript = function(_, _, fn) handler = fn end,
            }
        end,
        C_InstanceEncounter = { IsEncounterInProgress = no },
        GetInstanceInfo = function() return "Place", "raid" end,
        UnitExists = no,
        UnitCanAttack = yes,
        UnitCastingDuration = yes,
        strtrim = function(s) return s:match("^%s*(.-)%s*$") end,
        UnitName = function() return "Anna" end,
        IsInRaid = yes,
        GetNumSubgroupMembers = function() return 1 end,
        GetNumGroupMembers = function() return 1 end,
    }
    env._G = env
    local s = read("NaowhForever_RaidTools/Cooldowns/Interrupts.lua")
    -- Replace only presentation functions so the test needs no native widgets.
    run(s .. "\nShow=function() countPaint() end\nbar={Hide=function() end}", setmetatable(env, { __index = _G }))
    env.countPaint = function() painted = painted + 1 end
    CD.Media.PlaySound = noop
    handler(nil, "ENCOUNTER_START")
    assert(watch.UNIT_SPELLCAST_START)
    cfg.enabled = false
    handlers.SettingsChanged("interrupt", "enabled")
    handler(nil, "UNIT_SPELLCAST_START")
    assert(not watch.UNIT_SPELLCAST_START and not watch.ENCOUNTER_START and painted == 0)
    enabled = false
    cfg.enabled = true
    handlers.Reapply()
    handler(nil, "ENCOUNTER_START")
    assert(not watch.UNIT_SPELLCAST_START)
    enabled = true
    env.C_InstanceEncounter.IsEncounterInProgress = yes
    handlers.Reapply()
    assert(watch.UNIT_SPELLCAST_START)
    handler(nil, "ENCOUNTER_END")
    assert(not watch.UNIT_SPELLCAST_START)
end
do
    local file = "NaowhForever_RaidTools/Cooldowns/RaidCDs.lua"
    local slots = {}
    local cd = { IsSecret = no, Assigned = noop }
    local zone = { want = {}, seen = {}, at = {}, known = {}, mine = {}, lit = {}, owners = {} }
    local spell = { id = 10060, sig = "10060", filters = { includeSpellIDs = { [10060] = true } } }
    zone.want[spell.sig] = spell
    local now, counts, restricted, checks = 0, {}, false, 0
    local function wipe(t)
        for k in pairs(t) do
            t[k] = nil
        end
        return t
    end
    local env = {
        NaowhForever = { RaidTools = { Cooldowns = cd } },
        CD = cd,
        MAX = 8,
        slots = slots,
        zone = zone,
        stats = { reads = 0, secret = 0, zoneHidden = 0, edges = 0 },
        secret = no,
        Roll = no,
        GetTime = function() return now end,
        wipe = wipe,
        UnitIsVisible = yes,
        C_Secrets = {
            ShouldAurasBeSecret = function()
                checks = checks + 1
                return restricted
            end,
            ShouldSpellAuraBeSecret = no,
        },
        C_UnitAuras = { GetUnitAuraBySpellID = function(unit) counts[unit] = (counts[unit] or 0) + 1 end },
    }
    env._G = env
    run(read("NaowhForever_RaidTools/Cooldowns/Sensor.lua"), env)
    local readOne, aim = run(
        slice(file, "local function ShowUnknown", "local function PushCell")
            .. slice(file, "local function State(", "charge.Fin =")
            .. slice(file, "local function ReadOne(", "local function ReadSlot")
            .. slice(file, "local function NewSensor(", "local function Busy(")
            .. slice(file, "zone.Settle =", "zone.Churn =")
            .. slice(file, "zone.Aim =", "local function Unbind(")
            .. "return ReadOne,AimPair",
        env
    )
    for i = 1, 40 do
        local s = {
            index = i,
            unit = "raid" .. i,
            member = { guid = i },
            who = i,
            here = true,
            zone = {},
            any = {},
            tr = {},
            live = {},
            sens = {},
            short = {},
            dual = {},
            zevt = { RegisterUnitEvent = noop, UnregisterEvent = noop },
        }
        slots[i] = s
        if i > 1 and i <= 5 then
            s.tr[1] = { def = { id = 10060, spell = spell }, slot = { { v = 0 }, { v = 0 } } }
            s.live[1], s.dual[1] = aim(s, 1, s.tr[1].def)
            s.any[1] = spell.sig
        end
    end
    zone.Aim()
    for p = 1, 2 do
        now, restricted, counts, checks = p, p == 2, {}, 0
        for i = 2, 5 do
            readOne(slots[i], 1, slots[i].tr[1], now, false)
        end
        local total, units = 0, 0
        for _, n in pairs(counts) do
            total = total + n
            units = units + 1
        end
        assert(total == units and total == (restricted and 0 or 40) and checks == 1)
        print("40 units, 4 owners, shared aura, restricted", restricted, "queries", total, "global checks", checks)
    end
end
print("Raid cooldown and interrupt lifecycle passed")
