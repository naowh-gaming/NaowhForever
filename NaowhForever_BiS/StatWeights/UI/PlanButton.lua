-- PlanButton.lua: the title bar button that picks which of your characters gear is planned for (SW.PlanButton).
local ns = _G.NaowhForever

local SW = ns.StatWeights
local Parts, St = ns.Shared.Parts, ns.Shared.Style

local TEXT_TIP = ns.L("Plan for Another Character")
local TEXT_HINT = ns.L("Weigh gear for one of your other characters, as you last left it.")

local buttons = {}

local function Paint(button)
    local planned = SW.Planned()
    button:SetShown(planned ~= nil or SW.CanPlan())
    Parts.LabelBar(button, planned and planned.name or nil)
end

local function PaintAll()
    for i = 1, #buttons do Paint(buttons[i]) end
end

local function Closed(parent)
    if parent.stepAside then return end
    for i = 1, #buttons do
        if buttons[i]:GetParent():IsVisible() then return end
    end
    SW.PlanFor(nil)
end

local function Clicked(button)
    SW.PlanMenu(button)
end

function SW.PlanButton(parent)
    local button = Parts.BarButton(parent, St.PEOPLE, TEXT_TIP, TEXT_HINT, Clicked)
    buttons[#buttons + 1] = button
    parent:HookScript("OnShow", function() Paint(button) end)
    parent:HookScript("OnHide", Closed)
    Paint(button)
    return button
end

SW.OnPlan(PaintAll)
SW.Settings.OnChange(function(key)
    if key == "planAlts" then PaintAll() end
end)
