local addon = {}
local timers, events, scripts, displays, hooks = {}, {}, {}, {}, {}
local combat, ready, advisor = false, true, true
local now = 0
function GetTime() return now end
PawnSpecIconsDB = nil
PawnCommon = {Scales = {}}
SlashCmdList = {}
NUM_CONTAINER_FRAMES = 2
local function widget()
    local w = {shown = true}
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:SetTexture(t) self.texture = t; self.textureUpdates = (self.textureUpdates or 0) + 1 end
    function w:SetText(t) self.text = t end
    function w:GetFont() return "font" end
    function w:SetSize(width,height) self.width,self.height=width,height end
    function w:SetPoint(...) self.point={...} end
    function w:ClearAllPoints() self.point=nil end
    for _, name in ipairs({"SetColorTexture","SetTexCoord","SetFont","SetTextColor","SetAllPoints","SetFrameLevel","EnableMouse"}) do
        w[name] = function() end
    end
    return w
end
function CreateFrame(_, _, parent)
    local frame = widget()
    if parent then
        displays[parent] = frame
        frame.regions = {}
        function frame:CreateTexture()
            local w = widget()
            self.regions[#self.regions + 1] = w
            return w
        end
        frame.CreateFontString = frame.CreateTexture
    else
        function frame:RegisterEvent(ev) events[ev] = self end
        function frame:SetScript(name, callback) scripts[name] = callback end
    end
    return frame
end
function hooksecurefunc(target, name, callback)
    if type(target) == "string" then
        hooks[target] = name
    else
        hooks[target] = hooks[target] or {}
        hooks[target][name] = callback
    end
end
function ContainerFrame_Update() end
C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
local function flush(max)
    local count = 0
    while #timers > 0 and count < (max or 100) do
        local callback = table.remove(timers, 1)
        callback()
        count = count + 1
    end
    return count
end
function InCombatLockdown() return combat end
function IsLoggedIn() return false end
function UnitClass() return "Mage", "MAGE", 8 end
function PawnIsReady() return ready end
PawnBags = {IsEnabled = function() return advisor end, RefreshAll = function() end}
local eligibleCalls, upgradeCalls = {}, {}
local eligibility, links, upgrades = {}, {}, {}
function PawnShouldItemLinkHaveUpgradeArrow(link, checkLevel)
    assert(checkLevel)
    eligibleCalls[link] = (eligibleCalls[link] or 0) + 1
    if eligibility[link] == "pending" then return nil end
    return eligibility[link] ~= false
end
function GetItemInfoInstant() return 1, nil, nil, "INVTYPE_HEAD" end
function PawnCanItemHaveStats() return true end
function PawnGetItemData(link) return {Link=link} end
function PawnIsItemAnUpgrade(item)
    upgradeCalls[item.Link] = (upgradeCalls[item.Link] or 0) + 1
    return upgrades[item.Link]
end
C_Container = {GetContainerItemInfo = function(bag, slot)
    local link = links[bag .. ":" .. slot]
    if link == "uncached" then return {stackCount = 1} end
    if link then return {stackCount = 1, hyperlink = link} end
end}

local function makeBag(index, legacy, size)
    local b = {shown=true, size=size, buttons={}}
    function b:GetName() return "ContainerFrame" .. index end
    function b:GetID() return index - 1 end
    function b:IsVisible() return self.shown end
    function b:HookScript(name, callback) self[name] = callback end
    if not legacy then
        function b:EnumerateValidItems() return ipairs(self.buttons) end
        function b:UpdateItems() end
    end
    for i = 1, size do
        local button = {shown=true, slot=i, bag=b}
        function button:IsVisible() return self.shown and self.bag.shown end
        function button:GetParent() return self.bag end
        function button:GetID() return self.slot end
        function button:GetFrameLevel() return 1 end
        function button:GetWidth() return self.width or 37 end
        function button:GetHeight() return self.height or 37 end
        if not legacy then function button:GetBagID() return self.bag:GetID() end end
        b.buttons[i] = button
        if legacy then _G[b:GetName() .. "Item" .. i] = button end
    end
    return b
end
ContainerFrame1 = makeBag(1, true, 6)
ContainerFrame2 = makeBag(2, false, 3)
local a,b,c,d,e,f
-- Lua 5.1/5.3 compatible multiple-return assignment without 'and/or' truncation.
a,b,c,d,e,f = (table.unpack or unpack)(ContainerFrame1.buttons)
local g,h,j = (table.unpack or unpack)(ContainerFrame2.buttons)
local frost = {{ScaleName="Frost", LocalizedScaleName="Frost"}}
local two = {{ScaleName="Frost", LocalizedScaleName="Frost"},{ScaleName="Arcane",LocalizedScaleName="Arcane"}}
local function set(bag, slot, link) links[bag .. ":" .. slot] = link end
local function shown(button) return displays[button] and displays[button].shown end
local function fire(event) assert(events[event]); scripts.OnEvent(events[event], event) end
local function refresh() hooks[PawnBags].RefreshAll(); flush() end
upgrades.good, upgrades.multi = frost, two
upgrades.high = frost
eligibility.high = false
set(0,1,"good")
set(0,2,"good") -- identical link must use cache
set(0,3,"high")
set(1,1,"multi")
set(1,2,"ilevel") -- eligible but no scale-specific changes
assert(loadfile("PawnSpecIcons.lua"))("PawnSpecIcons", addon)
assert(loadfile("Icons.lua"))("PawnSpecIcons", addon)
assert(loadfile("Bags.lua"))("PawnSpecIcons", addon)
fire("PLAYER_LOGIN"); flush()
assert(shown(a) and shown(b) and shown(g))
assert(not shown(c) and not shown(h))
assert(upgradeCalls.good == 1 and not upgradeCalls.high)
assert(displays[g].regions[2].texture:find("MagicalSentry",1,true))
assert(displays[g].regions[5].texture:find("FrostBolt",1,true))
assert(displays[g].regions[1].width == 17 and displays[g].regions[2].width == 15)
assert(displays[g].regions[4].point[4] == 19)
-- Existing markers must not vanish when Pawn invalidates scores or returns pending.
local oldUpdates = displays[g].regions[2].textureUpdates
eligibility.multi = "pending"
hooks[PawnBags].RefreshAll()
assert(shown(g))
flush(1)
assert(shown(g))
hooks[PawnBags].RefreshAll()
flush(1)
assert(shown(g))
eligibility.multi = true
flush()
assert(shown(g))
assert(displays[g].regions[2].textureUpdates == oldUpdates)
-- A pending replacement must never inherit the previous item's markers.
eligibility.replacement = "pending"
set(1,1,"replacement")
fire("BAG_UPDATE_DELAYED"); flush(1)
assert(not shown(g))
eligibility.replacement = false
set(1,1,"multi")
fire("BAG_UPDATE_DELAYED"); flush()
assert(shown(g))
-- A refresh with no answer forever must not keep a stale indicator forever.
eligibility.multi = "pending"
hooks[PawnBags].RefreshAll(); flush(1)
assert(shown(g))
now = now + 9
flush(3)
assert(not shown(g))
eligibility.multi = true
fire("BAG_UPDATE_DELAYED"); flush()
assert(shown(g))
-- A third marker occupies the top-right instead of shrinking the bottom pair.
upgrades.multi[3] = {ScaleName="Fire",LocalizedScaleName="Fire"}
refresh()
assert(displays[g].regions[7].point[1] == "TOPRIGHT")
assert(displays[g].regions[7].width == 17)
upgrades.multi[3] = nil
refresh()
assert(not displays[g].regions[7].shown)
-- Resizing and per-character settings trigger a layout refresh.
g.width, g.height = 30, 30
fire("BAG_UPDATE_DELAYED"); flush()
assert(displays[g].regions[1].width == 13)
g.width, g.height = 37, 37
addon.Command("size 35"); flush()
assert(displays[g].regions[1].width == 12)
addon.Command("size 46"); flush()
assert(displays[g].regions[1].width == 17)
local goodCallsBeforeMove = upgradeCalls.good
set(0,1,nil); set(0,3,"good")
fire("BAG_UPDATE_DELAYED"); flush()
assert(not shown(a) and shown(c) and upgradeCalls.good == goodCallsBeforeMove)
-- same link, different Pawn results: refresh invalidates cache
upgrades.good = nil
hooks[PawnBags].RefreshAll()
assert(shown(b) and shown(c))
flush()
assert(not shown(b) and not shown(c) and upgradeCalls.good == goodCallsBeforeMove + 1)
-- Many pending links must not starve a later valid link
for i=1,5 do set(0,i,"aaa" .. i); eligibility["aaa" .. i] = "pending" end
set(0,6,"zzz"); upgrades.zzz = frost
fire("BAG_UPDATE_DELAYED"); flush(1)
hooks[PawnBags].RefreshAll(); flush(1)
hooks[PawnBags].RefreshAll(); flush(1)
assert(shown(f))
for i=1,5 do eligibility["aaa" .. i] = false end
flush()
-- item info is delayed; it resolves without manual refresh
set(1,3,"uncached"); fire("BAG_UPDATE_DELAYED"); flush(1)
assert(not shown(j))
set(1,3,"zzz"); flush()
assert(shown(j))
-- bag and advisor state
ContainerFrame2.shown = false; ContainerFrame2.OnHide(); flush()
assert(not shown(g) and not shown(j))
ContainerFrame2.shown = true; ContainerFrame2.OnShow(); flush()
assert(shown(g) and shown(j))
advisor = false; refresh(); assert(not shown(g) and not shown(f))
advisor = true; refresh(); assert(shown(g) and shown(f))
PawnIsAThirdPartyBagRegistered = true; refresh(); assert(not shown(g))
PawnIsAThirdPartyBagRegistered = false; refresh(); assert(shown(g))
-- combat must not create or leave outdated overlays
combat = true; fire("PLAYER_REGEN_DISABLED")
assert(not shown(g)); fire("BAG_UPDATE_DELAYED"); flush(); assert(not shown(g))
combat = false; fire("PLAYER_REGEN_ENABLED"); flush(); assert(shown(g))
-- turning the companion off leaves Pawn alone
addon.Command("off"); flush(); assert(not shown(g))
addon.Command("on"); flush(); assert(shown(g))
print("PawnSpecIcons bag lifecycle tests passed")
