-- /jws: shows the character as one line of JSON to copy into the web page.
-- Item stats are exported as the game reports them (ratings, not percent);
-- the web page does the converting, so a wrong rate needs no new addon.
local ADDON = "JplayWowFStats"

local STAT_KEYS = {
	ITEM_MOD_STRENGTH_SHORT = "str", ITEM_MOD_AGILITY_SHORT = "agi", ITEM_MOD_STAMINA_SHORT = "sta",
	ITEM_MOD_INTELLECT_SHORT = "int", ITEM_MOD_SPIRIT_SHORT = "spi",
	ITEM_MOD_ATTACK_POWER_SHORT = "ap", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "rap",
	ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "feral_ap",
	ITEM_MOD_SPELL_POWER_SHORT = "spell_power",
	ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "sp", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "heal_power",
	ITEM_MOD_HOLY_DAMAGE_DONE_SHORT = "sp_holy", ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = "sp_fire",
	ITEM_MOD_NATURE_DAMAGE_DONE_SHORT = "sp_nature", ITEM_MOD_FROST_DAMAGE_DONE_SHORT = "sp_frost",
	ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = "sp_shadow", ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT = "sp_arcane",
	ITEM_MOD_HIT_RATING_SHORT = "hit_rating", ITEM_MOD_CRIT_RATING_SHORT = "crit_rating",
	ITEM_MOD_HASTE_RATING_SHORT = "haste_rating", ITEM_MOD_EXPERTISE_RATING_SHORT = "expertise_rating",
	ITEM_MOD_DODGE_RATING_SHORT = "dodge_rating", ITEM_MOD_PARRY_RATING_SHORT = "parry_rating",
	ITEM_MOD_BLOCK_RATING_SHORT = "block_rating", ITEM_MOD_BLOCK_VALUE_SHORT = "block_value",
	ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "defense_rating",
	ITEM_MOD_MANA_REGENERATION_SHORT = "mp5", ITEM_MOD_POWER_REGEN0_SHORT = "mp5",
	RESISTANCE0_NAME = "armor",
}

local WEAPON_TYPES = {
	[0] = "axe", [1] = "axe2h", [2] = "bow", [3] = "gun", [4] = "mace", [5] = "mace2h", [6] = "polearm",
	[7] = "sword", [8] = "sword2h", [10] = "staff", [13] = "fist", [15] = "dagger", [16] = "thrown",
	[18] = "crossbow", [19] = "wand",
}

local function Quote(s)
	return '"' .. tostring(s):gsub('[%c\\"]', function(c)
		if c == '"' or c == "\\" then return "\\" .. c end
		return string.format("\\u%04x", c:byte())
	end) .. '"'
end

-- Enough JSON for this file: arrays are tables with a first element or the
-- `array` mark, everything else is an object with sorted keys.
local ARRAY = {}
local function Json(v)
	local kind = type(v)
	if kind == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "0" end
		return (string.format("%.4f", v):gsub("%.?0+$", ""))
	end
	if kind == "boolean" then return tostring(v) end
	if kind ~= "table" then return Quote(v) end
	local out = {}
	if v[1] ~= nil or v[ARRAY] then
		for i, item in ipairs(v) do out[i] = Json(item) end
		return "[" .. table.concat(out, ",") .. "]"
	end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys)
	for i, k in ipairs(keys) do out[i] = Quote(k) .. ":" .. Json(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end

local function Talents()
	local list = { [ARRAY] = true }
	local config = C_ClassTalents and C_ClassTalents.GetActiveConfigID()
	local info = config and C_Traits.GetConfigInfo(config)
	for _, tree in ipairs(info and info.treeIDs or {}) do
		for _, nodeID in ipairs(C_Traits.GetTreeNodes(tree)) do
			local node = C_Traits.GetNodeInfo(config, nodeID)
			local rank = node and (node.currentRank or node.activeRank) or 0
			if rank > 0 and node.activeEntry then
				local entry = C_Traits.GetEntryInfo(config, node.activeEntry.entryID)
				local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
				local name = def and def.overrideName
				if def and (not name or name == "") and def.spellID then
					name = C_Spell.GetSpellName(def.spellID)
				end
				if name then list[#list + 1] = { name = name, rank = rank, spell = def.spellID or 0 } end
			end
		end
	end
	return list
end

-- Damage range and speed come from the item's tooltip (English client).
local function Weapon(slot, link)
	local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(link)
	if classID ~= 2 or not WEAPON_TYPES[subClassID] then return end
	local weapon = { type = WEAPON_TYPES[subClassID] }
	local data = C_TooltipInfo and C_TooltipInfo.GetInventoryItem("player", slot)
	for _, line in ipairs(data and data.lines or {}) do
		local left = line.leftText or ""
		local min, max, school = left:match("^(%d+) %- (%d+) (%a*) ?Damage$")
		if min then
			weapon.min, weapon.max = tonumber(min), tonumber(max)
			if school ~= "" then weapon.school = school:lower() end
		end
		local speed = (line.rightText or ""):match("Speed (%d+[%.,]%d+)")
		if speed then weapon.speed = tonumber((speed:gsub(",", "."))) end
	end
	return weapon
end

local function Gear()
	local stats, weapons, items = {}, {}, { [ARRAY] = true }
	local shield, unread
	for slot = 1, 18 do
		local link = slot ~= 4 and GetInventoryItemLink("player", slot)
		if link then
			local raw = C_Item.GetItemStats(link)
			if not raw then unread = true end
			local _, _, _, equipLoc = C_Item.GetItemInfoInstant(link)
			items[#items + 1] = { slot = slot, link = link:match("|h%[(.-)%]|h") or link,
				id = tonumber(link:match("item:(%d+)")) or 0 }
			for name, value in pairs(raw or {}) do
				local key = STAT_KEYS[name]
				if key and equipLoc == "INVTYPE_SHIELD" and (key == "armor" or key == "block_value") then
					shield = shield or { armor = 0, block_value = 0 }
					shield[key] = shield[key] + value
				elseif key then
					stats[key] = (stats[key] or 0) + value
				end
			end
			local weapon = Weapon(slot, link)
			if weapon then
				weapons[slot == 16 and "mh" or slot == 17 and "oh" or "ranged"] = weapon
			end
		end
	end
	return stats, weapons, shield, items, unread
end

-- What the character sheet says, to check the simulator against.
local function Sheet()
	local function Stat(i) local _, effective = UnitStat("player", i); return effective end
	local function Power(get) local base, plus, minus = get("player"); return base + plus + minus end
	local _, armor = UnitArmor("player")
	return {
		strength = Stat(1), agility = Stat(2), stamina = Stat(3), intellect = Stat(4), spirit = Stat(5),
		attack_power = Power(UnitAttackPower), ranged_attack_power = Power(UnitRangedAttackPower),
		melee_crit = GetCritChance(), ranged_crit = GetRangedCritChance(), spell_crit = GetSpellCritChance(2),
		health = UnitHealthMax("player"), mana = UnitPowerMax("player", 0), armor = armor,
	}
end

local function Export()
	local _, class = UnitClass("player")
	local race, raceFile = UnitRace("player")
	local stats, weapons, shield, items, unread = Gear()
	local data = {
		format = ADDON, version = 1,
		build = select(2, GetBuildInfo()),
		name = UnitName("player"), level = UnitLevel("player"),
		class = class, race = race, race_file = raceFile,
		talents = Talents(), gear = stats, weapons = weapons, shield = shield, items = items,
		sheet = Sheet(),
	}
	return Json(data), unread
end

local window

local function Show()
	if InCombatLockdown() then
		print("|cff66ccff" .. ADDON .. ":|r try again after combat.")
		return
	end
	local text, unread = Export()
	if not window then
		window = CreateFrame("Frame", "JplayWowFStatsWindow", UIParent, "BasicFrameTemplateWithInset")
		window:SetSize(520, 140)
		window:SetPoint("CENTER")
		window:SetFrameStrata("DIALOG")
		tinsert(UISpecialFrames, "JplayWowFStatsWindow")
		local help = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		help:SetPoint("TOPLEFT", 14, -34)
		help:SetText("Press Ctrl+C to copy, then paste it at stats.jplay.cloud")
		local box = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
		box:SetPoint("TOPLEFT", 20, -60)
		box:SetPoint("TOPRIGHT", -16, -60)
		box:SetHeight(24)
		box:SetAutoFocus(false)
		box:SetMaxLetters(0)
		box:SetScript("OnEscapePressed", function() window:Hide() end)
		window.box = box
	end
	window.box:SetText(text)
	window:Show()
	window.box:SetFocus()
	window.box:HighlightText()
	if unread then
		print("|cff66ccff" .. ADDON .. ":|r some items weren't loaded yet; run /jws again.")
	end
end

SLASH_JPLAYWOWFSTATS1 = "/jws"
SlashCmdList.JPLAYWOWFSTATS = Show
