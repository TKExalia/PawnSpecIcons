local _, addon = ...
local overlays = setmetatable({}, {__mode = "k"})
local hooked = setmetatable({}, {__mode = "k"})
local cache, attempts, sequence = {}, {}, 0
local retryAt = {}
local scheduled, retries = nil, 0
local MAX_RETRIES = 60
local EVALUATIONS_PER_SCAN = 24
local FALLBACK_EVALUATIONS_PER_SCAN = 8
local EVALUATION_BUDGET_MS = 3
local RETRY_DELAY = 0.12
local MAX_STALE_SECONDS = 8
local scan, schedule
local ellesmereSlots = setmetatable({}, {__mode = "k"})
local registeredEllesmere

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

local function layoutMarker(marker, frame, index, size, ellesmere)
    marker.background:ClearAllPoints()
    marker.background:SetSize(size, size)
    if ellesmere then
        -- EllesmereUI places its Pawn arrow at the bottom-right. Keep the
        -- two primary spec icons above it, and the third at bottom-left.
        if index == 3 then
            marker.background:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
        else
            marker.background:SetPoint("TOPLEFT", frame, "TOPLEFT", 1 + (index - 1) * (size + 1), -1)
        end
    elseif index == 3 then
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
        local host = overlay.host or button
        local size = math.max(1, math.floor(math.min(host:GetWidth(), host:GetHeight()) * 0.5))
        if overlay.arrowAnchor or overlay.arrowSize ~= size then
            arrow:ClearAllPoints()
            arrow:SetSize(size, size)
            local corner = overlay.host ~= button and "BOTTOMRIGHT" or "TOPLEFT"
            arrow:SetPoint(corner, overlay.frame, corner, 0, 0)
            overlay.arrowAnchor, overlay.arrowSize = nil, size
        end
    end
    arrow:Show()
end

local function display(button, link, upgrades, host, ellesmere)
    if #upgrades == 0 then hide(button); return end
    host = host or button
    local overlay = overlays[button]
    if overlay and overlay.host ~= host then
        overlay.frame:Hide()
        overlays[button] = nil
        overlay = nil
    end
    if not overlay then
        local frame = CreateFrame("Frame", nil, host)
        frame:SetAllPoints(host)
        frame:SetFrameLevel(host:GetFrameLevel() + 5)
        frame:EnableMouse(false)
        overlay = {frame = frame, markers = {}, host = host}
        overlays[button] = overlay
    end
    local size = markerSize(host)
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
                layoutMarker(marker, overlay.frame, index, size, ellesmere)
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

local function itemAt(button, external)
    if not button:IsVisible() then return nil end
    local bag, slot
    if external then
        bag, slot = external.bag, external.slot
    else
        if button.isExtended or not button.GetID then return nil end
        local parent = button:GetParent()
        bag = button.GetBagID and button:GetBagID() or (parent and parent.GetID and parent:GetID())
        slot = button:GetID()
    end
    if type(bag) ~= "number" or type(slot) ~= "number" or slot < 1 then return nil end
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info and (info.stackCount or 0) > 0 then
            -- A recycled EUI slot must not be annotated using a link from
            -- a different paint. Wait for its next callback if they differ.
            if external and external.link and info.hyperlink ~= external.link then return nil end
            return info.hyperlink, not info.hyperlink
        end
    elseif type(GetContainerItemLink) == "function" then
        local link = GetContainerItemLink(bag, slot)
        if external and external.link and external.link ~= link then return nil end
        return link
    end
end

-- Read-only bridge for the verified Pawn 2.14.12 stock bag implementation.
-- A nil cache stamp or a different hyperlink means Pawn has not finished;
-- the displayed arrow alone can still belong to the previous item.
local function stockPawnAdvisor()
    if PawnIsAThirdPartyBagRegistered or not PawnBags
        or type(PawnBags.IsEnabled) ~= "function" then return false end
    local ok, enabled = pcall(PawnBags.IsEnabled, PawnBags)
    if not ok or not enabled then return false end
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if type(metadata) ~= "function" then return false end
    local found, version = pcall(metadata, "Pawn", "Version")
    return found and version == "2.14.12"
end

local function nativeArrow(button, link, stock)
    local icon = button.UpgradeIcon
    if not stock or not icon or type(icon.IsShown) ~= "function" then return nil end
    if button.PawnLastCheckedItemLink ~= link or type(button.PawnLastCheckedRefresh) ~= "number" then
        return "pending"
    end
    return not not icon:IsShown()
end

local function enabled()
    return not addon.GetSettings().disabled
        and PawnBags and PawnBags.IsEnabled and PawnBags:IsEnabled()
end

local function request()
    retries = 0
    schedule(0)
end

-- EllesmereUI's public overlay painter supplies transient slot data.
-- Copy only the slot identity; do not score, create, or modify protected
-- buttons inside the painter. The regular throttled scan handles rendering.
local function ellesmerePaint(button, data)
    if not button then return end
    local bag, slot = data and data.bag, data and data.slot
    local host = button._textOverlay
    if type(bag) == "number" and bag >= 0 and bag <= (NUM_BAG_SLOTS or 4)
        and type(slot) == "number" and slot > 0 and host
        and data.itemLink then
        ellesmereSlots[button] = {bag = bag, slot = slot, link = data.itemLink, host = host}
    else
        ellesmereSlots[button] = nil
    end
    request()
end

local function registerEllesmere()
    local frame = _G.EUI_Bags
    if not frame or frame == registeredEllesmere or type(frame.RegisterItemOverlayIcon) ~= "function" then return end
    if pcall(frame.RegisterItemOverlayIcon, "PawnSpecIcons", ellesmerePaint) then
        registeredEllesmere = frame
    end
end

function addon.GetBagCompatibility()
    if PawnIsAThirdPartyBagRegistered then
        return registeredEllesmere and "EllesmereUI overlay API registered" or "third-party bags detected (unsupported)"
    end
    return registeredEllesmere and "default bags / EllesmereUI overlay API available" or "default bags"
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
    local nativeResults = {}
    local stock = stockPawnAdvisor()
    local now = GetTime()
    local function visit(button, external)
        if visited[button] then return end
        visited[button] = true
        local link, uncached = itemAt(button, external)
        if not link then
            hide(button)
            if uncached then pending = true end
            return
        end
        slots[#slots + 1] = {button = button, link = link, host = external and external.host, ellesmere = external ~= nil}
        activeLinks[link] = true
        local native = nativeArrow(button, link, stock and not external)
        if type(native) == "boolean" and nativeResults[link] ~= true then nativeResults[link] = native end
        if native ~= "pending" and cache[link] == nil and not unique[link]
            and (not retryAt[link] or retryAt[link] <= now) then
            unique[link] = true
            missing[#missing + 1] = link
        end
    end
    if not PawnIsAThirdPartyBagRegistered then
        eachFrame(function(frame)
            hookFrame(frame)
            eachButton(frame, visit)
        end)
    end
    if registeredEllesmere then
        for button, external in pairs(ellesmereSlots) do
            if button:IsVisible() and external.host:IsVisible() then
                visit(button, external)
            end
        end
    end
    -- Only retain scheduling history for currently visible links. Do not
    -- reset that history on Pawn refreshes: frequent invalidations must not
    -- cause the same first four items to monopolize evaluation.
    for link in pairs(attempts) do
        if not activeLinks[link] then attempts[link] = nil; retryAt[link] = nil end
    end
    -- Oldest attempt first: slow Pawn/item-data responses cannot starve
    -- upgrades in later bag slots.
    table.sort(missing, function(a, b)
        local left, right = attempts[a] or 0, attempts[b] or 0
        if left == right then return a < b end
        return left < right
    end)
    -- Slice ready work across frames; Pawn's own throttle can still
    -- return nil. Only those unresolved links need the longer retry delay.
    local profile = type(debugprofilestop) == "function" and debugprofilestop
    local start = profile and profile()
    local limit = profile and EVALUATIONS_PER_SCAN or FALLBACK_EVALUATIONS_PER_SCAN
    local processed = 0
    for index = 1, math.min(#missing, limit) do
        if index > 1 and profile and profile() - start >= EVALUATION_BUDGET_MS then break end
        local link = missing[index]
        sequence = sequence + 1
        attempts[link] = sequence
        local upgrades = addon.Evaluate(link, nativeResults[link])
        if upgrades ~= nil then
            cache[link] = upgrades
            retryAt[link] = nil
        else
            retryAt[link] = now + RETRY_DELAY
        end
        processed = processed + 1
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
            display(slot.button, slot.link, upgrades, slot.host, slot.ellesmere)
        end
    end
    for button in pairs(overlays) do
        if not visited[button] then hide(button) end
    end
    return pending, processed < #missing
end

schedule = function(delay)
    -- New inventory/UI work must not sit behind a previously scheduled
    -- slow retry. Supersede that callback without running two scans.
    if scheduled and (scheduled.delay == 0 or delay > 0) then return end
    local ticket = {delay = delay}
    scheduled = ticket
    C_Timer.After(delay, function()
        if scheduled ~= ticket then return end
        scheduled = nil
        if delay > 0 then retries = retries + 1 end
        local pending, backlog = scan()
        if backlog then
            schedule(0)
        elseif pending and retries < MAX_RETRIES then
            schedule(RETRY_DELAY)
        end
    end)
end

local function invalidateBagPairs()
    retryAt = {}
    addon.InvalidatePairInventory()
    if addon.RefreshQuestRewards then addon.RefreshQuestRewards() end
    if addon.RefreshJournal then addon.RefreshJournal() end
    for link, result in pairs(cache) do
        if result.bagDependent then cache[link] = nil end
    end
    request()
end

function addon.Invalidate()
    addon.InvalidatePairInventory()
    cache = {}
    retryAt = {}
    if addon.RefreshQuestRewards then addon.RefreshQuestRewards() end
    if addon.RefreshJournal then addon.RefreshJournal() end
    -- Pawn refreshes can occur frequently. Preserve valid-looking markers
    -- during revalidation and let the scan remove them on a definite negative.
    if not addon.IsReady() or not enabled() or InCombatLockdown() then hideAll() end
    request()
end

local started
local function start()
    if started then return end
    started = true
    registerEllesmere()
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
    "PLAYER_REGEN_DISABLED", "PLAYER_ENTERING_WORLD", "ITEM_DATA_LOAD_RESULT", "ADDON_LOADED"}) do
    pcall(eventFrame.RegisterEvent, eventFrame, event)
end
eventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        start()
    elseif event == "ADDON_LOADED" then
        if started then registerEllesmere() end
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
