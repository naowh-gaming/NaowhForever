-- Raid request subscriptions, profile changes and deferred macro edits.
local function expect(label, actual, expected)
    assert(actual == expected, label)
end

local enabled, combat, known = true, false, true
local secret, name, realm = {}, "Anna", "Realm"
local profile = {raidPowerInfusion={enabled=true,target="Alpha"}}
local frames, onApply, macros = {}, {}, {}
local ns = {RaidTools={On=function() return enabled end,Settings={Set=function(_, value) enabled=value end},Print=function() end},
    FEATURES=setmetatable({}, {__index=function() return {enabled=false} end}), UI={}}
function ns.OnApply(fn) onApply[#onApply+1] = fn end
local function reapply() for _, fn in ipairs(onApply) do fn() end end
local function new()
    local f = {events={}}
    frames[#frames+1] = f
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:UnregisterAllEvents() self.events = {} end
    function f:SetScript(k, fn) self[k] = fn end
    return f
end
local function listeners(event)
    local n = 0
    for _, f in ipairs(frames) do if f.events[event] then n = n+1 end end
    return n
end
local env = setmetatable({NaowhForever=ns, CreateFrame=new, SlashCmdList={},
    C_AddOns={DoesAddOnExist=function() return false end},
    hooksecurefunc=function(t,k,fn) local old=t[k] t[k]=function(...) if old then old(...) end fn(...) end end,
    issecretvalue=function(v) return v == secret end,
    UnitIsPlayer=function() return true end, UnitName=function() return name, realm end,
    InCombatLockdown=function() return combat end, geterrorhandler=function() return function(err) print(err) end end,
    C_Spell={GetSpellName=function() return "Power Infusion" end,GetSpellTexture=function() return 1 end},
    C_SpellBook={IsSpellKnown=function(id) return known and id==10060 end},
    GetNumMacros=function() return 0,0 end, GetMacroIndexByName=function(key)
        if not macros[key] then return 0 end
        return key == "PRT PI" and 1 or 2
    end,
    GetMacroBody=function(index) return macros[index == 1 and "PRT PI" or "PRT PI ME"] end,
    EditMacro=function(_, key, _, body) assert(not combat); macros[key]=body end,
    CreateMacro=function(key,_,body) assert(not combat); macros[key]=body end}, {__index=_G})
env._G = env
local widgets = assert(io.open("Core/Options/Widgets.lua","rb"))
local src = widgets:read("*a")
widgets:close()
local a = assert(src:find("function UI.ModuleSettings(",1,true))
local b = assert(src:find("ns.UnlockModeSettings =",a,true))
env.ns, env.UI, env.RegisterDefaults = ns, ns.UI, function() end
ns.SettingsRoot=function() return profile end
setfenv(assert(loadstring(src:sub(a,b-1))),env)()
for _, file in ipairs({"Cooldowns","Requests"}) do
    setfenv(assert(loadfile("NaowhForever_RaidTools/Cooldowns/"..file..".lua")),env)()
end
for _,f in ipairs(frames) do if f.events.PLAYER_LOGIN then f:OnEvent("PLAYER_LOGIN") end end
assert(listeners("CHAT_MSG_WHISPER")==1 and macros["PRT PI"]:find("Alpha"))
profile = {raidPowerInfusion={enabled=false,target="Beta"}}
reapply()
expect("PI disabled via profile, whisper listeners", listeners("CHAT_MSG_WHISPER"), 0)
profile = {raidPowerInfusion={enabled=true,target="Beta"}}
reapply()
local cd = ns.RaidTools.Cooldowns
assert(cd.Settings().pi.target=="Beta")
assert(macros["PRT PI"]:find("Beta"))
profile = {raidPowerInfusion={enabled=true,target="Bad\nName",priest="Bad\rName"}}
reapply()
assert(not macros["PRT PI"]:find("Bad") and not macros["PRT PI ME"], "invalid names entered a macro")
profile = {raidPowerInfusion={enabled=true,target="Beta",priest="Anna-Realm"}}
reapply()
assert(macros["PRT PI ME"] == "/w Anna-Realm PI")
local function fire(event)
    for _, frame in ipairs(frames) do if frame.events[event] then frame:OnEvent(event) end end
end
local set = cd.SettingsStore("pi").Set
ns.RaidTools.Settings.Set("enabled", false)
assert(listeners("CHAT_MSG_WHISPER")==0 and listeners("SPELLS_CHANGED")==0)
ns.RaidTools.Settings.Set("enabled", true)
assert(listeners("CHAT_MSG_WHISPER")==1)
known = false
fire("SPELLS_CHANGED")
assert(listeners("SPELLS_CHANGED")==1 and listeners("CHAT_MSG_WHISPER")==0)
known = true
fire("SPELLS_CHANGED")
assert(listeners("CHAT_MSG_WHISPER")==1)
assert(cd.TargetName()=="Anna-Realm")
name = secret
cd.commands.pi("")
assert(cd.Settings().pi.target=="Beta")
name, realm = "Anna", secret
cd.commands.pi("")
assert(cd.Settings().pi.target=="Beta")
combat = true
set("target", "Gamma")
assert(listeners("PLAYER_REGEN_ENABLED")==1)
profile = {raidPowerInfusion={enabled=true,target="Delta"}}
reapply()
assert(macros["PRT PI"]:find("Beta"))
combat = false
fire("PLAYER_REGEN_ENABLED")
assert(macros["PRT PI"]:find("Delta") and listeners("PLAYER_REGEN_ENABLED")==0)
set("target", "")
assert(not macros["PRT PI"]:find("Delta"))
set("target", "Anna")
assert(macros["PRT PI"]:find("Anna"))
macros["PRT PI"] = "#showtooltip Heal\n/cast [@Anna,help,nodead][] Heal"
set("target", "Alice")
assert(macros["PRT PI"]:find("Heal"))
macros["PRT PI"] = "/say mine"
set("target", "Bob")
assert(macros["PRT PI"]=="/say mine")
combat = true
set("target", "Carl")
assert(listeners("PLAYER_REGEN_ENABLED")==1)
cd.SettingsStore("pi").Set("enabled",false)
expect("PI disabled via toggle, whisper listeners",listeners("CHAT_MSG_WHISPER"),0)
expect("Both requests off, SPELLS_CHANGED listeners",listeners("SPELLS_CHANGED"),0)
expect("Both requests off, nothing pending, regen listeners",listeners("PLAYER_REGEN_ENABLED"),0)
print("test-raid-requests passed")
