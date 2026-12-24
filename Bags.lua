local _, addon = ...
local overlays = setmetatable({}, {__mode = "k"})
local hooked = setmetatable({}, {__mode = "k"})
local cache, attempts, sequence = {}, {}, 0
local scheduled, retries = false, 0
local MAX_RETRIES = 60
local EVALUATIONS_PER_SCAN = 4
local RETRY_DELAY = 0.12
local MAX_STALE_SECONDS = 8
local scan, schedule

local function hide(button)
    local overlay = overlays[button]
    if overlay then
        overlay.frame:Hide()
        overlay.link = nil
        overlay.pendingSince = nil
    end
end

local function hideAll()
    for button in pairs(overlays) do hide(button) end
end

local function newMarker(frame)
    local marker = {}
    marker.background = frame:CreateTexture(nil, "ARTWORK")
    marker.background:SetColorTexture(0, 0, 0, 0.92)
    marker.texture = frame:CreateTexture(nil, "OVERLAY")
    marker.texture:SetPoint("CENTER", marker.background)
    marker.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    marker.label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    marker.label:SetPoint("CENTER", marker.background)
    marker.label:SetTextColor(1, 1, 1)
    return marker
end

-- Two full-size markers fit side-by-side at the bottom. A third occupies
-- the top-right corner, clear of Pawn's stock top-left upgrade arrow.
local function markerSize(button)
    local width, height = button:GetWidth(), button:GetHeight()
    if width <= 0 or height <= 0 then width, height = 37, 37 end
    local target = math.min(width, height) * addon.GetSettings().size / 100
    return math.max(1, math.floor(math.min(target, (width - 3) / 2)))
end

local function layoutMarker(marker, frame, index, size)
    marker.background:ClearAllPoints()
    marker.background:SetSize(size, size)
    if index == 3 then
        marker.background:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    else
        marker.background:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1 + (index - 1) * (size + 1), 1)
    end
    marker.texture:SetSize(math.max(1, size - 2), math.max(1, size - 2))
end

local function sameMarkers(a, b)
    if not a or #a ~= #b then return false end
    for i, marker in ipairs(a) do
        if marker.texture ~= b[i].texture or marker.label ~= b[i].label then return false end
    end
    return true
end

-- Use the game's existing native upgrade artwork on a separate region.
-- Read stock icon properties, but never change the native icon itself.
local function updateArrow(overlay, button, upgrades)
    local native = button.UpgradeIcon
    if not upgrades or not upgrades.companionArrow or not addon.GetSettings().crossWeapons
        or (native and native.IsShown and native:IsShown()) then
        if overlay.arrow then overlay.arrow:Hide() end
        return
    end
    local arrow = overlay.arrow
    if not arrow then
        arrow = overlay.frame:CreateTexture(nil, "OVERLAY")
        overlay.arrow = arrow
        local atlas = native and native.GetAtlas and native:GetAtlas()
        local texture = native and native.GetTexture and native:GetTexture()
        if atlas and arrow.SetAtlas then
            arrow:SetAtlas(atlas, false)
        elseif texture then
            arrow:SetTexture(texture)
            if native.GetTexCoord then arrow:SetTexCoord(native:GetTexCoord()) end
        elseif arrow.SetAtlas then
            arrow:SetAtlas("bags-greenarrow", false)
        end
    end
    if native and native.GetWidth and native.GetHeight
        and native:GetWidth() > 0 and native:GetHeight() > 0 then
        -- Match the exact stock icon size and anchor when it is present.
        if overlay.arrowAnchor ~= native then
            arrow:ClearAllPoints()
            arrow:SetAllPoints(native)
            overlay.arrowAnchor, overlay.arrowSize = native, nil
        end
    else
        local size = math.max(1, math.floor(math.min(button:GetWidth(), button:GetHeight()) * 0.5))
        if overlay.arrowAnchor or overlay.arrowSize ~= size then
            arrow:ClearAllPoints()
            arrow:SetSize(size, size)
            arrow:SetPoint("TOPLEFT", overlay.frame, "TOPLEFT", 0, 0)
            overlay.arrowAnchor, overlay.arrowSize = nil, size
        end
    end
    arrow:Show()
end

local function display(button, link, upgrades)
    if #upgrades == 0 then hide(button); return end
    local overlay = overlays[button]
    if not overlay then
        local frame = CreateFrame("Frame", nil, button)
        frame:SetAllPoints(button)
        frame:SetFrameLevel(button:GetFrameLevel() + 5)
        frame:EnableMouse(false)
        overlay = {frame = frame, markers = {}}
        overlays[button] = overlay
    end
    local size = markerSize(button)
    overlay.link = link
    overlay.pendingSince = nil
    -- Refresh arrow visibility even when the specialization markers are cached.
    updateArrow(overlay, button, upgrades)
    if overlay.result == upgrades and overlay.size == size then
        overlay.frame:Show()
        return
    end
    local markers = addon.BuildMarkers(upgrades)
    local unchanged = overlay.size == size and sameMarkers(overlay.rendered, markers)
    overlay.result = upgrades
    overlay.size = size
    overlay.rendered = markers
    if unchanged then
        overlay.frame:Show()
        return
    end
    for index = 1, 3 do
        local data = markers[index]
        local marker = overlay.markers[index]
        if data and not marker then
            marker = newMarker(overlay.frame)
            overlay.markers[index] = marker
        end
        if marker then
            if not data then
                marker.background:Hide()
                marker.label:Hide()
                marker.texture:Hide()
            else
                layoutMarker(marker, overlay.frame, index, size)
                marker.background:Show()
                if data.texture then
                    marker.label:Hide()
                    marker.texture:SetTexture(data.texture)
                    marker.texture:Show()
                else
                    marker.texture:Hide()
                    marker.label:SetText(data.label)
                    local font = marker.label:GetFont()
                    if font then
                        local fontSize = math.max(6, math.floor(size * (#data.label > 2 and 0.48 or 0.67)))
                        marker.label:SetFont(font, fontSize, "OUTLINE")
                    end
                    marker.label:Show()
                end
            end
        end
    end
    overlay.frame:Show()
end

-- Discover only the stock container buttons; Pawn itself handles all scoring.
local function eachButton(frame, visit)
    if not frame or not frame:IsVisible() then return end
    if type(frame.EnumerateValidItems) == "function" then
        for _, button in frame:EnumerateValidItems() do
            if button then visit(button) end
        end
    elseif frame.GetName and frame:GetName() and type(frame.size) == "number" then
        for i = 1, frame.size do
            local button = _G[frame:GetName() .. "Item" .. i]
            if button then visit(button) end
        end
    end
end

local function eachFrame(visit)
    if ContainerFrameCombinedBags then visit(ContainerFrameCombinedBags) end
    for i = 1, (NUM_TOTAL_BAG_FRAMES or NUM_CONTAINER_FRAMES or 13) do
        local frame = _G["ContainerFrame" .. i]
        if frame then visit(frame) end
    end
end

local function itemAt(button)
    if button.isExtended or not button:IsVisible() or not button.GetID then return nil end
    local parent = button:GetParent()
    local bag = button.GetBagID and button:GetBagID() or (parent and parent.GetID and parent:GetID())
    local slot = button:GetID()
    if type(bag) ~= "number" or type(slot) ~= "number" or slot < 1 then return nil end
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info and (info.stackCount or 0) > 0 then
            return info.hyperlink, not info.hyperlink
        end
    elseif type(GetContainerItemLink) == "function" then
        return GetContainerItemLink(bag, slot)
    end
end

local function enabled()
    return not addon.GetSettings().disabled
        and not PawnIsAThirdPartyBagRegistered
        and PawnBags and PawnBags.IsEnabled and PawnBags:IsEnabled()
end

local function request()
    retries = 0
    schedule(0)
end

local function hookFrame(frame)
    if hooked[frame] then return end
    hooked[frame] = true
    frame:HookScript("OnShow", request)
    frame:HookScript("OnHide", request)
    if type(frame.UpdateItems) == "function" then
        hooksecurefunc(frame, "UpdateItems", request)
    end
end

scan = function()
    if not addon.IsReady() or not enabled() or InCombatLockdown() then
        hideAll()
        return false
    end
    local visited, slots, missing, unique, activeLinks = {}, {}, {}, {}, {}
    local pending = false
    local function visit(button)
        if visited[button] then return end
        visited[button] = true
        local link, uncached = itemAt(button)
        if not link then
            hide(button)
            if uncached then pending = true end
            return
        end
        slots[#slots + 1] = {button = button, link = link}
        activeLinks[link] = true
        if cache[link] == nil and not unique[link] then
            unique[link] = true
            missing[#missing + 1] = link
        end
    end
    eachFrame(function(frame)
        hookFrame(frame)
        eachButton(frame, visit)
    end)
    -- Only retain scheduling history for currently visible links. Do not
    -- reset that history on Pawn refreshes: frequent invalidations must not
    -- cause the same first four items to monopolize evaluation.
    for link in pairs(attempts) do
        if not activeLinks[link] then attempts[link] = nil end
    end
    -- Oldest attempt first: slow Pawn/item-data responses cannot starve
    -- upgrades in later bag slots.
    table.sort(missing, function(a, b)
        local left, right = attempts[a] or 0, attempts[b] or 0
        if left == right then return a < b end
        return left < right
    end)
    for index = 1, math.min(#missing, EVALUATIONS_PER_SCAN) do
        local link = missing[index]
        sequence = sequence + 1
        attempts[link] = sequence
        local upgrades = addon.Evaluate(link)
        if upgrades ~= nil then cache[link] = upgrades end
    end
    for _, slot in ipairs(slots) do
        local upgrades = cache[slot.link]
        if upgrades == nil then
            -- Keep an already-rendered result only while the same exact
            -- hyperlink is still in this button and Pawn is resolving it.
            -- Never carry an old indicator over to a different/empty item.
            local overlay = overlays[slot.button]
            if overlay and overlay.link == slot.link then
                local now = GetTime()
                overlay.pendingSince = overlay.pendingSince or now
                if retries >= MAX_RETRIES or now - overlay.pendingSince >= MAX_STALE_SECONDS then
                    hide(slot.button)
                else
                    updateArrow(overlay, slot.button, overlay.result)
                end
            else
                hide(slot.button)
            end
            pending = true
        else
            display(slot.button, slot.link, upgrades)
        end
    end
    for button in pairs(overlays) do
        if not visited[button] then hide(button) end
    end
    return pending
end

schedule = function(delay)
    if scheduled then return end
    scheduled = true
    C_Timer.After(delay, function()
        scheduled = false
        if scan() and retries < MAX_RETRIES then
            retries = retries + 1
            schedule(RETRY_DELAY)
        end
    end)
end

local function invalidateBagPairs()
    addon.InvalidatePairInventory()
    if addon.RefreshQuestRewards then addon.RefreshQuestRewards() end
    for link, result in pairs(cache) do
        if result.bagDependent then cache[link] = nil end
    end
    request()
end

function addon.Invalidate()
    addon.InvalidatePairInventory()
    cache = {}
    if addon.RefreshQuestRewards then addon.RefreshQuestRewards() end
    -- Pawn refreshes can occur frequently. Preserve valid-looking markers
    -- during revalidation and let the scan remove them on a definite negative.
    if not addon.IsReady() or not enabled() or InCombatLockdown() then hideAll() end
    request()
end

local started
local function start()
    if started then return end
    started = true
    eachFrame(hookFrame)
    if type(ContainerFrame_Update) == "function" then
        hooksecurefunc("ContainerFrame_Update", request)
    end
    if ContainerFrameMixin and type(ContainerFrameMixin.UpdateItems) == "function" then
        hooksecurefunc(ContainerFrameMixin, "UpdateItems", request)
    end
    if PawnBags and type(PawnBags.RefreshAll) == "function" then
        hooksecurefunc(PawnBags, "RefreshAll", addon.Invalidate)
    end
    SLASH_PAWNSPECICONS1 = "/psi"
    SLASH_PAWNSPECICONS2 = "/pawnspecicons"
    SlashCmdList.PAWNSPECICONS = addon.Command
    request()
end

local eventFrame = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED",
    "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
    "PLAYER_REGEN_DISABLED", "PLAYER_ENTERING_WORLD", "ITEM_DATA_LOAD_RESULT"}) do
    pcall(eventFrame.RegisterEvent, eventFrame, event)
end
eventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        start()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_LEVEL_UP"
        or event == "PLAYER_ENTERING_WORLD" then
        addon.Invalidate()
    elseif event == "BAG_UPDATE_DELAYED" or event == "GET_ITEM_INFO_RECEIVED"
        or event == "ITEM_DATA_LOAD_RESULT" then
        invalidateBagPairs()
    elseif event == "PLAYER_REGEN_DISABLED" then
        hideAll()
    elseif event == "PLAYER_REGEN_ENABLED" then
        addon.Invalidate()
    else
        request()
    end
end)
if IsLoggedIn and IsLoggedIn() then start() end
