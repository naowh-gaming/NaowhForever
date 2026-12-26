-- Consume Tracker scan, filters, reports and combat boundaries in a simulated raid.
local checks, locked, secret, count, reads = 0, false, {}, 40, 0
local function check(ok, label)
    assert(ok, label)
    checks = checks + 1
end
local function noop() end
local function yes() return true end
local function L(s, ...) if select("#", ...) == 0 then return s end return s:format(...) end
local settings = { consumeWarn = 5 }
local S = { Get = function(k) return settings[k] end, Set = function(k, v) settings[k] = v end,
    OnChange = function(fn) settings.changed = fn end }
local rt = { Settings = S, On = yes, RaidList = { TargetRaid = noop },
    Raids = { { name = "Onyxia's Lair", instance = 249 } } }
local ns = { RaidTools = rt, L = L, WELL_FED = { 19705 } }
local env = setmetatable({ NaowhForever = ns, issecretvalue = function(v) return v == secret end,
    InCombatLockdown = function() return locked end, C_Secrets = { ShouldAurasBeSecret = function() return false end },
    GetInstanceInfo = function() return "Testing", "raid" end, IsInRaid = yes, IsInGroup = yes,
    GetTime = function() return 200 end, GetNumGroupMembers = function() return count end,
    GetUnitName = function(unit) return unit .. "-Realm" end, UnitExists = yes,
    UnitIsConnected = function(unit) return unit ~= "raid4" end,
    UnitIsVisible = function(unit) return unit ~= "raid5" end, UnitIsUnit = function(unit) return unit == "raid1" end,
    UnitClass = function() return "Warrior", "WARRIOR" end, UnitGroupRolesAssigned = function() return "TANK" end,
    C_Item = { GetWeaponEnchantInfo = function() return { { hasEnchant = true, enchantType = 1, timeLeft = 900000 } } end },
    Enum = { ItemEnchantType = { Temporary = 1, Imbue = 2 } }, RAID_CLASS_COLORS = {},
    wipe = function(t) for k in pairs(t) do t[k] = nil end end,
}, { __index = _G })
env._G = env
local function load(path)
    local chunk = assert(loadfile("NaowhForever_RaidTools/" .. path .. ".lua"))
    setfenv(chunk, env)
    chunk()
end
env.C_UnitAuras = { GetAuraDataByIndex = function(unit, i)
    assert(not locked)
    reads = reads + 1
    if unit == "raid2" then return nil end
    if unit == "raid3" and i == 1 then return { spellId = secret } end
    if i == 1 then return { spellId = 17626, name = "Titans", expirationTime = unit == "raid6" and 270 or 5600 } end
    if i == 2 then return { spellId = 19705, name = "Well Fed", expirationTime = secret } end
    if i == 3 then return { spellId = 16325, name = "Juju Chill" } end
    if i == 4 then return { spellId = 16326, name = "Juju Ember" } end
    if i == 5 then return { spellId = 17538, name = "Mongoose" } end
end }
load("Consumes")
local C = rt.Consumes
local rows = C.Scan()
local score = C.Score(rows)
check(#rows == 40 and score.ready == 35, "full raid")
check(score.missing == 1 and score.low == 1 and score.unknown == 3, "exclusive totals")
check(rows[1][5].left == 900 and rows[2][5].state == "unknown", "personal weapon only")
check(rows[1][2].left == nil and rows[1][2].state == "ready", "secret duration")
check(#rows[1][4].buffs == 2 and rows[1][3].first.name == "Mongoose", "stacked Juju and elixir")
check(rows[4].offline and rows[5].state == "unknown", "out of range and disconnected")
C.ToggleRule("Testing", "Tank", 5)
check(C.Score(rows).ready == 1 and not C.Required("Other", "Tank", 5), "rules scoped to raid")
C.ToggleRule("Testing", "Tank", 5)
local instance = env.GetInstanceInfo
env.GetInstanceInfo = function() return "Onyxias Hort", "raid", nil, nil, nil, nil, nil, 249 end
check(C.Raid() == "Onyxia's Lair", "translated raid keeps its rules")
env.GetInstanceInfo = instance
C.SetRole("raid1-Realm", "Healer")
check(C.Scan()[1].role == "Healer", "manual role")
C.Remember(rows, "Boss")
check(C.History():find("Titans"), "pre-pull snapshot")
local before = reads
locked = true
check(not C.Scan() and reads == before, "no combat scan")
locked = false
env.C_Secrets.ShouldAurasBeSecret = yes
check(not C.Scan() and reads == before, "hidden auras")
env.C_Secrets.ShouldAurasBeSecret = function() return false end
local window, auto, timer, menu, onApply
local buttons, frames, sent = {}, {}, {}
local methods = {}
local function frame()
    local t = setmetatable({ events = {}, shown = true }, { __index = methods })
    frames[#frames + 1] = t
    return t
end
for _, k in ipairs({ "SetPoint", "SetSize", "SetHeight", "SetWidth", "SetTexture", "SetTexCoord", "SetColorTexture",
    "SetVertexColor", "SetWordWrap", "SetJustifyH", "SetAllPoints", "SetTextColor", "SetHighlightTexture", "SetScale",
    "EnableMouseWheel", "Card", "Paint", "HideTooltip" }) do methods[k] = noop end
for _, k in ipairs({ "SetOrientation", "SetValueStep", "SetObeyStepOnDrag", "SetThumbTexture" }) do methods[k] = noop end
methods.EnableMouse, methods.SetHitRectInsets = noop, noop
function methods:SetSize(_, h) self.height = h end
function methods:SetHeight(h) self.height = h end
function methods:GetHeight() return self.height end
function methods:GetValue() return self.value end
function methods:GetEffectiveScale() return .8 end
function methods:GetMinMaxValues() return 0, self.max end
function methods:GetCenter() return 0, 375 end
function methods:SetMinMaxValues(_, max) self.max = max end
function methods:SetValue(v) self.value = v; self:OnValueChanged(v) end
methods.CreateTexture, methods.GetHighlightTexture = frame, frame
function methods:SetText(v) self.text = v end
function methods:SetEnabled(v) self.enabled = v end
function methods:SetScript(k, v) self[k] = v end
methods.HookScript = methods.SetScript
function methods:RegisterEvent(e) self.events[e] = true; if e == "READY_CHECK" then auto = self end end
function methods:UnregisterAllEvents() self.events = {} end
function methods:SetShown(v) self.shown = v end
function methods:IsShown() return self.shown end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false; if self.OnHide then self:OnHide() end end
env.CreateFrame = frame
env.GameTooltip = { IsOwned = function() return false end, Hide = noop }
env.C_Timer = { NewTimer = function(_, fn)
    timer = { fn = fn, Cancel = function(self) self.stopped = true end }
    return timer
end }
env.C_ChatInfo = { SendChatMessage = function(...) sent[#sent + 1] = { ... } end }
ns.THEME = { muted = {}, fg = {}, accent = {} }
ns.Shared = { Style = { WINDOW_HEADER = 54, WINDOW_FOOTER = 26 },
    Parts = { Window = function() window = frame(); window.backdrop = frame(); window.subtitle = frame(); return window end,
        TitleBar = noop, FooterBrand = noop } }
ns.Solid, ns.PrimaryButton, ns.UIScale = frame, noop, function() return 1 end
env.UIParent = { GetHeight = function() return 720 end, GetWidth = function() return 1280 end }
rt.UI = { Label = frame, BODY_SIZE = 13, HEAD_SIZE = 20, TITLE_SIZE = 15, SMALL_SIZE = 11, BUTTON_HEIGHT = 24, PAD = 14, GAP = 6 }
function ns.OnApply(fn) onApply = fn end
function ns.Button(_, name, _, _, fn)
    local b = frame()
    b.label, b.click = frame(), fn
    buttons[name] = b
    return b
end
function ns.ContextMenu(owner, fn)
    menu = { CreateTitle = noop, CreateDivider = noop, CreateRadio = noop,
        CreateButton = function(self, text, cb) self[text] = cb end,
        CreateCheckbox = function(self, text, _, cb) self[text] = cb end }
    fn(owner, menu)
end
local viewed, notice
function ns.ShowCopyBox(_, text) viewed = text end
function rt.Print(text) notice = text end
-- Exercise the shared drag handler at a non-default UI scale.
local cursor = 300
env.GetCursorPosition = function() return 0, cursor end
env.IsMouseButtonDown = yes
ns.UI = {}
local widgets = assert(io.open("Core/Options/Widgets.lua"))
local source = widgets:read("*a")
widgets:close()
env.UI, env.ns, env.T = ns.UI, ns, ns.THEME
local gripCode = assert(source:match("(local function StopDrag.-)function UI.SlimScroll"))
setfenv(assert(loadstring(gripCode)), env)()
load("UI/Consumes")
onApply()
check(not window and not auto, "off by default")
ns.OpenConsumeTracker(true)
check(window.shown and not next(window.events) , "preview is isolated")
local function find(key, value)
    for _, f in ipairs(frames) do if f[key] == value then return f end end
end
local rail = find("max", 20)
check(rail and rail.shown, "40-player preview")
buttons.Requirements.click()
local tank
for _, f in ipairs(frames) do if f.role == "Tank" and f.index == 4 then tank = f end end
tank.click()
check(tank.mark.shown and not C.Required("General", "Tank", 4), "preview rules stay isolated")
buttons["Back to roster"].click()
buttons.Report.click()
menu["View report"]()
check(viewed:find("/40 ready") and not menu["Post to raid"] and #sent == 0, "private preview report")
buttons.Preview.click()
check(window.events.UNIT_AURA, "live scan")
before = reads
window:OnEvent("UNIT_AURA", "raid6")
local queued = timer
window:OnEvent("UNIT_AURA", "raid6")
check(queued == timer, "coalesced repeated aura events")
timer.fn()
check(reads - before == 6, "only updated one raid member")
local function line()
    for _, f in ipairs(frames) do if f.data and f.shown then return f end end
end
check(line().data.unit == "raid2", "missing players first")
line():OnClick()
menu["Whisper needs"]()
check(sent[1][2] == "WHISPER" and sent[1][4] == "raid2-Realm", "single targeted whisper")
buttons.Report.click()
check(#sent == 1 and menu["Post to raid"], "report menu never posts automatically")
menu["View report"]()
check(viewed:find("raid2%-Realm") and #sent == 1, "private live summary")
local post = menu["Post to raid"]
post()
check(sent[2][2] == "RAID" and not sent[2][1]:find("raid3%-Realm"), "no unverified callouts")
local function size()
    local n = 0
    for _, f in ipairs(frames) do if f.data and f.shown then n = n + 1 end end
    return n
end
check(size() == 20 and rail.max == 20, "20 visible")
window:OnMouseWheel(-1)
check(rail.value == 1 and line().data.unit == "raid6", "scroll one")
local grip
for _, f in ipairs(frames) do if f.OnMouseDown and f.OnMouseWheel then grip = f end end
grip:OnMouseWheel(1)
check(rail.value == 0, "wheel over grip")
grip:OnMouseDown("LeftButton")
cursor = 200
grip:OnUpdate()
check(rail.value == 10, "drag to middle")
cursor = 60
grip:OnUpdate()
grip:OnMouseUp()
check(not grip.OnUpdate and rail.value == 20, "drag clamps and releases")
check(size() == 20 and line().data.unit ~= "raid2", "last 20")
local player, role = find("key", "name"), find("key", "role")
player:OnClick()
check(rail.value == 0 and line().data.unit == "raid1", "alphabetic")
player:OnClick()
check(line().data.unit == "raid9", "reverse alphabetic")
role:OnClick()
check(line().data.role == "Healer", "role")
role:OnClick()
check(line().data.role == "Tank", "reverse role")
for _, f in ipairs(frames) do
    if f.selected then
        f:OnClick()
        player:OnClick()
        check(size() >= 1 and rail.shown == (size() == 20), "filtered players")
        role:OnClick()
        check(line().data.role ~= nil, "filtered roles")
        buttons.All.click()
    end
end
rail:SetValue(20)
count = 20
buttons.Refresh.click()
check(size() == 20 and not rail.shown, "clamps when raid shrinks")
count = 40
buttons.Refresh.click()
buttons.Requirements.click()
check(size() == 0 and not rail.shown, "requirements grid replaces roster")
tank.click()
buttons.Requirements.click()
check(size() == 20, "toggle back")
check(C.Required("Testing", "Tank", 4), "role menu changes correct column")
before = reads
locked = true
window:OnEvent("PLAYER_REGEN_DISABLED")
window:OnEvent("UNIT_AURA", "raid2")
buttons.Report.click()
post()
check(notice and menu["View report"] and not menu["Post to raid"] and reads == before and #sent == 2, "combat freeze")
locked = false
env.C_Secrets.ShouldAurasBeSecret = yes
window:OnEvent("PLAYER_REGEN_ENABLED")
check(not timer.stopped and reads == before, "retry while aura restrictions linger")
env.C_Secrets.ShouldAurasBeSecret = function() return false end
timer.fn()
buttons.Report.click()
check(reads > before and menu["Post to raid"], "refresh after combat")
env.IsInRaid = function() return false end
env.GetNumSubgroupMembers = function() return 2 end
post()
check(#sent == 2, "stale raid action cannot post to party")
buttons.Report.click()
menu["Post to party"]()
check(sent[3][2] == "PARTY", "party report")
env.IsInGroup = function() return false end
env.GetNumSubgroupMembers = function() return 0 end
buttons.Refresh.click()
buttons.Report.click()
menu["View report"]()
check(viewed:find("/1 ready") and not menu["Post to party"] and #sent == 3, "solo report")
window:Hide()
check(timer.stopped and not next(window.events), "closed tracker releases listeners")
settings.consumeReady = true
onApply()
auto:OnEvent("READY_CHECK")
check(window.shown, "opt-in ready check")
buttons.Requirements.click()
auto:OnEvent("READY_CHECK")
check(size() == 0, "ready check leaves an open tracker alone")
buttons.Requirements.click()
settings.consumeReady = false
onApply()
check(not next(auto.events), "ready check listener detached")
env.IsInRaid = function() return false end
env.GetNumSubgroupMembers = function() return 2 end
check(#C.Scan() == 3, "party includes player")
env.GetNumSubgroupMembers = function() return 0 end
check(#C.Scan() == 1, "solo roster")
print(checks .. " consume tracker checks passed")

