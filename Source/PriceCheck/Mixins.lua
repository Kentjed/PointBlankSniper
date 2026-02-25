-- Price Check Mixins - 3.3.5a compatible

-------------------------------------------------------------------------------
-- Base Mixin
-------------------------------------------------------------------------------

PointBlankSniper.PriceCheck.PriceCheckMixin = {}

function PointBlankSniper.PriceCheck.PriceCheckMixin:GetValueUsed(itemKey)
    error("This needs to be overridden")
end

function PointBlankSniper.PriceCheck.PriceCheckMixin:CheckResult(price, itemKey)
    error("This needs to be overridden")
end

-------------------------------------------------------------------------------
-- None Mixin (accepts everything)
-------------------------------------------------------------------------------

PointBlankSniper.PriceCheck.NoneMixin = CreateFromMixins(PointBlankSniper.PriceCheck.PriceCheckMixin)

function PointBlankSniper.PriceCheck.NoneMixin:GetValueUsed(itemKey)
    return nil
end

function PointBlankSniper.PriceCheck.NoneMixin:CheckResult(price, itemKey)
    return true
end

-------------------------------------------------------------------------------
-- TSM Mixin
-------------------------------------------------------------------------------

PointBlankSniper.PriceCheck.TSMMixin = CreateFromMixins(PointBlankSniper.PriceCheck.PriceCheckMixin)

function PointBlankSniper.PriceCheck.TSMMixin:Init(parameter, percentage)
    self.parameter = parameter
    self.percentage = percentage
end

local function ToTSMItemString(itemKey)
    if itemKey.battlePetSpeciesID and itemKey.battlePetSpeciesID ~= 0 then
        return "p:" .. itemKey.battlePetSpeciesID
    else
        return "i:" .. tostring(itemKey.itemID)
    end
end

function PointBlankSniper.PriceCheck.TSMMixin:GetValueUsed(itemKey)
    if not TSM_API or not TSM_API.GetCustomPriceValue then
        return nil
    end
    
    local TSMPrice = TSM_API.GetCustomPriceValue(self.parameter, ToTSMItemString(itemKey))
    return TSMPrice and TSMPrice * self.percentage
end

function PointBlankSniper.PriceCheck.TSMMixin:CheckResult(price, itemKey)
    if not TSM_API or not TSM_API.GetCustomPriceValue then
        return true -- Accept if TSM not available
    end
    
    local TSMPrice = TSM_API.GetCustomPriceValue(self.parameter, ToTSMItemString(itemKey))
    return TSMPrice and price <= TSMPrice * self.percentage
end

-------------------------------------------------------------------------------
-- Auctioneer Mixin (for WotLK)
-------------------------------------------------------------------------------

PointBlankSniper.PriceCheck.AuctioneerMixin = CreateFromMixins(PointBlankSniper.PriceCheck.PriceCheckMixin)

function PointBlankSniper.PriceCheck.AuctioneerMixin:Init(parameter, percentage)
    self.parameter = parameter
    self.percentage = percentage
end

function PointBlankSniper.PriceCheck.AuctioneerMixin:GetValueUsed(itemKey)
    if not AucAdvanced or not AucAdvanced.API then
        return nil
    end
    
    -- Get item link
    local link = select(2, GetItemInfo(itemKey.itemID))
    if not link then
        return nil
    end
    
    -- Get market value from Auctioneer
    local marketValue = AucAdvanced.API.GetMarketValue(link)
    return marketValue and marketValue * self.percentage
end

function PointBlankSniper.PriceCheck.AuctioneerMixin:CheckResult(price, itemKey)
    local targetPrice = self:GetValueUsed(itemKey)
    if not targetPrice then
        return true -- Accept if no data
    end
    return price <= targetPrice
end
