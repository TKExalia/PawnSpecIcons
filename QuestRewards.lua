local _, addon = ...
local overlays = setmetatable({}, {__mode = "k"})
local active, scheduled, retries = false, false, 0
local privateTooltip
local MAX_RETRIES = 20

local function enabled()
    local settings = addon.GetSettings()
    return not settings.disabled and PawnCommon and PawnCommon.ShowQuestUpgradeAdvisor
        and not InCombatLockdown()
end

local function hide(button)
    local overlay = overlays[button]
    if overlay then overlay:Hide() end
end

local function clear()
    for button in pairs(overlays) do hide(button) end
end

local function rewardLink(isLog, kind, index)
    local get = isLog and GetQuestLogItemLink or (not isLog and GetQuestItemLink)
    if type(get) == "function" then
        local link = get(kind, index)
        if link then return link end
    end
    -- A private tooltip is a fallback for clients lacking direct quest links.
    if not privateTooltip then
        privateTooltip = CreateFrame("GameTooltip", "PawnSpecIconsQuestTooltip", UIParent, "GameTooltipTemplate")
    end
    local setter = isLog and privateTooltip.SetQuestLogItem or (not isLog and privateTooltip.SetQuestItem)
    if type(setter) ~= "function" then return nil end
    privateTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    privateTooltip:ClearLines()
    setter(privateTooltip, kind, index)
    local _, link = privateTooltip:GetItem()
    privateTooltip:Hide()
    return link
end

function addon.RenderItemMarkers(pool, button, upgrades, compact)
    local icon = button.Icon or button.icon or button.IconTexture
        or (button:GetName() and _G[button:GetName() .. "IconTexture"])
    local overlay = pool[button]
    if not overlay then
        overlay = CreateFrame("Frame", nil, button)
        overlay:EnableMouse(false)
        overlay:SetFrameLevel(button:GetFrameLevel() + 5)
        overlay.markers = {}
        local arrow = overlay:CreateTexture(nil, "OVERLAY")
        overlay.arrow = arrow
        arrow:SetPoint("TOPLEFT", overlay, "TOPLEFT", 0, 0)
        if arrow.SetAtlas then arrow:SetAtlas("bags-greenarrow", false) end
        pool[button] = overlay
    end
    overlay:ClearAllPoints()
    if icon and icon.GetWidth and icon:GetWidth() > 0 then
        overlay:SetAllPoints(icon)
    else
        local size = math.max(1, button:GetHeight())
        overlay:SetSize(size, size)
        overlay:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    end
    local width, height = overlay:GetWidth(), overlay:GetHeight()
    if width <= 0 or height <= 0 then width, height = button:GetHeight(), button:GetHeight() end
    local size = math.max(1, math.floor(math.min(width, height) * 0.43))
    local arrowSize = compact and size or 18
    overlay.arrow:SetSize(arrowSize, arrowSize)
    -- Normal scale upgrades need markers only; leave Pawn's quest arrow
    -- untouched. Companion-only weapon upgrades also need our own arrow.
    if upgrades.companionArrow then overlay.arrow:Show() else overlay.arrow:Hide() end
    local markers = addon.BuildMarkers(upgrades)
    for i = 1, 3 do
        local data = markers[i]
        local marker = overlay.markers[i]
        if data and not marker then
            marker = {bg=overlay:CreateTexture(nil, "ARTWORK"),
                texture=overlay:CreateTexture(nil, "OVERLAY"),
                label=overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")}
            marker.bg:SetColorTexture(0,0,0,0.92)
            marker.texture:SetPoint("CENTER", marker.bg)
            marker.label:SetPoint("CENTER", marker.bg)
            overlay.markers[i] = marker
        end
        if marker then
            if data then
                marker.bg:ClearAllPoints()
                marker.bg:SetSize(size, size)
                if i == 3 then
                    marker.bg:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", -1, -1)
                else
                    marker.bg:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", 1+(i-1)*(size+1), 1)
                end
                marker.bg:Show()
                if data.texture then
                    marker.texture:SetSize(math.max(1,size-2), math.max(1,size-2))
                    marker.texture:SetTexture(data.texture)
                    marker.texture:Show()
                    marker.label:Hide()
                else
                    marker.texture:Hide()
                    if marker.label.SetScale then marker.label:SetScale(compact and 0.6 or 1) end
                    marker.label:SetText(data.label)
                    marker.label:Show()
                end
            else
                marker.bg:Hide(); marker.texture:Hide(); marker.label:Hide()
            end
        end
    end
    overlay:Show()
end

local function scan()
    if not active or not enabled() then clear(); return false end
    if not addon.IsReady() then return true end
    local frame = QuestInfoFrame
    local rewards = frame and frame.rewardsFrame
    if not rewards or not rewards:IsVisible() or type(QuestInfo_GetRewardButton) ~= "function" then
        clear(); return true
    end
    local choices, fixed
    if frame.questLog then
        local id = C_QuestLog and C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
        if not GetNumQuestLogChoices or not GetNumQuestLogRewards then return false end
        choices, fixed = GetNumQuestLogChoices(id, false), GetNumQuestLogRewards()
    else
        if not GetNumQuestChoices or not GetNumQuestRewards then return false end
        choices, fixed = GetNumQuestChoices(), GetNumQuestRewards()
    end
    choices, fixed = tonumber(choices) or 0, tonumber(fixed) or 0
    -- Turn-in data and reward buttons can arrive after QUEST_COMPLETE.
    if choices + fixed == 0 then clear(); return true end
    local pending, visited = false, {}
    local function inspect(kind, i, buttonIndex)
        local button = QuestInfo_GetRewardButton(rewards, buttonIndex)
        if not button or not button:IsVisible() then pending = true; return end
        visited[button] = true
        local link = rewardLink(frame.questLog, kind, i)
        local upgrades
        if link then upgrades = addon.Evaluate(link) end
        if not upgrades then
            pending = true
            hide(button)
        elseif #upgrades == 0 then
            hide(button)
        else
            addon.RenderItemMarkers(overlays, button, upgrades)
        end
    end
    for i = 1, choices do inspect("choice", i, i) end
    for i = 1, fixed do inspect("reward", i, choices+i) end
    for button in pairs(overlays) do if not visited[button] then hide(button) end end
    return pending
end

local function schedule(delay)
    if scheduled then return end
    scheduled = true
    C_Timer.After(delay or 0, function()
        scheduled = false
        if scan() and retries < MAX_RETRIES then
            retries = retries + 1
            schedule(0.15)
        end
    end)
end

function addon.RefreshQuestRewards()
    if not active then return end
    if not enabled() then clear(); return end
    retries = 0
    schedule()
end

local function displayed(template)
    active = false
    clear()
    if type(template) == "table" and type(template.elements) == "table" then
        for _, element in pairs(template.elements) do
            if element == QuestInfo_ShowRewards then active = true; break end
        end
    end
    if active then addon.RefreshQuestRewards() end
end

-- Only annotate the actual reward tooltip, not its equipped comparison
-- tooltips. A tooltip clear resets the deduplication guard.
local lastTooltipLink
local function rewardTooltip(tip, kind)
    if (kind ~= "choice" and kind ~= "reward") or not enabled()
        or not addon.IsReady() or not addon.GetSettings().crossWeapons then return end
    local _, link = tip:GetItem()
    if not link or link == lastTooltipLink then return end
    local upgrades = addon.GetCrossWeaponUpgrades(link)
    if not upgrades or #upgrades == 0 then return end
    lastTooltipLink = link
    for _, upgrade in ipairs(upgrades) do
        local detail = upgrade.percent and string.format("+%.1f%%", upgrade.percent*100) or "best alternate set"
        tip:AddLine("PawnSpecIcons: " .. detail .. " (" .. upgrade.label .. ")", 0.3, 1, 0.3, true)
    end
    tip:Show()
end

local started
local function start()
    if started then return end
    started = true
    if type(QuestInfo_Display) == "function" then hooksecurefunc("QuestInfo_Display", displayed) end
    if GameTooltip then
        GameTooltip:HookScript("OnTooltipCleared", function() lastTooltipLink = nil end)
        for _, method in ipairs({"SetQuestItem", "SetQuestLogItem"}) do
            if type(GameTooltip[method]) == "function" then hooksecurefunc(GameTooltip, method, rewardTooltip) end
        end
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN","QUEST_FINISHED","QUEST_DETAIL","QUEST_COMPLETE",
    "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then start()
    elseif event == "QUEST_FINISHED" then active = false; clear()
    elseif event == "PLAYER_REGEN_DISABLED" then clear()
    elseif event == "QUEST_COMPLETE" then
        -- The turn-in event is also a fallback if a quest UI bypasses the
        -- usual reward template hook. Defer until its controls are populated.
        active = true
        clear()
        addon.RefreshQuestRewards()
    else addon.RefreshQuestRewards() end
end)
if IsLoggedIn and IsLoggedIn() then start() end
