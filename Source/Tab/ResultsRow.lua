-- Results Row Mixin for 3.3.5a
PointBlankSniperResultsRowMixin = {}

function PointBlankSniperResultsRowMixin:OnLoad()
    -- Initialize row
end

function PointBlankSniperResultsRowMixin:Populate(rowData)
    self.rowData = rowData
    if rowData.highlight and self.SelectedHighlight then
        self.SelectedHighlight:Show()
    elseif self.SelectedHighlight then
        self.SelectedHighlight:Hide()
    end
end

function PointBlankSniperResultsRowMixin:OnClick(button)
    Auctionator.Debug.Message("PointBlankSniperResultsRowMixin:OnClick", self.rowData and self.rowData.itemKey.itemID)
    
    if IsShiftKeyDown() then
        -- Shift+click to try on / link to chat
        if self.rowData and self.rowData.itemKey then
            local link = select(2, GetItemInfo(self.rowData.itemKey.itemID))
            if link and ChatFrame1EditBox:IsVisible() then
                ChatFrame1EditBox:Insert(link)
            end
        end
    else
        -- Normal click - open buy view
        if self.rowData then
            Auctionator.EventBus
                :RegisterSource(self, "PointBlankSniperResultRow")
                :Fire(self, PointBlankSniper.Events.OpenBuyView, {
                    itemKey = self.rowData.itemKey,
                    price = self.rowData.minPrice,
                    quantity = self.rowData.totalQuantity,
                    comparisonPrice = self.rowData.comparisonPrice,
                    rawSearchTermInfo = self.rowData.rawSearchTermInfo,
                })
                :UnregisterSource(self)
        end
    end
end

function PointBlankSniperResultsRowMixin:OnEnter()
    if self.rowData and self.rowData.itemKey then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local link = select(2, GetItemInfo(self.rowData.itemKey.itemID))
        if link then
            GameTooltip:SetHyperlink(link)
        else
            GameTooltip:SetHyperlink("item:" .. self.rowData.itemKey.itemID)
        end
        GameTooltip:Show()
    end
end

function PointBlankSniperResultsRowMixin:OnLeave()
    GameTooltip:Hide()
end
