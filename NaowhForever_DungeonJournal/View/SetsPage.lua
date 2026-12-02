-- SetsPage.lua: the Item Sets page: its picks, then every set that fits them, each opening to its pieces, where they come from and its bonuses.
local ns = _G.NaowhForever

local J = ns.Journal
local Sets = J.Sets
local ViewMixin = J.View.Mixin
local St = J.Style
local SECTION_SPACE = St.SECTION_SPACE

local SIDE_W, SIDE_GAP = 236, 18

local TEXT_TITLE = ns.L("Item Sets")
local TEXT_SETS = ns.L("Sets")
local TEXT_NONE = ns.L("No sets fit what you picked.")

function ViewMixin:DrawSet(set)
    local open = Sets.IsOpen(set)
    self:SectionToggle(Sets.Name(set), Sets.Count(set), open, Sets.Toggler(set, self))
    if not open then return end
    for _, id in ipairs(set.items) do
        local where, boss, dungeon = Sets.Where(id)
        local row = self:Add("item", id, nil, self:ItemRank(id), self:ItemUpgrade(id), nil, where)
        row.boss, row.dungeon = boss, dungeon
    end
    local bonuses = set.bonuses
    for i = 1, #bonuses, 2 do self:Add("ability", bonuses[i + 1], nil, Sets.BonusPrefix(bonuses[i], set)) end
    self:Space(SECTION_SPACE)
end

function ViewMixin:DrawSetList()
    local found = self.found
    local n = Sets.Collect(found)
    self:Section(TEXT_SETS, n)
    if n == 0 then self:Note(TEXT_NONE) end
    for i = 1, n do self:DrawSet(found[i]) end
end

function ViewMixin:DrawSetsAside()
    local width = self:GetWidth()
    self:Column(0, SIDE_W, 0)
    for _, group in ipairs(Sets.Groups()) do self:Add("finderPicks", group) end
    local sideBottom = self.cursor
    self:Column(SIDE_W + SIDE_GAP, width - SIDE_W - SIDE_GAP, 0)
    self:DrawSetList()
    self:Column(0, width, math.max(sideBottom, self.cursor))
    self:Finish()
end

function ViewMixin:DrawSets()
    self:Begin()
    self.sets, self.striped, self.showChance = true, true, false
    if self.finderAside then return self:DrawSetsAside() end
    self:Section(TEXT_TITLE)
    for _, group in ipairs(Sets.Groups()) do self:Add("finderPicks", group) end
    self:Space(SECTION_SPACE)
    self:DrawSetList()
    self:Finish()
end
