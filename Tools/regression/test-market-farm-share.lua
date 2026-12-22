-- Run with Lua 5.1 from the repository root: Farm's party sharing: what is said when you gather, when it waits, and
-- which messages are taken.
local World = dofile("Tools/regression/market_world.lua")
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(label, value) assert(value, label); checks = checks + 1 end

local SILVERLEAF, COPPER, CHEST = 1617, 1731, 2843
local ME, PAL = "Player-1-0A", "Player-1-0B"
local SECRET = {}

local t = World.Setup({})
local env, ns, Runs = t.env, t.ns, t.M.Runs
t.now, t.serverAhead, t.playerMap = 100000, 500, 1
t.playerAt = { GetXY = function() return 0.25, 0.5 end }
ns.Glimmer = { NODES = { [SILVERLEAF] = { "herb", 1 }, [COPPER] = { "ore", 1 }, [CHEST] = { "chest", 1 } },
    Target = { Skill = function() return 50 end } }
ns.SenderIs = function(sender, channel, guid) return sender == "Pal Taps" and channel == "PARTY" and guid == PAL end
local sent = {}
env.UnitGUID = function(unit)
    if unit == "player" then return ME end
    return t.party and unit == "party1" and t.member or nil
end
env.GetServerTime = function() return t.now + t.serverAhead end
env.LE_PARTY_CATEGORY_HOME = 1
env.IsInGroup = function() return t.party or t.raid or false end
env.IsInRaid = function() return t.raid or false end
env.InCombatLockdown = function() return t.combat or false end
env.issecretvalue = function(v) return v == SECRET end
env.Ambiguate = function(name) return name end
env.Enum.SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3 }
env.C_ChatInfo = {
    RegisterAddonMessagePrefix = function(prefix) t.prefix = prefix end,
    InChatMessagingLockdown = function() return t.lockdown or false end,
    SendAddonMessage = function(prefix, text, channel)
        if t.refuse then return 3 end
        sent[#sent + 1] = { prefix = prefix, text = text, channel = channel }
        return 0
    end,
}
local S, changed = ns.MarketSettings, {}
S.OnChange = function(fn) changed[#changed + 1] = fn end
local function Set(key, value)
    S.Set(key, value)
    for _, fn in ipairs(changed) do fn(key, value) end
end
Load({ "NaowhForever_Market/FarmShare.lua" }, env)
local Share = t.M.FarmShare
local heard = {}
Share.OnGathered = function(gather) heard[#heard + 1] = gather end

local guids = 0
local function Gather(id, guid)
    guids = guids + 1
    Runs.Record(id, "herb", guid or ("node" .. guids), { [765] = 1 })
end
local function Hear(text, sender, channel, prefix)
    local before = #Share.List()
    t.Fire("CHAT_MSG_ADDON", prefix or "NaowhFarm", text, channel or "PARTY", sender or "Pal Taps")
    return #Share.List() - before
end
local function Text(opts)
    opts = opts or {}
    return ("1 G %s %s %s %s %s %s"):format(opts.guid or PAL, opts.map or 1, opts.id or COPPER, opts.x or 3000,
        opts.y or 4000, opts.at or t.now + t.serverAhead - 60)
end

-- Off.
t.party = true
Set("enabled", true)
ns.Apply()
Gather(SILVERLEAF)
Check("off by default, nothing is said, heard or registered", #sent == 0 and not t.prefix
    and not t.Listening("CHAT_MSG_ADDON") and not t.Listening("GROUP_ROSTER_UPDATE"))

-- Saying.
Set("farmShare", true)
Check("on in a party it listens", t.prefix == "NaowhFarm" and t.Listening("CHAT_MSG_ADDON"))
Gather(SILVERLEAF, "a")
Check("a gather is said to the party, where and when", #sent == 1 and sent[1].prefix == "NaowhFarm"
    and sent[1].channel == "PARTY" and sent[1].text == "1 G Player-1-0A 1 1617 2500 5000 100500")
Gather(COPPER, "b")
Gather(COPPER, "b")
Gather(COPPER, "b")
Check("a vein mined in several goes is said once", #sent == 2)
t.playerAt = nil
Gather(SILVERLEAF)
Check("with no position nothing is said", #sent == 2)
t.playerAt = { GetXY = function() return 0.25, 0.5 end }

t.combat = true
Gather(SILVERLEAF)
t.now = t.now + 30
Check("in a fight it waits", #sent == 2)
t.combat = false
t.Fire("PLAYER_REGEN_ENABLED")
Check("and goes out after it, with the time you gathered", #sent == 3 and sent[3].text:find("100500$"))
t.lockdown = true
Gather(SILVERLEAF)
t.lockdown = false
Check("so it does in chat lockdown", #sent == 3)
t.refuse = true
Gather(SILVERLEAF)
t.refuse = false
Check("and when the channel refuses it", #sent == 3)
Gather(SILVERLEAF)
Check("all of it with the next one", #sent == 6)
t.combat = true
for _ = 1, 15 do Gather(SILVERLEAF) end
t.combat = false
t.Fire("PLAYER_REGEN_ENABLED")
Check("at most ten wait", #sent == 16)

t.combat = true
Gather(SILVERLEAF)
t.combat, t.party = false, false
t.Fire("GROUP_ROSTER_UPDATE")
Check("leaving the party stops listening", not t.Listening("CHAT_MSG_ADDON") and t.Listening("GROUP_ROSTER_UPDATE"))
Gather(SILVERLEAF)
t.party = true
t.Fire("GROUP_ROSTER_UPDATE")
Gather(SILVERLEAF)
Check("and what waited is not told to the next one", #sent == 17)
t.raid = true
t.Fire("GROUP_ROSTER_UPDATE")
Gather(SILVERLEAF)
Check("a raid is told nothing", #sent == 17 and not t.Listening("CHAT_MSG_ADDON"))
t.raid = false
t.Fire("GROUP_ROSTER_UPDATE")

-- Hearing.
Check("a party member's gather is taken", Hear(Text()) == 1)
local gather = heard[#heard]
Check("with its node, place, your clock's time and who", gather.id == COPPER and gather.map == 1 and gather.x == 0.3
    and gather.y == 0.4 and gather.when == t.now - 60 and gather.by == "Pal Taps")
Check("your own message coming back is not", Hear(Text({ guid = ME })) == 0)
Check("nor one from someone who is not who they say", Hear(Text(), "Other Taps") == 0)
Check("nor another channel's or addon's", Hear(Text(), nil, "GUILD") == 0 and Hear(Text(), nil, nil, "Other") == 0)
Check("nor one that cannot be read", Hear(SECRET) == 0 and Hear(Text(), SECRET) == 0 and Hear(Text(), nil, SECRET) == 0
    and Hear(Text(), nil, nil, SECRET) == 0)
Check("nor a broken one", Hear("") == 0 and Hear("1 G " .. PAL) == 0 and Hear(Text() .. " 5") == 0
    and Hear(Text({ x = "-5" })) == 0 and Hear("2" .. Text():sub(2)) == 0)
Check("nor a node that is no herb or vein", Hear(Text({ id = 99 })) == 0 and Hear(Text({ id = CHEST })) == 0)
Check("nor a place off the map", Hear(Text({ x = 10001 })) == 0 and Hear(Text({ y = 10001 })) == 0)
local server = t.now + t.serverAhead
Check("nor one from the future or over an hour old", Hear(Text({ at = server + 60 })) == 0
    and Hear(Text({ at = server - 3600 })) == 0)
Check("a clock a little ahead counts as now", Hear(Text({ at = server + 3 })) == 1 and heard[#heard].when == t.now)
Check("my own runs and yields hold none of it", not t.account.marketYields[COPPER]
    or t.account.marketYields[COPPER].n == 1)
for _ = 1, 250 do Hear(Text()) end
Check("at most two hundred are kept", #Share.List() == 200)

-- Claims.
server = t.now + t.serverAhead
local function Claim(x, at, guid)
    t.Fire("CHAT_MSG_ADDON", "NaowhFarm", ("1 N %s 1 %d 5000 %d"):format(guid or PAL, x, at or server), "PARTY", "Pal Taps")
end
sent = {}
Share.Claim(1, 0.2, 0.5)
Check("the stop you ride to is said", #sent == 1 and sent[1].text == "1 N Player-1-0A 1 2000 5000 " .. server)
Share.Claim(1, 0.2, 0.5)
Check("once", #sent == 1)
Check("your own claim does not stop you", not Share.Claimed(1, 0.2, 0.5))
Claim(6000)
Check("a stop a member rides to is claimed", Share.Claimed(1, 0.6, 0.5))
Check("so is one within 30 yards", Share.Claimed(1, 0.62, 0.5) and not Share.Claimed(1, 0.64, 0.5))
Check("but not the same place on another map", not Share.Claimed(2, 0.6, 0.5))
Claim(7000)
Check("their next one frees it", not Share.Claimed(1, 0.6, 0.5) and Share.Claimed(1, 0.7, 0.5))
Claim(2000, server + 1)
Check("a stop you claimed first is yours", not Share.Claimed(1, 0.2, 0.5))
Claim(2000, server - 1)
Check("one they claimed first is theirs", Share.Claimed(1, 0.2, 0.5))
Claim(2000, server)
Check("in the same second the lower GUID keeps it", not Share.Claimed(1, 0.2, 0.5))
local told = #sent
Claim(2000, server + 1)
Check("one claimed after yours is told yours again", #sent == told + 1 and sent[#sent].text == sent[1].text)
Claim(6000)
Claim(2000, server - 1)
Check("one claimed before it, or elsewhere, is not", #sent == told + 1)
sent = { sent[1] }
Claim(2000, server)
sent = { sent[1] }
ME = "Player-1-0C"
Check("and the higher gives it up", Share.Claimed(1, 0.2, 0.5))
ME = "Player-1-0A"
Claim(6000, server - 300)
Check("a claim five minutes old is over", not Share.Claimed(1, 0.6, 0.5))
Claim(6000, server + 60)
Claim(10001)
Claim(6000, server, ME)
Check("one from the future, off the map or your own is not taken", not Share.Claimed(1, 0.6, 0.5))
Claim(6000)
Hear("1 E " .. PAL, "Other Taps")
Check("only they can end it", Share.Claimed(1, 0.6, 0.5))
Hear("1 E " .. PAL)
Check("as they do with their loop", not Share.Claimed(1, 0.6, 0.5))

t.combat = true
Share.Claim(1, 0.3, 0.5)
Share.Claim(1, 0.4, 0.5)
t.combat = false
t.Fire("PLAYER_REGEN_ENABLED")
Check("after a fight only the last claim is said", #sent == 2 and sent[2].text:find(" 4000 5000 "))
t.member = PAL
t.Fire("GROUP_ROSTER_UPDATE")
Check("someone joining is told yours", #sent == 3 and sent[3].text == sent[2].text)
t.Fire("GROUP_ROSTER_UPDATE")
Check("another roster change says nothing", #sent == 3)
Claim(6000)
t.member = nil
t.Fire("GROUP_ROSTER_UPDATE")
Check("a member who leaves claims nothing", not Share.Claimed(1, 0.6, 0.5))
Share.Release()
Share.Release()
Check("the end of your loop is said once", #sent == 4 and sent[4].text == "1 E Player-1-0A")
Share.Claim(1, 0.3, 0.5)
Claim(6000)

Set("farmShare", false)
Check("turning it off ends your claim and forgets theirs", sent[#sent].text == "1 E Player-1-0A"
    and not Share.Claimed(1, 0.6, 0.5))
Share.Claim(1, 0.5, 0.5)
Check("and claims nothing more", #sent == 6)
Check("turned off it forgets them and listens to nothing", #Share.List() == 0 and not t.Listening("CHAT_MSG_ADDON")
    and not t.Listening("GROUP_ROSTER_UPDATE"))

print("market farm share: " .. checks .. " checks passed")
