-- BountyIntegration.lua - Hooks PBS results to show bounty opportunities
-- Shows when an AH item is cheaper than its bounty reward

PointBlankSniper.Bounty = PointBlankSniper.Bounty or {}

local Bounty = PointBlankSniper.Bounty

-- Config defaults
Bounty.Config = {
    enabled = true,
    alertOnBountySnipe = true,
    minProfitGold = 100, -- Minimum profit in gold to trigger alert
}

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

-- Integration with PBS results
local BountyIntegrationMixin = {}

function BountyIntegrationMixin:Init()
    Auctionator.EventBus:Register(self, {
        PointBlankSniper.Events.SnipeSearchNewResults,
        PointBlankSniper.Events.SnipeSearchComplete,
    })
    
    self.bountyAlerts = {}
    print("|cff00ff00[PBS Bounty]|r Integration loaded - will alert on bounty snipes!")
end

function BountyIntegrationMixin:CheckResultsForBounties(results)
    if not Bounty.Config.enabled then return end
    
    local minProfitCopper = Bounty.Config.minProfitGold * 10000
    
    for _, result in ipairs(results) do
        local itemId = result.itemKey and result.itemKey.itemID
        local ahPrice = result.minPrice
        
        if itemId and ahPrice then
            local bountyData = Bounty:GetBounty(itemId)
            
            if bountyData then
                local profit = bountyData.amount - ahPrice
                
                if profit >= minProfitCopper then
                    local key = itemId .. "-" .. ahPrice
                    
                    -- Only alert once per unique item/price combo
                    if not self.bountyAlerts[key] then
                        self.bountyAlerts[key] = true
                        self:AlertBountySnipe(result, bountyData, profit)
                    end
                end
            end
        end
    end
end

function BountyIntegrationMixin:AlertBountySnipe(result, bountyData, profit)
    local itemId = result.itemKey.itemID
    local link = select(2, GetItemInfo(itemId)) or bountyData.itemName or ("[" .. itemId .. "]")
    
    local ahGold = math.floor(result.minPrice / 10000)
    local bountyGold = math.floor(bountyData.amount / 10000)
    local profitGold = math.floor(profit / 10000)
    
    -- Big alert message
    local msg = string.format(
        "|cffff0000>>> BOUNTY SNIPE! <<<|r %s\n" ..
        "|cffffffffAH Price:|r %s g  |cffffffffBounty:|r %s g  |cff00ff00PROFIT: %s g|r\n" ..
        "|cffffffffPosted by:|r %s",
        link,
        FormatNumber(ahGold),
        bountyData.amountGold or FormatNumber(bountyGold),
        FormatNumber(profitGold),
        bountyData.poster or "Unknown"
    )
    
    -- Print to chat
    print(" ")
    print(msg)
    print(" ")
    
    -- Play special alert sound
    if Bounty.Config.alertOnBountySnipe then
        -- Play a distinct sound - gold coin sound
        PlaySound(895) -- SOUNDKIT.MONEY_FRAME_OPEN (coins)
        
        -- Flash screen if PBS flash is enabled
        if PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.USE_FLASH) then
            FlashClientIcon()
        end
    end
    
    -- Also show as raid warning style text
    RaidNotice_AddMessage(RaidWarningFrame, 
        string.format("BOUNTY SNIPE: %s - %sg PROFIT!", 
            bountyData.itemName or link, 
            FormatNumber(profitGold)), 
        ChatTypeInfo["RAID_WARNING"])
end

function BountyIntegrationMixin:ReceiveEvent(eventName, results)
    if eventName == PointBlankSniper.Events.SnipeSearchNewResults or 
       eventName == PointBlankSniper.Events.SnipeSearchComplete then
        self:CheckResultsForBounties(results)
    end
end

function BountyIntegrationMixin:ResetAlerts()
    wipe(self.bountyAlerts)
end

-- Create and initialize the integration
Bounty.Integration = CreateFrame("Frame")
Mixin(Bounty.Integration, BountyIntegrationMixin)

-- Initialize when addon loads
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame.elapsed = 0
initFrame.initialized = false
initFrame:SetScript("OnEvent", function(self)
    -- Use OnUpdate to delay init slightly
    self:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = self.elapsed + elapsed
        if self.elapsed >= 2 and not self.initialized then
            self.initialized = true
            self:SetScript("OnUpdate", nil)
            if Auctionator and Auctionator.EventBus then
                Bounty.Integration:Init()
            else
                print("|cffff0000[PBS Bounty]|r Warning: Auctionator EventBus not found")
            end
        end
    end)
end)

-- Slash commands extension
local oldSlashHandler = SlashCmdList["PBSBOUNTY"]
SlashCmdList["PBSBOUNTY"] = function(msg)
    if msg == "enable" then
        Bounty.Config.enabled = true
        print("|cff00ff00[PBS Bounty]|r Enabled")
    elseif msg == "disable" then
        Bounty.Config.enabled = false
        print("|cff00ff00[PBS Bounty]|r Disabled")
    elseif msg == "test" then
        -- Test alert with fake data
        Bounty.Integration:AlertBountySnipe(
            {itemKey = {itemID = 19019}, minPrice = 500000}, -- 50g AH price
            {amount = 10000000, amountGold = "1,000", poster = "TestPlayer", itemName = "Thunderfury"},
            9500000 -- 950g profit
        )
    elseif msg == "reset" then
        Bounty.Integration:ResetAlerts()
        print("|cff00ff00[PBS Bounty]|r Alerts reset - will re-alert on same items")
    elseif msg == "minprofit" then
        print("|cff00ff00[PBS Bounty]|r Min profit threshold: " .. Bounty.Config.minProfitGold .. "g")
    elseif msg:match("^minprofit%s+(%d+)$") then
        local gold = tonumber(msg:match("^minprofit%s+(%d+)$"))
        Bounty.Config.minProfitGold = gold
        print("|cff00ff00[PBS Bounty]|r Min profit set to: " .. gold .. "g")
    else
        if oldSlashHandler then
            oldSlashHandler(msg)
        end
        print("  /pbsbounty enable - Enable bounty snipe alerts")
        print("  /pbsbounty disable - Disable bounty snipe alerts")
        print("  /pbsbounty test - Test the alert system")
        print("  /pbsbounty reset - Reset seen alerts")
        print("  /pbsbounty minprofit <gold> - Set minimum profit threshold")
    end
end
