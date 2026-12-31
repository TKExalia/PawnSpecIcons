local _, addon = ...
local prefix = "Interface\\Icons\\"
-- Classic talent-tree art; IDs are Pawn's class ID and one-based spec index.
local specs = {
    [1] = {{"Arms", "Ability_Warrior_SavageBlow"}, {"Fury", "Ability_Warrior_InnerRage"}, {"Protection", "INV_Shield_06"}},
    [2] = {{"Holy", "Spell_Holy_HolyBolt"}, {"Protection", "Spell_Holy_DevotionAura"}, {"Retribution", "Spell_Holy_AuraOfLight"}},
    [3] = {{"Beast Mastery", "Ability_Hunter_BeastTaming"}, {"Marksmanship", "Ability_Marksmanship"}, {"Survival", "Ability_Hunter_SwiftStrike"}},
    [4] = {{"Assassination", "Ability_Rogue_Eviscerate"}, {"Combat", "Ability_BackStab"}, {"Subtlety", "Ability_Stealth"}},
    [5] = {{"Discipline", "Spell_Holy_WordFortitude"}, {"Holy", "Spell_Holy_HolyBolt"}, {"Shadow", "Spell_Shadow_ShadowWordPain"}},
    [7] = {{"Elemental", "Spell_Nature_Lightning"}, {"Enhancement", "Spell_Nature_LightningShield"}, {"Restoration", "Spell_Nature_MagicImmunity"}},
    [8] = {{"Arcane", "Spell_Holy_MagicalSentry"}, {"Fire", "Spell_Fire_FireBolt02"}, {"Frost", "Spell_Frost_FrostBolt02"}},
    [9] = {{"Affliction", "Spell_Shadow_DeathCoil"}, {"Demonology", "Spell_Shadow_SummonVoidWalker"}, {"Destruction", "Spell_Shadow_RainOfFire"}},
    [11] = {{"Balance", "Spell_Nature_StarFall"}, {"Feral", "Ability_Racial_BearForm"}, {"Restoration", "Spell_Nature_HealingTouch"}},
}
local aliases = {}
for _, entries in pairs(specs) do
    for _, spec in ipairs(entries) do
        local key = spec[1]:lower():gsub("%s+", "")
        local texture = prefix .. spec[2]
        if aliases[key] == nil then
            aliases[key] = texture
        elseif aliases[key] ~= texture then
            aliases[key] = false
        end
    end
end
-- For names shared by different classes, resolve against the active class.
function addon.FindIconAlias(name, classID)
    local key = name:lower():gsub("%s+", "")
    for _, spec in ipairs(specs[classID] or {}) do
        if key == spec[1]:lower():gsub("%s+", "") then return prefix .. spec[2] end
    end
    return aliases[key]
end

function addon.GetSettings()
    if type(PawnSpecIconsDB) ~= "table" then PawnSpecIconsDB = {} end
    if type(PawnSpecIconsDB.scales) ~= "table" then PawnSpecIconsDB.scales = {} end
    if type(PawnSpecIconsDB.weaponStyles) ~= "table" then PawnSpecIconsDB.weaponStyles = {} end
    local size = tonumber(PawnSpecIconsDB.size)
    if not size or size < 30 or size > 48 then size = 46 end
    PawnSpecIconsDB.size = size
    if type(PawnSpecIconsDB.crossWeapons) ~= "boolean" then PawnSpecIconsDB.crossWeapons = true end
    return PawnSpecIconsDB
end

local function abbreviation(label)
    local initials = {}
    for word in label:gmatch("[%w]+") do
        initials[#initials + 1] = word:sub(1, 1):upper()
        if #initials == 3 then break end
    end
    if #initials == 1 then return label:match("[%w]+"):sub(1, 3):upper() end
    if #initials == 0 then return "?" end
    return table.concat(initials)
end

local function currentClass()
    if type(UnitClass) == "function" then
        local _, _, classID = UnitClass("player")
        return classID
    end
end

-- Imported/custom Paladin scales sometimes lack Pawn's stock handedness
-- preferences. Mirror the stock Holy/Prot (1H) and Ret (2H) defaults when
-- the spec is known unambiguously. Other classes keep Pawn's policy.
local paladinSpecs = {holy=1, protection=2, prot=2, retribution=3, ret=3}
function addon.GetWeaponStyle(name, label)
    local explicit = addon.GetSettings().weaponStyles[name]
    if explicit == "1h" or explicit == "2h" or explicit == "pawn" then return explicit end
    local metadata = PawnCommon and PawnCommon.Scales and PawnCommon.Scales[name]
    local classID = metadata and metadata.ClassID or currentClass()
    if classID ~= 2 then return "pawn" end
    local specID = metadata and metadata.ClassID == 2 and metadata.SpecID
    if not specID then
        for word in ((label or "") .. " " .. name):lower():gmatch("[%w]+") do
            local found = paladinSpecs[word]
            if found then
                if specID and specID ~= found then return "pawn" end
                specID = found
            end
        end
    end
    if specID == 1 or specID == 2 then return "1h" end
    if specID == 3 then return "2h" end
    return "pawn"
end

function addon.AllowsWeaponSet(name, label, weaponSet)
    local style = addon.GetWeaponStyle(name, label)
    if (style == "1h" and weaponSet == 2) or (style == "2h" and weaponSet == 1) then
        return false
    end
    -- Companion policies may further restrict but never override an
    -- explicit exclusion in the installed Pawn scale.
    return PawnGetShowUpgradesForWeapons(name, weaponSet)
end

local function inferSpec(label, classID)
    local found
    local words = " " .. label:lower():gsub("[^%w]+", " ") .. " "
    for _, spec in ipairs(specs[classID] or {}) do
        if words:find(" " .. spec[1]:lower() .. " ", 1, true) then
            if found then return nil end
            found = prefix .. spec[2]
        end
    end
    return found
end

function addon.DescribeScale(upgrade)
    local settings = addon.GetSettings()
    local custom = settings.scales[upgrade.name]
    if type(custom) == "table" then
        if type(custom.label) == "string" and #custom.label > 0 then return {label = custom.label} end
        if type(custom.texture) == "string" or type(custom.texture) == "number" then return {texture = custom.texture} end
    end
    -- Read Pawn metadata without mutating its saved variables.
    local scale = PawnCommon and PawnCommon.Scales and PawnCommon.Scales[upgrade.name]
    if scale then
        local spec = specs[scale.ClassID] and specs[scale.ClassID][scale.SpecID]
        if scale.IconTexturePath and scale.IconTexturePath ~= "" then return {texture = scale.IconTexturePath} end
        if spec then return {texture = prefix .. spec[2]} end
    end
    local texture = inferSpec(upgrade.label or upgrade.name, currentClass())
    if texture then return {texture = texture} end
    return {label = abbreviation(upgrade.label or upgrade.name)}
end

-- Keep ordering deterministic even if Pawn supplies results in a different order.
-- At most three visible markers: use a compact overflow count rather than
-- obscuring the entire item icon when many custom scales are enabled.
function addon.BuildMarkers(upgrades)
    local sorted = {}
    for i, upgrade in ipairs(upgrades) do sorted[i] = upgrade end
    table.sort(sorted, function(a,b) return a.name < b.name end)
    local markers = {}
    for i = 1, math.min(#sorted, 3) do
        if i == 3 and #sorted > 3 then
            markers[i] = {label = "+" .. (#sorted - 2)}
        else
            markers[i] = addon.DescribeScale(sorted[i])
        end
    end
    return markers
end

function addon.GetScales()
    local result = {}
    if not addon.IsReady() or type(PawnGetAllScalesEx) ~= "function" then return result end
    for _, scale in ipairs(PawnGetAllScalesEx() or {}) do
        if scale.IsVisible then
            result[#result + 1] = {name = scale.Name, label = scale.LocalizedName or scale.Name}
        end
    end
    table.sort(result, function(a,b) return a.name < b.name end)
    return result
end

local function message(text) print("|cff66ccffPawnSpecIcons:|r " .. text) end

function addon.Command(input)
    local command, rest = input:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    local settings = addon.GetSettings()
    if command == "on" or command == "off" then
        settings.disabled = command == "off"
        addon.Invalidate()
        message(settings.disabled and "disabled" or "enabled")
    elseif command == "journal" then
        if rest == "on" or rest == "off" then
            settings.journalDisabled = rest == "off"
            if addon.RefreshJournal then addon.RefreshJournal() end
        end
        message("Journal markers: " .. (settings.journalDisabled and "off" or "on") .. ". Use /psi journal on or off.")
    elseif command == "weapons" then
        if rest ~= "on" and rest ~= "off" then
            message("Cross-weapon comparison: " .. (settings.crossWeapons and "on" or "off") .. ". Use /psi weapons on or off."); return
        end
        settings.crossWeapons = rest == "on"
        addon.Invalidate()
        addon.NotifyCrossWeaponChange()
        message("Cross-weapon comparison: " .. rest)
    elseif command == "weaponstyle" then
        local number, value = rest:match("^(%d+)%s*(.-)$")
        local scale = number and addon.GetScales()[tonumber(number)]
        if not scale or (value ~= "auto" and value ~= "pawn" and value ~= "1h" and value ~= "2h") then
            message("Use /psi list, then /psi weaponstyle <number> auto|pawn|1h|2h."); return
        end
        settings.weaponStyles[scale.name] = value ~= "auto" and value or nil
        addon.Invalidate()
        addon.NotifyCrossWeaponChange()
        message(scale.label .. " cross-weapon style: " .. addon.GetWeaponStyle(scale.name, scale.label))
    elseif command == "size" then
        local size = tonumber(rest)
        if not size or size < 30 or size > 48 then
            message("Marker size is 30–48% of the slot. Default: 46%."); return
        end
        settings.size = size
        addon.Invalidate()
        message("Marker size: " .. size .. "%")
    elseif command == "list" then
        local list = addon.GetScales()
        if #list == 0 then message("No visible Pawn scales found.") end
        for i, scale in ipairs(list) do
            local marker = addon.DescribeScale(scale)
            message(i .. ". " .. scale.label .. " [" .. (marker.label or tostring(marker.texture)) .. "] | weapons: " .. addon.GetWeaponStyle(scale.name, scale.label))
        end
    elseif command == "icon" or command == "label" or command == "reset" then
        local number, value = rest:match("^(%d+)%s*(.-)$")
        local scale = number and addon.GetScales()[tonumber(number)]
        if not scale then message("Use /psi list to find a visible scale number."); return end
        if command == "reset" then
            settings.scales[scale.name] = nil
        elseif command == "label" then
            if not value:match("^[%w][%w]?[%w]?$") then message("Use a 1–3 character alphanumeric label."); return end
            settings.scales[scale.name] = {label = value:upper()}
        else
            local texture = tonumber(value) or addon.FindIconAlias(value, currentClass())
            if not texture or (type(texture) == "number" and (texture <= 0 or texture % 1 ~= 0)) then
                message("Use a specialization name (e.g. frost) or numeric texture ID."); return
            end
            settings.scales[scale.name] = {texture = texture}
        end
        addon.Invalidate()
        message("Updated " .. scale.label)
    elseif command == "status" then
        message(addon.version .. " | Pawn " .. (addon.IsReady() and "ready" or "not ready")
            .. " | " .. (settings.disabled and "disabled" or "enabled")
            .. " | Journal " .. (settings.journalDisabled and "off" or "on")
            .. " | Weapon comparison " .. (settings.crossWeapons and "on" or "off")
            .. " | " .. (addon.GetBagCompatibility and addon.GetBagCompatibility() or (PawnIsAThirdPartyBagRegistered and "third-party bags detected (unsupported)" or "default bags")))
    else
        message("/psi list | icon <number> <spec or texture ID> | label <number> <1–3 characters> | reset <number> | size 30–48 | journal on/off | weapons on/off | weaponstyle <number> auto/pawn/1h/2h | on | off | status")
    end
end
