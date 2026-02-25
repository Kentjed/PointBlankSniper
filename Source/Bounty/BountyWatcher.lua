-- BountyWatcher.lua - Monitors for new bounty postings via server API
-- No need to open the bounty menu - queries server data directly!

PointBlankSniper.Bounty = PointBlankSniper.Bounty or {}

local Bounty = PointBlankSniper.Bounty

Bounty.Watcher = Bounty.Watcher or {}
local Watcher = Bounty.Watcher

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

-- State
Watcher.knownBounties = {}      -- itemId -> {amount, firstSeen}
Watcher.currentBounties = {}    -- itemId -> amount (from latest scan)
Watcher.watcherEnabled = true
Watcher.pollInterval = 30       -- Check every 30 seconds
Watcher.lastPoll = 0

-- Initialize from saved variables
function Watcher:Init()
    -- Check if server API exists
    if not GetCustomGameData or not GetCustomGameDataCount or not GetCustomGameDataIndex then
        print("|cffff0000[PBS Bounty Watcher]|r Server API not available!")
        return false
    end
    
    -- Load saved data
    if PointBlankSniperBountyDB then
        self.knownBounties = PointBlankSniperBountyDB.knownBounties or {}
    end
    
    local known = self:CountKnown()
    print("|cff00ff00[PBS Bounty Watcher]|r Loaded - tracking " .. known .. " known bounties")
    
    -- Do initial scan
    self:ScanBounties()
    
    return true
end

function Watcher:CountKnown()
    local count = 0
    for _ in pairs(self.knownBounties) do count = count + 1 end
    return count
end

-- Save to SavedVariables
function Watcher:Save()
    PointBlankSniperBountyDB = PointBlankSniperBountyDB or {}
    PointBlankSniperBountyDB.knownBounties = self.knownBounties
end

-- Scan all bounties from server API
function Watcher:ScanBounties()
    if not GetCustomGameDataCount then return {} end
    
    local totalBounties = GetCustomGameDataCount(BOUNTY_DATA_TYPE) or 0
    
    wipe(self.currentBounties)
    
    for i = 0, totalBounties do
        local itemId = GetCustomGameDataIndex(BOUNTY_DATA_TYPE, i)
        if itemId and itemId > 0 then
            local amount = GetCustomGameData(BOUNTY_DATA_TYPE, itemId) or 0
            if amount > 0 then
                self.currentBounties[itemId] = amount
            end
        end
    end
    
    return self.currentBounties
end

-- Check for new bounties
function Watcher:CheckForNewBounties()
    if not self.watcherEnabled then return end
    
    -- Scan current bounties from server
    self:ScanBounties()
    
    local newBounties = {}
    
    for itemId, amount in pairs(self.currentBounties) do
        local known = self.knownBounties[itemId]
        
        -- New bounty if we haven't seen this item, OR if amount increased significantly
        if not known then
            -- Brand new bounty
            table.insert(newBounties, {
                itemId = itemId,
                amount = amount,
                isNew = true,
            })
            self.knownBounties[itemId] = {
                amount = amount,
                firstSeen = time(),
            }
        elseif amount > (known.amount or 0) * 1.1 then
            -- Bounty increased by more than 10%
            table.insert(newBounties, {
                itemId = itemId,
                amount = amount,
                oldAmount = known.amount,
                isIncrease = true,
            })
            self.knownBounties[itemId].amount = amount
        end
    end
    
    -- Alert on new bounties
    if #newBounties > 0 then
        self:AlertNewBounties(newBounties)
        self:Save()
    end
    
    return newBounties
end

-- Format gold amount (input is in gold, not copper for this API)
local function FormatGold(amount)
    if not amount then return "?" end
    return FormatNumber(amount) .. "g"
end

-- Alert the player about new bounties
function Watcher:AlertNewBounties(bounties)
    -- First, try to cache all item info
    for _, bounty in ipairs(bounties) do
        GetItemInfo(bounty.itemId) -- Request cache
    end
    
    -- Small delay to let items cache, then show alert
    local alertFrame = CreateFrame("Frame")
    alertFrame.elapsed = 0
    alertFrame.bounties = bounties
    alertFrame:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = self.elapsed + elapsed
        if self.elapsed >= 0.5 then
            self:SetScript("OnUpdate", nil)
            Watcher:ShowBountyAlert(self.bounties)
        end
    end)
end

function Watcher:ShowBountyAlert(bounties)
    print(" ")
    print("|cff00ff00+------------------------------------------|r")
    print("|cff00ff00|      NEW BOUNTIES DETECTED!              ||r")
    print("|cff00ff00+------------------------------------------|r")
    
    for _, bounty in ipairs(bounties) do
        local itemName, itemLink = GetItemInfo(bounty.itemId)
        
        -- Build display string
        local displayName
        if itemLink then
            displayName = itemLink
        elseif itemName then
            displayName = itemName
        else
            displayName = "|cffffffff[Unknown Item " .. bounty.itemId .. "]|r"
        end
        
        if bounty.isNew then
            print(string.format("  |cff00ff00NEW:|r %s - |cffFFD700%s|r",
                displayName,
                FormatGold(bounty.amount)
            ))
        elseif bounty.isIncrease then
            print(string.format("  |cff00ffff↑ UP:|r %s - |cffFFD700%s|r (was %s)",
                displayName,
                FormatGold(bounty.amount),
                FormatGold(bounty.oldAmount)
            ))
        end
        
        -- Store in recent bounties for BountyFarm addon
        Watcher.recentBounties = Watcher.recentBounties or {}
        table.insert(Watcher.recentBounties, 1, {
            itemId = bounty.itemId,
            itemName = itemName or ("Item " .. bounty.itemId),
            itemLink = itemLink,
            amount = bounty.amount,
            isNew = bounty.isNew,
            isIncrease = bounty.isIncrease,
            oldAmount = bounty.oldAmount,
            timestamp = time(),
        })
        
        -- Keep only last 50 recent
        while #Watcher.recentBounties > 50 do
            table.remove(Watcher.recentBounties)
        end
        
        -- Also update the main bounty cache for sniper integration
        if Bounty.cache then
            Bounty.cache[bounty.itemId] = {
                amount = bounty.amount * 10000,
                amountGold = FormatGold(bounty.amount),
                itemName = itemName,
            }
        end
    end
    
    print(" ")
    
    -- Play alert sound
    PlaySound(8959)
    
    -- Raid warning for first item
    if bounties[1] then
        local first = bounties[1]
        local name = GetItemInfo(first.itemId) or ("Item " .. first.itemId)
        RaidNotice_AddMessage(RaidWarningFrame,
            string.format("NEW BOUNTY: %s - %s!",
                name,
                FormatGold(first.amount)),
            ChatTypeInfo["RAID_WARNING"])
    end
end

-- Background polling frame
local pollFrame = CreateFrame("Frame")
pollFrame.elapsed = 0

pollFrame:SetScript("OnUpdate", function(self, elapsed)
    self.elapsed = self.elapsed + elapsed
    
    if self.elapsed >= Watcher.pollInterval then
        self.elapsed = 0
        
        if Watcher.watcherEnabled then
            Watcher:CheckForNewBounties()
        end
    end
end)

-- Force an immediate check
function Watcher:ForceCheck()
    pollFrame.elapsed = Watcher.pollInterval -- Trigger on next frame
end

-- Get all current bounties (for sniper integration)
function Watcher:GetAllBounties()
    if not self.currentBounties or next(self.currentBounties) == nil then
        self:ScanBounties()
    end
    return self.currentBounties
end

-- Get bounty for specific item
function Watcher:GetBounty(itemId)
    if not self.currentBounties or next(self.currentBounties) == nil then
        self:ScanBounties()
    end
    return self.currentBounties[itemId]
end

-- Clear known bounties (to re-alert on everything)
function Watcher:ClearKnown()
    wipe(self.knownBounties)
    self:Save()
    print("|cff00ff00[PBS Bounty Watcher]|r Cleared all known bounties - will re-alert on next scan")
    self:ForceCheck()
end

-- List all current bounties
function Watcher:ListAll()
    self:ScanBounties()
    
    local sorted = {}
    for itemId, amount in pairs(self.currentBounties) do
        table.insert(sorted, {itemId = itemId, amount = amount})
    end
    table.sort(sorted, function(a, b) return a.amount > b.amount end)
    
    print("|cff00ff00[PBS Bounty Watcher]|r Current bounties (top 20 by value):")
    for i = 1, math.min(20, #sorted) do
        local b = sorted[i]
        local link = select(2, GetItemInfo(b.itemId)) or ("[" .. b.itemId .. "]")
        print(string.format("  %s - |cffFFD700%s|r", link, FormatGold(b.amount)))
    end
    print(string.format("  ... and %d more (total: %d bounties)", 
        math.max(0, #sorted - 20), #sorted))
end

-- Set poll interval
function Watcher:SetInterval(seconds)
    self.pollInterval = seconds
    print("|cff00ff00[PBS Bounty Watcher]|r Poll interval set to " .. seconds .. " seconds")
end

-- Initialize on load
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:RegisterEvent("PLAYER_LOGOUT")
initFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == "PointBlankSniper" then
        -- Delay init slightly to ensure everything is loaded
        local delayFrame = CreateFrame("Frame")
        delayFrame.elapsed = 0
        delayFrame:SetScript("OnUpdate", function(self, elapsed)
            self.elapsed = self.elapsed + elapsed
            if self.elapsed >= 3 then
                self:SetScript("OnUpdate", nil)
                Watcher:Init()
            end
        end)
    elseif event == "PLAYER_LOGOUT" then
        Watcher:Save()
    end
end)

-- Slash commands
local baseHandler = SlashCmdList["PBSBOUNTY"]
SlashCmdList["PBSBOUNTY"] = function(msg)
    local cmd, arg = msg:match("^(%S+)%s*(.*)$")
    cmd = cmd or msg
    
    if cmd == "watch" then
        Watcher.watcherEnabled = true
        print("|cff00ff00[PBS Bounty Watcher]|r Enabled - polling every " .. Watcher.pollInterval .. "s")
    elseif cmd == "unwatch" then
        Watcher.watcherEnabled = false
        print("|cff00ff00[PBS Bounty Watcher]|r Disabled")
    elseif cmd == "check" then
        print("|cff00ff00[PBS Bounty Watcher]|r Checking for new bounties...")
        local new = Watcher:CheckForNewBounties()
        if #new == 0 then
            print("|cff00ff00[PBS Bounty Watcher]|r No new bounties found")
        end
    elseif cmd == "list" then
        Watcher:ListAll()
    elseif cmd == "clearknown" then
        Watcher:ClearKnown()
    elseif cmd == "interval" then
        local secs = tonumber(arg) or 30
        Watcher:SetInterval(secs)
    elseif cmd == "count" then
        local total = GetCustomGameDataCount(BOUNTY_DATA_TYPE) or 0
        print("|cff00ff00[PBS Bounty Watcher]|r Server reports " .. total .. " bounties")
        print("|cff00ff00[PBS Bounty Watcher]|r We are tracking " .. Watcher:CountKnown() .. " known bounties")
    elseif cmd == "status" then
        print("|cff00ff00[PBS Bounty Watcher]|r Status:")
        print("  Enabled: " .. tostring(Watcher.watcherEnabled))
        print("  Poll interval: " .. Watcher.pollInterval .. "s")
        print("  Known bounties: " .. Watcher:CountKnown())
        local total = GetCustomGameDataCount(BOUNTY_DATA_TYPE) or 0
        print("  Server bounties: " .. total)
    else
        if baseHandler then
            baseHandler(msg)
        end
        print("  --- Watcher Commands ---")
        print("  /pbsbounty watch - Enable background polling")
        print("  /pbsbounty unwatch - Disable background polling")
        print("  /pbsbounty check - Force check now")
        print("  /pbsbounty list - List top bounties by value")
        print("  /pbsbounty count - Show bounty counts")
        print("  /pbsbounty status - Show watcher status")
        print("  /pbsbounty interval <sec> - Set poll interval (default 30)")
        print("  /pbsbounty clearknown - Reset known bounties")
    end
end
