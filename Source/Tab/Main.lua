-- Main Tab Frame - 3.3.5a compatible standalone version
PointBlankSniperTabFrameMixin = {}

local MAX_RESULTS_SHOWN = 12
local RESULT_ROW_HEIGHT = 22

-- Sort modes
local SORT_NONE = 0
local SORT_PRICE_ASC = 1
local SORT_PRICE_DESC = 2
local SORT_FORGE_ASC = 3  -- None -> Titan -> War -> Light
local SORT_FORGE_DESC = 4 -- Light -> War -> Titan -> None
local SORT_NAME_ASC = 5
local SORT_NAME_DESC = 6

function PointBlankSniperTabFrameMixin:SetStatusText(text)
    for _, child in pairs({self:GetChildren()}) do
        if child.StatusText then
            child.StatusText:SetText(text)
            return
        end
    end
end

function PointBlankSniperTabFrameMixin:OnLoad()
    print("PBS: Sniper tab loaded")
    
    self.Alert = CreateAndInitFromMixin(PointBlankSniperAlertMixin)
    self.results = {}
    self.searchTerms = {}
    self.forgeFilter = 0 -- 0=None, 1=Titan, 2=War, 3=Light, 4=Any
    self.sortMode = SORT_NONE
    self.scrollOffset = 0
    
    -- Filter settings
    self.filterUsable = false
    self.filterMythic = false
    self.filterBuyoutOnly = false
    self.filterMaxGold = 0 -- 0 = no limit
    self.filterArmorType = 0 -- 0=Any, 1=Cloth, 2=Leather, 3=Mail, 4=Plate
    self.filterRarity = 0 -- 0=Any, 2=Uncommon, 3=Rare, 4=Epic
    self.filterMinLevel = 0 -- 0 = no limit (equip level)
    self.filterMaxLevel = 0 -- 0 = no limit (equip level)
    self.filterMinItemLevel = 0 -- 0 = no limit (item level)
    self.filterMaxItemLevel = 0 -- 0 = no limit (item level)
    
    Auctionator.EventBus:Register(self, {
        PointBlankSniper.Events.SnipeSearchStart,
        PointBlankSniper.Events.SnipeSearchNewResults,
        PointBlankSniper.Events.SnipeSearchProgress,
        PointBlankSniper.Events.SnipeSearchComplete,
        PointBlankSniper.Events.SnipeSearchAbort,
        PointBlankSniper.Events.OpenBuyView,
    })
    Auctionator.EventBus:RegisterSource(self, "PointBlankSniperTabFrame")
    
    PointBlankSniper.Config.InitializeData()
    
    -- Load saved search terms
    if POINT_BLANK_SNIPER_SEARCH_TERMS and #POINT_BLANK_SNIPER_SEARCH_TERMS > 0 then
        self.searchTerms = POINT_BLANK_SNIPER_SEARCH_TERMS
    else
        -- No defaults - user adds their own
        self.searchTerms = {}
    end
    
    -- Load saved forge filter
    if POINT_BLANK_SNIPER_FORGE_FILTER then
        self.forgeFilter = POINT_BLANK_SNIPER_FORGE_FILTER
    end
    
    -- Load saved filter settings
    if POINT_BLANK_SNIPER_FILTER_USABLE then
        self.filterUsable = POINT_BLANK_SNIPER_FILTER_USABLE
    end
    if POINT_BLANK_SNIPER_FILTER_MYTHIC then
        self.filterMythic = POINT_BLANK_SNIPER_FILTER_MYTHIC
    end
    if POINT_BLANK_SNIPER_FILTER_BUYOUT_ONLY then
        self.filterBuyoutOnly = POINT_BLANK_SNIPER_FILTER_BUYOUT_ONLY
    end
    if POINT_BLANK_SNIPER_FILTER_MAX_GOLD then
        self.filterMaxGold = POINT_BLANK_SNIPER_FILTER_MAX_GOLD
    end
    if POINT_BLANK_SNIPER_FILTER_ARMOR_TYPE then
        self.filterArmorType = POINT_BLANK_SNIPER_FILTER_ARMOR_TYPE
    end
    if POINT_BLANK_SNIPER_FILTER_RARITY then
        self.filterRarity = POINT_BLANK_SNIPER_FILTER_RARITY
    end
    if POINT_BLANK_SNIPER_FILTER_MAX_LEVEL then
        self.filterMaxLevel = POINT_BLANK_SNIPER_FILTER_MAX_LEVEL
    end
    if POINT_BLANK_SNIPER_FILTER_MIN_LEVEL then
        self.filterMinLevel = POINT_BLANK_SNIPER_FILTER_MIN_LEVEL
    end
    if POINT_BLANK_SNIPER_FILTER_MAX_ILVL then
        self.filterMaxItemLevel = POINT_BLANK_SNIPER_FILTER_MAX_ILVL
    end
    if POINT_BLANK_SNIPER_FILTER_MIN_ILVL then
        self.filterMinItemLevel = POINT_BLANK_SNIPER_FILTER_MIN_ILVL
    end
    
    -- Build shopping list
    self:RebuildShoppingList()
    
    -- Create scanner
    self.ScannerNameCache = CreateFrame("Frame", nil, self)
    for k, v in pairs(PointBlankSniperListScannerNameCacheMixin) do
        self.ScannerNameCache[k] = v
    end
    self.ScannerNameCache:OnLoad()
    
    -- Create forge dropdown
    self:CreateForgeDropdown()
    
    -- Create filter controls
    self:CreateFilterControls()
    
    -- Create result rows
    self:CreateResultRows()
    
    -- Create Buy Panel
    self:CreateBuyPanel()
    
    self.scanCount = 0
    self.currentPage = 0
    self.totalPages = 0
    
    -- Find and store references to UI elements
    self:FindUIElements()
    
    self:UpdateSearchTermsDisplay()
    self:SetStatusText("Ready - Click Start Scan")
end

function PointBlankSniperTabFrameMixin:CreateForgeDropdown()
    -- Forge filter - in line with Add/Clear buttons but shifted right (row 2, y=-30)
    local label = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", 380, -35)
    label:SetText("Forge:")
    self.ForgeLabel = label
    
    -- Create dropdown frame
    local dropdown = CreateFrame("Frame", "PBSForgeDropdown", self, "UIDropDownMenuTemplate")
    dropdown:SetPoint("LEFT", label, "RIGHT", -15, -2)
    UIDropDownMenu_SetWidth(dropdown, 90)
    
    local forgeOptions = {
        {text = "None", value = 0},
        {text = "Any Forged", value = 4},
        {text = "Titanforged", value = 1},
        {text = "Warforged", value = 2},
        {text = "Lightforged", value = 3},
    }
    
    local function OnClick(self, arg1)
        local parent = PBSForgeDropdown:GetParent()
        parent.forgeFilter = arg1
        POINT_BLANK_SNIPER_FORGE_FILTER = arg1
        UIDropDownMenu_SetText(PBSForgeDropdown, self.value == 0 and "None" or self:GetText())
        CloseDropDownMenus()
    end
    
    local function Initialize(self, level)
        for _, option in ipairs(forgeOptions) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = option.text
            info.arg1 = option.value
            info.func = OnClick
            info.checked = (PBSForgeDropdown:GetParent().forgeFilter == option.value)
            UIDropDownMenu_AddButton(info, level)
        end
    end
    
    UIDropDownMenu_Initialize(dropdown, Initialize)
    
    -- Set initial text
    local initialText = "None"
    for _, opt in ipairs(forgeOptions) do
        if opt.value == self.forgeFilter then
            initialText = opt.text
            break
        end
    end
    UIDropDownMenu_SetText(dropdown, initialText)
    
    self.ForgeDropdown = dropdown
end

function PointBlankSniperTabFrameMixin:CreateFilterControls()
    -- Row 1: Rarity and Armor dropdowns (same row as Forge, continuing to the right)
    
    -- Rarity dropdown (right of Forge)
    local rarityLabel = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rarityLabel:SetPoint("LEFT", self.ForgeDropdown, "RIGHT", -5, 2)
    rarityLabel:SetText("Rarity:")
    
    local rarityDropdown = CreateFrame("Frame", "PBSRarityDropdown", self, "UIDropDownMenuTemplate")
    rarityDropdown:SetPoint("LEFT", rarityLabel, "RIGHT", -15, -2)
    UIDropDownMenu_SetWidth(rarityDropdown, 75)
    
    local rarityOptions = {
        {text = "Any", value = 0},
        {text = "|cff1eff00Uncommon|r", value = 2},
        {text = "|cff0070ddRare|r", value = 3},
        {text = "|cffa335eeEpic|r", value = 4},
    }
    
    local function RarityOnClick(btn, arg1)
        self.filterRarity = arg1
        POINT_BLANK_SNIPER_FILTER_RARITY = arg1
        UIDropDownMenu_SetText(PBSRarityDropdown, btn:GetText())
        CloseDropDownMenus()
    end
    
    local function RarityInitialize(dropdown, level)
        for _, option in ipairs(rarityOptions) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = option.text
            info.arg1 = option.value
            info.func = RarityOnClick
            info.checked = (self.filterRarity == option.value)
            UIDropDownMenu_AddButton(info, level)
        end
    end
    
    UIDropDownMenu_Initialize(rarityDropdown, RarityInitialize)
    local rarityText = "Any"
    for _, opt in ipairs(rarityOptions) do
        if opt.value == self.filterRarity then rarityText = opt.text break end
    end
    UIDropDownMenu_SetText(rarityDropdown, rarityText)
    self.RarityDropdown = rarityDropdown
    
    -- Armor dropdown (right of Rarity)
    local armorLabel = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    armorLabel:SetPoint("LEFT", rarityDropdown, "RIGHT", -5, 2)
    armorLabel:SetText("Armor:")
    
    local armorDropdown = CreateFrame("Frame", "PBSArmorDropdown", self, "UIDropDownMenuTemplate")
    armorDropdown:SetPoint("LEFT", armorLabel, "RIGHT", -15, -2)
    UIDropDownMenu_SetWidth(armorDropdown, 70)
    
    local armorOptions = {
        {text = "Any", value = 0},
        {text = "Cloth", value = 1},
        {text = "Leather", value = 2},
        {text = "Mail", value = 3},
        {text = "Plate", value = 4},
    }
    
    local function ArmorOnClick(btn, arg1)
        self.filterArmorType = arg1
        POINT_BLANK_SNIPER_FILTER_ARMOR_TYPE = arg1
        UIDropDownMenu_SetText(PBSArmorDropdown, btn:GetText())
        CloseDropDownMenus()
    end
    
    local function ArmorInitialize(dropdown, level)
        for _, option in ipairs(armorOptions) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = option.text
            info.arg1 = option.value
            info.func = ArmorOnClick
            info.checked = (self.filterArmorType == option.value)
            UIDropDownMenu_AddButton(info, level)
        end
    end
    
    UIDropDownMenu_Initialize(armorDropdown, ArmorInitialize)
    local armorText = "Any"
    for _, opt in ipairs(armorOptions) do
        if opt.value == self.filterArmorType then armorText = opt.text break end
    end
    UIDropDownMenu_SetText(armorDropdown, armorText)
    self.ArmorDropdown = armorDropdown
    
    -- Row 2: Usable, Mythic, Max Gold (moved down and right)
    local yOffset = -65
    local xStart = 380
    
    -- Usable Only checkbox
    local usableCheck = CreateFrame("CheckButton", "PBSUsableCheck", self, "UICheckButtonTemplate")
    usableCheck:SetPoint("TOPLEFT", xStart, yOffset)
    usableCheck:SetSize(20, 20)
    usableCheck:SetChecked(self.filterUsable)
    usableCheck:SetScript("OnClick", function(btn)
        self.filterUsable = btn:GetChecked()
        POINT_BLANK_SNIPER_FILTER_USABLE = self.filterUsable
    end)
    
    local usableLabel = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    usableLabel:SetPoint("LEFT", usableCheck, "RIGHT", 0, 0)
    usableLabel:SetText("Usable")
    self.UsableCheckbox = usableCheck
    
    -- Mythic Only checkbox (Synastria-specific)
    local mythicCheck = CreateFrame("CheckButton", "PBSMythicCheck", self, "UICheckButtonTemplate")
    mythicCheck:SetPoint("LEFT", usableLabel, "RIGHT", 8, 0)
    mythicCheck:SetSize(20, 20)
    mythicCheck:SetChecked(self.filterMythic or false)
    mythicCheck:SetScript("OnClick", function(btn)
        self.filterMythic = btn:GetChecked()
        POINT_BLANK_SNIPER_FILTER_MYTHIC = self.filterMythic
    end)
    
    local mythicLabel = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mythicLabel:SetPoint("LEFT", mythicCheck, "RIGHT", 0, 0)
    mythicLabel:SetText("|cffff8000Mythic|r")
    self.MythicCheckbox = mythicCheck
    
    -- Buyout Only checkbox (filter out bid-only auctions)
    local buyoutCheck = CreateFrame("CheckButton", "PBSBuyoutCheck", self, "UICheckButtonTemplate")
    buyoutCheck:SetPoint("LEFT", mythicLabel, "RIGHT", 8, 0)
    buyoutCheck:SetSize(20, 20)
    buyoutCheck:SetChecked(self.filterBuyoutOnly or false)
    buyoutCheck:SetScript("OnClick", function(btn)
        self.filterBuyoutOnly = btn:GetChecked()
        POINT_BLANK_SNIPER_FILTER_BUYOUT_ONLY = self.filterBuyoutOnly
    end)
    
    local buyoutLabel = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    buyoutLabel:SetPoint("LEFT", buyoutCheck, "RIGHT", 0, 0)
    buyoutLabel:SetText("Buyout")
    self.BuyoutCheckbox = buyoutCheck
    
    -- Row 3: Max Gold, Lvl, iLvl (moved down to avoid status text overlap)
    local yOffset2 = -110
    
    -- Max Gold input (moved to row 3)
    local goldLabel = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    goldLabel:SetPoint("TOPLEFT", xStart, yOffset2)
    goldLabel:SetText("Max:")
    
    local goldInput = CreateFrame("EditBox", "PBSMaxGoldInput", self, "InputBoxTemplate")
    goldInput:SetPoint("LEFT", goldLabel, "RIGHT", 3, 0)
    goldInput:SetSize(45, 18)
    goldInput:SetAutoFocus(false)
    goldInput:SetNumeric(true)
    goldInput:SetMaxLetters(6)
    goldInput:SetNumber(self.filterMaxGold or 0)
    goldInput:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
    goldInput:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
    
    local goldSuffix = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    goldSuffix:SetPoint("LEFT", goldInput, "RIGHT", 1, 0)
    goldSuffix:SetText("|cffffd700g|r")
    self.MaxGoldInput = goldInput
    
    -- Req Level range (after gold)
    local levelLabel = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    levelLabel:SetPoint("LEFT", goldSuffix, "RIGHT", 10, 0)
    levelLabel:SetText("Lvl:")
    
    local minLevelInput = CreateFrame("EditBox", "PBSMinLevelInput", self, "InputBoxTemplate")
    minLevelInput:SetPoint("LEFT", levelLabel, "RIGHT", 3, 0)
    minLevelInput:SetSize(25, 18)
    minLevelInput:SetAutoFocus(false)
    minLevelInput:SetNumeric(true)
    minLevelInput:SetMaxLetters(2)
    minLevelInput:SetNumber(self.filterMinLevel or 0)
    minLevelInput:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
    minLevelInput:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
    self.MinLevelInput = minLevelInput
    
    local levelDash = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    levelDash:SetPoint("LEFT", minLevelInput, "RIGHT", 1, 0)
    levelDash:SetText("-")
    
    local maxLevelInput = CreateFrame("EditBox", "PBSMaxLevelInput", self, "InputBoxTemplate")
    maxLevelInput:SetPoint("LEFT", levelDash, "RIGHT", 1, 0)
    maxLevelInput:SetSize(25, 18)
    maxLevelInput:SetAutoFocus(false)
    maxLevelInput:SetNumeric(true)
    maxLevelInput:SetMaxLetters(2)
    maxLevelInput:SetNumber(self.filterMaxLevel or 0)
    maxLevelInput:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
    maxLevelInput:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
    self.MaxLevelInput = maxLevelInput
    
    -- Item Level range
    local ilvlLabel = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ilvlLabel:SetPoint("LEFT", maxLevelInput, "RIGHT", 15, 0)
    ilvlLabel:SetText("iLvl:")
    
    local minIlvlInput = CreateFrame("EditBox", "PBSMinILvlInput", self, "InputBoxTemplate")
    minIlvlInput:SetPoint("LEFT", ilvlLabel, "RIGHT", 3, 0)
    minIlvlInput:SetSize(30, 18)
    minIlvlInput:SetAutoFocus(false)
    minIlvlInput:SetNumeric(true)
    minIlvlInput:SetMaxLetters(3)
    minIlvlInput:SetNumber(self.filterMinItemLevel or 0)
    minIlvlInput:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
    minIlvlInput:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
    self.MinILvlInput = minIlvlInput
    
    local ilvlDash = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ilvlDash:SetPoint("LEFT", minIlvlInput, "RIGHT", 1, 0)
    ilvlDash:SetText("-")
    
    local maxIlvlInput = CreateFrame("EditBox", "PBSMaxILvlInput", self, "InputBoxTemplate")
    maxIlvlInput:SetPoint("LEFT", ilvlDash, "RIGHT", 1, 0)
    maxIlvlInput:SetSize(30, 18)
    maxIlvlInput:SetAutoFocus(false)
    maxIlvlInput:SetNumeric(true)
    maxIlvlInput:SetMaxLetters(3)
    maxIlvlInput:SetNumber(self.filterMaxItemLevel or 0)
    maxIlvlInput:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
    maxIlvlInput:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
    self.MaxILvlInput = maxIlvlInput
end

function PointBlankSniperTabFrameMixin:CreateBuyPanel()
    -- Create a compact buy panel in the top right, aligned with results table
    self.BuyPanel = CreateFrame("Frame", nil, self)
    self.BuyPanel:SetSize(180, 220)
    self.BuyPanel:SetPoint("TOPRIGHT", -5, -140)  -- Align with results table top
    self.BuyPanel:Hide()
    
    -- Background
    local bg = self.BuyPanel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(0, 0, 0, 0.95)
    
    -- Border
    local border = self.BuyPanel:CreateTexture(nil, "BORDER")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetTexture(0.4, 0.4, 0.4, 1)
    
    -- Inner background
    local innerBg = self.BuyPanel:CreateTexture(nil, "ARTWORK")
    innerBg:SetAllPoints()
    innerBg:SetTexture(0.1, 0.1, 0.1, 0.98)
    
    -- Title
    self.BuyPanel.Title = self.BuyPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.BuyPanel.Title:SetPoint("TOP", 0, -8)
    self.BuyPanel.Title:SetText("Buy Item")
    
    -- Item Icon
    self.BuyPanel.Icon = self.BuyPanel:CreateTexture(nil, "OVERLAY")
    self.BuyPanel.Icon:SetSize(36, 36)
    self.BuyPanel.Icon:SetPoint("TOPLEFT", 10, -30)
    
    -- Item Name
    self.BuyPanel.ItemName = self.BuyPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.BuyPanel.ItemName:SetPoint("LEFT", self.BuyPanel.Icon, "RIGHT", 8, 0)
    self.BuyPanel.ItemName:SetPoint("RIGHT", -8, 0)
    self.BuyPanel.ItemName:SetJustifyH("LEFT")
    self.BuyPanel.ItemName:SetWordWrap(true)
    
    -- Price label
    self.BuyPanel.PriceLabel = self.BuyPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    self.BuyPanel.PriceLabel:SetPoint("TOPLEFT", 10, -75)
    self.BuyPanel.PriceLabel:SetText("Price:")
    
    -- Price value
    self.BuyPanel.Price = self.BuyPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.BuyPanel.Price:SetPoint("LEFT", self.BuyPanel.PriceLabel, "RIGHT", 5, 0)
    
    -- Seller label
    self.BuyPanel.SellerLabel = self.BuyPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    self.BuyPanel.SellerLabel:SetPoint("TOPLEFT", 10, -92)
    self.BuyPanel.SellerLabel:SetText("Seller:")
    
    -- Seller value
    self.BuyPanel.Seller = self.BuyPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.BuyPanel.Seller:SetPoint("LEFT", self.BuyPanel.SellerLabel, "RIGHT", 5, 0)
    
    -- Quantity label
    self.BuyPanel.QtyLabel = self.BuyPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    self.BuyPanel.QtyLabel:SetPoint("TOPLEFT", 10, -109)
    self.BuyPanel.QtyLabel:SetText("Qty:")
    
    -- Quantity value
    self.BuyPanel.Qty = self.BuyPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.BuyPanel.Qty:SetPoint("LEFT", self.BuyPanel.QtyLabel, "RIGHT", 5, 0)
    
    -- Status text
    self.BuyPanel.Status = self.BuyPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.BuyPanel.Status:SetPoint("TOPLEFT", 10, -130)
    self.BuyPanel.Status:SetPoint("RIGHT", -10, 0)
    self.BuyPanel.Status:SetJustifyH("CENTER")
    self.BuyPanel.Status:SetTextColor(1, 1, 0)
    
    -- Buy Button
    self.BuyPanel.BuyButton = CreateFrame("Button", nil, self.BuyPanel, "UIPanelButtonTemplate")
    self.BuyPanel.BuyButton:SetSize(160, 26)
    self.BuyPanel.BuyButton:SetPoint("TOP", 0, -150)
    self.BuyPanel.BuyButton:SetText("Buy Now")
    self.BuyPanel.BuyButton:SetScript("OnClick", function()
        self:DoBuyNow()
    end)
    
    -- Cancel Button
    self.BuyPanel.CancelButton = CreateFrame("Button", nil, self.BuyPanel, "UIPanelButtonTemplate")
    self.BuyPanel.CancelButton:SetSize(160, 22)
    self.BuyPanel.CancelButton:SetPoint("TOP", self.BuyPanel.BuyButton, "BOTTOM", 0, -3)
    self.BuyPanel.CancelButton:SetText("Cancel")
    self.BuyPanel.CancelButton:SetScript("OnClick", function()
        self.BuyPanel:Hide()
        self:Start()
    end)
    
    -- Register for auction events
    self.BuyPanel.eventFrame = CreateFrame("Frame")
    self.BuyPanel.eventFrame:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
    self.BuyPanel.eventFrame:SetScript("OnEvent", function(frame, event)
        if event == "AUCTION_ITEM_LIST_UPDATE" and self.BuyPanel.searchPending then
            self:ProcessBuySearch()
        end
    end)
end

function PointBlankSniperTabFrameMixin:ShowBuyPanel(data)
    -- Stop scanning first
    if self.ScannerNameCache then
        self.ScannerNameCache:Stop()
    end
    
    self.buyData = data
    self.BuyPanel.retryCount = 0  -- Reset retry counter
    self.BuyPanel.retryCountdown = 0
    
    -- Update panel display
    self.BuyPanel.Icon:SetTexture(data.texture or "Interface\\Icons\\INV_Misc_QuestionMark")
    
    local color = ITEM_QUALITY_COLORS[data.quality or 1]
    if color then
        self.BuyPanel.ItemName:SetTextColor(color.r, color.g, color.b)
    end
    self.BuyPanel.ItemName:SetText(data.name or "Unknown")
    
    -- Show appropriate price label based on buyout availability
    local hasBuyout = data.buyoutPrice and data.buyoutPrice > 0
    if hasBuyout then
        self.BuyPanel.PriceLabel:SetText("Buyout:")
        self.BuyPanel.Price:SetText(GetMoneyString(data.buyoutPrice))
        self.BuyPanel.Title:SetText("Buy Item")
    else
        self.BuyPanel.PriceLabel:SetText("Bid:")
        self.BuyPanel.Price:SetText(GetMoneyString(data.minPrice or 0))
        self.BuyPanel.Title:SetText("Bid on Item")
    end
    
    self.BuyPanel.Seller:SetText(data.owner or "Unknown")
    self.BuyPanel.Qty:SetText(tostring(data.totalQuantity or 1))
    self.BuyPanel.Status:SetText("|cffffff00Searching...|r")
    
    self.BuyPanel.BuyButton:Disable()
    self.BuyPanel.BuyButton:SetText("Searching...")
    
    self.BuyPanel:Show()
    
    -- Search for this item to get current auction
    -- Add delay to let the scanner fully stop before searching
    self.BuyPanel.searchPending = false
    self.BuyPanel.foundAuction = nil
    
    C_Timer.After(0.5, function()
        if self.BuyPanel:IsVisible() then
            self.BuyPanel.Status:SetText("|cffffff00Searching... (attempt 1/3)|r")
            self:DoBuySearch()
        end
    end)
end

function PointBlankSniperTabFrameMixin:ProcessBuySearch()
    self.BuyPanel.searchPending = false
    
    local numResults = GetNumAuctionItems("list")
    local data = self.buyData
    
    if not data then return end
    
    -- Determine if we're looking for a buyout or bid-only auction
    local lookingForBuyout = data.buyoutPrice and data.buyoutPrice > 0
    
    -- Find the matching auction
    local foundIndex = nil
    local foundPrice = nil
    local foundIsBuyout = false
    
    for i = 1, numResults do
        local name, texture, count, quality, canUse, level,
            minBid, minIncrement, buyoutPrice, bidAmount, highBidder, owner = GetAuctionItemInfo("list", i)
        
        if name and name == data.name and owner == data.owner then
            if lookingForBuyout then
                -- Looking for buyout auction
                if buyoutPrice and buyoutPrice > 0 then
                    if not foundPrice or buyoutPrice < foundPrice then
                        foundIndex = i
                        foundPrice = buyoutPrice
                        foundIsBuyout = true
                    end
                end
            else
                -- Looking for bid-only auction (no buyout)
                if (not buyoutPrice or buyoutPrice == 0) and minBid and minBid > 0 then
                    -- Calculate bid price: current bid + increment, or minBid if no bids
                    local currentBid = bidAmount or 0
                    local bidPrice
                    if currentBid > 0 then
                        bidPrice = currentBid + (minIncrement or 0)
                    else
                        bidPrice = minBid
                    end
                    
                    if not foundPrice or bidPrice < foundPrice then
                        foundIndex = i
                        foundPrice = bidPrice
                        foundIsBuyout = false
                    end
                end
            end
        end
    end
    
    if foundIndex then
        self.BuyPanel.foundAuction = {
            index = foundIndex,
            price = foundPrice,
            isBuyout = foundIsBuyout,
        }
        if foundIsBuyout then
            self.BuyPanel.Status:SetText("|cff00ff00Found! Ready to buy.|r")
            self.BuyPanel.BuyButton:Enable()
            self.BuyPanel.BuyButton:SetText("Buy Now")
        else
            self.BuyPanel.Status:SetText("|cff00ff00Found! Ready to bid.|r")
            self.BuyPanel.BuyButton:Enable()
            self.BuyPanel.BuyButton:SetText("Place Bid")
            -- Update displayed price to current bid price
            self.BuyPanel.Price:SetText(GetMoneyString(foundPrice))
        end
    else
        -- Not found - check if we should retry
        local maxRetries = 2
        self.BuyPanel.retryCount = (self.BuyPanel.retryCount or 0) + 1
        
        if self.BuyPanel.retryCount <= maxRetries then
            -- Start countdown and retry
            self:StartBuyRetryCountdown()
        else
            -- Final failure after all retries
            self.BuyPanel.Status:SetText("|cffff0000Auction not found|r")
            self.BuyPanel.BuyButton:Disable()
            self.BuyPanel.BuyButton:SetText("Not Available")
        end
    end
end

function PointBlankSniperTabFrameMixin:StartBuyRetryCountdown()
    local countdown = 2
    self.BuyPanel.retryCountdown = countdown
    self.BuyPanel.BuyButton:Disable()
    self.BuyPanel.BuyButton:SetText("Retrying...")
    
    local attempt = self.BuyPanel.retryCount
    self.BuyPanel.Status:SetText("|cffff9900Not found... retrying (" .. countdown .. ")|r")
    
    -- Countdown timer
    local function doCountdown()
        if not self.BuyPanel:IsVisible() then return end
        
        countdown = countdown - 1
        if countdown > 0 then
            self.BuyPanel.Status:SetText("|cffff9900Not found... retrying (" .. countdown .. ")|r")
            C_Timer.After(1, doCountdown)
        else
            -- Countdown finished, do the retry search
            self.BuyPanel.Status:SetText("|cffffff00Searching... (attempt " .. (attempt + 1) .. "/3)|r")
            self:DoBuySearch()
        end
    end
    
    C_Timer.After(1, doCountdown)
end

function PointBlankSniperTabFrameMixin:DoBuySearch()
    if not self.BuyPanel:IsVisible() then return end
    
    local itemName = self.buyData and self.buyData.name
    if not itemName then return end
    
    self.BuyPanel.searchPending = true
    if CanSendAuctionQuery() then
        QueryAuctionItems(itemName, nil, nil, nil, nil, nil, 0, nil, nil)
    else
        -- Wait a bit if we can't query yet
        C_Timer.After(0.3, function()
            if self.BuyPanel:IsVisible() and itemName then
                QueryAuctionItems(itemName, nil, nil, nil, nil, nil, 0, nil, nil)
            end
        end)
    end
end

function PointBlankSniperTabFrameMixin:DoBuyNow()
    if not self.BuyPanel.foundAuction then
        return
    end
    
    local index = self.BuyPanel.foundAuction.index
    local price = self.BuyPanel.foundAuction.price
    local isBuyout = self.BuyPanel.foundAuction.isBuyout
    
    -- Place the bid (at buyout price = instant buy, at bid price = place bid)
    PlaceAuctionBid("list", index, price)
    
    self.BuyPanel.BuyButton:Disable()
    
    if isBuyout then
        self.BuyPanel.BuyButton:SetText("Purchasing...")
        self.BuyPanel.Status:SetText("|cffffff00Buying...|r")
    else
        self.BuyPanel.BuyButton:SetText("Bidding...")
        self.BuyPanel.Status:SetText("|cffffff00Placing bid...|r")
    end
    
    -- Close panel and resume scanning after short delay
    C_Timer.After(1.5, function()
        self.BuyPanel:Hide()
        if isBuyout then
            print("PBS: Purchase attempted for " .. (self.buyData and self.buyData.name or "item"))
        else
            print("PBS: Bid placed for " .. (self.buyData and self.buyData.name or "item"))
        end
        self:Start()
    end)
end

function PointBlankSniperTabFrameMixin:FindUIElements()
    for _, child in pairs({self:GetChildren()}) do
        if child.SearchInput then
            self.SearchInput = child.SearchInput
        end
        if child.SearchTermsLabel then
            self.SearchTermsLabel = child.SearchTermsLabel
        end
    end
end

function PointBlankSniperTabFrameMixin:AddSearchTerm(term)
    if not term or term == "" then return end
    
    term = string.lower(term:match("^%s*(.-)%s*$"))
    
    for _, existing in ipairs(self.searchTerms) do
        if existing == term then
            print("PBS: '" .. term .. "' already in list")
            return
        end
    end
    
    table.insert(self.searchTerms, term)
    POINT_BLANK_SNIPER_SEARCH_TERMS = self.searchTerms
    
    self:RebuildShoppingList()
    self:UpdateSearchTermsDisplay()
    
    print("PBS: Added '" .. term .. "'")
end

function PointBlankSniperTabFrameMixin:ClearSearchTerms()
    self.searchTerms = {}
    POINT_BLANK_SNIPER_SEARCH_TERMS = self.searchTerms
    
    -- Also disable bounty mode filter if it was active
    if PointBlankSniper.Bounty and PointBlankSniper.Bounty.Scan then
        PointBlankSniper.Bounty.Scan.bountyMode = false
        if PointBlankSniper.Bounty.Scan.bountyItemIds then
            wipe(PointBlankSniper.Bounty.Scan.bountyItemIds)
        end
    end
    
    self:RebuildShoppingList()
    self:UpdateSearchTermsDisplay()
    
    print("PBS: Cleared search list (bounty filter disabled)")
end

function PointBlankSniperTabFrameMixin:RebuildShoppingList()
    Auctionator.Shopping.ListManager:DeleteList("Sniper List")
    local list = Auctionator.Shopping.ListManager:CreateList("Sniper List")
    
    for _, term in ipairs(self.searchTerms) do
        list:AddItem(term)
    end
    
    PointBlankSniper.Config.Set(PointBlankSniper.Config.Options.CURRENT_LIST, "Sniper List")
end

function PointBlankSniperTabFrameMixin:UpdateSearchTermsDisplay()
    if not self.SearchTermsLabel then
        self:FindUIElements()
    end
    
    if self.SearchTermsLabel then
        if #self.searchTerms == 0 then
            self.SearchTermsLabel:SetText("|cffffff00No search terms|r - will scan all auctions (use filters to narrow)")
        else
            local termList = table.concat(self.searchTerms, ", ")
            self.SearchTermsLabel:SetText("|cff00ff00Searching for:|r " .. termList)
        end
    end
end

function PointBlankSniperTabFrameMixin:CreateResultRows()
    self.resultRows = {}
    self.scrollOffset = 0
    
    -- Create container
    local container = CreateFrame("Frame", nil, self)
    container:SetPoint("TOPLEFT", 10, -140)
    container:SetSize(620, MAX_RESULTS_SHOWN * RESULT_ROW_HEIGHT + 20)
    self.ResultsList = container
    
    -- Column layout: Icon(22) + Name(240) + iLvl(40) + Forge(60) + Price(120) + scroll(20) = ~502
    local COL_ICON_X = 2
    local COL_NAME_X = 25
    local COL_NAME_W = 240
    local COL_ILVL_X = COL_NAME_X + COL_NAME_W + 5  -- 270
    local COL_ILVL_W = 40
    local COL_FORGE_X = COL_ILVL_X + COL_ILVL_W + 5  -- 315
    local COL_FORGE_W = 60
    local COL_PRICE_X = COL_FORGE_X + COL_FORGE_W + 5  -- 380
    local COL_PRICE_W = 100
    
    -- Column headers
    local headerY = 0
    
    local nameHeader = CreateFrame("Button", nil, container)
    nameHeader:SetSize(COL_NAME_W, 20)
    nameHeader:SetPoint("TOPLEFT", COL_NAME_X, headerY)
    nameHeader.text = nameHeader:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    nameHeader.text:SetPoint("LEFT", 0, 0)
    nameHeader.text:SetText("Name")
    nameHeader.text:SetJustifyH("LEFT")
    nameHeader:SetScript("OnClick", function()
        if self.sortMode == SORT_NAME_ASC then
            self.sortMode = SORT_NAME_DESC
        else
            self.sortMode = SORT_NAME_ASC
        end
        self:ApplySort()
    end)
    nameHeader:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    
    local ilvlHeader = CreateFrame("Button", nil, container)
    ilvlHeader:SetSize(COL_ILVL_W, 20)
    ilvlHeader:SetPoint("TOPLEFT", COL_ILVL_X, headerY)
    ilvlHeader.text = ilvlHeader:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    ilvlHeader.text:SetPoint("CENTER", 0, 0)
    ilvlHeader.text:SetText("iLvl")
    ilvlHeader.text:SetJustifyH("CENTER")
    ilvlHeader:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    
    local forgeHeader = CreateFrame("Button", nil, container)
    forgeHeader:SetSize(COL_FORGE_W, 20)
    forgeHeader:SetPoint("TOPLEFT", COL_FORGE_X, headerY)
    forgeHeader.text = forgeHeader:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    forgeHeader.text:SetPoint("CENTER", 0, 0)
    forgeHeader.text:SetText("Forge")
    forgeHeader.text:SetJustifyH("CENTER")
    forgeHeader:SetScript("OnClick", function()
        if self.sortMode == SORT_FORGE_ASC then
            self.sortMode = SORT_FORGE_DESC
        else
            self.sortMode = SORT_FORGE_ASC
        end
        self:ApplySort()
    end)
    forgeHeader:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    
    local priceHeader = CreateFrame("Button", nil, container)
    priceHeader:SetSize(COL_PRICE_W, 20)
    priceHeader:SetPoint("TOPLEFT", COL_PRICE_X, headerY)
    priceHeader.text = priceHeader:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    priceHeader.text:SetPoint("RIGHT", 0, 0)
    priceHeader.text:SetText("Price")
    priceHeader.text:SetJustifyH("RIGHT")
    priceHeader:SetScript("OnClick", function()
        if self.sortMode == SORT_PRICE_ASC then
            self.sortMode = SORT_PRICE_DESC
        else
            self.sortMode = SORT_PRICE_ASC
        end
        self:ApplySort()
    end)
    priceHeader:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    
    -- Scroll buttons
    local scrollUp = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    scrollUp:SetSize(20, 20)
    scrollUp:SetPoint("TOPRIGHT", 0, -20)
    scrollUp:SetText("^")
    scrollUp:SetScript("OnClick", function()
        if self.scrollOffset > 0 then
            self.scrollOffset = self.scrollOffset - 1
            self:UpdateResultsList()
        end
    end)
    self.ScrollUpButton = scrollUp
    
    local scrollDown = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    scrollDown:SetSize(20, 20)
    scrollDown:SetPoint("BOTTOMRIGHT", 0, 0)
    scrollDown:SetText("v")
    scrollDown:SetScript("OnClick", function()
        local maxOffset = math.max(0, #self.results - MAX_RESULTS_SHOWN)
        if self.scrollOffset < maxOffset then
            self.scrollOffset = self.scrollOffset + 1
            self:UpdateResultsList()
        end
    end)
    self.ScrollDownButton = scrollDown
    
    -- Mouse wheel scrolling on container
    container:EnableMouseWheel(true)
    container:SetScript("OnMouseWheel", function(frame, delta)
        local parent = frame:GetParent()
        if delta > 0 then
            if parent.scrollOffset > 0 then
                parent.scrollOffset = parent.scrollOffset - 1
                parent:UpdateResultsList()
            end
        else
            local maxOffset = math.max(0, #parent.results - MAX_RESULTS_SHOWN)
            if parent.scrollOffset < maxOffset then
                parent.scrollOffset = parent.scrollOffset + 1
                parent:UpdateResultsList()
            end
        end
    end)
    
    -- Store column positions for rows
    self.colLayout = {
        iconX = COL_ICON_X,
        nameX = COL_NAME_X,
        nameW = COL_NAME_W,
        ilvlX = COL_ILVL_X,
        ilvlW = COL_ILVL_W,
        forgeX = COL_FORGE_X,
        forgeW = COL_FORGE_W,
        priceX = COL_PRICE_X,
        priceW = COL_PRICE_W,
    }
    
    -- Result rows
    for i = 1, MAX_RESULTS_SHOWN do
        local row = CreateFrame("Button", nil, container)
        row:SetSize(500, RESULT_ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 0, -((i-1) * RESULT_ROW_HEIGHT) - 22)
        
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetTexture(0.15, 0.15, 0.15, (i % 2 == 0) and 0.5 or 0.3)
        
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT", COL_ICON_X, 0)
        
        row.nameText = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        row.nameText:SetPoint("LEFT", COL_NAME_X, 0)
        row.nameText:SetWidth(COL_NAME_W)
        row.nameText:SetJustifyH("LEFT")
        
        row.ilvlText = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        row.ilvlText:SetPoint("LEFT", COL_ILVL_X, 0)
        row.ilvlText:SetWidth(COL_ILVL_W)
        row.ilvlText:SetJustifyH("CENTER")
        
        row.forgeText = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        row.forgeText:SetPoint("LEFT", COL_FORGE_X, 0)
        row.forgeText:SetWidth(COL_FORGE_W)
        row.forgeText:SetJustifyH("CENTER")
        
        row.priceText = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        row.priceText:SetPoint("LEFT", COL_PRICE_X, 0)
        row.priceText:SetWidth(COL_PRICE_W)
        row.priceText:SetJustifyH("RIGHT")
        
        -- Click to buy
        row:SetScript("OnClick", function(btn, button)
            if btn.data then
                if button == "LeftButton" and IsShiftKeyDown() and btn.data.itemLink then
                    if ChatFrameEditBox and ChatFrameEditBox:IsVisible() then
                        ChatFrameEditBox:Insert(btn.data.itemLink)
                    elseif ChatEdit_GetActiveWindow() then
                        ChatEdit_InsertLink(btn.data.itemLink)
                    end
                else
                    local main = btn:GetParent():GetParent()
                    if main.ShowBuyPanel then
                        main:ShowBuyPanel(btn.data)
                    end
                end
            end
        end)
        
        row:SetScript("OnEnter", function(btn)
            if btn.data then
                GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
                if btn.data.itemLink then
                    GameTooltip:SetHyperlink(btn.data.itemLink)
                elseif btn.data.itemKey then
                    GameTooltip:SetHyperlink("item:" .. btn.data.itemKey.itemID)
                end
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(btn, delta)
            local main = btn:GetParent():GetParent()
            if delta > 0 then
                if main.scrollOffset > 0 then
                    main.scrollOffset = main.scrollOffset - 1
                    main:UpdateResultsList()
                end
            else
                local maxOffset = math.max(0, #main.results - MAX_RESULTS_SHOWN)
                if main.scrollOffset < maxOffset then
                    main.scrollOffset = main.scrollOffset + 1
                    main:UpdateResultsList()
                end
            end
        end)
        
        row:Hide()
        self.resultRows[i] = row
    end
end

function PointBlankSniperTabFrameMixin:ApplySort()
    if self.sortMode == SORT_NONE then return end
    
    table.sort(self.results, function(a, b)
        if self.sortMode == SORT_PRICE_ASC then
            return (a.minPrice or 0) < (b.minPrice or 0)
        elseif self.sortMode == SORT_PRICE_DESC then
            return (a.minPrice or 0) > (b.minPrice or 0)
        elseif self.sortMode == SORT_FORGE_ASC then
            return (a.forgeLevel or 0) < (b.forgeLevel or 0)
        elseif self.sortMode == SORT_FORGE_DESC then
            return (a.forgeLevel or 0) > (b.forgeLevel or 0)
        elseif self.sortMode == SORT_NAME_ASC then
            return (a.name or "") < (b.name or "")
        elseif self.sortMode == SORT_NAME_DESC then
            return (a.name or "") > (b.name or "")
        end
        return false
    end)
    
    self.scrollOffset = 0
    self:UpdateResultsList()
end

function PointBlankSniperTabFrameMixin:UpdateResultsList()
    if not self.resultRows then return end
    
    local numResults = #self.results
    local offset = self.scrollOffset or 0
    
    local forgeLabelMap = {
        [0] = "",
        [1] = "|cff8080ffTitan|r",
        [2] = "|cffff9966War|r",
        [3] = "|cffffff66Light|r",
    }
    
    for i = 1, MAX_RESULTS_SHOWN do
        local row = self.resultRows[i]
        local dataIndex = i + offset
        local data = self.results[dataIndex]
        
        if data then
            row.data = data
            
            row.icon:SetTexture(data.texture or "Interface\\Icons\\INV_Misc_QuestionMark")
            
            local color = ITEM_QUALITY_COLORS[data.quality or 1]
            if color then
                row.nameText:SetTextColor(color.r, color.g, color.b)
            else
                row.nameText:SetTextColor(1, 1, 1)
            end
            
            row.nameText:SetText(data.name or "Unknown")
            
            -- iLvl column
            local itemLevel = data.itemKey and data.itemKey.itemLevel or 0
            if itemLevel and itemLevel > 0 then
                row.ilvlText:SetText(tostring(itemLevel))
            else
                -- Try to get from itemLink
                if data.itemLink then
                    local _, _, _, iLvl = GetItemInfo(data.itemLink)
                    if iLvl and iLvl > 0 then
                        row.ilvlText:SetText(tostring(iLvl))
                    else
                        row.ilvlText:SetText("")
                    end
                else
                    row.ilvlText:SetText("")
                end
            end
            
            -- Forge column
            row.forgeText:SetText(forgeLabelMap[data.forgeLevel or 0] or "")
            
            row.priceText:SetText(GetMoneyString(data.minPrice or 0))
            
            row:Show()
        else
            row:Hide()
        end
    end
    
    -- Update scroll button states
    if self.ScrollUpButton then
        if offset > 0 then
            self.ScrollUpButton:Enable()
        else
            self.ScrollUpButton:Disable()
        end
    end
    
    if self.ScrollDownButton then
        local maxOffset = math.max(0, numResults - MAX_RESULTS_SHOWN)
        if offset < maxOffset then
            self.ScrollDownButton:Enable()
        else
            self.ScrollDownButton:Disable()
        end
    end
end

function PointBlankSniperTabFrameMixin:OnShow()
    self:FindUIElements()
    self:UpdateSearchTermsDisplay()
    self:UpdateResultsList()
    
    -- Move the AuctionFrame money display to bottom right when Sniper tab is shown
    -- In 3.3.5a the money frame is called AuctionFrameMoneyFrame
    local moneyFrame = AuctionFrameMoneyFrame or (AuctionFrame and AuctionFrame.MoneyFrame)
    if moneyFrame then
        -- Save original position if not already saved
        if not self.originalMoneyFramePoint then
            local point, relativeTo, relativePoint, xOfs, yOfs = moneyFrame:GetPoint()
            self.originalMoneyFramePoint = {point, relativeTo, relativePoint, xOfs, yOfs}
        end
        moneyFrame:ClearAllPoints()
        moneyFrame:SetPoint("BOTTOMRIGHT", AuctionFrame, "BOTTOMRIGHT", -10, 12)
    end
end

function PointBlankSniperTabFrameMixin:OnHide()
    POINT_BLANK_SNIPER_SEARCH_TERMS = self.searchTerms
    if self.ScannerNameCache then
        self.ScannerNameCache:Stop()
    end
    
    -- Restore the AuctionFrame money display to original position
    local moneyFrame = AuctionFrameMoneyFrame or (AuctionFrame and AuctionFrame.MoneyFrame)
    if moneyFrame and self.originalMoneyFramePoint then
        moneyFrame:ClearAllPoints()
        local point, relativeTo, relativePoint, xOfs, yOfs = unpack(self.originalMoneyFramePoint)
        moneyFrame:SetPoint(point, relativeTo, relativePoint, xOfs, yOfs)
    end
end

function PointBlankSniperTabFrameMixin:StartButtonClicked()
    -- Allow scanning with any combination (search terms, filters, or both)
    -- Scanning without search terms will scan ALL auctions, filtered by the dropdowns/checkboxes
    
    if self.Alert then
        self.Alert:Reset()
    end
    
    self.results = {}
    self:UpdateResultsList()
    self:Start()
end

function PointBlankSniperTabFrameMixin:Start()
    if self.ScannerNameCache then
        self.ScannerNameCache:Stop()
    end
    
    -- Hide buy panel if open
    if self.BuyPanel then
        self.BuyPanel:Hide()
    end
    
    self.Scanner = self.ScannerNameCache
    
    if not self.Scanner then
        self:SetStatusText("|cffff0000Error: Scanner not available|r")
        return
    end
    
    -- Read current filter values from UI
    if self.MaxGoldInput then
        self.filterMaxGold = self.MaxGoldInput:GetNumber() or 0
        POINT_BLANK_SNIPER_FILTER_MAX_GOLD = self.filterMaxGold
    end
    if self.UsableCheckbox then
        self.filterUsable = self.UsableCheckbox:GetChecked() or false
        POINT_BLANK_SNIPER_FILTER_USABLE = self.filterUsable
    end
    if self.MaxLevelInput then
        self.filterMaxLevel = self.MaxLevelInput:GetNumber() or 0
        POINT_BLANK_SNIPER_FILTER_MAX_LEVEL = self.filterMaxLevel
    end
    if self.MinLevelInput then
        self.filterMinLevel = self.MinLevelInput:GetNumber() or 0
        POINT_BLANK_SNIPER_FILTER_MIN_LEVEL = self.filterMinLevel
    end
    if self.MaxILvlInput then
        self.filterMaxItemLevel = self.MaxILvlInput:GetNumber() or 0
        POINT_BLANK_SNIPER_FILTER_MAX_ILVL = self.filterMaxItemLevel
    end
    if self.MinILvlInput then
        self.filterMinItemLevel = self.MinILvlInput:GetNumber() or 0
        POINT_BLANK_SNIPER_FILTER_MIN_ILVL = self.filterMinItemLevel
    end
    
    self.Scanner:SetPriceCheck(PointBlankSniper.PriceCheck.Get())
    self.Scanner:SetCategories("")
    self.Scanner:SetList("Sniper List")
    self.Scanner:SetForgeFilter(self.forgeFilter)
    self.Scanner:SetUsableFilter(self.filterUsable)
    self.Scanner:SetMaxGoldFilter(self.filterMaxGold)
    self.Scanner:SetArmorTypeFilter(self.filterArmorType)
    self.Scanner:SetRarityFilter(self.filterRarity)
    self.Scanner:SetMinLevelFilter(self.filterMinLevel)
    self.Scanner:SetMaxLevelFilter(self.filterMaxLevel)
    self.Scanner:SetMinItemLevelFilter(self.filterMinItemLevel)
    self.Scanner:SetMaxItemLevelFilter(self.filterMaxItemLevel)
    
    -- Mythic filter
    if self.MythicCheckbox then
        self.filterMythic = self.MythicCheckbox:GetChecked() or false
        POINT_BLANK_SNIPER_FILTER_MYTHIC = self.filterMythic
    end
    self.Scanner:SetMythicFilter(self.filterMythic)
    
    -- Buyout only filter
    if self.BuyoutCheckbox then
        self.filterBuyoutOnly = self.BuyoutCheckbox:GetChecked() or false
        POINT_BLANK_SNIPER_FILTER_BUYOUT_ONLY = self.filterBuyoutOnly
    end
    self.Scanner:SetBuyoutOnlyFilter(self.filterBuyoutOnly)
    
    self.scanCount = self.scanCount + 1
    self.scanStartTime = debugprofilestop()
    self:SetStatusText("|cffffff00Starting scan...|r")
    self.Scanner:Start()
end

function PointBlankSniperTabFrameMixin:Stop()
    if self.ScannerNameCache then
        self.ScannerNameCache:Stop()
    end
    self:SetStatusText("Stopped - " .. #self.results .. " items found")
end

function PointBlankSniperTabFrameMixin:ReceiveEvent(eventName, ...)
    if eventName == PointBlankSniper.Events.SnipeSearchStart then
        self.currentPage = 0
        
    elseif eventName == PointBlankSniper.Events.SnipeSearchProgress then
        local progress = ...
        if progress then
            local statusParts = {}
            
            -- Show round number
            table.insert(statusParts, "|cff88ff88Round " .. (progress.scanRound or 1) .. "|r")
            
            -- Show page progress
            table.insert(statusParts, "Page " .. progress.currentPage .. "/" .. progress.totalPages)
            
            -- Show term progress if searching multiple terms
            if progress.totalTerms > 1 then
                table.insert(statusParts, "Term " .. progress.currentTerm .. "/" .. progress.totalTerms)
            end
            
            -- Show result count
            table.insert(statusParts, "|cff00ff00" .. progress.resultCount .. " found|r")
            
            self:SetStatusText(table.concat(statusParts, " | "))
        end
        
    elseif eventName == PointBlankSniper.Events.SnipeSearchNewResults then
        local results = ...
        self.results = results or {}
        
        -- Auto-apply sort if one is set
        if self.sortMode and self.sortMode ~= SORT_NONE then
            self:ApplySort()
        else
            self:UpdateResultsList()
        end
        
    elseif eventName == PointBlankSniper.Events.SnipeSearchComplete then
        local results = ...
        self.results = results or {}
        
        -- Auto-apply sort if one is set
        if self.sortMode and self.sortMode ~= SORT_NONE then
            self:ApplySort()
        else
            self:UpdateResultsList()
        end
        
        local elapsed = (debugprofilestop() - self.scanStartTime) / 1000
        
        if #self.results > 0 then
            self:SetStatusText(string.format("|cff00ff00Done! %d items found|r (%.1fs) - rescanning...", #self.results, elapsed))
            if self.Alert then
                self.Alert:DoAlert()
            end
        else
            self:SetStatusText(string.format("No matches (%.1fs) - restarting...", elapsed))
        end
        
        -- Auto-restart after delay, preserving results
        C_Timer.After(2, function()
            if self:IsVisible() and not (self.BuyPanel and self.BuyPanel:IsVisible()) then
                -- Pass results to scanner to preserve them
                if self.Scanner then
                    self.Scanner.results = self.results
                end
                self.scanStartTime = debugprofilestop()
                self.Scanner:Start(true) -- true = preserve results
            end
        end)
        
    elseif eventName == PointBlankSniper.Events.SnipeSearchAbort then
        self:SetStatusText("Stopped - " .. #self.results .. " items found")
        
    elseif eventName == PointBlankSniper.Events.OpenBuyView then
        local details = ...
        if details then
            self:ShowBuyPanel(details)
        end
    end
end
