local _, addon = ...

-- Keep all addon-owned state in the private addon namespace.
addon.version = "0.1.0"

-- Read only scale-specific results. The caller must wait until Pawn has
-- initialized, and throttle requests before using this adapter in bag scans.
-- A nil result means the item could not be evaluated; an empty table means
-- there is no scale-specific upgrade. Item-level-only upgrades are not scales.
function addon.GetScaleUpgrades(itemLink)
    if type(itemLink) ~= "string" or itemLink == "" then
        return nil, "invalid-item"
    end

    if type(PawnCanItemHaveStats) ~= "function"
        or type(PawnGetItemData) ~= "function"
        or type(PawnIsItemAnUpgrade) ~= "function" then
        return nil, "pawn-api-unavailable"
    end

    if not PawnCanItemHaveStats(itemLink) then
        return {}
    end

    local item = PawnGetItemData(itemLink)
    if not item or not item.Link then
        return nil, "item-data-unavailable"
    end

    local upgrades = PawnIsItemAnUpgrade(item)
    local result = {}
    local seen = {}

    for _, upgrade in ipairs(upgrades or {}) do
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
