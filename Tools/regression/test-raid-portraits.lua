-- Run with Lua 5.1 from the repository root. Exercise the shared Reminders grid across raid changes.
local root = "NaowhForever_RaidTools/"
local cards, models = {}, 0
local function None() end
local methods = {}
local function Frame(kind)
    if kind == "PlayerModel" then models = models + 1 end
    return setmetatable({}, { __index = methods })
end
function methods:SetSize(w, h) self.w, self.h = w, h end
function methods:GetWidth() return self.w or 80 end
function methods:SetShown(value) self.shown = value end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:IsVisible() return self.shown end
function methods:SetTexCoord(l, r, t, b) self.crop = { l, r, t, b } end
function methods:SetPortraitZoom(zoom) self.zoom = zoom end
function methods:SetTexture(path) self.path = path end
function methods:SetDisplayInfo(id) self.id = id end
function methods:ClearModel() self.id = nil end
function methods:SetPaused(paused) self.paused = paused end
function methods:SetPoint(_, x) self.x = x end
methods.CreateTexture = Frame
for _, key in ipairs({ "SetWidth", "SetHeight", "SetAllPoints", "SetScript", "HookScript", "GetParent", "SetParent",
    "ClearAllPoints", "SetText", "SetJustifyV", "SetWordWrap", "EnableMouse" }) do
    methods[key] = None
end
local rt = { Alerts = { List = function() return {} end }, Editor = { Build = Frame, Flush = None } }
local ns = { RaidTools = rt, THEME = {}, UI = {}, Solid = Frame }
local env = setmetatable({ NaowhForever = ns, CreateFrame = Frame }, { __index = _G })
env._G = env
local function Load(path)
    setfenv(assert(loadfile(root .. path)), env)()
end
Load("Data/Raids.lua")
Load("UI/Widgets.lua")
local W = rt.UI
W.Label, W.Button, W.Field = Frame, Frame, Frame
W.Scroll = function() return Frame(), Frame() end
W.Row = function(f) cards[#cards + 1] = f; return f end
Load("UI/RaidsPage.lua")

local function Visit(raid, slot, id)
    ns.BuildRaidToolsTab(Frame(), 0, raid.key)
    for i, card in ipairs(cards) do
        local boss = raid.bosses[i]
        assert(card.shown == (boss ~= nil), "card visibility")
        if boss then
            local art = card.portrait
            if i == slot then
                art = card.model
                assert(art.id == id and art.zoom > 0.5 and art.zoom <= 1 and art.paused and not card.portrait.shown, boss.name)
            else
                assert(not card.model or (not card.model.shown and not card.model.id), "stale model")
                local file = boss.portrait .. ".blp"
                assert(art.path == "Interface\\AddOns\\NaowhForever_RaidTools\\Media\\BossPortraits\\" .. file, boss.name)
                local l, r, t, b = unpack(art.crop)
                assert(l >= 0 and r <= 1 and t >= 0 and b <= 1 and r > l and r - l < 1, boss.name)
                assert(math.abs((r - l) - (b - t)) < 0.00001, "unequal portrait scaling on " .. boss.name)
                local f = assert(io.open(root .. "Media/BossPortraits/" .. file, "rb"))
                local header = f:read(20)
                f:close()
                assert(header:sub(1, 4) == "BLP2" and header:sub(13) == "\0\2\0\0\0\2\0\0", file)
            end
            assert(art.shown and art.w == art.h and art.h == card.h - 2 and art.w < card.text.x, boss.name)
        end
    end
end
Visit(rt.Raids[1], 3, 136165)
Visit(rt.Raids[2], 9, 144614)
Visit(rt.Raids[1], 3, 136165)
assert(models == 2, "models are reused")
print("test-raid-portraits: both raids passed")
