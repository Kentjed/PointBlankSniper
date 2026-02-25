-- Tab Registration - Hooks into the Auction House for 3.3.5a
-- Creates a "Sniper" tab on the Auction House frame

local TAB_ID = 5 -- After Browse, Bid, Auctions, (maybe Mail)

local function CreateSniperTab()
    if not AuctionFrame then return end
    if PointBlankSniperTab then return end -- Already created
    
    -- Create the tab button
    local numTabs = AuctionFrame.numTabs or 3
    local tabIndex = numTabs + 1
    
    local tabButton = CreateFrame("Button", "AuctionFrameTab" .. tabIndex, AuctionFrame, "AuctionTabTemplate")
    tabButton:SetID(tabIndex)
    tabButton:SetText("Sniper")
    tabButton:SetPoint("LEFT", _G["AuctionFrameTab" .. numTabs], "RIGHT", -8, -4)
    
    -- Make tab wider to match others
    PanelTemplates_TabResize(tabButton, 0)
    -- Force minimum width
    local tabWidth = tabButton:GetTextWidth() + 40
    if tabWidth < 80 then tabWidth = 80 end
    tabButton:SetWidth(tabWidth)
    
    -- Store reference
    PointBlankSniperTab = tabButton
    AuctionFrame.numTabs = tabIndex
    PanelTemplates_SetNumTabs(AuctionFrame, tabIndex)
    
    -- Create the sniper frame
    local sniperFrame = CreateFrame("Frame", "PointBlankSniperFrame", AuctionFrame, "PointBlankSniperTabFrameTemplate")
    sniperFrame:SetPoint("TOPLEFT", AuctionFrame, "TOPLEFT", 0, 0)
    sniperFrame:SetPoint("BOTTOMRIGHT", AuctionFrame, "BOTTOMRIGHT", 0, 0)
    sniperFrame:Hide()
    
    PointBlankSniperMainFrame = sniperFrame
    
    -- Hook the tab click
    tabButton:SetScript("OnClick", function(self)
        -- Hide other content
        AuctionFrameBrowse:Hide()
        AuctionFrameBid:Hide()
        AuctionFrameAuctions:Hide()
        
        -- Show our frame
        PointBlankSniperMainFrame:Show()
        
        -- Update tab selection
        PanelTemplates_SetTab(AuctionFrame, tabIndex)
        
        -- Play sound
        PlaySound("igCharacterInfoTab")
    end)
    
    -- Function to hide sniper frame
    local function HideSniperFrame()
        if PointBlankSniperMainFrame and PointBlankSniperMainFrame:IsShown() then
            PointBlankSniperMainFrame:Hide()
        end
    end
    
    -- Hook the other tabs to hide our frame
    for i = 1, numTabs do
        local existingTab = _G["AuctionFrameTab" .. i]
        if existingTab then
            local oldScript = existingTab:GetScript("OnClick")
            existingTab:SetScript("OnClick", function(self, ...)
                HideSniperFrame()
                if oldScript then
                    oldScript(self, ...)
                end
            end)
        end
    end
    
    -- Also hook AuctionFrameTab_OnClick if it exists (standard Blizzard function)
    if AuctionFrameTab_OnClick then
        local originalTabOnClick = AuctionFrameTab_OnClick
        AuctionFrameTab_OnClick = function(self, button, ...)
            -- Only hide if clicking a non-sniper tab
            if self ~= tabButton then
                HideSniperFrame()
            end
            return originalTabOnClick(self, button, ...)
        end
    end
    
    -- Hook PanelTemplates_SetTab for AuctionFrame to ensure we hide
    hooksecurefunc("PanelTemplates_SetTab", function(frame, id)
        if frame == AuctionFrame and id ~= tabIndex then
            HideSniperFrame()
        end
    end)
    
    PointBlankSniper.Utilities.Message("Sniper tab added to Auction House")
end

-- Hook into Auction House opening
local hookFrame = CreateFrame("Frame")
hookFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
hookFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
hookFrame:SetScript("OnEvent", function(self, event)
    if event == "AUCTION_HOUSE_SHOW" then
        -- Create tab if it doesn't exist
        CreateSniperTab()
        
        -- Ensure sniper frame is hidden when AH first opens (starts on Browse tab)
        if PointBlankSniperMainFrame then
            PointBlankSniperMainFrame:Hide()
        end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        -- Make sure to hide sniper frame when AH closes
        if PointBlankSniperMainFrame then
            PointBlankSniperMainFrame:Hide()
        end
    end
end)

-- Also try to create when addon loads (in case AH is already open)
if AuctionFrame and AuctionFrame:IsVisible() then
    CreateSniperTab()
end
