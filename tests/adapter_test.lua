local addon = {}
assert(loadfile("PawnSpecIcons.lua"))("PawnSpecIcons", addon)
assert(addon.version == "0.1.0")
local get = addon.GetScaleUpgrades

local result, reason = get(nil)
assert(result == nil and reason == "invalid-item")
result, reason = get("item:1")
assert(result == nil and reason == "pawn-api-unavailable")

function PawnCanItemHaveStats(link)
    return link ~= "item:0"
end

function PawnGetItemData(link)
    if link == "item:2" then return nil end
    return { Link = link }
end

function PawnIsItemAnUpgrade(item)
    if item.Link == "item:3" then return nil, 5 end
    return {
        { ScaleName = "Frost", LocalizedScaleName = "Frost PvE", PercentUpgrade = 0.12 },
        { ScaleName = "Arcane", PercentUpgrade = 0.05 },
        { ScaleName = "Frost", PercentUpgrade = 0.12 },
    }
end

assert(#get("item:0") == 0)
result, reason = get("item:2")
assert(result == nil and reason == "item-data-unavailable")
assert(#get("item:3") == 0)
result = get("item:1")
assert(#result == 2)
assert(result[1].name == "Frost")
assert(result[1].label == "Frost PvE")
assert(result[1].percent == 0.12)
assert(result[2].name == "Arcane")
assert(result[2].label == "Arcane")
print("PawnSpecIcons adapter tests passed")
