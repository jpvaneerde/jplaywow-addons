local _, ns = ...

local CHECKS = {
	{ "sortOnOpen", "Autosort bags when opened" },
	{ "sortItems", "Sort the other items by quality and type" },
	{ "liveArrange", "Re-arrange while the window is open" },
	{ "showReagentBag", "Show the reagent bag" },
	{ "fillSpecial", "Fill reagent and profession bags first" },
}

local COLORS = {
	hearth = { 0.20, 0.60, 1.00 },
	camp = { 0.90, 0.25, 0.20 },
	tools = { 1.00, 0.55, 0.10 },
	quest = { 1.00, 0.85, 0.10 },
	reagent = { 0.25, 0.80, 0.35 },
	grey = { 0.50, 0.50, 0.50 },
	food = { 0.20, 0.85, 0.85 },
	white = { 0.92, 0.92, 0.92 },
	green = { 0.12, 1.00, 0.00 },
	blue = { 0.00, 0.44, 0.87 },
	epic = { 0.64, 0.21, 0.93 },
	legendary = { 1.00, 0.50, 0.00 },
	other = { 0.60, 0.45, 0.30 },
	empty = { 0.14, 0.14, 0.14 },
}

local ZONE_W, ZONE_H, NONE_H, CHIP_H = 170, 254, 110, 19
local PREVIEW_COLUMNS = 6 -- preview width the window is designed around
local PREVIEW_W = PREVIEW_COLUMNS * 22
local MIN_COLUMNS, MAX_COLUMNS = 6, 16

local ZONES = {
	{ key = "TOP", x = 14, y = -58, w = ZONE_W, h = ZONE_H },
	{ key = "BOTTOM", x = 18 + ZONE_W, y = -58, w = ZONE_W, h = ZONE_H },
	{ key = "NONE", x = 14, y = -62 - ZONE_H, w = 2 * ZONE_W + 4, h = NONE_H },
}

-- A made-up bag with something of every kind, so the preview shows all groups.
local function SampleBag()
	local kinds = {
		"green", "grey", "reagent", "empty", "hearth", "white", "quest", "blue", "tools", "empty",
		"reagent", "grey", "empty", "epic", "quest", "reagent", "tools", "empty", "white", "grey",
		"green", "camp", "reagent", "food", "food", "legendary", "empty", "empty", "empty", "empty",
	}
	local templates = {
		hearth = { itemID = 6948, quality = 1, classID = 15 },
		camp = { itemID = 279956, quality = 1, classID = 0 },
		tools = { itemID = 2901, quality = 1, classID = 2 },
		quest = { itemID = 1, quality = 1, classID = 12 },
		reagent = { itemID = 2, quality = 1, classID = 7 },
		grey = { itemID = 3, quality = 0, classID = 15 },
		white = { itemID = 4, quality = 1, classID = 15 },
		food = { itemID = 6, quality = 1, classID = 0 },
		green = { itemID = 5, quality = 2, classID = 4 },
		blue = { itemID = 7, quality = 3, classID = 4 },
		epic = { itemID = 8, quality = 4, classID = 4 },
		legendary = { itemID = 9, quality = 5, classID = 2 },
	}
	local slots = {}
	for i, kind in ipairs(kinds) do
		local entry = { bag = 0, slot = i, kind = kind }
		for key, value in pairs(templates[kind] or {}) do entry[key] = value end
		slots[i] = entry
	end
	return slots
end

local frame, zones, chips, cells = nil, {}, {}, {}

local function Backdrop(target, alpha)
	target:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	target:SetBackdropColor(0.06, 0.06, 0.06, alpha)
end

local function Text(parent, font, text)
	local label = parent:CreateFontString(nil, "OVERLAY", font)
	label:SetText(text)
	return label
end

local function Redraw()
	for _, zone in ipairs(ZONES) do
		local members = ns.InCorner(ns.db.order, ns.db.positions, zone.key)
		for i, category in ipairs(members) do
			local chip, box = chips[category], zones[zone.key]
			chip:ClearAllPoints()
			if zone.key == "NONE" then
				chip:SetPoint("TOPLEFT", box, "TOPLEFT", 6 + ((i - 1) % 2) * (ZONE_W - 4),
					-20 - math.floor((i - 1) / 2) * CHIP_H * 0.75)
				chip:SetSize(ZONE_W - 10, CHIP_H - 6)
				chip.text:SetText(ns.CATEGORY_NAMES[category])
			else
				-- number 1 sits against the corner: top in top boxes, bottom in bottom boxes
				if zone.key:match("^BOTTOM") then
					chip:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 6, 6 + (i - 1) * CHIP_H)
				else
					chip:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -20 - (i - 1) * CHIP_H)
				end
				chip:SetSize(ZONE_W - 12, CHIP_H - 2)
				chip.text:SetText(i .. ". " .. ns.CATEGORY_NAMES[category])
			end
		end
	end

	-- the preview keeps its size and shrinks the squares for wider bags
	local columns = ns.db.columns
	local step = math.floor(PREVIEW_W / columns)
	local placed = ns.Arrange(SampleBag(), columns, ns.db.positions, nil, ns.db.sortItems, ns.db.order)
	for _, cell in ipairs(cells) do cell:Hide() end
	for i, p in ipairs(placed) do
		local color, cell = COLORS[p.slot.kind], cells[i]
		cell:SetSize(step - 2, step - 2)
		cell:ClearAllPoints()
		cell:SetPoint("TOPLEFT", frame.previewX + p.col * step, -76 - p.row * step)
		cell:SetColorTexture(color[1], color[2], color[3])
		cell:Show()
	end
	frame.columnsText:SetText("Slots per row: " .. columns)
	frame.narrower:SetEnabled(columns > MIN_COLUMNS)
	frame.wider:SetEnabled(columns < MAX_COLUMNS)
end

local function Changed()
	Redraw()
	ns.Refresh()
end

local function Drop(chip)
	chip:StopMovingOrSizing()
	for _, zone in ipairs(ZONES) do
		local box = zones[zone.key]
		if box:IsMouseOver() then
			local _, cursorY = GetCursorPosition()
			cursorY = cursorY / box:GetEffectiveScale()
			-- count how many chips lie between the corner and the drop point
			local bottom = zone.key:match("^BOTTOM")
			local index = 1
			for _, category in ipairs(ns.InCorner(ns.db.order, ns.db.positions, zone.key)) do
				if category ~= chip.category then
					local _, centerY = chips[category]:GetCenter()
					if centerY and ((bottom and cursorY > centerY) or (not bottom and cursorY < centerY)) then
						index = index + 1
					end
				end
			end
			ns.MoveCategory(ns.db.order, ns.db.positions, chip.category, zone.key, index)
			break
		end
	end
	Changed() -- dropped outside every box: the chip snaps back
end

local function CreateChip(category)
	local chip = CreateFrame("Button", nil, frame, "BackdropTemplate")
	chip.category = category
	chip:SetFrameLevel(frame:GetFrameLevel() + 5)
	Backdrop(chip, 1)
	chip:SetMovable(true)
	chip:RegisterForDrag("LeftButton")
	chip:SetScript("OnDragStart", chip.StartMoving)
	chip:SetScript("OnDragStop", Drop)

	local swatch = chip:CreateTexture(nil, "ARTWORK")
	swatch:SetSize(10, 10)
	swatch:SetPoint("LEFT", 5, 0)
	swatch:SetColorTexture(unpack(COLORS[category]))
	chip.text = Text(chip, "GameFontHighlightSmall", "")
	chip.text:SetPoint("LEFT", swatch, "RIGHT", 5, 0)
	return chip
end

local function Create()
	frame = CreateFrame("Frame", "JPlayBagsOptions", UIParent, "BackdropTemplate")
	local previewX = 2 * ZONE_W + 34
	frame.previewX = previewX
	local height = 70 + ZONE_H + NONE_H + (#CHECKS + 1) * 26 + 40
	frame:SetSize(previewX + PREVIEW_W + 16, height)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	Backdrop(frame, 0.96)
	tinsert(UISpecialFrames, "JPlayBagsOptions")

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetSize(24, 24)
	icon:SetPoint("TOPLEFT", 12, -8)
	icon:SetTexture("Interface\\AddOns\\JPlayBags\\icon")
	Text(frame, "GameFontNormalLarge", "JPlayBags organiser"):SetPoint("LEFT", icon, "RIGHT", 8, 0)
	Text(frame, "GameFontHighlightSmall", "Drag a group to Top or Bottom. Number 1 goes furthest to that end.")
		:SetPoint("TOPLEFT", 14, -38)

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	for _, zone in ipairs(ZONES) do
		local box = CreateFrame("Frame", nil, frame, "BackdropTemplate")
		box:SetSize(zone.w, zone.h)
		box:SetPoint("TOPLEFT", zone.x, zone.y)
		Backdrop(box, 0.6)
		Text(box, "GameFontNormalSmall", ns.POSITION_NAMES[zone.key]):SetPoint("TOPLEFT", 8, -6)
		zones[zone.key] = box
	end
	for _, category in ipairs(ns.CATEGORIES) do
		chips[category] = CreateChip(category)
	end

	Text(frame, "GameFontNormalSmall", "Preview"):SetPoint("TOPLEFT", previewX, -60)
	for i = 1, #SampleBag() do
		cells[i] = frame:CreateTexture(nil, "ARTWORK")
	end
	local y = -76 - 5 * 22 - 8
	for _, kind in ipairs({ "hearth", "camp", "tools", "quest", "grey", "reagent", "food", "white", "green", "blue", "epic", "legendary", "empty" }) do
		local swatch = frame:CreateTexture(nil, "ARTWORK")
		swatch:SetSize(10, 10)
		swatch:SetPoint("TOPLEFT", previewX, y)
		swatch:SetColorTexture(unpack(COLORS[kind]))
		local name = ns.CATEGORY_NAMES[kind] or (kind == "other" and "Other items") or "Empty"
		Text(frame, "GameFontHighlightSmall", name):SetPoint("LEFT", swatch, "RIGHT", 5, 0)
		y = y - 15
	end

	y = -70 - ZONE_H - NONE_H
	for _, option in ipairs(CHECKS) do
		local key = option[1]
		local check = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
		check:SetPoint("TOPLEFT", 10, y)
		check:SetChecked(ns.db[key])
		check:SetScript("OnClick", function(self)
			ns.db[key] = self:GetChecked() and true or false
			Changed()
			if key == "fillSpecial" and ns.db[key] then ns.QueueFill() end
		end)
		Text(frame, "GameFontHighlightSmall", option[2]):SetPoint("LEFT", check, "RIGHT", 4, 0)
		y = y - 26
	end

	local function WidthButton(label, x, change)
		local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		button:SetSize(24, 22)
		button:SetPoint("TOPLEFT", x, y - 2)
		button:SetText(label)
		button:SetScript("OnClick", function()
			ns.db.columns = math.max(MIN_COLUMNS, math.min(MAX_COLUMNS, ns.db.columns + change))
			Changed()
		end)
		return button
	end
	frame.narrower = WidthButton("-", 14, -1)
	frame.wider = WidthButton("+", 40, 1)
	frame.columnsText = Text(frame, "GameFontHighlightSmall", "")
	frame.columnsText:SetPoint("LEFT", frame.wider, "RIGHT", 8, 0)

	if JPlayBags_API and JPlayBags_API.OpenUpgradeOptions then
		local upgrades = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		upgrades:SetSize(160, 22)
		upgrades:SetPoint("BOTTOMLEFT", 14, 10)
		upgrades:SetText("Upgrade arrows...")
		upgrades:SetScript("OnClick", function() JPlayBags_API.OpenUpgradeOptions() end)
	end

	frame:Hide()
	Redraw()
	return frame
end

function ns.ToggleOptions()
	ns.options = ns.options or Create()
	ns.options:SetShown(not ns.options:IsShown())
end
