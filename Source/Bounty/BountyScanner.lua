-- BountyScanner.lua - Synastria Bounty Board Integration
-- Uses server API to get bounty data - no need to open the menu!

PointBlankSniper.Bounty = PointBlankSniper.Bounty or {}

local Bounty = PointBlankSniper.Bounty

-- Constants
local BOUNTY_DATA_TYPE = 31 -- Server data type for bounties

-- 3.3.5 compatibility: BreakUpLargeNumbers doesn't exist
local function FormatNumber(num)
    if not num then return "0" end
    local formatted = tostring(math.floor(num))
    local k
    while true do
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", '%1,%2')
        if k == 0 then break end
    end
    return formatted
end

-- Cache of bounty data: itemId -> {amount (copper), amountGold, itemName}
Bounty.cache = {}
Bounty.lastScan = 0
Bounty.SCAN_COOLDOWN = 5 -- seconds between cache refreshes

-- Scan all bounties from server API and cache them
function Bounty:ScanBounties()
    local now = GetTime()
    if now - self.lastScan < self.SCAN_COOLDOWN then
        return self.cache
    end
    
    if not GetCustomGameDataCount or not GetCustomGameDataIndex or not GetCustomGameData then
        return self.cache
    end
    
    self.lastScan = now
    wipe(self.cache)
    
    local totalBounties = GetCustomGameDataCount(BOUNTY_DATA_TYPE) or 0
    
    for i = 0, totalBounties do
        local itemId = GetCustomGameDataIndex(BOUNTY_DATA_TYPE, i)
        if itemId and itemId > 0 then
            local amountGold = GetCustomGameData(BOUNTY_DATA_TYPE, itemId) or 0
            if amountGold > 0 then
                local itemName = GetItemInfo(itemId)
                self.cache[itemId] = {
                    amount = amountGold * 10000, -- Convert gold to copper
                    amountGold = FormatNumber(amountGold),
                    itemName = itemName,
                }
            end
        end
    end
    
    return self.cache
end

-- Alias for backwards compatibility
Bounty.ScanBountyBoard = Bounty.ScanBounties

-- Get bounty for a specific item ID
function Bounty:GetBounty(itemId)
    -- Refresh cache if needed
    self:ScanBounties()
    return self.cache[itemId]
end

-- Get all cached bounties
function Bounty:GetAllBounties()
    self:ScanBounties()
    return self.cache
end

-- Check if an item has a bounty
function Bounty:HasBounty(itemId)
    return self:GetBounty(itemId) ~= nil
end

-- Calculate profit: bounty - ahPrice
-- Returns profit in copper, or nil if no bounty
function Bounty:CalculateProfit(itemId, ahPriceCopper)
    local bounty = self:GetBounty(itemId)
    if not bounty then return nil end
    return bounty.amount - ahPriceCopper
end

-- Check if buying this item for AH price would be profitable
function Bounty:IsProfitable(itemId, ahPriceCopper)
    local profit = self:CalculateProfit(itemId, ahPriceCopper)
    return profit and profit > 0
end

-- Format copper as gold string
function Bounty:FormatGold(copper)
    if not copper then return "0g" end
    local gold = math.floor(copper / 10000)
    return FormatNumber(gold) .. "g"
end

-- Get count of bounties
function Bounty:GetBountyCount()
    if GetCustomGameDataCount then
        return GetCustomGameDataCount(BOUNTY_DATA_TYPE) or 0
    end
    return 0
end

-- Debug: Print all cached bounties
function Bounty:PrintCache()
    self:ScanBounties()
    
    print("|cff00ff00[PBS Bounty]|r Cached bounties (top 20 by value):")
    
    local sorted = {}
    for itemId, data in pairs(self.cache) do
        table.insert(sorted, {itemId = itemId, data = data})
    end
    table.sort(sorted, function(a, b) return a.data.amount > b.data.amount end)
    
    for i = 1, math.min(20, #sorted) do
        local entry = sorted[i]
        local link = select(2, GetItemInfo(entry.itemId)) or ("[" .. entry.itemId .. "]")
        print(string.format("  %s - %sg", link, entry.data.amountGold))
    end
    
    local total = self:GetBountyCount()
    if total > 20 then
        print(string.format("  ... and %d more", total - 20))
    end
end

-- Slash command for testing
SLASH_PBSBOUNTY1 = "/pbsbounty"
SlashCmdList["PBSBOUNTY"] = function(msg)
    if msg == "scan" then
        Bounty:ScanBounties()
        Bounty:PrintCache()
    elseif msg == "clear" then
        wipe(Bounty.cache)
        print("|cff00ff00[PBS Bounty]|r Cache cleared")
    else
        print("|cff00ff00[PBS Bounty]|r Commands:")
        print("  /pbsbounty scan - Scan and show all bounties")
        print("  /pbsbounty clear - Clear bounty cache")
    end
end
