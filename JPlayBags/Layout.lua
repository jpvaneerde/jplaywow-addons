-- Pure sorting/placement logic. No game API calls in this file.
local _, ns = ...

ns.CATEGORIES = { "hearth", "camp", "tools", "quest", "grey", "reagent", "food", "white", "green", "blue", "epic", "legendary" }
ns.CATEGORY_NAMES = {
	hearth = "Hearthstone",
	camp = "Campfire items",
	tools = "Profession tools",
	quest = "Quest items",
	food = "Food & potions",
	reagent = "Reagents",
	grey = "Grey items (junk)",
	white = "White items",
	green = "Green items",
	blue = "Blue items",
	epic = "Epic items",
	legendary = "Legendary items",
}
-- TOP fills from the top left downwards, BOTTOM from the bottom right upwards.
ns.POSITIONS = { "TOP", "BOTTOM", "NONE" }
ns.POSITION_NAMES = {
	TOP = "Top",
	BOTTOM = "Bottom",
	NONE = "Middle (no fixed place)",
}

-- Up to 1.7 there were four corners. Each pair becomes one list; the old top
-- left and bottom right corners stay furthest in.
function ns.Migrate(order, positions)
	local rank = { TOPLEFT = 1, BOTTOMRIGHT = 1, TOPRIGHT = 2, BOTTOMLEFT = 2 }
	local merged = {}
	for pass = 1, 3 do
		for _, category in ipairs(order) do
			if (rank[positions[category]] or 3) == pass then merged[#merged + 1] = category end
		end
	end
	for i, category in ipairs(merged) do order[i] = category end
	for category, position in pairs(positions) do
		if position:match("^TOP") then
			positions[category] = "TOP"
		elseif position:match("^BOTTOM") then
			positions[category] = "BOTTOM"
		end
	end
end

local HEARTHSTONES = { [6948] = true }

-- Campfire kits, camp features and what you need to light a fire.
-- Feature and kit IDs as listed by Wowhead's Forever camping guide.
local CAMP = {
	[279981] = true, [279961] = true, [279974] = true, [279957] = true, -- campfire kits, Cookie's Feast
	[279956] = true, [279970] = true, [279990] = true, -- alchemy: Mana Well, Fermenter, Laboratory
	[279944] = true, [279988] = true, [279955] = true, -- blacksmithing
	[279976] = true, [279985] = true, [279987] = true, -- enchanting
	[279950] = true, [279949] = true, [279989] = true, -- engineering
	[279962] = true, [279964] = true, [279947] = true, -- herbalism
	[279978] = true, [279941] = true, [279945] = true, -- leatherworking
	[279960] = true, [279948] = true, [279952] = true, -- mining
	[279979] = true, [279969] = true, [279938] = true, -- skinning
	[279972] = true, [279943] = true, [279959] = true, -- tailoring
	[279968] = true, [279940] = true, [279951] = true, -- first aid
	[279967] = true, [279965] = true, [279966] = true, -- fishing
	[4470] = true, [4471] = true, -- Simple Wood, Flint and Tinder
}

-- Tools that the game does not flag as tools by item type.
local TOOLS = {
	[2901] = true, [756] = true, [778] = true, [1819] = true, [1959] = true, [9465] = true, -- mining picks
	[7005] = true, [12709] = true, [19901] = true, -- skinning knives
	[5956] = true, -- Blacksmith Hammer
	[6219] = true, [10498] = true, -- Arclight Spanner, Gyromatic Micro-Adjustor
	[6218] = true, [6339] = true, [11130] = true, [11145] = true, [16207] = true, -- runed rods
	[9149] = true, [13503] = true, -- Philosopher's Stones
	[15846] = true, -- Salt Shaker
	[6256] = true, -- Fishing Pole
}

local QUALITIES = { [1] = "white", [2] = "green", [3] = "blue", [4] = "epic", [5] = "legendary" }

function ns.Categorize(item, overrides)
	local forced = overrides and overrides[item.itemID]
	if forced then return forced end
	if HEARTHSTONES[item.itemID] then return "hearth" end
	if CAMP[item.itemID] then return "camp" end
	-- weapon subclass 20 = fishing poles, item class 19 = profession equipment
	if TOOLS[item.itemID] or (item.classID == 2 and item.subClassID == 20) or item.classID == 19 then
		return "tools"
	end
	if item.isQuest or item.classID == 12 then return "quest" end
	if item.quality == 0 then return "grey" end
	if item.classID == 0 then return "food" end -- consumables
	if item.classID == 5 or item.classID == 7 or item.isReagent then return "reagent" end
	local byQuality = QUALITIES[item.quality]
	if byQuality then return byQuality end
	return "other"
end

local function Compare(a, b)
	if (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) > (b.quality or 0) end
	if (a.classID or 99) ~= (b.classID or 99) then return (a.classID or 99) < (b.classID or 99) end
	if (a.subClassID or 99) ~= (b.subClassID or 99) then return (a.subClassID or 99) < (b.subClassID or 99) end
	if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
	if (a.itemID or 0) ~= (b.itemID or 0) then return (a.itemID or 0) < (b.itemID or 0) end
	if (a.count or 0) ~= (b.count or 0) then return (a.count or 0) > (b.count or 0) end
	if a.bag ~= b.bag then return a.bag < b.bag end
	return a.slot < b.slot
end

-- All cells of the grid, starting at that end and filling row by row.
local function EndCells(position, rows, columns)
	local bottom = position == "BOTTOM"
	local right = bottom
	local cells = {}
	for r = 1, rows do
		local row = bottom and (rows - r) or (r - 1)
		for c = 1, columns do
			local col = right and (columns - c) or (c - 1)
			cells[#cells + 1] = row * columns + col
		end
	end
	return cells
end

-- Categories that share a corner, first one = deepest in the corner.
function ns.InCorner(order, positions, corner)
	local list = {}
	for _, category in ipairs(order) do
		if positions[category] == corner then list[#list + 1] = category end
	end
	return list
end

-- Put a category into a corner as number `index` there (1 = deepest).
function ns.MoveCategory(order, positions, category, corner, index)
	for i = #order, 1, -1 do
		if order[i] == category then table.remove(order, i) end
	end
	positions[category] = corner
	local members = ns.InCorner(order, positions, corner)
	local before = members[math.max(index, 1)]
	for i, other in ipairs(order) do
		if other == before then
			table.insert(order, i, category)
			return
		end
	end
	order[#order + 1] = category
end

-- Drop unknown or duplicate saved entries and add any that are missing.
function ns.CleanOrder(saved)
	local order, seen = {}, {}
	local function Add(category)
		if ns.CATEGORY_NAMES[category] and not seen[category] then
			seen[category] = true
			order[#order + 1] = category
		end
	end
	for _, category in ipairs(saved or {}) do Add(category) end
	for _, category in ipairs(ns.CATEGORIES) do Add(category) end
	return order
end

-- slots: every bag slot in real order; empty slots have no itemID.
-- Returns a list of { slot = <entry>, row = 0.., col = 0.. } and the row count.
function ns.Arrange(slots, columns, positions, overrides, sortItems, order)
	local rows = math.ceil(#slots / columns)
	local pinned, rest, empty = {}, {}, {}

	for _, entry in ipairs(slots) do
		if entry.itemID then
			local category = ns.Categorize(entry, overrides)
			local corner = positions[category]
			if corner and corner ~= "NONE" then
				pinned[category] = pinned[category] or {}
				table.insert(pinned[category], entry)
			else
				rest[#rest + 1] = entry
			end
		elseif sortItems then
			empty[#empty + 1] = entry
		else
			rest[#rest + 1] = entry
		end
	end

	local used, placed = {}, {}
	local function Place(entry, cell)
		used[cell] = true
		placed[#placed + 1] = { slot = entry, row = math.floor(cell / columns), col = cell % columns }
	end

	for _, category in ipairs(order or ns.CATEGORIES) do
		local list = pinned[category]
		if list then
			table.sort(list, Compare)
			local cells, i = EndCells(positions[category], rows, columns), 1
			for _, entry in ipairs(list) do
				while used[cells[i]] do i = i + 1 end
				Place(entry, cells[i])
			end
		end
	end

	if sortItems then table.sort(rest, Compare) end
	for _, entry in ipairs(empty) do rest[#rest + 1] = entry end

	local cell = 0
	for _, entry in ipairs(rest) do
		while used[cell] do cell = cell + 1 end
		Place(entry, cell)
	end

	return placed, rows
end
