local addon = {}
assert(loadfile("PawnSpecIcons.lua"))("PawnSpecIcons", addon)
assert(loadfile("Icons.lua"))("PawnSpecIcons", addon)
assert(addon.version == "0.2.13")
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
    assert((weaponSet==1 or weaponSet==2) and name~="Hidden")
    return weaponSet==1 or (name~="Protection" and allowed)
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
-- Reverse comparison: equipped Enhancement 2H; Restoration's 1H + shield
-- must both be protected, even if neither is individually better than the axe.
equipment[16]="axe";equipment[17]=nil
types.axe="INVTYPE_2HWEAPON"
types.mace="INVTYPE_WEAPONMAINHAND"
types.healShield="INVTYPE_SHIELD"
types.frill="INVTYPE_HOLDABLE"
types.weak="INVTYPE_WEAPON"
types.weakShield="INVTYPE_SHIELD"
types.dualOff="INVTYPE_WEAPONOFFHAND"
types.highMace="INVTYPE_WEAPON"
local bagSlots={[0]={"mace","weak","frill","dualOff","highMace"},[4]={"healShield","weakShield"}}
local missingLink, missingInfo
NUM_BAG_SLOTS=4
local slotReads=0
C_Container={
    GetContainerNumSlots=function(bag)
        assert(bag>=0 and bag<=4,"bank and reagent bag excluded")
        return #(bagSlots[bag] or {})
    end,
    GetContainerItemInfo=function(bag,slot)
        slotReads=slotReads+1
        local link=(bagSlots[bag] or {})[slot]
        if link==missingLink then return {stackCount=1,itemID=link} end
        if link then return {stackCount=1,hyperlink=link} end
    end
}
function GetItemInfoInstant(link) return 1,nil,nil,types[link] or "INVTYPE_HEAD" end
function GetItemInfo(link)
    local need=link=="highMace" and 50 or 20
    if link==missingInfo then need=nil end
    return "Gear",nil,2,30,need
end
function PawnGetAllScalesEx()
    return {
        {Name="Restoration",LocalizedName="Restoration",IsVisible=true},
        {Name="Enhancement",LocalizedName="Enhancement",IsVisible=true},
        {Name="Hidden",IsVisible=false}
    }
end
local allowResto=true
function PawnGetShowUpgradesForWeapons(name,weaponSet)
    assert((weaponSet==1 or weaponSet==2) and name~="Hidden")
    return weaponSet==2 or name~="Restoration" or allowResto
end
local resto={axe=65,mace=48,healShield=30,frill=17,weak=5,weakShield=5,dualOff=99,highMace=999}
local enhance={axe=120,mace=30,healShield=15,frill=0,weak=5,weakShield=5,dualOff=99,highMace=999}
function PawnGetSingleValueFromItem(item,scale)
    if item.Link==failedScore then return 999,nil end
    return 999,(scale=="Restoration" and resto or enhance)[item.Link]
end
addon.InvalidatePairInventory()
result=addon.Evaluate("mace")
assert(result.bagDependent and #result==1 and result[1].name=="Restoration")
assert(result.companionArrow and math.abs(result[1].percent-(78-65)/65)<0.00001)
local reads=slotReads
result=PawnSpecIconsAPI.GetCrossWeaponUpgrades("healShield")
assert(result.bagDependent and #result==1 and result[1].name=="Restoration")
assert(slotReads==reads,"complete bag snapshot should be shared")
assert(#addon.Evaluate("weak")==0 and #addon.Evaluate("weakShield")==0)
assert(#addon.Evaluate("frill")==0,"tie is not an upgrade")
assert(#addon.Evaluate("highMace")==0 and #addon.Evaluate("dualOff")==0)
-- Removing a partner changes the result of an unchanged item's hyperlink.
bagSlots[4]={"weakShield"};addon.InvalidatePairInventory()
assert(#addon.Evaluate("mace")==0)
bagSlots[4]={"healShield"};addon.InvalidatePairInventory()
assert(#addon.Evaluate("mace")==1)
bagSlots[0]={"weak","highMace"};addon.InvalidatePairInventory()
assert(#addon.Evaluate("healShield")==0,"over-level partner must not qualify")
bagSlots[0]={};addon.InvalidatePairInventory()
assert(#addon.Evaluate("healShield")==0,"shield cannot be used alone")
bagSlots[0]={"mace"};addon.InvalidatePairInventory()
allowResto=false;assert(#addon.Evaluate("mace")==0 and #addon.Evaluate("healShield")==0)
allowResto=true;addon.InvalidatePairInventory()
missingLink="healShield";assert(addon.Evaluate("mace")==nil)
missingLink=nil;assert(#addon.Evaluate("mace")==1)
missingInfo="healShield";addon.InvalidatePairInventory();assert(addon.Evaluate("mace")==nil)
missingInfo=nil;missing="healShield";assert(addon.Evaluate("mace")==nil)
missing=nil;failedScore="healShield";assert(addon.Evaluate("mace")==nil)
failedScore=nil;assert(#addon.Evaluate("mace")==1)
bagSlots[4]={};resto.mace=70;addon.InvalidatePairInventory()
assert(#addon.Evaluate("mace")==1,"main-hand may replace a 2H alone")
addon.Command("weapons off");assert(#addon.Evaluate("mace")==0)
addon.Command("weapons on")
-- Paladin defaults explicitly disallow 2H on Holy and Protection.
-- A Ret axe's raw score must not suppress the best compatible alternate sets.
local holy={axe=200,mace=48,healShield=30,weak=10,weakShield=5,frill=10,staff=100,late=70}
local prot={axe=300,mace=12,healShield=10,weak=50,weakShield=60,frill=1,staff=150,late=80}
local ret={axe=200,mace=500,healShield=30,weak=50,weakShield=2,frill=1,staff=115,late=80}
function PawnGetAllScalesEx()
    return {{Name="Holy",IsVisible=true},{Name="Protection",IsVisible=true},{Name="Retribution",IsVisible=true}}
end
function PawnGetShowUpgradesForWeapons(name,set)
    return (name=="Retribution" and set==2) or (name~="Retribution" and set==1)
end
function PawnGetSingleValueFromItem(item,scale)
    return 999,({Holy=holy,Protection=prot,Retribution=ret})[scale][item.Link]
end
bagSlots[0]={"mace","weak","frill"};bagSlots[4]={"healShield","weakShield"}
addon.InvalidatePairInventory()
result=addon.Evaluate("mace")
assert(#result==1 and result[1].name=="Holy" and result[1].alternateSet and result[1].percent==nil)
result=addon.Evaluate("healShield")
assert(#result==1 and result[1].name=="Holy")
result=addon.Evaluate("weak")
assert(#result==1 and result[1].name=="Protection")
result=addon.Evaluate("weakShield")
assert(#result==1 and result[1].name=="Protection")
assert(#addon.Evaluate("frill")==0,"inferior off-hand should not be protected")
-- Each scale's strongest valid weapon set can differ. If a better healing
-- main-hand is later acquired, the former best stationarily loses protection.
holy.weak=70;addon.InvalidatePairInventory()
assert(#addon.Evaluate("mace")==0)
result=addon.Evaluate("weak")
assert(#result==2)
-- Symmetric case: Ret's preferred 2H must not compete against a disallowed
-- 1H/shield's raw score; only the best carried 2H qualifies.
equipment[16]="mace";equipment[17]="healShield"
bagSlots[0]={"staff","late"};bagSlots[4]={}
addon.InvalidatePairInventory()
result=addon.Evaluate("staff")
assert(#result==1 and result[1].name=="Retribution" and result.bagDependent)
result=addon.Evaluate("late")
assert(#result==0 and result.bagDependent)
bagSlots[0]={"late"};addon.InvalidatePairInventory()
assert(#addon.Evaluate("late")==1)
-- Imported Paladin scales may leave both sets allowed in Pawn. Auto style
-- restricts recognized Prot/Holy scales and allows Ret, in both directions.
function UnitClass() return "Paladin","PALADIN",2 end
PawnCommon.Scales = {Holy={ClassID=2,SpecID=1},Retribution={ClassID=2,SpecID=3}}
function PawnGetShowUpgradesForWeapons() return true end
assert(addon.GetWeaponStyle("Holy","Any label")=="1h")
assert(addon.GetWeaponStyle("Protection","Protection PvE")=="1h")
assert(addon.GetWeaponStyle("My build","Prot paladin")=="1h")
assert(addon.GetWeaponStyle("My build","Holy Ret mix")=="pawn")
assert(addon.GetWeaponStyle("Retribution","DPS")=="2h")
bagSlots[0]={"staff","late"}
addon.InvalidatePairInventory()
result=addon.Evaluate("staff")
assert(#result==1 and result[1].name=="Retribution","2H incorrectly marked Holy/Prot")
assert(#addon.Evaluate("late")==0)
-- Explicit override is visible and reversible, and emits update events
-- consumed by LootAdvisor as well as invalidating companion results.
local previousNotifications=notifications
addon.Command("weaponstyle 2 pawn") -- sorted: Holy, Protection, Retribution
assert(addon.GetWeaponStyle("Protection","Protection")=="pawn")
result=addon.Evaluate("staff")
assert(#result==2 and result[1].name=="Protection" and result[2].name=="Retribution")
assert(notifications==previousNotifications+1)
addon.Command("weaponstyle 2 auto")
assert(addon.GetWeaponStyle("Protection","Protection")=="1h")
assert(#addon.Evaluate("staff")==1)
addon.Command("weaponstyle 3 1h")
assert(#addon.Evaluate("staff")==0)
addon.Command("weaponstyle 3 auto")
assert(#addon.Evaluate("staff")==1)
addon.Command("journal off")
assert(addon.GetSettings().journalDisabled and not addon.GetSettings().disabled)
addon.Command("journal on")
assert(not addon.GetSettings().journalDisabled)
-- Do not infer Paladin preferences for other classes; retain explicit Pawn restrictions.
function UnitClass() return "Warrior","WARRIOR",1 end
assert(addon.GetWeaponStyle("Protection","Protection")=="pawn")
function UnitClass() return "Paladin","PALADIN",2 end
function PawnGetShowUpgradesForWeapons(name,set) return name~="Retribution" or set~=2 end
assert(#addon.Evaluate("staff")==0)
print("PawnSpecIcons adapter, alternate spec set and weapon policy tests passed")
