local addon = {}
assert(loadfile("PawnSpecIcons.lua"))("PawnSpecIcons", addon)
assert(loadfile("Icons.lua"))("PawnSpecIcons", addon)
assert(addon.version == "0.2.2")
local result, reason = addon.GetScaleUpgrades(nil)
assert(result == nil and reason == "invalid-item")
result, reason = addon.GetScaleUpgrades("item:1")
assert(result == nil and reason == "pawn-api-unavailable")

local ready, checks = false, 0
function PawnIsReady() return ready end
function PawnCanItemHaveStats(link) return link ~= "item:0" end
function PawnGetItemData(link)
    if link == "item:2" then return nil end
    return {Link = link}
end
function PawnIsItemAnUpgrade(item)
    checks = checks + 1
    if item.Link == "item:3" then return nil, 5 end
    return {
        {ScaleName = "Frost", LocalizedScaleName = "Frost PvE", PercentUpgrade = 0.12},
        {ScaleName = "Arcane", PercentUpgrade = 0.05},
        {ScaleName = "Frost", PercentUpgrade = 0.12},
    }
end
function PawnShouldItemLinkHaveUpgradeArrow(link, level)
    assert(level == true)
    if link == "pending" then return nil end
    return link ~= "high-level"
end
result, reason = addon.GetScaleUpgrades("item:1")
assert(result == nil and reason == "pawn-not-ready")
ready = true
assert(#addon.Evaluate("high-level") == 0 and checks == 0)
result, reason = addon.Evaluate("pending")
assert(result == nil and reason == "pending")
assert(#addon.Evaluate("item:0") == 0)
result, reason = addon.Evaluate("item:2")
assert(result == nil and reason == "item-data-unavailable")
assert(#addon.Evaluate("item:3") == 0)
result = addon.Evaluate("item:1")
assert(#result == 2 and result[1].name == "Frost" and result[1].label == "Frost PvE")
assert(result[1].percent == 0.12 and result[2].label == "Arcane")
function UnitClass() return "Mage", "MAGE", 8 end
PawnCommon = {Scales = {Arcane = {ClassID = 8, SpecID = 1}}}
local markers = addon.BuildMarkers(result)
assert(markers[1].texture:find("MagicalSentry", 1, true))
assert(markers[2].texture:find("FrostBolt", 1, true))
assert(addon.DescribeScale({name="Misc",label="Raid PvE"}).label == "RP")
assert(addon.DescribeScale({name="Mix",label="Frost Fire"}).label == "FF")
assert(addon.FindIconAlias("Frost", 8):find("FrostBolt", 1, true))
function PawnGetAllScalesEx() return {
    {Name="Frost",LocalizedName="Frost PvE",IsVisible=true},
    {Name="Arcane",IsVisible=true}, {Name="Hidden",IsVisible=false}
} end
local invalidations = 0
function addon.Invalidate() invalidations = invalidations + 1 end
addon.Command("label 2 FR")
assert(addon.DescribeScale(result[1]).label == "FR")
addon.Command("icon 2 fire")
assert(addon.DescribeScale(result[1]).texture:find("FireBolt", 1, true))
addon.Command("reset 2")
assert(addon.DescribeScale(result[1]).texture:find("FrostBolt", 1, true))
addon.Command("off")
assert(addon.GetSettings().disabled)
addon.Command("on")
assert(not addon.GetSettings().disabled and invalidations == 5)
assert(addon.GetScales()[1].name == "Arcane" and #addon.GetScales() == 2)
local many = {{name="a",label="A"},{name="b",label="B"},{name="c",label="C"},{name="d",label="D"}}
markers = addon.BuildMarkers(many)
assert(#markers == 3 and markers[3].label == "+2")
print("PawnSpecIcons adapter and marker tests passed")
