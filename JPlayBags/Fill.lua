-- Keeps the reagent bag and profession bags filled: whatever they can hold is
-- moved out of the normal bags, reagent bag first.
local _, ns = ...

local REAGENT_BAG = Enum.BagIndex.ReagentBag
local GIVE_UP = 3 -- tries before an item the game won't accept is left alone

local tries = {}
local pending = false

-- Don't move things while the player may be splitting a stack to sell or send.
local BUSY = { "MerchantFrame", "TradeFrame", "AuctionHouseFrame", "SendMailFrame" }

local function Busy()
	if InCombatLockdown() or GetCursorInfo() then return true end
	for _, name in ipairs(BUSY) do
		local frame = _G[name]
		if frame and frame:IsShown() then return true end
	end
	return false
end

-- The special bags in the order they should fill, and the normal bags.
local function Bags()
	local special, normal = {}, {}
	if REAGENT_BAG and (C_Container.GetContainerNumSlots(REAGENT_BAG) or 0) > 0 then
		special[1] = { bag = REAGENT_BAG }
	end
	for bag = 0, NUM_BAG_SLOTS do
		local _, family = C_Container.GetContainerNumFreeSlots(bag)
		if bag > 0 and family and family ~= 0 then
			special[#special + 1] = { bag = bag, family = family }
		else
			normal[#normal + 1] = bag
		end
	end
	return special, normal
end

local function Accepts(target, item)
	if target.bag == REAGENT_BAG then return item.reagent end
	return bit.band(item.family, target.family) ~= 0
end

-- A partial stack of the same item first, otherwise an empty slot.
local function FindSlot(special, item, used)
	for _, target in ipairs(special) do
		if Accepts(target, item) then
			local empty
			for slot = 1, C_Container.GetContainerNumSlots(target.bag) do
				if not used[target.bag * 100 + slot] then
					local there = C_Container.GetContainerItemInfo(target.bag, slot)
					if not there then
						empty = empty or slot
					elseif there.itemID == item.itemID and not there.isLocked and there.stackCount < item.maxStack then
						return target.bag, slot
					end
				end
			end
			if empty then return target.bag, empty end
		end
	end
end

local function Fill()
	pending = false
	if not ns.db or not ns.db.fillSpecial or Busy() then return end
	local special, normal = Bags()
	if #special == 0 then return end

	local used, seen = {}, {} -- one move per target slot in each pass
	for _, bag in ipairs(normal) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and not info.isLocked then
				local _, _, _, _, _, _, _, maxStack, equipLoc, _, _, _, _, _, _, _, reagent = C_Item.GetItemInfo(info.itemID)
				-- bags report the family they hold, not one they fit into
				if maxStack and equipLoc ~= "INVTYPE_BAG" then
					local item = {
						itemID = info.itemID,
						maxStack = maxStack,
						reagent = reagent,
						family = C_Item.GetItemFamily(info.itemID) or 0,
					}
					local key = bag .. ":" .. slot .. ":" .. info.itemID .. ":" .. info.stackCount
					local toBag, toSlot
					if (tries[key] or 0) < GIVE_UP then toBag, toSlot = FindSlot(special, item, used) end
					if toBag then
						used[toBag * 100 + toSlot] = true
						seen[key] = (tries[key] or 0) + 1
						C_Container.PickupContainerItem(bag, slot)
						C_Container.PickupContainerItem(toBag, toSlot)
						-- the move was refused: put it back rather than leave it on the cursor
						if GetCursorInfo() then ClearCursor() end
					elseif tries[key] then
						seen[key] = tries[key]
					end
				end
			end
		end
	end
	tries = seen
end

-- A short wait lets looting or a sort finish before anything is moved.
function ns.QueueFill()
	if pending then return end
	pending = true
	C_Timer.After(0.5, Fill)
end

local events = CreateFrame("Frame")
for _, name in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED", "MERCHANT_CLOSED" }) do
	events:RegisterEvent(name)
end
events:SetScript("OnEvent", ns.QueueFill)
ns.fillEvents = events
