local _, addon = ...
addon.version = "0.2.2"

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

-- Use Pawn's own arrow eligibility first (including level requirements).
function addon.Evaluate(link)
    if not addon.IsReady() or type(PawnShouldItemLinkHaveUpgradeArrow) ~= "function" then
        return nil, "pawn-not-ready"
    end
    local eligible = PawnShouldItemLinkHaveUpgradeArrow(link, true)
    if eligible == nil then return nil, "pending" end
    if not eligible then return {} end
    return addon.GetScaleUpgrades(link)
end
