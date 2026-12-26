local addonName, ns = ...

local db
local cache, equipped, context = {}, nil, nil
local refreshPending = false
local window

local function Print(text)
	print("|cff66ccffJPlayBags Upgrades:|r " .. text)
end

---------------------------------------------------------------------------
-- Spec: the talent tree with the most points, unless one was chosen
---------------------------------------------------------------------------

local function TreePoints()
	local configID = C_ClassTalents.GetActiveConfigID()
	local config = configID and C_Traits.GetConfigInfo(configID)
	local treeID = config and config.treeIDs and config.treeIDs[1]
	if not treeID then return end

	local groups = C_Traits.GetGroupDisplayInfoByTreeID(treeID)
	if not groups or #groups == 0 then return end
	table.sort(groups, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)

	local ids, spent = {}, {}
	for i, group in ipairs(groups) do ids[i] = group.groupID end
	for _, group in ipairs(C_Traits.GetGroupCurrencyInfo(configID, ids) or {}) do
		local currency = group.currencyInfos and group.currencyInfos[1]
		if currency then spent[group.traitNodeGroupID] = currency.spent or 0 end
	end

	local points = {}
	for i, id in ipairs(ids) do points[i] = spent[id] or 0 end
	return points
end

local function ActiveSpec(class)
	local specs = ns.SPECS[class]
	if db.spec and specs[db.spec] then return specs[db.spec], "chosen" end

	local ok, points = pcall(TreePoints)
	local tree, most = nil, 0
	if ok and points then
		for i, value in ipairs(points) do
			if value > most then tree, most = i, value end
		end
	end
	if tree then
		for _, spec in ipairs(specs) do
			if spec.tree == tree then return spec, "from your talents" end
		end
	end
	return specs[ns.LEVELING_SPEC[class]], "no talents yet"
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

local function ReadItem(link, class)
	local _, _, _, equipLoc, _, classID, subClassID = C_Item.GetItemInfoInstant(link)
	local raw = C_Item.GetItemStats(link)
	if not raw then return end -- not loaded yet
	return { link = link, equipLoc = equipLoc, classID = classID, subClassID = subClassID, stats = ns.Stats(raw, class) }
end

local function HitFor(class, spec)
	if spec.caster then
		return GetCombatRatingBonus(CR_HIT_SPELL) + GetSpellHitModifier()
	end
	local ranged = class == "HUNTER" and not spec.melee
	return GetCombatRatingBonus(ranged and CR_HIT_RANGED or CR_HIT_MELEE) + GetHitModifier()
end

local function Context()
	if context then return context end
	local _, class = UnitClass("player")
	local level = UnitLevel("player")
	local spec, source = ActiveSpec(class)
	context = { class = class, level = level, spec = spec, source = source }
	return context
end

-- A slot we can't read yet is left out, so nothing is compared against it.
local function Equipped(class)
	if equipped then return equipped end
	equipped = {}
	for slot = 1, 18 do
		local link = GetInventoryItemLink("player", slot)
		if link then
			equipped[slot] = ReadItem(link, class) or { unknown = true, stats = {} }
		else
			equipped[slot] = false
		end
	end
	return equipped
end

-- Gain of this item for one spec (the current one unless told otherwise).
local function Evaluate(link, spec)
	local c = Context()
	spec = spec or c.spec
	cache[link] = cache[link] or {}
	local cached = cache[link][spec]
	if cached ~= nil then
		return cached.gain, cached.percent, cached.change
	end

	local item = ReadItem(link, c.class)
	if not item then return end

	local gain, percent, change
	if ns.Allowed(c.class, c.level, item, db.allowLighter) then
		local worn = Equipped(c.class)
		local known = true
		for _, slot in ipairs(ns.Slots(item.equipLoc)) do
			if worn[slot] and worn[slot].unknown then known = false end
		end
		if known then
			gain, percent, change = ns.Compare(item, worn, ns.Weights(spec, c.level), c.class, c.level, spec,
				HitFor(c.class, spec))
		end
	end
	cache[link][spec] = { gain = gain, percent = percent, change = change }
	return gain, percent, change
end

local function RequiredLevel(link)
	local minLevel = select(5, C_Item.GetItemInfo(link))
	if minLevel and minLevel > Context().level then return minLevel end
end

local GREY = { 0.75, 0.75, 0.75 }
local RED = "|cffff2020"

-- Text after the spec name. A downgrade carries its own red colour code, so the
-- spec name in front keeps its colour.
local function Amount(gain, percent, change)
	if gain then return percent and string.format("+%.0f%%", percent) or "upgrade (empty slot)" end
	if not change then return "no upgrade" end -- nothing to compare against
	local rounded = math.floor(change + 0.5)
	if rounded < 0 then return RED .. rounded .. "%|r" end
	-- too small to count as an upgrade
	return rounded > 0 and "+" .. rounded .. "% (minor)" or "0%"
end

-- What to say about a piece of gear: the current spec first. Returns nil for
-- things that aren't gear or can't be read yet, else lines and the current gain.
local function Report(link)
	local c = Context()
	local item = ReadItem(link, c.class)
	if not item or not ns.Slots(item.equipLoc) then return end

	if not ns.Allowed(c.class, c.level, item, db.allowLighter) then
		local why = item.classID == 4 and "Not your armor type" or "Your class can't use this"
		return { { text = why, color = GREY } }
	end

	local worn = Equipped(c.class)
	for _, slot in ipairs(ns.Slots(item.equipLoc)) do
		if worn[slot] then
			if worn[slot].unknown then return end
			if worn[slot].link == link then return { { text = "You are wearing this", color = GREY } } end
		end
	end

	local gain, percent, change = Evaluate(link, c.spec)
	local lines = { { text = c.spec.name .. ": " .. Amount(gain, percent, change), color = c.spec.color, bold = true } }
	for _, spec in ipairs(ns.SPECS[c.class]) do
		if spec ~= c.spec then
			lines[#lines + 1] = { text = spec.name .. ": " .. Amount(Evaluate(link, spec)), color = GREY }
		end
	end
	local level = RequiredLevel(link)
	if level then
		lines[#lines + 1] = { text = "Usable at level " .. level, color = GREY }
		gain = nil -- no arrow yet
	end
	return lines, gain
end

---------------------------------------------------------------------------
-- Bag arrows
---------------------------------------------------------------------------

local function ShowArrow(owner, show)
	local arrow = owner.JPlayUpgradeArrow
	if show then
		if not arrow then
			arrow = owner:CreateTexture(nil, "OVERLAY", nil, 7)
			arrow:SetAtlas("bags-greenarrow", true)
			arrow:SetPoint("TOPLEFT", -1, 1)
			owner.JPlayUpgradeArrow = arrow
		end
		arrow:Show()
	elseif arrow then
		arrow:Hide()
	end
end

local function Decorate(button, _, _, info)
	local link = info and info.hyperlink
	ShowArrow(button, link and Evaluate(link) and not RequiredLevel(link))
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------

-- Tooltip lines are reused by the game, so a restyled line has to be put back.
local boldFont
local boldLines = {}

local function BoldFont()
	if not boldFont then
		local file, size = GameTooltipText:GetFont()
		boldFont = CreateFont("JPlayUpgradeBoldFont")
		boldFont:SetFont(file, size + 2, "OUTLINE")
	end
	return boldFont
end

local function RestoreFonts(tooltip)
	for line, owner in pairs(boldLines) do
		if owner == tooltip then
			line:SetFontObject(GameTooltipText)
			boldLines[line] = nil
		end
	end
end

local function AddLine(tooltip, entry)
	local color = entry.color
	tooltip:AddLine(entry.text, color[1], color[2], color[3])
	if not entry.bold then return end
	local line = _G[tooltip:GetName() .. "TextLeft" .. tooltip:NumLines()]
	if not line then return end
	line:SetFontObject(BoldFont())
	line:SetTextColor(color[1], color[2], color[3])
	boldLines[line] = tooltip
end

local function HookTooltip()
	if not (TooltipDataProcessor and Enum.TooltipDataType) then return end
	local tooltips = { [GameTooltip] = true }
	if ItemRefTooltip then tooltips[ItemRefTooltip] = true end -- links clicked in chat
	for tooltip in pairs(tooltips) do
		tooltip:HookScript("OnTooltipCleared", RestoreFonts)
	end
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
		if not tooltips[tooltip] or not tooltip.GetItem then return end
		local _, link = tooltip:GetItem()
		if not link then return end
		for _, entry in ipairs(Report(link) or {}) do
			AddLine(tooltip, entry)
		end
	end)
end

---------------------------------------------------------------------------
-- Loot roll popups: arrow on the icon, percentages beside the popup
---------------------------------------------------------------------------

local rollFrames = {}

local function UpdateRoll(frame)
	local link = frame.rollID and GetLootRollItemLink(frame.rollID)
	local lines, gain
	if link then lines, gain = Report(link) end

	local texts = frame.JPlayTexts
	for i = 1, math.max(#texts, lines and #lines or 0) do
		local entry = lines and lines[i]
		local text = texts[i]
		if entry then
			if not text then
				text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				if i == 1 then
					text:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, -6)
				else
					text:SetPoint("TOPLEFT", texts[i - 1], "BOTTOMLEFT", 0, -2)
				end
				texts[i] = text
			end
			text:SetFontObject(entry.bold and BoldFont() or GameFontHighlightSmall)
			text:SetTextColor(entry.color[1], entry.color[2], entry.color[3])
			text:SetText(entry.text)
			text:Show()
		elseif text then
			text:Hide()
		end
	end
	ShowArrow(frame.IconFrame, gain ~= nil)
end

local function UpdateRolls()
	for _, frame in ipairs(rollFrames) do
		if frame:IsShown() then UpdateRoll(frame) end
	end
end

local function HookRolls()
	for i = 1, NUM_GROUP_LOOT_FRAMES or 4 do
		local frame = _G["GroupLootFrame" .. i]
		if frame then
			frame.JPlayTexts = {}
			rollFrames[#rollFrames + 1] = frame
			frame:HookScript("OnShow", UpdateRoll)
		end
	end
end

local function Reset()
	cache, equipped, context = {}, nil, nil
	if not refreshPending then
		refreshPending = true
		C_Timer.After(0.3, function()
			refreshPending = false
			JPlayBags_API.Refresh()
			UpdateRolls()
			if window and window:IsShown() then window.Update() end
		end)
	end
end

---------------------------------------------------------------------------
-- Options
---------------------------------------------------------------------------

local function CreateOptions()
	local _, class = UnitClass("player")
	local specs = ns.SPECS[class]

	window = CreateFrame("Frame", "JPlayBagsUpgradeOptions", UIParent, "BackdropTemplate")
	window:SetSize(250, 130 + #specs * 26)
	window:SetPoint("CENTER")
	window:SetFrameStrata("FULLSCREEN_DIALOG")
	window:EnableMouse(true)
	window:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	window:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
	tinsert(UISpecialFrames, "JPlayBagsUpgradeOptions")

	local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 14, -12)
	title:SetText("Upgrade arrows")
	local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	local status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("TOPLEFT", 14, -36)

	local buttons = {}
	local function Choose(index)
		db.spec = index
		Reset()
		window.Update()
	end
	for i = 0, #specs do
		local button = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
		button:SetSize(222, 22)
		button:SetPoint("TOPLEFT", 14, -56 - i * 26)
		button:SetScript("OnClick", function() Choose(i > 0 and i or nil) end)
		buttons[i] = button
	end

	local lighter = CreateFrame("CheckButton", nil, window, "UICheckButtonTemplate")
	lighter:SetPoint("BOTTOMLEFT", 10, 8)
	lighter:SetChecked(db.allowLighter)
	lighter:SetScript("OnClick", function(self)
		db.allowLighter = self:GetChecked() and true or false
		Reset()
	end)
	local label = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetPoint("LEFT", lighter, "RIGHT", 4, 0)
	label:SetText("Also allow lighter armor")

	window.Update = function()
		local c = Context()
		status:SetText("Using: " .. c.spec.name .. " (" .. c.source .. "), level " .. c.level)
		for i = 0, #specs do
			local text = i == 0 and "Automatic (talents)" or specs[i].name
			local selected = (db.spec or 0) == i
			buttons[i]:SetText(selected and ("> " .. text .. " <") or text)
		end
	end
	window:Hide()
end

local function ToggleOptions()
	if not window then CreateOptions() end
	window:SetShown(not window:IsShown())
	if window:IsShown() then window.Update() end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 == addonName then
			JPlayBagsUpgradesDB = JPlayBagsUpgradesDB or {}
			db = JPlayBagsUpgradesDB
		end
	elseif event == "PLAYER_LOGIN" then
		JPlayBags_API.OnButtonUpdate(Decorate)
		JPlayBags_API.OpenUpgradeOptions = ToggleOptions
		HookTooltip()
		HookRolls()
		for _, name in ipairs({
			"PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD",
			"TRAIT_CONFIG_UPDATED", "GET_ITEM_INFO_RECEIVED",
		}) do
			self:RegisterEvent(name)
		end
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		UpdateRolls()
		-- only matters while something is still unread
		if equipped then
			for slot = 1, 18 do
				if equipped[slot] and equipped[slot].unknown then return Reset() end
			end
		end
	else
		Reset()
	end
end)

SLASH_JPLAYUPGRADES1 = "/jpu"
SlashCmdList.JPLAYUPGRADES = ToggleOptions
