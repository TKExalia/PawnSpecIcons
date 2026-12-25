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
    function w:IsShown() return self.shown end
    function w:SetAtlas(atlas) self.atlas=atlas end
    function w:GetAtlas() return self.atlas end
    function w:GetWidth() return self.width or 0 end
    function w:GetHeight() return self.height or 0 end
    function w:SetTexture(t) self.texture = t; self.textureUpdates = (self.textureUpdates or 0) + 1 end
    function w:SetText(t) self.text = t end
    function w:GetFont() return "font" end
    function w:SetSize(width,height) self.width,self.height=width,height end
    function w:SetPoint(...) self.point={...} end
    function w:ClearAllPoints() self.point=nil;self.allPoints=nil end
    function w:SetAllPoints(target) self.allPoints=target end
    for _, name in ipairs({"SetColorTexture","SetTexCoord","SetFont","SetTextColor","SetFrameLevel","EnableMouse"}) do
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
C_Timer = {After = function(delay, callback)
    timers[#timers + 1] = {at=now+math.max(delay,1/60), callback=callback}
end}
local function flush(max)
    local count = 0
    while #timers > 0 and count < (max or 100) do
        local first=1
        for i=2,#timers do if timers[i].at < timers[first].at then first=i end end
        local timer = table.remove(timers, first)
        now=math.max(now,timer.at)
        timer.callback()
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
-- Companion-only results receive an independent stock-looking up arrow.
-- Native arrows remain unmodified, including when results are cached/pending.
local evaluate=addon.Evaluate
local mode="cross"
function addon.Evaluate(link)
    if link=="cross" then
        if mode=="pending" then return nil end
        if mode=="no" then return {} end
        return {{name="Frost",label="Frost",crossWeapon=true},companionArrow=mode=="cross"}
    end
    return evaluate(link)
end
local native=widget()
native:SetAtlas("bags-greenarrow")
native:SetSize(18,18)
native:Hide()
a.UpgradeIcon=native
set(0,1,"cross");fire("BAG_UPDATE_DELAYED");flush()
assert(shown(a))
local function arrowFor(button)
    for _, region in ipairs(displays[button].regions) do
        if region.atlas=="bags-greenarrow" then return region end
    end
end
local arrow=assert(arrowFor(a))
assert(arrow.shown and arrow.allPoints==native and not native.shown)
-- A native arrow becoming visible suppresses the independent one without
-- modifying native state; cache-hit refreshes must still update visibility.
native:Show()
fire("BAG_UPDATE_DELAYED");flush()
assert(not arrow.shown and native.shown)
native:Hide()
fire("BAG_UPDATE_DELAYED");flush()
assert(arrow.shown and not native.shown and arrowFor(a)==arrow)
mode="pending";hooks[PawnBags].RefreshAll();flush(1)
assert(shown(a) and arrow.shown)
native:Show();flush(1)
assert(not arrow.shown and native.shown)
mode="native";flush()
assert(shown(a) and not arrow.shown and native.shown)
native:Hide();mode="cross";refresh()
assert(arrow.shown and shown(a))
-- Standalone fallback for stock-style bags without the native texture field.
set(0,2,"cross");fire("BAG_UPDATE_DELAYED");flush()
local fallback=assert(arrowFor(b))
assert(fallback.shown and fallback.point[1]=="TOPLEFT")
mode="no";refresh();assert(not shown(a) and not shown(b))
mode="cross";refresh();assert(shown(a) and arrow.shown)
set(0,1,nil);fire("BAG_UPDATE_DELAYED");flush();assert(not shown(a))
addon.Command("off");flush();assert(not shown(b))
addon.Command("on");flush();assert(shown(b))
-- Reverse set comparisons have cross-slot dependencies. A bag update
-- invalidates both confirmed positive and negative pair results for a
-- stationary item, without globally invalidating native Pawn results.
local previousEvaluate=addon.Evaluate
local partnerPresent=false
local pairCalls=0
function addon.Evaluate(link)
    if link=="pairMain" then
        pairCalls=pairCalls+1
        if partnerPresent then return {{name="Restoration",label="Restoration"},bagDependent=true,companionArrow=true} end
        return {bagDependent=true}
    end
    return previousEvaluate(link)
end
set(0,1,"pairMain")
fire("BAG_UPDATE_DELAYED");flush();assert(not shown(a))
local prior=pairCalls
partnerPresent=true
set(0,4,"shield")
fire("BAG_UPDATE_DELAYED");flush()
assert(shown(a) and arrowFor(a).shown and pairCalls==prior+1)
partnerPresent=false
set(0,4,nil)
fire("BAG_UPDATE_DELAYED");flush();assert(not shown(a))
partnerPresent=true
fire("ITEM_DATA_LOAD_RESULT");flush();assert(shown(a))
-- EllesmereUI registers a public paint callback; its secure buttons are
-- not Blizzard frame buttons, and the renderer must parent to the text host.
local painter
EUI_Bags = {RegisterItemOverlayIcon = function(name, fn)
    assert(name == "PawnSpecIcons")
    painter = fn
end}
PawnIsAThirdPartyBagRegistered = true
fire("ADDON_LOADED")
assert(painter and addon.GetBagCompatibility():find("EllesmereUI",1,true))
local eui = widget()
function eui:IsVisible() return self.shown end
function eui:GetFrameLevel() return 1 end
eui:SetSize(250,40) -- list row is wider than icon
local host = widget()
function host:IsVisible() return self.shown and eui.shown end
function host:GetFrameLevel() return 2 end
host:SetSize(40,40)
eui._textOverlay = host
set(0,1,"cross")
local data={bag=0,slot=1,itemLink="cross"}
painter(eui,data)
data.bag=99;data.itemLink="reusedTable"
flush()
assert(not shown(a)) -- default bags suppressed when replacement registered
assert(displays[host] and displays[host].shown and displays[host].allPoints == host)
local marks=displays[host].regions
local marker
for _, region in ipairs(marks) do
    if region.point and region.point[1]=="TOPLEFT" then marker=region end
end
assert(marker and marker.width==18) -- host, not list row
local euiArrow=assert(arrowFor(host))
assert(euiArrow.point[1]=="BOTTOMRIGHT")
-- A recycled slot must not display an old result, even before repaint.
set(0,1,"other")
fire("BAG_UPDATE_DELAYED");flush()
assert(not shown(host))
painter(eui,{bag=0,slot=1,itemLink="other"});flush();assert(not shown(host))
set(0,1,"cross");painter(eui,{bag=0,slot=1,itemLink="cross"});flush();assert(shown(host))
painter(eui,{bag=0,slot=0});flush();assert(not shown(host))
painter(eui,{bag=0,slot=1,itemLink="cross"});flush();assert(shown(host))
painter(eui,{bag=6,slot=1,itemLink="cross"});flush();assert(not shown(host))
painter(eui,{bag=0,slot=1,itemLink="cross"});flush();assert(shown(host))
addon.Command("off");flush();assert(not shown(host))
addon.Command("on");flush();assert(shown(host))
eui.shown=false;fire("BAG_UPDATE_DELAYED");flush();assert(not shown(host))
-- Cold bag: ready work continues at frame rate, not every 120 ms.
PawnIsAThirdPartyBagRegistered=false
ContainerFrame1.shown=false; ContainerFrame2.shown=false
ContainerFrame3=makeBag(3,false,40); NUM_CONTAINER_FRAMES=3
for i=1,40 do set(2,i,string.format("speed%02d",i)); upgrades[string.format("speed%02d",i)]=frost end
local start=now
fire("BAG_UPDATE_DELAYED"); flush(1)
assert(shown(ContainerFrame3.buttons[1]) and not shown(ContainerFrame3.buttons[40]))
flush()
assert(shown(ContainerFrame3.buttons[40]) and now-start<0.2)
for i=1,40 do assert(eligibleCalls[string.format("speed%02d",i)]==1) end
-- Profiler budget stops expensive scanning even before the hard cap.
local elapsed=0
debugprofilestop=function() elapsed=elapsed+1.6;return elapsed end
hooks[PawnBags].RefreshAll();flush(1)
local total=0
for i=1,40 do total=total+eligibleCalls[string.format("speed%02d",i)] end
assert(total==42)
flush();debugprofilestop=nil
-- Unresolved items wait for a slow retry; fresh items preempt that timer.
eligibility.waiting="pending";set(2,1,"waiting")
fire("BAG_UPDATE_DELAYED");flush(1)
local waitCalls=eligibleCalls.waiting
local promptStart=now
set(2,40,"new-ready");upgrades["new-ready"]=frost
ContainerFrame3.OnShow();flush(1)
assert(shown(ContainerFrame3.buttons[40]) and now-promptStart<0.12)
assert(eligibleCalls.waiting==waitCalls)
eligibility.waiting=true;upgrades.waiting=frost
flush();assert(shown(ContainerFrame3.buttons[1]))
-- On the verified stock Pawn version, do not consume its predicate budget.
addon.Evaluate=evaluate
C_AddOns={GetAddOnMetadata=function(name,key) assert(name=="Pawn" and key=="Version");return "2.14.12" end}
ContainerFrame3.shown=false; ContainerFrame1.shown=true
for i=1,6 do set(0,i,nil) end
set(0,1,"native-good");upgrades["native-good"]=frost
set(0,2,"native-bad");upgrades["native-bad"]=frost
set(0,3,"native-good") -- duplicate ready result should rescue a pending slot
set(0,4,"native-pending");upgrades["native-pending"]=frost
for _,button in ipairs({a,b,c,d}) do button.UpgradeIcon=widget() end
a.PawnLastCheckedItemLink="old-item"; a.PawnLastCheckedRefresh=1
b.PawnLastCheckedItemLink="native-bad";b.PawnLastCheckedRefresh=2;b.UpgradeIcon:Hide()
c.PawnLastCheckedItemLink="native-good";c.PawnLastCheckedRefresh=2
d.PawnLastCheckedItemLink="native-pending";d.PawnLastCheckedRefresh=nil
fire("BAG_UPDATE_DELAYED");flush(1)
assert(shown(a) and not shown(b) and shown(c) and not shown(d))
assert(not eligibleCalls["native-good"] and not eligibleCalls["native-bad"] and not eligibleCalls["native-pending"])
d.PawnLastCheckedRefresh=2;flush()
assert(shown(d) and not eligibleCalls["native-pending"])
-- Unknown version uses public API again; missing native icon does too.
C_AddOns.GetAddOnMetadata=function()return "unknown" end
refresh()
assert(eligibleCalls["native-good"]==1)
C_AddOns.GetAddOnMetadata=function()return "2.14.12" end
a.UpgradeIcon=nil;c.UpgradeIcon=nil
refresh()
assert(eligibleCalls["native-good"]==2)
print("PawnSpecIcons bag lifecycle, scheduling, native arrow reuse, cross-slot dependency and EllesmereUI tests passed")
