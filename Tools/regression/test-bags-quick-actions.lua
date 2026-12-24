-- Run with Lua 5.1 from the repository root: Quick Actions in the bag window (NaowhForever_Bags/Rules/Quick.lua and
-- View/QuickBar.lua). A button per spell you know casts on the next item with each click: the least tried, then the
-- lowest quality; never a locked, kept or too hard one, nothing in combat or during a cast. A button that ran out
-- stays until the window closes, the window doesn't shrink under the mouse, and right-click lets you choose items.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local SCROLL, HARD_SCROLL, BOX, HARD_BOX, RING = 211780, 281015, 4632, 5758, 900
local COMPREHEND, DISENCHANT, PICK_LOCK = 1296017, 13262, 1804
local slots, opened, known, locked, ranks = {}, {}, {}, {}, {}
local settings = { quickActions = false }
local made, printed, combat, targeting, casting, dims = {}, {}, false, false, nil, 0

local function New(kind, name, parent, template)
    local f = setmetatable({ kind = kind, name = name, parent = parent, template = template, shown = true, scripts = {},
        events = {}, attributes = {}, w = 1 }, { __index = function(_, key)
            if type(key) == "string" and key:find("^%u") then return noop end
        end })
    function f:SetAttribute(k, v) self.attributes[k] = v end
    function f:SetScript(k, fn) self.scripts[k] = fn end
    f.HookScript = f.SetScript
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterAllEvents() self.events = {} end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetShown(on) self.shown = on end
    function f:IsShown() return self.shown end
    function f:SetAlpha(a) self.alpha = a end
    function f:SetWidth(w) self.w = w end
    function f:GetWidth() return self.w end
    function f:SetPoint(_, x) self.x = x end
    function f:SetAllPoints(on) self.on = on end
    function f:GetFrameLevel() return 1 end
    function f:IsMouseOver() return self.over == true end
    made[#made + 1] = f
    return f
end

local hover
local refreshed = 0
local B = {
    C = { REAGENT_BAG = 5, TOOL_H = 30, BAG_PAD = 8, BAR_GAP = 4 },
    Settings = { Get = function(key) return settings[key] end },
    Lock = { Is = function(id) return locked[id] == true end },
    Layout = { DimAll = function() dims = dims + 1 end },
    Button = { OnHover = function(fn) hover = fn end },
    Window = { Refresh = function() refreshed = refreshed + 1 end },
}
local records = {}
local D = {
    Collect = function()
        local n = 0
        for slot = 1, 20 do
            local item = slots[slot]
            if item and item.id >= RING then
                if item.id < SCROLL and item.id ~= BOX and item.id ~= HARD_BOX then
                    n = n + 1
                    records[n] = { bag = 0, slot = slot, link = "item:" .. item.id, quality = item.quality, kept = item.kept or locked[item.id] }
                end
            end
        end
        return records, n
    end,
    Ready = function(r) return not r.kept end,
}
local ns = {
    Bags = B, L = tostring, THEME = { muted = {}, accent = {} }, LockboxSkills = { [BOX] = 1, [HARD_BOX] = 225 },
    Professions = { Disenchant = D }, Print = function(text) printed[#printed + 1] = text end,
    Button = function(parent, _, w, _, _, template, name)
        local b = New("Button", name, parent, template)
        b.w = w
        b.label = { SetText = function(self, text) self.text = text end }
        return b
    end,
}
local env = setmetatable({
    NaowhForever = ns, BACKPACK_CONTAINER = 0, LOCKED = "Locked", CreateFrame = New, GameTooltip = New(),
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    InCombatLockdown = function() return combat end,
    SpellIsTargeting = function() return targeting end,
    ItemLocation = { CreateFromBagAndSlot = function(_, _, slot) return slot end },
    C_Item = { GetItemGUID = function(slot) return slots[slot].guid end },
    C_Spell = { GetSpellName = function(id) return "Spell" .. id end, IsCurrentSpell = function(id) return casting == id end },
    C_SpellBook = { IsSpellKnown = function(id) return known[id] == true end },
    C_SkillInfo = { GetSkillLineInfoByID = function(id) return ranks[id] and { rank = ranks[id], modifier = 0 } end },
    C_TooltipInfo = { GetBagItem = function(_, slot)
        return { lines = { { leftText = "Box" }, { leftText = not opened[slot] and "Locked" or nil } } }
    end },
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 20 or 0 end,
        GetContainerItemInfo = function(bag, slot)
            local item = bag == 0 and slots[slot]
            return item and { itemID = item.id, quality = item.quality, hyperlink = "item:" .. item.id } or nil
        end,
    },
}, { __index = _G })
env._G = env
local tipOwner, tip
function env.GameTooltip:SetOwner(owner) tipOwner, tip = owner, {} end
function env.GameTooltip:AddLine(text) tip[#tip + 1] = text end
function env.GameTooltip:IsOwned(owner) return tipOwner == owner end
function env.GameTooltip:Hide() tipOwner = nil end
for _, path in ipairs({ "Rules/Quick.lua", "View/QuickBar.lua" }) do
    setfenv(assert(loadfile("NaowhForever_Bags/" .. path)), env)()
end
local QuickBar = B.QuickBar

local guids = 0
local function Put(slot, id, quality, kept)
    guids = guids + 1
    slots[slot] = id and { id = id, quality = quality or 1, kept = kept, guid = "guid" .. guids } or nil
end
local window = New()
function window.GetHeight() return 500 end
local function Update() return QuickBar.Update(window, 0) end
local function ButtonOf(i)
    for _, f in ipairs(made) do if f.name == "NaowhForeverBagsQuick" .. i then return f end end
end
local function Click(button, mouse)
    button.scripts.PreClick(button, mouse or "LeftButton")
    local a = button.attributes
    local macro = a.macrotext1
    local at = mouse ~= "RightButton" and a.type1 and a["target-slot1"] or nil
    check("a right-click aims at nothing", a["target-slot"] == nil and a["target-bag"] == nil)
    button.scripts.PostClick(button, mouse or "LeftButton")
    return at, macro
end

Put(1, SCROLL)
Put(2, SCROLL)
known[COMPREHEND], ranks[3012] = true, 10
local before = #made
check("off, it makes nothing and takes no room", Update() == 0 and #made == before)
settings.quickActions = true
combat = true
check("nothing is made in combat", Update() == 0 and #made == before)
combat = false
check("on, a row for the spells you know", Update() == 30)
local scroll, dis, lock = ButtonOf(1), ButtonOf(2), ButtonOf(3)
check("made so the window stays unprotected", scroll.template == "InsecureActionButtonTemplate")
check("counted", scroll.shown and scroll.label.text == "Spell1296017 (2)")
check("not for spells you don't know", not dis.shown and not lock.shown)

local first, macro = Click(scroll)
check("a click does one item", first == 1 and macro == "/stopspelltarget\n/cast Spell1296017")
check("the next click the other, though the first is still there", Click(scroll) == 2)
check("then around again", Click(scroll) == 1)
casting = COMPREHEND
check("a click during the cast does nothing", Click(scroll) == nil)
targeting = true
printed = {}
check("a cast still waiting for a target may be aimed again", Click(scroll) == 2)
check("and one the game refused says the cursor is still up", #printed == 1 and printed[1]:find("item:" .. SCROLL, 1, true))
printed = {}
casting, targeting = nil, false
Put(3, HARD_SCROLL)
Update()
check("a scroll above your Comprehension is left out", scroll.label.text == "Spell1296017 (2)")
ranks[3012] = nil
Update()
check("with no rank from the game, none is left out", scroll.label.text == "Spell1296017 (3)")
ranks[3012] = 10
locked[SCROLL] = true
Put(3)
check("a locked item is left out, and the button that ran out stays", Update() == 30 and scroll.shown
    and scroll.label.text == "Spell1296017 (0)" and Click(scroll) == nil)
QuickBar.Reset()
check("until the window closes", Update() == 0 and not scroll.shown)
locked[SCROLL] = nil

known[DISENCHANT] = true
Put(4, RING, 3)
Put(5, RING + 1, 2)
Put(6, RING + 2, 2, true)
Update()
check("Disenchant leaves out what its window keeps", dis.label.text == "Spell13262 (2)")
check("the lowest quality first", Click(dis) == 5 and Click(dis) == 4)

known[PICK_LOCK], ranks[633] = true, 100
Put(7, BOX)
Put(8, HARD_BOX)
Update()
check("lockboxes you can open", lock.label.text == "Spell1804 (1)" and Click(lock) == 7)
opened[7] = true
Update()
check("an opened one is done", lock.label.text == "Spell1804 (0)")

QuickBar.Reset()
opened[7] = false
local greens = { slots[4], slots[5], slots[6] }
slots[1], slots[2], slots[4], slots[5], slots[6] = nil, nil, nil, nil, nil
Update()
local x = lock.x
slots[4], slots[5], slots[6] = greens[1], greens[2], greens[3]
Update()
check("a button that turns up later goes to the right, so none moves under the mouse", x == 0 and lock.x == 0 and dis.x > 0)
opened[7] = true
Put(1, SCROLL)
Put(2, SCROLL)
Update()

combat = true
check("in combat a click only says so", Click(dis) == nil and #printed == 1)
combat = false

dis.scripts.OnEnter(dis)
check("pointing at a button lights what it takes", B.pick(0, 4) and B.pick(0, 5) and not B.pick(0, 1) and not B.pick(0, 6))
check("the tooltip names the next item", tip[1] == "Next: item:901" or tip[1] == "Next: item:900")
Put(9, RING + 3, 0)
Update()
check("and follows the bags while you point at it", tip[1] == "Next: item:903")
Put(9)
Update()
local bar = dis.parent
bar.over = true
check("the window doesn't shrink under the mouse", QuickBar.Hold(400, window) == 500 and QuickBar.Hold(600, window) == 600)
QuickBar.Hold(400, window)
bar.over = false
dis.scripts.OnLeave(dis)
check("it does once the mouse leaves", refreshed == 1 and B.pick == nil and QuickBar.Hold(400, window) == 400)

local function Item(slot)
    return { GetParent = function() return { GetID = function() return 0 end } end, GetID = function() return slot end,
        GetFrameLevel = function() return 1 end }
end
local over
for _, f in ipairs(made) do if f.template and not f.name then over = f end end
hover(Item(4))
check("items are the game's until you choose", not over.shown)
Click(dis, "RightButton")
check("right-click starts choosing", dis.label.text == "Picking: Spell13262" and B.pick(0, 4))
hover(Item(1))
check("an item the spell can't take is left alone", not over.shown)
hover(Item(4))
check("one it can is covered, and a click casts on that one", over.shown and Click(over) == 4)
Put(4, RING, 3)
check("same ID but another copy before refresh", Click(over) == nil and not over.shown)
Update()
hover(Item(4))
Put(4, RING + 7, 3)
Update()
check("a different eligible item needs a new hover", not over.shown and not over.attributes.type1)
hover(Item(4))
check("a fresh selection works", Click(over) == 4)
hover(Item(4))
locked[RING + 7] = true
check("new protection after selection cancels the cast", Click(over) == nil and not over.shown)
locked[RING + 7] = nil
Put(4)
Update()
check("the cover goes with the item", not over.shown)
hover(Item(5))
Click(over, "RightButton")
check("right-click stops choosing", not over.shown and B.pick == nil and dis.label.text == "Spell13262 (1)")
Click(dis, "RightButton")
local events
for _, f in ipairs(made) do if f.events.PLAYER_REGEN_DISABLED then events = f end end
events.scripts.OnEvent(events, "PLAYER_REGEN_DISABLED")
check("so does combat, and nothing is watched after", B.pick == nil and next(events.events) == nil)
Click(dis, "RightButton")
settings.quickActions = false
check("turned off, it is gone", Update() == 0 and not bar.shown and B.pick == nil)
print(("PASS bags quick actions (%d checks)"):format(checks))
