-- A button on the minimap that opens the export window. Drag it around the
-- edge; "/jws minimap" hides or shows it.
local DEFAULT_ANGLE = 200

local db, button

local function Place()
	local angle = math.rad(db.minimapAngle or DEFAULT_ANGLE)
	local radius = Minimap:GetWidth() / 2 + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function Drag()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	local cx, cy = Minimap:GetCenter()
	db.minimapAngle = math.deg(math.atan2(y / scale - cy, x / scale - cx))
	Place()
end

local function Create()
	button = CreateFrame("Button", "JplayWowFStatsMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local icon = button:CreateTexture(nil, "BACKGROUND")
	icon:SetTexture("Interface\\AddOns\\JplayWowFStats\\icon")
	icon:SetSize(21, 21)
	icon:SetPoint("CENTER")

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function() SlashCmdList.JPLAYWOWFSTATS("") end)
	button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", Drag) end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("JplayWowFStats")
		GameTooltip:AddLine("Click to export your character", 1, 1, 1)
		GameTooltip:AddLine("Drag to move, /jws minimap to hide", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	Place()
	if db.minimapHidden then button:Hide() end
end

local export = SlashCmdList.JPLAYWOWFSTATS
SlashCmdList.JPLAYWOWFSTATS = function(msg)
	if (msg or ""):lower():match("^%s*minimap%s*$") and button then
		db.minimapHidden = not db.minimapHidden
		button:SetShown(not db.minimapHidden)
		print("|cff66ccffJplayWowFStats:|r minimap button " .. (db.minimapHidden and "hidden" or "shown") .. ".")
	else
		export()
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
	JplayWowFStatsDB = JplayWowFStatsDB or {}
	db = JplayWowFStatsDB
	Create()
end)
