local addonName, ns = ...

local SIZE, GAP, PAD, TOP, BOTTOM, SECTION = 37, 4, 10, 34, 26, 18
local KEYRING = Enum.BagIndex.Keyring
local REAGENT_BAG = Enum.BagIndex.ReagentBag

local DEFAULTS = {
	columns = 6,
	scale = 1,
	sortItems = true,
	sortOnOpen = false,
	fillSpecial = true,
	liveArrange = false,
	showReagentBag = true,
	showKeys = false,
	positions = {
		hearth = "TOP",
		camp = "TOP",
		tools = "TOP",
		quest = "TOP",
		grey = "BOTTOM",
		reagent = "BOTTOM",
		food = "BOTTOM",
		white = "NONE",
		green = "NONE",
		blue = "NONE",
		epic = "NONE",
		legendary = "NONE",
	},
	overrides = {},
}

local function ApplyDefaults(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(target[key]) ~= "table" then target[key] = {} end
			ApplyDefaults(target[key], value)
		elseif target[key] == nil then
			target[key] = value
		end
	end
end

local function Print(text)
	print("|cff66ccffJPlayBags:|r " .. text)
end

-- Small public interface so companion addons can draw on the bag buttons.
JPlayBags_API = { buttonHooks = {} }
function JPlayBags_API.OnButtonUpdate(callback)
	table.insert(JPlayBags_API.buttonHooks, callback)
end

local db
local window, grid
local bagParents, buttons = {}, {}
local layoutDirty = true
local signature = ""
local rearrangeUntil = 0

---------------------------------------------------------------------------
-- Reading the bags
---------------------------------------------------------------------------

local function ReadSlot(bag, slot)
	local entry = { bag = bag, slot = slot }
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if not info then return entry end

	entry.itemID = info.itemID
	entry.quality = info.quality
	entry.count = info.stackCount
	entry.name = info.hyperlink and info.hyperlink:match("%[(.-)%]")

	local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
	entry.classID, entry.subClassID = classID, subClassID
	entry.isReagent = select(17, C_Item.GetItemInfo(info.itemID)) and true or false

	local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
	entry.isQuest = quest and (quest.isQuestItem or quest.questID ~= nil) or false
	return entry
end

-- "main" = backpack and ordinary bags. Quivers, soul bags, herb bags and the
-- like, the reagent bag and the keyring get their own blocks underneath.
local function CollectSections()
	local main, special, reagent, keys = {}, {}, {}, {}

	local function Add(list, bag)
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			list[#list + 1] = ReadSlot(bag, slot)
		end
	end

	for bag = 0, NUM_BAG_SLOTS do
		local _, family = C_Container.GetContainerNumFreeSlots(bag)
		Add((bag > 0 and family and family ~= 0) and special or main, bag)
	end
	if db.showReagentBag and REAGENT_BAG then Add(reagent, REAGENT_BAG) end
	if db.showKeys and KEYRING then Add(keys, KEYRING) end

	return {
		{ slots = main, arrange = true },
		{ slots = special, label = "Special bags" },
		{ slots = reagent, label = "Reagent bag" },
		{ slots = keys, label = "Keys" },
	}
end

local function Signature()
	local parts = {}
	for bag = KEYRING or 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		parts[#parts + 1] = C_Container.GetContainerNumSlots(bag)
	end
	return table.concat(parts, ",")
end

---------------------------------------------------------------------------
-- Item buttons (Blizzard's own template, so clicking, selling, using,
-- splitting and tooltips behave exactly like the default bags)
---------------------------------------------------------------------------

local function GetButton(bag, slot)
	buttons[bag] = buttons[bag] or {}
	local button = buttons[bag][slot]
	if button then return button end

	local parent = bagParents[bag]
	if not parent then
		-- The template reads the bag number from its parent's ID.
		parent = CreateFrame("Frame", nil, grid)
		parent:SetID(bag)
		parent:SetAllPoints(grid)
		bagParents[bag] = parent
	end

	local name = "JPlayBagsItem" .. (bag < 0 and "Keys" or bag) .. "_" .. slot
	button = CreateFrame("ItemButton", name, parent, "ContainerFrameItemButtonTemplate")
	button:SetID(slot)
	button:SetSize(SIZE, SIZE)
	buttons[bag][slot] = button
	return button
end

local function UpdateButton(button)
	local bag, slot = button:GetParent():GetID(), button:GetID()
	local info = C_Container.GetContainerItemInfo(bag, slot)
	local texture = info and info.iconFileID
	local quality = info and info.quality
	local quest = C_Container.GetContainerItemQuestInfo(bag, slot)

	ClearItemButtonOverlay(button)
	button:SetHasItem(texture)
	button:SetItemButtonTexture(texture)
	button:SyncAppearanceWithHasItem()
	SetItemButtonQuality(button, quality, info and info.hyperlink, false, info and info.isBound)
	SetItemButtonCount(button, info and info.stackCount)
	SetItemButtonDesaturated(button, info and info.isLocked)
	button:UpdateQuestItem(quest.isQuestItem, quest.questID, quest.isActive)
	button:UpdateNewItem(quality)
	button:UpdateJunkItem(quality, info and info.hasNoValue)
	button:UpdateCooldown(texture)
	button:SetReadable(info and info.isReadable)
	button:CheckUpdateTooltip(GameTooltip:GetOwner())
	for _, callback in ipairs(JPlayBags_API.buttonHooks) do
		callback(button, bag, slot, info)
	end
end

local function UpdateFooter()
	local free = 0
	for bag = 0, NUM_BAG_SLOTS do
		local count, family = C_Container.GetContainerNumFreeSlots(bag)
		if not family or family == 0 then free = free + (count or 0) end
	end
	window.free:SetText(free .. " free")
	window.money:SetText(GetMoneyString(GetMoney(), true))
end

local function UpdateContents()
	for _, list in pairs(buttons) do
		for _, button in pairs(list) do
			if button:IsShown() then UpdateButton(button) end
		end
	end
	UpdateFooter()
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------

local function Layout()
	if not window then return end
	local columns = db.columns
	local width = columns * SIZE + (columns - 1) * GAP

	for _, list in pairs(buttons) do
		for _, button in pairs(list) do button:Hide() end
	end
	for _, label in ipairs(window.labels) do label:Hide() end

	local y, labelIndex = 0, 0
	for _, section in ipairs(CollectSections()) do
		if #section.slots > 0 then
			if section.label then
				labelIndex = labelIndex + 1
				local label = window.labels[labelIndex]
				if not label then
					label = grid:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
					window.labels[labelIndex] = label
				end
				label:ClearAllPoints()
				label:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, -y - 4)
				label:SetText(section.label)
				label:Show()
				y = y + SECTION
			end

			local placed, rows
			if section.arrange then
				placed, rows = ns.Arrange(section.slots, columns, db.positions, db.overrides, db.sortItems, db.order)
			else
				placed, rows = ns.Arrange(section.slots, columns, {}, nil, false)
			end

			for _, p in ipairs(placed) do
				local button = GetButton(p.slot.bag, p.slot.slot)
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", grid, "TOPLEFT", p.col * (SIZE + GAP), -y - p.row * (SIZE + GAP))
				button:Show()
			end
			y = y + rows * (SIZE + GAP)
		end
	end

	local height = math.max(y - GAP, SIZE)
	grid:SetSize(width, height)
	window:SetSize(width + 2 * PAD, height + TOP + BOTTOM + PAD)
	window:SetScale(db.scale)

	signature = Signature()
	layoutDirty = false
	UpdateContents()
end

function JPlayBags_API.Refresh()
	ns.Refresh()
end

function ns.Refresh()
	layoutDirty = true
	if window and window:IsShown() then Layout() end
end

local function SortNow()
	if InCombatLockdown() then
		Print("In combat: the window is re-arranged, but stacks are not merged.")
	else
		rearrangeUntil = GetTime() + 3
		C_Container.SortBags()
	end
	ns.Refresh()
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function SavePosition()
	db.right, db.bottom = window:GetRight(), window:GetBottom()
end

local function RestorePosition()
	window:ClearAllPoints()
	if db.right and db.bottom then
		window:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", db.right, db.bottom)
	else
		window:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110)
	end
end

local function TextButton(text, width, onClick)
	local button = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	button:SetSize(width, 20)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

local function CreateWindow()
	window = CreateFrame("Frame", "JPlayBagsFrame", UIParent, "BackdropTemplate")
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SavePosition()
		RestorePosition()
	end)
	window:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	window:SetBackdropColor(0.05, 0.05, 0.05, 0.93)
	window.labels = {}
	window:Hide()

	local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function()
		CloseAllBags()
		window:Hide()
	end)

	local sort = TextButton("Sort", 50, SortNow)
	sort:SetPoint("TOPLEFT", PAD, -8)
	local options = TextButton("Options", 66, function() ns.ToggleOptions() end)
	options:SetPoint("LEFT", sort, "RIGHT", 4, 0)
	local keys = TextButton("Keys", 46, function()
		db.showKeys = not db.showKeys
		ns.Refresh()
	end)
	keys:SetPoint("LEFT", options, "RIGHT", 4, 0)

	local icon = window:CreateTexture(nil, "ARTWORK")
	icon:SetSize(22, 22)
	icon:SetPoint("TOPRIGHT", -30, -7)
	icon:SetTexture("Interface\\AddOns\\JPlayBags\\icon")

	grid = CreateFrame("Frame", nil, window)
	grid:SetPoint("TOPLEFT", PAD, -TOP)

	window.free = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	window.free:SetPoint("BOTTOMLEFT", PAD, 10)
	window.money = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	window.money:SetPoint("BOTTOMRIGHT", -PAD, 10)

	RestorePosition()
end

local function OnOpen()
	if db.sortOnOpen and not InCombatLockdown() then
		rearrangeUntil = GetTime() + 3
		C_Container.SortBags()
	end
	Layout()
end

---------------------------------------------------------------------------
-- Replacing the default bags: Blizzard's frames keep opening and closing as
-- usual (keys, bag buttons, vendors, mail), but invisibly. We follow them.
---------------------------------------------------------------------------

local hidden = CreateFrame("Frame")
hidden:Hide()

local blizzardFrames = {}
local syncPending = false

local function Sync()
	syncPending = false
	local open = false
	for _, frame in ipairs(blizzardFrames) do
		if frame:GetParent() ~= hidden then frame:SetParent(hidden) end
		if frame:IsShown() then open = true end
	end
	if open and not window:IsShown() then
		window:Show()
		OnOpen()
	elseif not open and window:IsShown() then
		window:Hide()
		if ns.options then ns.options:Hide() end
	end
end

-- Waiting one frame avoids flicker when Blizzard closes and reopens bags.
local function QueueSync()
	if not syncPending then
		syncPending = true
		C_Timer.After(0, Sync)
	end
end

local function HookBlizzardBags()
	local function Add(frame)
		if not frame then return end
		blizzardFrames[#blizzardFrames + 1] = frame
		frame:SetParent(hidden)
		hooksecurefunc(frame, "Show", QueueSync)
		hooksecurefunc(frame, "Hide", QueueSync)
		hooksecurefunc(frame, "SetShown", QueueSync)
	end
	Add(ContainerFrameCombinedBags)
	for i = 1, NUM_CONTAINER_FRAMES or 13 do
		Add(_G["ContainerFrame" .. i])
	end
end

---------------------------------------------------------------------------
-- Events and slash command
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 == addonName then
			JPlayBagsDB = JPlayBagsDB or {}
			db = JPlayBagsDB
			ApplyDefaults(db, DEFAULTS)
			db.order = ns.CleanOrder(db.order)
			ns.Migrate(db.order, db.positions)
			ns.db = db
		end
	elseif event == "PLAYER_LOGIN" then
		CreateWindow()
		HookBlizzardBags()
		for _, name in ipairs({
			"BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "ITEM_LOCK_CHANGED", "PLAYER_MONEY",
			"QUEST_ACCEPTED", "UNIT_QUEST_LOG_CHANGED", "MERCHANT_SHOW", "MERCHANT_CLOSED",
		}) do
			self:RegisterEvent(name)
		end
	elseif not window:IsShown() then
		layoutDirty = true
	elseif event == "BAG_UPDATE_DELAYED" then
		if db.liveArrange or layoutDirty or GetTime() < rearrangeUntil or signature ~= Signature() then
			Layout()
		else
			UpdateContents()
		end
	else
		UpdateContents()
	end
end)

SLASH_JPLAYBAGS1 = "/jplaybags"
SLASH_JPLAYBAGS2 = "/jpb"
SlashCmdList.JPLAYBAGS = function(message)
	message = message or ""
	local command, rest = message:match("^%s*(%S*)%s*(.-)%s*$")
	command = command:lower()

	if command == "" then
		ns.ToggleOptions()
	elseif command == "set" then
		local category = rest:match("^(%a+)")
		category = category and category:lower()
		local itemID = tonumber(rest:match("item:(%d+)"))
		if itemID and (ns.CATEGORY_NAMES[category] or category == "other") then
			db.overrides[itemID] = category
			Print("Item " .. itemID .. " now counts as: " .. category)
			ns.Refresh()
		else
			Print("Usage: /jpb set hearth|camp|tools|quest|food|reagent|grey|white|green|blue|epic|legendary|other [shift-click item]")
		end
	elseif command == "clear" then
		local itemID = tonumber(rest:match("item:(%d+)"))
		if itemID then
			db.overrides[itemID] = nil
			Print("Item " .. itemID .. " is automatic again.")
			ns.Refresh()
		else
			Print("Usage: /jpb clear [shift-click item]")
		end
	elseif command == "columns" then
		local n = tonumber(rest)
		if n and n >= 6 and n <= 16 then
			db.columns = math.floor(n)
			ns.Refresh()
		else
			Print("Usage: /jpb columns 6-16")
		end
	elseif command == "scale" then
		local n = tonumber(rest)
		if n and n >= 0.5 and n <= 1.5 then
			db.scale = n
			ns.Refresh()
		else
			Print("Usage: /jpb scale 0.5-1.5")
		end
	elseif command == "reset" then
		db.right, db.bottom = nil, nil
		RestorePosition()
		Print("Window position reset.")
	else
		Print("/jpb (options), set, clear, columns, scale, reset")
	end
end
