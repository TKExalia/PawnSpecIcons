local _, addon = ...
addon.version = "0.2.10"

function addon.IsReady()
    return type(PawnIsReady) == "function" and PawnIsReady()
end

-- nil: evaluation has not finished; {}: no scale-specific upgrade.
function addon.GetScaleUpgrades(link)
    if type(link) ~= "string" or link == "" then
        return nil, "invalid-item"
    end
    if type(PawnCanItemHaveStats) ~= "function"
        or type(PawnGetItemData) ~= "function"
        or type(PawnIsItemAnUpgrade) ~= "function" then
        return nil, "pawn-api-unavailable"
    end
    if not addon.IsReady() then return nil, "pawn-not-ready" end
    if not PawnCanItemHaveStats(link) then return {} end
    local item = PawnGetItemData(link)
    if not item or not item.Link then return nil, "item-data-unavailable" end
    local result, seen = {}, {}
    for _, upgrade in ipairs(PawnIsItemAnUpgrade(item) or {}) do
        local name = upgrade.ScaleName
        if type(name) == "string" and not seen[name] then
            seen[name] = true
            result[#result + 1] = {
                name = name,
                label = upgrade.LocalizedScaleName or name,
                percent = upgrade.PercentUpgrade,
            }
        end
    end
    return result
end

-- Cross-handed upgrades use Pawn's unenchanted scores and visible scales.
-- Never modify Pawn's original advisor or attempt to equip items.
local function equipType(link)
    local get = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if type(get) ~= "function" then return nil end
    local _, _, _, equip = get(link)
    return equip
end

local function role(equip)
    if equip == "INVTYPE_WEAPON" or equip == "INVTYPE_WEAPONMAINHAND" then return "main" end
    if equip == "INVTYPE_SHIELD" or equip == "INVTYPE_HOLDABLE" then return "off" end
end

local function score(item, name)
    local _, value = PawnGetSingleValueFromItem(item, name)
    if type(value) == "number" and value == value and math.abs(value) < math.huge then
        return value
    end
end

-- Reverse comparisons depend on other carried slots, even when the item
-- being evaluated has not moved. Cache only complete inventory snapshots.
local inventory
function addon.InvalidatePairInventory()
    inventory = nil
end

local function bagInventory(info, level)
    if inventory then return inventory end
    local slots = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    local read = C_Container and C_Container.GetContainerItemInfo
    local getLink = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
    if type(slots) ~= "function" or (type(read) ~= "function" and type(getLink) ~= "function") then
        return nil, "bag-api-unavailable"
    end
    local snapshot = {main={}, off={}, two={}, best={main={},off={},two={}}}
    local seen = {}
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local count = slots(bag)
        if type(count) ~= "number" then return nil, "bag-data-unavailable" end
        for slot = 1, count do
            local item = read and read(bag, slot)
            local link = item and item.hyperlink
            if not link and getLink then link = getLink(bag, slot) end
            if link or (item and ((item.stackCount or 0) > 0 or item.itemID)) then
                local equip = equipType(link or item.itemID)
                if equip == nil then return nil, "bag-data-unavailable" end
                local kind = role(equip) or (equip == "INVTYPE_2HWEAPON" and "two")
                if kind then
                    if not link then return nil, "bag-data-unavailable" end
                    if not seen[link] then
                        seen[link] = true
                        local _, _, _, _, required = info(link)
                        if type(required) ~= "number" then return nil, "bag-data-unavailable" end
                        if required <= level then
                            snapshot[kind][#snapshot[kind] + 1] = link
                        end
                    end
                end
            end
        end
    end
    inventory = snapshot
    return snapshot
end

-- Best compatible carried item of a given role. A main-hand may be used alone;
-- a shield or held-in-off-hand item needs a positive-scoring main-hand.
-- Dual-wield replacement sets are not inferred from current talent/proficiency.
local function bestCarried(kind, name, info, level)
    local snapshot, reason = bagInventory(info, level)
    if not snapshot then return nil, reason end
    local best = snapshot.best[kind][name]
    if best ~= nil then return best end
    best = 0
    for _, link in ipairs(snapshot[kind]) do
        local item = PawnGetItemData(link)
        if not item or not item.Link then return nil, "partner-data-unavailable" end
        local value = score(item, name)
        if value == nil then return nil, "partner-score-unavailable" end
        if value > best then best = value end
    end
    snapshot.best[kind][name] = best
    return best
end

local function crossWeaponUpgrades(link)
    if not addon.GetSettings().crossWeapons then return {} end
    if not addon.IsReady() then return nil, "pawn-not-ready" end
    local equip = equipType(link)
    if equip == nil then return nil, "item-data-unavailable" end
    local candidateRole = role(equip)
    if equip ~= "INVTYPE_2HWEAPON" and not candidateRole then return {} end
    if type(GetInventoryItemLink) ~= "function" then return nil, "inventory-api-unavailable" end
    local mainLink = GetInventoryItemLink("player", 16)
    if not mainLink then return {} end
    local mainType = equipType(mainLink)
    if mainType == nil then return nil, "item-data-unavailable" end
    local forward = equip == "INVTYPE_2HWEAPON" and role(mainType) == "main"
    local reverse = candidateRole ~= nil and mainType == "INVTYPE_2HWEAPON"
    if not forward and not reverse then return {} end

    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(info) ~= "function" or type(UnitLevel) ~= "function"
        or type(PawnGetItemData) ~= "function"
        or type(PawnGetAllScalesEx) ~= "function"
        or type(PawnGetShowUpgradesForWeapons) ~= "function"
        or type(PawnGetSingleValueFromItem) ~= "function" then
        return nil, "cross-weapon-api-unavailable"
    end
    local _, _, _, _, required = info(link)
    local level = UnitLevel("player")
    if type(required) ~= "number" or type(level) ~= "number" then return nil, "item-data-unavailable" end
    if required > level then return {} end

    local scales = PawnGetAllScalesEx()
    if type(scales) ~= "table" then return nil, "scales-unavailable" end
    local candidate, main = PawnGetItemData(link), PawnGetItemData(mainLink)
    local offLink = forward and GetInventoryItemLink("player", 17)
    local off = offLink and PawnGetItemData(offLink)
    if not candidate or not candidate.Link or not main or not main.Link
        or (offLink and (not off or not off.Link)) then return nil, "item-data-unavailable" end

    -- Include a flag on negatives too: receiving/removing another bag item
    -- can make the same exact hyperlink become (or stop being) an upgrade.
    local result, seen = {bagDependent=reverse}, {}
    for _, scale in ipairs(scales) do
        local name = scale.Name
        if scale.IsVisible and type(name) == "string" and not seen[name] then
            seen[name] = true
            local allowed = addon.AllowsWeaponSet(name, scale.LocalizedName or name, forward and 2 or 1)
            if allowed == nil then return nil, "scale-unavailable" end
            if allowed then
                local proposed = score(candidate, name)
                if proposed == nil then return nil, "score-unavailable" end
                if proposed > 0 then
                    -- The equipped configuration may itself be excluded for
                    -- this scale (e.g. a Ret 2H while assessing Holy/Prot).
                    -- Raw points on a disallowed configuration are not a
                    -- meaningful baseline. Protect only best valid carried
                    -- items for that scale instead of every random weapon.
                    local currentAllowed = addon.AllowsWeaponSet(name, scale.LocalizedName or name, forward and 1 or 2)
                    if currentAllowed == nil then return nil, "scale-unavailable" end
                    local current, valid, alternateSet = nil, true, not currentAllowed
                    if alternateSet then
                        result.bagDependent = true
                        local kind = forward and "two" or candidateRole
                        local best, reason = bestCarried(kind, name, info, level)
                        if best == nil then return nil, reason end
                        valid = proposed >= best
                        if valid and candidateRole == "off" then
                            local partner, why = bestCarried("main", name, info, level)
                            if partner == nil then return nil, why end
                            valid = partner > 0
                        end
                    else
                        current = score(main, name)
                        if current == nil then return nil, "score-unavailable" end
                        if forward then
                            local right = 0
                            if offLink then right = score(off, name) end
                            if right == nil then return nil, "score-unavailable" end
                            current = current + right
                        else
                            local partner, reason = bestCarried(candidateRole == "main" and "off" or "main", name, info, level)
                            if partner == nil then return nil, reason end
                            -- Off-hands cannot replace a 2H without a main-hand.
                            valid = candidateRole == "main" or partner > 0
                            proposed = proposed + partner
                        end
                        valid = valid and proposed > current
                    end
                    if valid then
                        result[#result + 1] = {
                            name = name,
                            label = scale.LocalizedName or name,
                            percent = current and current > 0 and (proposed - current) / current or nil,
                            crossWeapon = true,
                            alternateSet = alternateSet,
                        }
                    end
                end
            end
        end
    end
    return result
end

-- Public integration returns {} for a definite negative and nil for pending.
-- It intentionally remains available when only the visual overlays are off.
function addon.GetCrossWeaponUpgrades(link)
    if type(link) ~= "string" or link == "" then return nil, "invalid-item" end
    local ok, result, reason = pcall(crossWeaponUpgrades, link)
    if not ok then return nil, "cross-weapon-evaluation-failed" end
    return result, reason
end

local callbacks = {}
function addon.NotifyCrossWeaponChange()
    for callback in pairs(callbacks) do pcall(callback) end
end

PawnSpecIconsAPI = {
    version = 1,
    GetCrossWeaponUpgrades = addon.GetCrossWeaponUpgrades,
    RegisterForUpdates = function(callback)
        if type(callback) == "function" then callbacks[callback] = true end
    end,
}

-- Use Pawn's own arrow eligibility first (including level requirements).
function addon.Evaluate(link, nativeEligible)
    if not addon.IsReady() then return nil, "pawn-not-ready" end
    local eligible = nativeEligible
    if type(eligible) ~= "boolean" then
        if type(PawnShouldItemLinkHaveUpgradeArrow) ~= "function" then return nil, "pawn-not-ready" end
        eligible = PawnShouldItemLinkHaveUpgradeArrow(link, true)
    end
    if eligible == nil then return nil, "pending" end
    if eligible then
        local upgrades, reason = addon.GetScaleUpgrades(link)
        if not upgrades or #upgrades > 0 then return upgrades, reason end
    end
    local cross, reason = addon.GetCrossWeaponUpgrades(link)
    if cross and #cross > 0 then
        -- Native item-level-only upgrades can still have a stock arrow.
        -- The companion must draw its own arrow only when Pawn said false.
        cross.companionArrow = not eligible
    end
    return cross, reason
end
