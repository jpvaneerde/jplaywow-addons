local _, ns = ...

local BARS = {
	"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
	"MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar",
}

ns.DEFAULTS = {
	hideArt = true,
	flat = true,
	emptyBackground = true,
	hideKeys = false,
	hideNames = false,
	spacing = 2, -- screen pixels, -1 leaves it to Edit Mode
	border = 0, -- screen pixels
}

local extras = {} -- our own textures, per button

local function EachBar(callback)
	for _, name in ipairs(BARS) do
		local bar = _G[name]
		if bar and bar.actionButtons then callback(bar) end
	end
end

-- One screen pixel, in the units of a frame.
local function Pixel(frame)
	local _, height = GetPhysicalScreenSize()
	return 768 / height / frame:GetEffectiveScale()
end

-- Places the button containers the way Blizzard's grid does, with our spacing.
function ns.Space(bar)
	if InCombatLockdown() then
		ns.pending = true
		return
	end
	local spacing = ns.db.spacing
	if spacing < 0 and not bar.jpbSpaced then return end

	local shown = bar.shownButtonContainers
	if not shown or #shown == 0 then return end
	local gap
	if spacing < 0 then
		gap = math.max(bar.minButtonPadding, bar.buttonPadding)
	else
		gap = spacing * Pixel(bar)
	end

	local stride = math.ceil(#shown / bar.numRows)
	local right = bar.addButtonsToRight and 1 or -1
	local up = bar.addButtonsToTop and 1 or -1
	local point = (bar.addButtonsToTop and "BOTTOM" or "TOP") .. (bar.addButtonsToRight and "LEFT" or "RIGHT")
	local columns, rows, width, height, scale = 0, 0, 0, 0, 1
	for i, container in ipairs(shown) do
		local along, across = (i - 1) % stride, math.floor((i - 1) / stride)
		local column, row = along, across
		if not bar.isHorizontal then column, row = across, along end
		scale = container:GetScale()
		width, height = container:GetWidth(), container:GetHeight()
		container:ClearAllPoints()
		-- offsets are in the container's own scale, the gap is in the bar's
		container:SetPoint(point, bar, point,
			right * column * (width + gap / scale), up * row * (height + gap / scale))
		columns, rows = math.max(columns, column + 1), math.max(rows, row + 1)
	end
	bar:SetSize(columns * width * scale + (columns - 1) * gap, rows * height * scale + (rows - 1) * gap)
	bar.jpbSpaced = spacing >= 0 or nil
end

local function SetAlpha(region, hidden)
	if region then region:SetAlpha(hidden and 0 or 1) end
end

local function HideDividers()
	for _, pool in ipairs({ MainActionBar.HorizontalDividersPool, MainActionBar.VerticalDividersPool }) do
		for divider in pool:EnumerateActive() do divider:SetAlpha(ns.db.hideArt and 0 or 1) end
	end
end

local function Extra(button)
	local extra = extras[button]
	if extra then return extra end
	extra = { edges = {} }
	extra.background = button:CreateTexture(nil, "BACKGROUND", nil, -8)
	extra.background:SetAllPoints(button.icon)
	extra.background:SetColorTexture(0, 0, 0, 0.45)
	for i = 1, 4 do
		extra.edges[i] = button:CreateTexture(nil, "OVERLAY", nil, 2)
		extra.edges[i]:SetColorTexture(0, 0, 0, 1)
	end
	extras[button] = extra
	return extra
end

local function Border(button, extra)
	local size = ns.db.border * Pixel(button)
	local top, bottom, left, right = extra.edges[1], extra.edges[2], extra.edges[3], extra.edges[4]
	for _, edge in ipairs(extra.edges) do
		edge:ClearAllPoints()
		edge:SetShown(size > 0)
	end
	if size <= 0 then return end
	top:SetPoint("TOPLEFT", button)
	top:SetPoint("TOPRIGHT", button)
	top:SetHeight(size)
	bottom:SetPoint("BOTTOMLEFT", button)
	bottom:SetPoint("BOTTOMRIGHT", button)
	bottom:SetHeight(size)
	left:SetPoint("TOPLEFT", button)
	left:SetPoint("BOTTOMLEFT", button)
	left:SetWidth(size)
	right:SetPoint("TOPRIGHT", button)
	right:SetPoint("BOTTOMRIGHT", button)
	right:SetWidth(size)
end

local function Overlay(button, texture, r, g, b, a)
	if not texture then return end
	texture:SetColorTexture(r, g, b, a)
	texture:ClearAllPoints()
	texture:SetAllPoints(button.icon)
end

function ns.Style(button)
	local extra = Extra(button)
	local flat = ns.db.flat
	if flat then
		-- the game shows these again when it updates a button, but keeps the alpha
		button.NormalTexture:SetAlpha(0)
		if button.IconMask then button.icon:RemoveMaskTexture(button.IconMask) end
		button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		button.icon:ClearAllPoints()
		button.icon:SetAllPoints(button)
		Overlay(button, button.PushedTexture, 0, 0, 0, 0.4)
		Overlay(button, button.HighlightTexture, 1, 1, 1, 0.2)
		Overlay(button, button.CheckedTexture, 1, 0.85, 0.3, 0.35)
		for _, cooldown in ipairs({ button.cooldown, button.chargeCooldown, button.lossOfControlCooldown }) do
			cooldown:ClearAllPoints()
			cooldown:SetAllPoints(button.icon)
		end
	end
	SetAlpha(button.SlotArt, flat or ns.db.hideArt)
	SetAlpha(button.SlotBackground, flat or ns.db.hideArt)
	extra.background:SetShown(flat and ns.db.emptyBackground)
	Border(button, extra)
	SetAlpha(button.HotKey, ns.db.hideKeys)
	SetAlpha(button.Name, ns.db.hideNames)
end

local function ApplyArt()
	SetAlpha(MainActionBar.BorderArt, ns.db.hideArt)
	SetAlpha(MainActionBar.EndCaps, ns.db.hideArt)
	SetAlpha(MainActionBar.ActionBarPageNumber, ns.db.hideArt)
	if MainActionBar.HorizontalDividersPool then HideDividers() end
end

function ns.Apply()
	if InCombatLockdown() then
		ns.pending = true
		return
	end
	ns.pending = nil
	ApplyArt()
	EachBar(function(bar)
		for _, button in ipairs(bar.actionButtons) do ns.Style(button) end
		ns.Space(bar)
	end)
end

local function Hook()
	EachBar(function(bar)
		-- runs after every Blizzard layout, including Edit Mode changes
		hooksecurefunc(bar, "Layout", ns.Space)
		for _, button in ipairs(bar.actionButtons) do
			if button.UpdateButtonArt then
				hooksecurefunc(button, "UpdateButtonArt", function(self)
					if not InCombatLockdown() then ns.Style(self) else ns.pending = true end
				end)
			end
		end
	end)
	if MainActionBar.UpdateDividers then
		hooksecurefunc(MainActionBar, "UpdateDividers", function()
			if MainActionBar.HorizontalDividersPool then HideDividers() end
		end)
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		JPlayBarsDB = JPlayBarsDB or {}
		for key, value in pairs(ns.DEFAULTS) do
			if JPlayBarsDB[key] == nil then JPlayBarsDB[key] = value end
		end
		ns.db = JPlayBarsDB
		Hook()
		ns.Apply()
	elseif ns.db and (event ~= "PLAYER_REGEN_ENABLED" or ns.pending) then
		ns.Apply()
	end
end)
