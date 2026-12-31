local _, addon = ...
local overlays = setmetatable({}, {__mode = "k"})
local loot, quests, scheduled
local retries = 0

local function clear()
    for _, overlay in pairs(overlays) do overlay:Hide() end
end

local function enabled()
    local settings = addon.GetSettings()
    return ((loot and loot:IsVisible()) or (quests and quests:IsVisible())) and not settings.disabled
        and not settings.journalDisabled and not InCombatLockdown()
end

local function rowID(row)
    local item = row.item
    local id = type(item) == "table" and item[1]
    if type(id) == "number" and id > 0 and not item.ownTip and not item.page and row.icon
        and type(row.icon.GetWidth) == "function" and row:IsVisible() then return id end
end

-- FDJ 4.0.3 owns GameTooltip with the loot row and sets its hyperlink
-- before positioning it. Use the displayed result, never rescore on hover.
local tooltip, annotated
local function annotate(tip, link)
    local row = tip:GetOwner()
    local overlay = overlays[row]
    if not overlay or annotated or not overlay:IsShown() or not enabled()
        or rowID(row) ~= overlay.itemID or type(link) ~= "string"
        or tonumber(link:match("item:(%d+)")) ~= overlay.itemID or tip:NumLines() == 0 then return end
    annotated = true
    for _, upgrade in ipairs(overlay.upgrades) do
        local detail = upgrade.crossWeapon and "weapon set upgrade" or "upgrade"
        local percent = upgrade.percent
        if type(percent) == "number" and percent > 0 and percent < 100 then
            detail = detail .. string.format(" +%.1f%%", percent * 100)
        elseif upgrade.alternateSet then
            detail = "best alternate set"
        end
        tip:AddLine("PawnSpecIcons: " .. upgrade.label .. " (" .. detail .. ")", 0.3, 1, 0.3, true)
    end
end

-- Compare IDs, since enchants and link formatting can differ from journal loot.
local function equippedIDs()
    local ids = {}
    for slot = 1, 19 do
        local id
        if type(GetInventoryItemID) == "function" then
            id = GetInventoryItemID("player", slot)
        elseif type(GetInventoryItemLink) == "function" then
            local link = GetInventoryItemLink("player", slot)
            id = link and tonumber(link:match("item:(%d+)"))
        end
        if id then ids[id] = true end
    end
    return ids
end

local function uniqueLine(text)
    if type(text) ~= "string" then return false end
    -- Only the standalone restriction. Category limits can allow multiple copies.
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$")
    return plain == ITEM_UNIQUE_EQUIPPABLE or plain == "Unique-Equipped"
end

local scanner
local function uniqueEquipped(link)
    if C_TooltipInfo and type(C_TooltipInfo.GetHyperlink) == "function" then
        local data = C_TooltipInfo.GetHyperlink(link)
        if data and data.lines and #data.lines > 0 then
            for _, line in ipairs(data.lines) do
                if uniqueLine(line.leftText) then return true end
            end
            return false
        end
    end
    if not scanner then
        scanner = CreateFrame("GameTooltip", "PawnSpecIconsJournalScan", UIParent, "GameTooltipTemplate")
    end
    scanner:SetOwner(UIParent, "ANCHOR_NONE")
    scanner:ClearLines()
    scanner:SetHyperlink(link)
    local found = false
    for i = 1, scanner:NumLines() do
        local line = _G["PawnSpecIconsJournalScanTextLeft" .. i]
        if line and uniqueLine(line:GetText()) then found = true; break end
    end
    scanner:Hide()
    return found
end

-- FDJ uses the same button template for objectives and rewards.
local function collectRows(content, rows, excluded)
    if not content or not content:IsVisible() then return end
    local scroll = content:GetParent()
    local top, bottom = scroll:GetTop(), scroll:GetBottom()
    if not top or not bottom then return end
    for _, row in ipairs({content:GetChildren()}) do
        local id = rowID(row)
        if id and not (excluded and excluded[row]) and (row:GetBottom() or top) < top
            and (row:GetTop() or bottom) > bottom then
            rows[row] = id
        end
    end
end

local function visibleRows()
    local rows = {}
    collectRows(loot, rows)
    if quests and quests:IsVisible() then
        local frame = ForeverDungeonJournalFrame
        local excluded = {}
        for _, key in ipairs({"questStartItemButton", "questRequiredItemButton", "questNoteItemButton"}) do
            if frame[key] then excluded[frame[key]] = true end
        end
        for _, button in pairs(frame.questStepItemButtons or {}) do excluded[button] = true end
        collectRows(quests, rows, excluded)
    end
    return rows
end

local function scan()
    if not enabled() then clear(); return end
    if not addon.IsReady() then clear(); return true end
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(getInfo) ~= "function" then clear(); return end
    local equipped
    local visited, results, pending = {}, {}, false
    for row, id in pairs(visibleRows()) do
        if results[id] == nil then
            local _, link = getInfo(id)
            local upgrades
            if type(link) == "string" and link ~= "" then upgrades = addon.Evaluate(link) end
            if upgrades and #upgrades > 0 then
                equipped = equipped or equippedIDs()
                if equipped[id] then
                    local ok, unique = pcall(uniqueEquipped, link)
                    if ok and unique then upgrades = {} end
                end
            end
            if not upgrades then pending = true end
            results[id] = upgrades or false
        end
        local upgrades = results[id]
        if upgrades and #upgrades > 0 then
            visited[row] = true
            addon.RenderItemMarkers(overlays, row, upgrades, row.icon:GetWidth() < 30, true)
            overlays[row].itemID = id
            overlays[row].upgrades = upgrades
        elseif not upgrades and retries < 20 and overlays[row] and overlays[row].itemID == id then
            -- Keep the last result only while this same item is pending.
            visited[row] = true
        end
    end
    for row, overlay in pairs(overlays) do
        if not visited[row] then overlay:Hide() end
    end
    -- The cursor can already be over a row when delayed item data arrives.
    if tooltip and not annotated and tooltip:IsShown() and visited[tooltip:GetOwner()] then
        local _, link = tooltip:GetItem()
        annotate(tooltip, link)
        if annotated then tooltip:Show() end
    end
    return pending
end

local function schedule(delay)
    if scheduled then return end
    scheduled = true
    C_Timer.After(delay, function()
        scheduled = false
        if scan() and retries < 20 then
            retries = retries + 1
            schedule(0.15)
        end
    end)
end

function addon.RefreshJournal()
    if not loot and not quests then return end
    if not enabled() then clear(); return end
    retries = 0
    schedule(0)
end

local function watch(rows)
    if not rows or type(rows.GetChildren) ~= "function"
        or type(rows.GetParent) ~= "function" or type(rows.SetHeight) ~= "function"
        or type(rows.HookScript) ~= "function" or type(rows.IsVisible) ~= "function" then return end
    local scroll = rows:GetParent()
    if not scroll or type(scroll.HookScript) ~= "function" or type(scroll.GetTop) ~= "function"
        or type(scroll.GetBottom) ~= "function" or type(scroll.GetVerticalScroll) ~= "function" then return end
    -- FDJ 4.0.3 finishes both panel rebuilds with SetHeight, even for equal-sized lists.
    hooksecurefunc(rows, "SetHeight", function()
        for row, overlay in pairs(overlays) do
            if overlay.itemID ~= rowID(row) then overlay:Hide() end
        end
        addon.RefreshJournal()
    end)
    rows:HookScript("OnShow", addon.RefreshJournal)
    rows:HookScript("OnHide", addon.RefreshJournal)
    scroll:HookScript("OnVerticalScroll", addon.RefreshJournal)
    return rows
end

local function attach()
    local frame = ForeverDungeonJournalFrame
    if not frame or loot or quests then return end
    loot = watch(frame.lootContent)
    quests = watch(frame.questDetailContent)
    if not loot and not quests then return end
    local tip = GameTooltip
    if tip and type(tip.SetHyperlink) == "function" and type(tip.GetOwner) == "function"
        and type(tip.GetItem) == "function" and type(tip.NumLines) == "function"
        and type(tip.HookScript) == "function" and type(tip.AddLine) == "function" then
        tooltip = tip
        tip:HookScript("OnTooltipCleared", function() annotated = nil end)
        hooksecurefunc(tip, "SetHyperlink", annotate)
    end
    addon.RefreshJournal()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_REGEN_DISABLED" then clear()
    elseif event == "PLAYER_LOGIN" or name == "ForeverDungeonJournal" then
        C_Timer.After(0, attach)
    end
end)
if IsLoggedIn and IsLoggedIn() then C_Timer.After(0, attach) end
