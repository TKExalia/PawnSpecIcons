local addon = {}
local timers, globalHooks, eventHandlers, overlays = {}, {}, {}, {}
local settings = {crossWeapons=true}
local ready, combat = true, false
PawnCommon = {ShowQuestUpgradeAdvisor=true}
function addon.GetSettings() return settings end
function addon.IsReady() return ready end
function addon.BuildMarkers(upgrades) return {{texture="resto"}} end
local decisions = {staff={{label="Restoration",percent=0.25,crossWeapon=true},companionArrow=true}, weak={}, pending=false}
function addon.GetCrossWeaponUpgrades(link)
    return decisions[link] or nil
end
function addon.Evaluate(link)
    if link=="armor" then return {{label="Restoration",percent=0.1}} end
    if not settings.crossWeapons then return {} end
    return addon.GetCrossWeaponUpgrades(link)
end
local function widget()
    local w = {shown=true}
    function w:SetAllPoints(icon) self:SetSize(icon:GetWidth(),icon:GetHeight()) end
    function w:Show() self.shown=true end
    function w:Hide() self.shown=false end
    function w:IsShown() return self.shown end
    function w:IsVisible() return self.shown end
    function w:GetWidth() return self.width or 37 end
    function w:GetHeight() return self.height or 37 end
    function w:SetSize(x,y) self.width,self.height=x,y end
    function w:SetTexture(t) self.texture=t end
    function w:SetAtlas(t) self.atlas=t end
    function w:SetText(t) self.text=t end
    for _, name in ipairs({"SetPoint","ClearAllPoints","SetFrameLevel","EnableMouse","SetColorTexture"}) do w[name]=function() end end
    return w
end
function CreateFrame(kind,name,parent)
    local f=widget()
    if parent then
        overlays[parent]=f
        function f:CreateTexture() return widget() end
        f.CreateFontString=f.CreateTexture
    else
        function f:RegisterEvent(event) eventHandlers[event]=self end
        function f:SetScript(_,cb) self.onEvent=cb end
    end
    return f
end
function hooksecurefunc(target, method, callback)
    if type(target)=="string" then globalHooks[target]=method else target[method.."Hook"]=callback end
end
function InCombatLockdown() return combat end
function IsLoggedIn() return false end
C_Timer={After=function(_,cb) timers[#timers+1]=cb end}
local function flush(n)
    local count=0
    while #timers>0 and count<(n or 100) do
        table.remove(timers,1)(); count=count+1
    end
end
function QuestInfo_Display() end
function QuestInfo_ShowRewards() end
local rewards=widget()
QuestInfoFrame={rewardsFrame=rewards,questLog=false}
local buttons={widget(),widget(),widget()}
for i,b in ipairs(buttons) do
    b.Icon=widget()
    function b:GetName() return "Reward"..i end
    function b:GetFrameLevel() return 1 end
end
function QuestInfo_GetRewardButton(frame,i) assert(frame==rewards); return buttons[i] end
local choices, fixed = {"staff","weak"}, {"weak"}
function GetNumQuestChoices() return #choices end
function GetNumQuestRewards() return #fixed end
function GetQuestItemLink(kind,i) return (kind=="choice" and choices or fixed)[i] end
function GetNumQuestLogChoices() return 1 end
function GetNumQuestLogRewards() return 1 end
function GetQuestLogItemLink(kind) return kind=="reward" and "staff" or "weak" end
GameTooltip=widget()
function GameTooltip:HookScript(_,cb) self.cleared=cb end
function GameTooltip:SetQuestItem() end
function GameTooltip:SetQuestLogItem() end
function GameTooltip:GetItem() return "Reward",self.link end
function GameTooltip:AddLine(line) self.lines[#self.lines+1]=line end
GameTooltip.lines={}
assert(loadfile("QuestRewards.lua"))("PawnSpecIcons",addon)
local function event(name) local f=eventHandlers[name]; f.onEvent(f,name) end
event("PLAYER_LOGIN")
local function show() globalHooks.QuestInfo_Display({elements={QuestInfo_ShowRewards}}); flush() end
local function shown(i) return overlays[buttons[i]] and overlays[buttons[i]].shown end
show()
assert(shown(1) and not shown(2) and not shown(3))
assert(overlays[buttons[1]].arrow.atlas=="bags-greenarrow" and overlays[buttons[1]].arrow.shown)
GameTooltip.link="staff"
GameTooltip:SetQuestItemHook("choice",1)
assert(#GameTooltip.lines==1 and GameTooltip.lines[1]:find("+25.0%",1,true))
GameTooltip:SetQuestItemHook("choice",1); assert(#GameTooltip.lines==1)
GameTooltip.cleared(); GameTooltip.lines={}
GameTooltip.link="weak"
GameTooltip:SetQuestItemHook("choice",2); assert(#GameTooltip.lines==0)
-- Change the quest, reusing button 1; old markers must clear.
choices={"weak","pending"}; show()
assert(not shown(1) and not shown(2))
decisions.pending=decisions.staff
addon.RefreshQuestRewards(); flush()
assert(shown(2))
-- Fixed rewards are located after choices, including quest log.
QuestInfoFrame.questLog=true
show()
assert(not shown(1) and shown(2))
settings.crossWeapons=false; addon.RefreshQuestRewards(); flush(); assert(not shown(2))
settings.crossWeapons=true; addon.RefreshQuestRewards(); flush(); assert(shown(2))
PawnCommon.ShowQuestUpgradeAdvisor=false; addon.RefreshQuestRewards(); assert(not shown(2))
PawnCommon.ShowQuestUpgradeAdvisor=true; addon.RefreshQuestRewards(); flush(); assert(shown(2))
event("QUEST_FINISHED"); assert(not shown(2))
addon.RefreshQuestRewards(); flush(); assert(not shown(2))
show(); assert(shown(2))
globalHooks.QuestInfo_Display({elements={}}); flush(); assert(not shown(2))
-- Turn-in event without the template hook, with reward counts and buttons
-- populated late. Normal upgrades still display with crossWeapons disabled.
QuestInfoFrame.questLog=false
settings.crossWeapons=false
choices={};fixed={}
event("QUEST_COMPLETE");flush(1)
choices={"armor","staff"}
buttons[1].shown=false
flush(1);assert(not shown(1))
buttons[1].shown=true
flush()
assert(shown(1) and not shown(2))
assert(not overlays[buttons[1]].arrow.shown)
settings.crossWeapons=true;addon.RefreshQuestRewards();flush()
assert(shown(1) and shown(2) and overlays[buttons[2]].arrow.shown)
event("QUEST_FINISHED");assert(not shown(1) and not shown(2))
print("PawnSpecIcons quest reward tests passed")

-- Journal uses the same renderer but owns its rows independently.
assert(loadfile("Journal.lua"))("PawnSpecIcons",addon)
event("PLAYER_LOGIN"); flush() -- optional addon absent
local scroll, rows, row = widget(), widget(), widget()
function rows:HookScript(name, callback) self[name]=callback end
scroll.HookScript=rows.HookScript
function rows:GetParent() return scroll end
function rows:GetChildren() return row end
function rows:SetHeight() end
function scroll:GetVerticalScroll() return 0 end
function scroll:GetTop() return 100 end
function scroll:GetBottom() return 0 end
function row:GetTop() return self.top or 90 end
function row:GetBottom() return self:GetTop()-40 end
function row:GetFrameLevel() return 2 end
row.icon=widget()
row.icon:SetSize(38,38)
row.item={1}
local questScroll, details = widget(), widget()
questScroll.HookScript=scroll.HookScript
questScroll.GetVerticalScroll=scroll.GetVerticalScroll
questScroll.GetTop,questScroll.GetBottom=scroll.GetTop,scroll.GetBottom
details.shown=false
details.HookScript,details.SetHeight=rows.HookScript,rows.SetHeight
function details:GetParent() return questScroll end
local function questButton(id)
    local b=widget()
    b.item={id}
    b.icon=widget()
    b.icon:SetSize(34,34)
    b.GetTop,b.GetBottom,b.GetFrameLevel=row.GetTop,row.GetBottom,row.GetFrameLevel
    return b
end
local choice,guard,required,step=questButton(1),questButton(280696),questButton(1),questButton(1)
function details:GetChildren() return choice,guard,required,step end
ForeverDungeonJournalFrame={lootContent=rows,questDetailContent=details,
    questAdditionalRewardButtons={guard},questRequiredItemButton=required,questStepItemButtons={step}}
local links = {"armor","staff","weak"}
C_Item={GetItemInfo=function(id) return "item", links[id] end}
PawnCommon.ShowQuestUpgradeAdvisor=false
function GameTooltip:SetHyperlink() end
function GameTooltip:GetOwner() return self.owner end
function GameTooltip:NumLines() return 1 + #self.lines end
local handler=eventHandlers.ADDON_LOADED
handler.onEvent(handler,"ADDON_LOADED","ForeverDungeonJournal");flush()
local overlay=assert(overlays[row])
assert(overlay.shown and overlay.arrow.shown)
GameTooltip:SetHyperlinkHook("item:1")
assert(#GameTooltip.lines==0)
GameTooltip.owner=row
GameTooltip:SetHyperlinkHook("item:2")
assert(#GameTooltip.lines==0)
GameTooltip:SetHyperlinkHook("|Hitem:1:0|h[Gloves]|h")
GameTooltip:SetHyperlinkHook("item:1")
assert(#GameTooltip.lines==1 and GameTooltip.lines[1]:find("upgrade +10.0%",1,true))
GameTooltip.cleared();GameTooltip.lines={};GameTooltip.owner=nil
-- Equal-height rebuilds must never blank a marker between frames.
local hides = 0
function overlay:Hide() hides=hides+1; self.shown=false end
for i=1,3 do
    row.item={1}
    rows.SetHeightHook()
    assert(overlay.shown, "same item blinked during rebuild")
    flush()
end
links[1]=nil
addon.RefreshJournal();flush(1)
assert(overlay.shown and hides==0)
links[1]="armor";flush()
assert(overlay.shown and hides==0)
row.item={4}
rows.SetHeightHook();assert(not overlay.shown);flush(1)
GameTooltip.owner=row;GameTooltip.link="item:4"
links[4]="staff"
row.icon:SetSize(22,22)
flush()
assert(overlay.shown and overlay.arrow.shown and overlay.arrow.width==9)
assert(#GameTooltip.lines==1 and GameTooltip.lines[1]:find("weapon set upgrade +25.0%",1,true))
GameTooltip.cleared();GameTooltip.lines={};GameTooltip.owner=nil
settings.crossWeapons=false;addon.RefreshJournal();flush();assert(not overlay.shown)
settings.crossWeapons=true
row.item={3};rows.SetHeightHook();flush();assert(not overlay.shown)
row.item={1,ownTip=true};rows.SetHeightHook();flush();assert(not overlay.shown)
row.item={1};row.top=170;scroll.OnVerticalScroll();flush();assert(not overlay.shown)
row.top=80;scroll.OnVerticalScroll();flush();assert(overlay.shown)
-- Band of Crimson Light: an enchanted copy in either finger slot blocks
-- the journal recommendation, but ordinary duplicate rings remain valid.
local worn = 11
function GetInventoryItemLink(unit, slot)
    if slot == worn then return "|Hitem:274295:123|h[Band]|h" end
end
ITEM_UNIQUE_EQUIPPABLE="Unique-Equipped"
local restriction = ITEM_UNIQUE_EQUIPPABLE
C_TooltipInfo={GetHyperlink=function()
    return {lines={{leftText="Band"}, {leftText=restriction}}}
end}
links[274295]="armor"
row.item={274295}
rows.SetHeightHook();flush();assert(not overlay.shown, "already wearing unique ring")
GameTooltip.owner=row
GameTooltip:SetHyperlinkHook("item:274295")
assert(#GameTooltip.lines==0)
GameTooltip.owner=nil
worn=nil;addon.RefreshJournal();flush();assert(overlay.shown)
worn=12;addon.RefreshJournal();flush();assert(not overlay.shown)
restriction="Unique-Equipped: Group (2)"
addon.RefreshJournal();flush();assert(overlay.shown)
function GetInventoryItemID(_, slot) if slot==12 then return 274295 end end
C_TooltipInfo=nil
local create=CreateFrame
function CreateFrame(kind,name,parent,template)
    if name~="PawnSpecIconsJournalScan" then return create(kind,name,parent,template) end
    local tip=widget()
    function tip:SetOwner() end
    function tip:ClearLines() end
    function tip:SetHyperlink() end
    function tip:NumLines() return 1 end
    PawnSpecIconsJournalScanTextLeft1={GetText=function() return restriction end}
    return tip
end
restriction="|cffffffffUnique-Equipped|r"
addon.RefreshJournal();flush();assert(not overlay.shown)
restriction="Finger"
addon.RefreshJournal();flush();assert(overlay.shown)
settings.journalDisabled=true;addon.RefreshJournal();assert(not overlay.shown)
settings.journalDisabled=false;addon.RefreshJournal();flush();assert(overlay.shown)
combat=true;event("PLAYER_REGEN_DISABLED");assert(not overlay.shown)
combat=false;addon.RefreshJournal();flush();assert(overlay.shown)
rows.shown=false;rows.OnHide();assert(not overlay.shown)
-- The Quests tab owns a separate scroll frame and includes "also receive" rewards.
details.shown=true
assert(details.OnShow, "journal quest panel was not attached")
details.OnShow();flush(1)
assert(overlays[choice].arrow.shown and not overlays[guard])
assert(not overlays[required] and not overlays[step])
links[280696]="armor";flush()
assert(overlays[guard].shown and overlays[guard].arrow.shown)
GameTooltip.owner=guard
GameTooltip:SetHyperlinkHook("item:280696")
assert(#GameTooltip.lines==1)
guard.top=170;questScroll.OnVerticalScroll();flush();assert(not overlays[guard].shown)
guard.top=80;questScroll.OnVerticalScroll();flush();assert(overlays[guard].shown)
choice.item={1,page=true};details.SetHeightHook();assert(not overlays[choice].shown)
flush();assert(not overlays[choice].shown and overlays[guard].shown)
details.shown=false;details.OnHide();assert(not overlays[guard].shown)
rows.shown=true;rows.OnShow();flush();assert(overlay.shown)
print("PawnSpecIcons journal tests passed")
