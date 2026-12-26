-- Stat weights per class and spec. Edit freely.
--
-- Numbers: wowhandbook.com/classes/<class>/stat-priority (client 1.60.1.71619).
-- hit, crit, haste, expertise, dodge, parry and block are per 1 %, the rest per point.
-- haste and expertise are not in that source: they are our own estimates, placed to
-- follow the order in Wowhead's Forever stat priority guides for these specs.
local _, ns = ...

-- Specs are listed in talent tree order (Feral is split into cat and bear).
ns.SPECS = {
	WARRIOR = {
		{ name = "Arms", tree = 1, w = { hit = 46, expertise = 35, crit = 27.8, str = 2.2, agi = 1.54, haste = 1.3, ap = 1, sta = 0.4, dps = 14 } },
		{ name = "Fury", tree = 2, w = { hit = 47, expertise = 38, crit = 33, str = 2.2, agi = 1.65, haste = 1.3, ap = 1, sta = 0.4, dps = 14 } },
		{ name = "Protection", tree = 3, tank = true, w = { hit = 19.66, crit = 14.12, parry = 4.67, dodge = 4.35, def = 1.5, block = 1.5, str = 1.08, sta = 1, agi = 0.92, ap = 0.54, blockvalue = 0.1, dps = 7.56 } },
	},
	PALADIN = {
		{ name = "Holy", tree = 1, caster = true, w = { crit = 26.7, mp5 = 2.9, int = 2.8, heal = 1, spi = 0.62, sta = 0.1 } },
		{ name = "Protection", tree = 2, tank = true, w = { parry = 4.67, dodge = 4.35, block = 2, sp = 2, holy = 2, def = 1.5, str = 1.08, sta = 1, agi = 0.92, ap = 0.54, blockvalue = 0.15, dps = 7.56 } },
		{ name = "Retribution", tree = 3, w = { hit = 58, crit = 37.5, str = 2.42, sp = 1.97, agi = 1.95, holy = 1.81, int = 1.52, ap = 1, sta = 0.4, fire = 0.16, dps = 14 } },
	},
	HUNTER = {
		{ name = "Beast Mastery", tree = 1, w = { hit = 37, crit = 38.1, haste = 20, agi = 3, int = 1.32, ap = 1, mp5 = 0.8, sta = 0.4, dps = 9.5 } },
		{ name = "Marksmanship", tree = 2, w = { hit = 36.5, crit = 38.6, haste = 20, agi = 3, int = 1.47, mp5 = 1, ap = 1, sta = 0.4, dps = 10 } },
		{ name = "Survival", tree = 3, melee = true, w = { hit = 35.4, crit = 26.9, haste = 14, agi = 2.46, mp5 = 1.76, int = 1.63, ap = 1, str = 0.61, sta = 0.4, dps = 5.5 } },
	},
	ROGUE = {
		{ name = "Assassination", tree = 1, w = { crit = 24, hit = 21.5, agi = 2.01, str = 1.1, ap = 1, sta = 0.4, dps = 8 } },
		{ name = "Combat", tree = 2, w = { hit = 21, crit = 20.2, agi = 1.87, str = 1.1, ap = 1, sta = 0.4, dps = 14 } },
		{ name = "Subtlety", tree = 3, w = { crit = 19.6, hit = 18.7, agi = 1.85, str = 1.1, ap = 1, sta = 0.4, dps = 8.5 } },
	},
	PRIEST = {
		{ name = "Discipline", tree = 1, caster = true, w = { crit = 9.8, int = 1.47, mp5 = 1.37, heal = 1, spi = 0.95, sta = 0.1 } },
		{ name = "Holy", tree = 2, caster = true, w = { crit = 6.8, int = 1.47, mp5 = 1.37, heal = 1, spi = 0.95, sta = 0.1 } },
		{ name = "Shadow", tree = 3, caster = true, w = { crit = 13.6, hit = 11.8, sp = 1, shadow = 1, int = 0.27, sta = 0.15, spi = 0.05 } },
	},
	SHAMAN = {
		{ name = "Elemental", tree = 1, caster = true, w = { hit = 13.3, crit = 8.2, sp = 1, nature = 0.89, pen = 0.5, int = 0.16, fire = 0.11, sta = 0.1 } },
		{ name = "Enhancement", tree = 2, w = { hit = 66, crit = 43, int = 2.25, str = 2.2, agi = 1.7, sp = 1.6, ap = 1, nature = 0.96, fire = 0.64, sta = 0.4, dps = 14 } },
		{ name = "Restoration", tree = 3, caster = true, w = { crit = 5.8, mp5 = 1.79, int = 1.51, heal = 1, spi = 0.72, sta = 0.1 } },
	},
	MAGE = {
		{ name = "Arcane", tree = 1, caster = true, w = { hit = 20.3, crit = 11.8, mp5 = 1.15, int = 1.11, sp = 1, spi = 0.99, arcane = 0.56, pen = 0.5, fire = 0.44, sta = 0.15 } },
		{ name = "Fire", tree = 2, caster = true, w = { hit = 14.8, crit = 10.7, sp = 1, fire = 0.87, pen = 0.5, int = 0.46, mp5 = 0.31, spi = 0.24, sta = 0.15, arcane = 0.13 } },
		{ name = "Frost", tree = 3, caster = true, w = { hit = 14.7, crit = 8.9, sp = 1, frost = 0.82, pen = 0.5, int = 0.18, arcane = 0.18, sta = 0.15 } },
	},
	WARLOCK = {
		{ name = "Affliction", tree = 1, caster = true, w = { crit = 10.9, hit = 10.9, sp = 1, shadow = 0.9, pen = 0.5, int = 0.36, mp5 = 0.35, sta = 0.15, spi = 0.13, fire = 0.1 } },
		{ name = "Demonology", tree = 2, caster = true, w = { hit = 11.3, crit = 9.1, sp = 1, shadow = 0.82, pen = 0.5, int = 0.36, mp5 = 0.29, fire = 0.18, sta = 0.15, spi = 0.1 } },
		{ name = "Destruction", tree = 3, caster = true, w = { hit = 12, crit = 10, sp = 1, shadow = 0.79, pen = 0.5, int = 0.32, mp5 = 0.3, fire = 0.21, sta = 0.15, spi = 0.12 } },
	},
	DRUID = {
		{ name = "Balance", tree = 1, caster = true, w = { hit = 10.5, crit = 9.1, sp = 1, arcane = 0.65, nature = 0.35, int = 0.2, sta = 0.15 } },
		{ name = "Feral (cat)", tree = 2, feral = true, w = { crit = 29.2, hit = 13, agi = 2.7, str = 2.42, ap = 1, feralap = 1, sta = 0.4 } },
		{ name = "Feral (bear)", tree = 2, feral = true, tank = true, w = { hit = 19.66, crit = 14.12, dodge = 4.35, def = 1.5, str = 1.08, sta = 1, agi = 0.98, ap = 0.54, feralap = 0.54 } },
		{ name = "Restoration", tree = 3, caster = true, w = { crit = 7.6, mp5 = 2.33, int = 1.59, spi = 1.26, heal = 1, sta = 0.1 } },
	},
}

-- Tooltip colour for each spec, in the order listed above. The game has class
-- colours but no spec colours, so these are our own picks.
local COLORS = {
	WARRIOR = { { 0.95, 0.35, 0.25 }, { 1.00, 0.60, 0.15 }, { 0.40, 0.65, 0.95 } },
	PALADIN = { { 1.00, 0.90, 0.45 }, { 0.40, 0.65, 0.95 }, { 0.95, 0.35, 0.25 } },
	HUNTER = { { 1.00, 0.45, 0.25 }, { 0.35, 0.70, 1.00 }, { 0.50, 0.85, 0.30 } },
	ROGUE = { { 0.55, 0.85, 0.30 }, { 1.00, 0.55, 0.20 }, { 0.70, 0.45, 0.95 } },
	PRIEST = { { 0.90, 0.80, 0.55 }, { 1.00, 0.95, 0.65 }, { 0.70, 0.45, 0.95 } },
	SHAMAN = { { 0.75, 0.50, 1.00 }, { 0.35, 0.60, 1.00 }, { 0.30, 0.85, 0.70 } },
	MAGE = { { 0.80, 0.50, 1.00 }, { 1.00, 0.45, 0.15 }, { 0.45, 0.80, 1.00 } },
	WARLOCK = { { 0.55, 0.85, 0.35 }, { 0.70, 0.45, 0.95 }, { 1.00, 0.40, 0.25 } },
	DRUID = { { 0.55, 0.60, 1.00 }, { 1.00, 0.60, 0.15 }, { 0.80, 0.55, 0.35 }, { 0.35, 0.85, 0.40 } },
}
for class, specs in pairs(ns.SPECS) do
	for i, spec in ipairs(specs) do spec.color = COLORS[class][i] end
end

-- Used until talent points have been spent (the usual leveling spec).
ns.LEVELING_SPEC = {
	WARRIOR = 1, PALADIN = 3, HUNTER = 1, ROGUE = 2, PRIEST = 3,
	SHAMAN = 2, MAGE = 3, WARLOCK = 1, DRUID = 2,
}
