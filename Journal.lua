local _, addon = ...
local overlays = setmetatable({}, {__mode = "k"})
local content, scheduled
local retries = 0

local function clear()
    for _, overlay in pairs(overlays) do overlay:Hide() end
end

local function enabled()
    local settings = addon.GetSettings()
    return content and content:IsVisible() and not settings.disabled
        and not settings.journalDisabled and not InCombatLockdown()
end

local function rowID(row)
    local item = row.item
    local id = type(item) == "table" and item[1]
    if type(id) == "number" and id > 0 and not item.ownTip and row.icon
        and type(row.icon.GetWidth) == "function" and row:IsVisible() then return id end
end

local function scan()
    if not enabled() then clear(); return end
    if not addon.IsReady() then clear(); return true end
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(getInfo) ~= "function" then clear(); return end
    local scroll = content:GetParent()
    local top, bottom = scroll:GetTop(), scroll:GetBottom()
    local visited, results, pending = {}, {}, false
    for _, row in ipairs({content:GetChildren()}) do
        local id = rowID(row)
        if id and top and bottom and (row:GetBottom() or top) < top
            and (row:GetTop() or bottom) > bottom then
            if results[id] == nil then
                local _, link = getInfo(id)
                local upgrades
                if type(link) == "string" and link ~= "" then upgrades = addon.Evaluate(link) end
                if not upgrades then pending = true end
                results[id] = upgrades or false
            end
            local upgrades = results[id]
            if upgrades and #upgrades > 0 then
                visited[row] = true
                addon.RenderItemMarkers(overlays, row, upgrades, row.icon:GetWidth() < 30)
                overlays[row].itemID = id
            elseif not upgrades and retries < 20 and overlays[row] and overlays[row].itemID == id then
                -- Keep the last result only while this same item is pending.
                visited[row] = true
            end
        end
    end
    for row, overlay in pairs(overlays) do
        if not visited[row] then overlay:Hide() end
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
    if not content then return end
    if not enabled() then clear(); return end
    retries = 0
    schedule(0)
end

local function attach()
    local frame = ForeverDungeonJournalFrame
    local rows = frame and frame.lootContent
    if content or not rows or type(rows.GetChildren) ~= "function"
        or type(rows.GetParent) ~= "function" or type(rows.SetHeight) ~= "function"
        or type(rows.HookScript) ~= "function" or type(rows.IsVisible) ~= "function" then return end
    local scroll = rows:GetParent()
    if not scroll or type(scroll.HookScript) ~= "function" or type(scroll.GetTop) ~= "function"
        or type(scroll.GetBottom) ~= "function" or type(scroll.GetVerticalScroll) ~= "function" then return end
    content = rows
    -- FDJ 4.0.3 finishes each loot rebuild with SetHeight, even for equal-sized lists.
    hooksecurefunc(rows, "SetHeight", function()
        for row, overlay in pairs(overlays) do
            if overlay.itemID ~= rowID(row) then overlay:Hide() end
        end
        addon.RefreshJournal()
    end)
    rows:HookScript("OnShow", addon.RefreshJournal)
    rows:HookScript("OnHide", clear)
    scroll:HookScript("OnVerticalScroll", addon.RefreshJournal)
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
