local addon = {}
assert(loadfile("PawnSpecIcons.lua"))("PawnSpecIcons", addon)
assert(loadfile("Icons.lua"))("PawnSpecIcons", addon)
assert(addon.version == "0.2.4")
local result, reason = addon.GetScaleUpgrades(nil)
assert(result == nil and reason == "invalid-item")
result, reason = addon.GetScaleUpgrades("item:1")
assert(result == nil and reason == "pawn-api-unavailable")

local ready, checks = false, 0
function GetItemInfoInstant() return 1, nil, nil, "INVTYPE_HEAD" end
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
-- Independent two-hander comparison when native Pawn refuses to compare.
local equipment = {[16]="main",[17]="shield"}
local types = {main="INVTYPE_WEAPON",shield="INVTYPE_SHIELD",staff="INVTYPE_2HWEAPON",
    unusable="INVTYPE_2HWEAPON",late="INVTYPE_2HWEAPON",two="INVTYPE_2HWEAPON"}
local required = 20
local missing, failedScore, allowed = nil, nil, true
function GetItemInfoInstant(link) return 1, nil, nil, types[link] or "INVTYPE_HEAD" end
function GetItemInfo() return "Weapon", nil, 2, 30, required end
function UnitLevel() return 30 end
function GetInventoryItemLink(unit, slot) assert(unit=="player");return equipment[slot] end
function PawnGetItemData(link) if link~=missing then return {Link=link} end end
function PawnShouldItemLinkHaveUpgradeArrow() return false end
function PawnGetAllScalesEx() return {
    {Name="Arms",LocalizedName="Arms PvE",IsVisible=true},
    {Name="Protection",IsVisible=true},
    {Name="Hidden",IsVisible=false},
    {Name="Arms",IsVisible=true},
} end
function PawnGetShowUpgradesForWeapons(name, weaponSet)
    assert(weaponSet==2 and name~="Hidden")
    return name~="Protection" and allowed
end
local scores={main=50,shield=35,staff=100,unusable=0,late=100,two=100}
function PawnGetSingleValueFromItem(item, scale)
    assert(scale=="Arms")
    -- A misleading enchanted value would produce the wrong upgrade decision.
    if item.Link==failedScore then return 900,nil end
    return item.Link=="main" and 999 or 1, scores[item.Link]
end
assert(PawnSpecIconsAPI.version==1)
assert(addon.GetSettings().crossWeapons)
result=addon.Evaluate("staff")
assert(#result==1 and result[1].name=="Arms" and result[1].label=="Arms PvE")
assert(result[1].crossWeapon and math.abs(result[1].percent-15/85)<0.00001)
assert(result.companionArrow == true)
-- Native item-level-only arrows must not receive an extra companion arrow.
local previousUpgrade = PawnIsItemAnUpgrade
PawnIsItemAnUpgrade = function() return nil end
PawnShouldItemLinkHaveUpgradeArrow = function() return true end
result=addon.Evaluate("staff")
assert(#result==1 and result.companionArrow==false)
PawnIsItemAnUpgrade=previousUpgrade
PawnShouldItemLinkHaveUpgradeArrow=function() return false end
assert(#PawnSpecIconsAPI.GetCrossWeaponUpgrades("staff")==1)
scores.staff=80;assert(#addon.Evaluate("staff")==0) -- beats main alone, not combined
scores.staff=85;assert(#addon.Evaluate("staff")==0) -- tie
scores.staff=100;assert(#addon.Evaluate("unusable")==0)
allowed=false;assert(#addon.Evaluate("staff")==0);allowed=true
required=31;assert(#addon.Evaluate("staff")==0);required=20
missing="shield";assert(addon.Evaluate("staff")==nil);missing=nil
missing="staff";assert(addon.Evaluate("staff")==nil);missing=nil
failedScore="shield";assert(addon.Evaluate("staff")==nil);failedScore=nil
equipment[17]=nil;scores.staff=60;assert(#addon.Evaluate("staff")==1)
equipment[17]="shield";equipment[16]="two";assert(#addon.Evaluate("staff")==0)
equipment[16]=nil;assert(#addon.Evaluate("staff")==0)
equipment[16]="main";scores.staff=100
local notifications=0
PawnSpecIconsAPI.RegisterForUpdates(function() notifications=notifications+1 end)
addon.Command("weapons off");assert(#addon.Evaluate("staff")==0 and notifications==1)
addon.Command("weapons on");assert(#addon.Evaluate("staff")==1 and notifications==2)
addon.Command("off")
assert(#PawnSpecIconsAPI.GetCrossWeaponUpgrades("staff")==1)
addon.Command("on")
print("PawnSpecIcons adapter, marker and cross-weapon tests passed")
