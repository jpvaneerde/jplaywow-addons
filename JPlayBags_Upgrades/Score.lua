-- Rules and scoring. No game API calls in this file.
local _, ns = ...

local CLOTH, LEATHER, MAIL, PLATE = 1, 2, 3, 4

-- The class's own armor type at a given level.
function ns.ArmorType(class, level)
	if class == "WARRIOR" or class == "PALADIN" then return level >= 40 and PLATE or MAIL end
	if class == "HUNTER" or class == "SHAMAN" then return level >= 40 and MAIL or LEATHER end
	if class == "ROGUE" or class == "DRUID" then return LEATHER end
	return CLOTH
end

local function Set(...)
	local set = {}
	for _, v in ipairs({ ... }) do set[v] = true end
	return set
end

-- Weapon subclasses each class can train.
local WEAPONS = {
	WARRIOR = Set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18),
	PALADIN = Set(0, 1, 4, 5, 6, 7, 8),
	HUNTER = Set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18),
	ROGUE = Set(2, 3, 4, 7, 13, 15, 16, 18),
	PRIEST = Set(4, 10, 15, 19),
	SHAMAN = Set(0, 1, 4, 5, 10, 13, 15),
	MAGE = Set(7, 10, 15, 19),
	WARLOCK = Set(7, 10, 15, 19),
	DRUID = Set(4, 5, 10, 13, 15),
}
local SHIELD_USERS = Set("WARRIOR", "PALADIN", "SHAMAN")
local DUAL_WIELD = { WARRIOR = 20, ROGUE = 10, HUNTER = 20 }

local SLOTS = {
	INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
	INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
	INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
	INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
	INVTYPE_CLOAK = { 15 },
	INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
	INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
	INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}
-- Body armor must match the class's armor type.
local BODY = Set("INVTYPE_HEAD", "INVTYPE_SHOULDER", "INVTYPE_CHEST", "INVTYPE_ROBE", "INVTYPE_WAIST",
	"INVTYPE_LEGS", "INVTYPE_FEET", "INVTYPE_WRIST", "INVTYPE_HAND")

function ns.Slots(equipLoc)
	return SLOTS[equipLoc]
end

-- May this item be suggested at all? item = { equipLoc, classID, subClassID }
function ns.Allowed(class, level, item, allowLighter)
	if not SLOTS[item.equipLoc] then return false end
	if item.classID == 2 then
		if item.equipLoc == "INVTYPE_WEAPONOFFHAND" and not (DUAL_WIELD[class] and level >= DUAL_WIELD[class]) then
			return false
		end
		return WEAPONS[class][item.subClassID] == true
	end
	if item.equipLoc == "INVTYPE_SHIELD" then return SHIELD_USERS[class] == true end
	if BODY[item.equipLoc] then
		local own = ns.ArmorType(class, level)
		if allowLighter then return item.subClassID >= CLOTH and item.subClassID <= own end
		return item.subClassID == own
	end
	return true -- cloaks, necks, rings, trinkets, held off-hands
end

local KEYS = {
	ITEM_MOD_STRENGTH_SHORT = "str", ITEM_MOD_AGILITY_SHORT = "agi", ITEM_MOD_STAMINA_SHORT = "sta",
	ITEM_MOD_INTELLECT_SHORT = "int", ITEM_MOD_SPIRIT_SHORT = "spi",
	ITEM_MOD_HIT_RATING_SHORT = "hit", ITEM_MOD_CRIT_RATING_SHORT = "crit",
	ITEM_MOD_HASTE_RATING_SHORT = "haste", ITEM_MOD_EXPERTISE_RATING_SHORT = "expertise",
	ITEM_MOD_DODGE_RATING_SHORT = "dodge", ITEM_MOD_PARRY_RATING_SHORT = "parry",
	ITEM_MOD_BLOCK_RATING_SHORT = "block", ITEM_MOD_BLOCK_VALUE_SHORT = "blockvalue",
	ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "def",
	ITEM_MOD_ATTACK_POWER_SHORT = "ap", ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "feralap",
	ITEM_MOD_SPELL_PENETRATION_SHORT = "pen",
	ITEM_MOD_SPELL_HEALING_DONE_SHORT = "heal", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "sp",
	ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = "shadow", ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT = "arcane",
	ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = "fire", ITEM_MOD_FROST_DAMAGE_DONE_SHORT = "frost",
	ITEM_MOD_NATURE_DAMAGE_DONE_SHORT = "nature", ITEM_MOD_HOLY_DAMAGE_DONE_SHORT = "holy",
	ITEM_MOD_MANA_REGENERATION_SHORT = "mp5", ITEM_MOD_POWER_REGEN0_SHORT = "mp5",
	ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps",
}
-- The game reports these as rating points; tooltips and weights use percent.
local RATING_PER_PERCENT = { hit = 10, crit = 14, haste = 10, expertise = 10, dodge = 12, parry = 15, block = 5 }

-- Turns the result of GetItemStats into { str = 5, crit = 1, ... }.
function ns.Stats(raw, class)
	local stats = {}
	local function Add(key, value) stats[key] = (stats[key] or 0) + value end
	for name, value in pairs(raw) do
		local key = KEYS[name]
		if key then
			Add(key, value / (RATING_PER_PERCENT[key] or 1))
		elseif name == "ITEM_MOD_SPELL_POWER_SHORT" then
			Add("sp", value)
			Add("heal", value)
		elseif name == "ITEM_MOD_RANGED_ATTACK_POWER_SHORT" and class == "HUNTER" then
			Add("ap", value)
		end
	end
	return stats
end

-- Below level 60 hit matters a bit less, stamina (and spirit for casters) more.
-- The source says so but gives no numbers; these factors are our own.
function ns.Weights(spec, level)
	local w = {}
	for k, v in pairs(spec.w) do w[k] = v end
	if level < 60 then
		if w.hit then w.hit = w.hit * 0.8 end
		if w.sta then w.sta = w.sta * 2 end
		if spec.caster and w.spi then w.spi = w.spi * 1.5 end
	end
	return w
end

-- slot is the equipment slot the item would sit in. Weapon damage only counts
-- where the spec attacks with it. hitRoom = hit % still useful before the cap.
function ns.Score(stats, w, class, spec, slot, hitRoom)
	local total = 0
	for key, value in pairs(stats) do
		local weight = w[key]
		if weight then
			if key == "dps" then
				local ranged = class == "HUNTER" and not spec.melee
				if (ranged and slot ~= 18) or (not ranged and slot == 18) then weight = 0 end
			elseif key == "hit" and hitRoom then
				value = math.min(value, math.max(hitRoom, 0))
			end
			total = total + value * weight
		end
	end
	return total
end

-- equipped[slot] = false (empty) or { equipLoc, stats }. Returns the gain and the
-- gain as a percentage (nil if the slot was empty). If it is not an upgrade the
-- first two are nil and the third is the change in percent (zero or negative
-- for a downgrade), nil when there is nothing to compare with.
function ns.Compare(item, equipped, w, class, level, spec, hitTotal)
	local slots = SLOTS[item.equipLoc]
	if not slots then return end
	local cap = level >= 60 and 8 or 5

	local function Value(stats, slot, replaced)
		local room = hitTotal and (cap - (hitTotal - replaced)) or nil
		return ns.Score(stats, w, class, spec, slot, room)
	end

	local mainhand = equipped[16]
	local holdsTwoHander = mainhand and mainhand.equipLoc == "INVTYPE_2HWEAPON"
	local best, bestPercent, change

	for _, slot in ipairs(slots) do
		local skip = false
		if slot == 17 and item.equipLoc == "INVTYPE_WEAPON" and not (DUAL_WIELD[class] and level >= DUAL_WIELD[class]) then
			skip = true
		end
		-- a one-hander or off-hand can't be judged against a two-hander on its own
		if holdsTwoHander and (slot == 16 or slot == 17) and item.equipLoc ~= "INVTYPE_2HWEAPON" then
			skip = true
		end
		if not skip then
			local others = { equipped[slot] }
			local slotsReplaced = { slot }
			if item.equipLoc == "INVTYPE_2HWEAPON" then
				others, slotsReplaced = { equipped[16], equipped[17] }, { 16, 17 }
			end
			local oldHit = 0
			for i = 1, 2 do
				if others[i] then oldHit = oldHit + (others[i].stats.hit or 0) end
			end
			local old = 0
			for i = 1, 2 do
				if others[i] then old = old + Value(others[i].stats, slotsReplaced[i], oldHit) end
			end
			local new = Value(item.stats, slot, oldHit)
			local gain = new - old
			-- the least bad slot, for items that are not an upgrade
			if old > 0 then
				local percent = gain / old * 100
				if not change or percent > change then change = percent end
			end
			if gain > 0.5 and gain > old * 0.02 and (not best or gain > best) then
				best = gain
				bestPercent = old > 0 and (gain / old * 100) or nil
			end
		end
	end
	if best then return best, bestPercent end
	return nil, nil, change
end
