local _, ns = ...

local CHECKS = {
	{ "hideArt", "Hide the Blizzard bar art" },
	{ "flat", "Flat square buttons" },
	{ "emptyBackground", "Dark background on empty slots" },
	{ "hideKeys", "Hide keybind text" },
	{ "hideNames", "Hide macro names" },
}

local STEPPERS = {
	{ "spacing", "Spacing", -1, 30 },
	{ "border", "Border", 0, 6 },
}

local frame

local function Text(parent, font, text)
	local label = parent:CreateFontString(nil, "OVERLAY", font)
	label:SetText(text)
	return label
end

local function Create()
	frame = CreateFrame("Frame", "JPlayBarsOptions", UIParent, "BackdropTemplate")
	frame:SetSize(330, 290)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	frame:SetBackdropColor(0.06, 0.06, 0.06, 0.96)
	tinsert(UISpecialFrames, "JPlayBarsOptions")

	Text(frame, "GameFontNormalLarge", "JPlayBars"):SetPoint("TOPLEFT", 14, -12)
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	local y = -36
	for _, option in ipairs(CHECKS) do
		local key = option[1]
		local check = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
		check:SetPoint("TOPLEFT", 10, y)
		check:SetChecked(ns.db[key])
		check:SetScript("OnClick", function(self)
			ns.db[key] = self:GetChecked() and true or false
			ns.Apply()
			if key == "flat" and not ns.db[key] then print("JPlayBars: type /reload to get Blizzard's buttons back.") end
		end)
		Text(frame, "GameFontHighlightSmall", option[2]):SetPoint("LEFT", check, "RIGHT", 4, 0)
		y = y - 26
	end

	y = y - 6
	for _, stepper in ipairs(STEPPERS) do
		local key, name, low, high = stepper[1], stepper[2], stepper[3], stepper[4]
		local label = Text(frame, "GameFontHighlightSmall", "")
		local function Show()
			local value = ns.db[key]
			label:SetText(name .. ": " .. (value < 0 and "as in Edit Mode" or value .. " px"))
		end
		local function Button(text, x, change)
			local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
			button:SetSize(24, 22)
			button:SetPoint("TOPLEFT", x, y)
			button:SetText(text)
			button:SetScript("OnClick", function()
				ns.db[key] = math.max(low, math.min(high, ns.db[key] + change))
				Show()
				ns.Apply()
			end)
			return button
		end
		Button("-", 14, -1)
		label:SetPoint("LEFT", Button("+", 40, 1), "RIGHT", 8, 0)
		Show()
		y = y - 28
	end

	Text(frame, "GameFontDisableSmall", "Move and size the bars with Esc > Edit Mode.\nChanges made in combat apply when it ends.")
		:SetPoint("BOTTOMLEFT", 14, 12)
	frame:Hide()
	return frame
end

SLASH_JPLAYBARS1 = "/jpb"
SLASH_JPLAYBARS2 = "/jplaybars"
SlashCmdList.JPLAYBARS = function()
	if not ns.db then return end
	frame = frame or Create()
	frame:SetShown(not frame:IsShown())
end
