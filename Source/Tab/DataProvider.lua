-- Data Provider - 3.3.5a compatible (simplified)
-- This manages the results list display

PointBlankSniperDataProviderMixin = {}

function PointBlankSniperDataProviderMixin:OnLoad()
    Auctionator.Debug.Message("PointBlankSniperDataProviderMixin:OnLoad()")
    
    self.results = {}
    self.lastRound = {}
    self.thisRound = {}
    
    Auctionator.EventBus:RegisterSource(self, "PointBlankSniper Data Provider")
    
    Auctionator.EventBus:Register(self, {
        PointBlankSniper.Events.SnipeSearchStart,
        PointBlankSniper.Events.SnipeSearchNewResults,
        PointBlankSniper.Events.SnipeSearchComplete,
        PointBlankSniper.Events.SnipeSearchAbort,
    })
end

function PointBlankSniperDataProviderMixin:OnUpdate()
    -- Update display if needed
end

function PointBlankSniperDataProviderMixin:Reset()
    self.results = {}
end

local function ResultKey(result)
    return Auctionator.Utilities.ItemKeyString(result.itemKey) .. " " .. (result.minPrice or 0)
end

function PointBlankSniperDataProviderMixin:ProcessThisScan(results, lastBatch)
    local showHighlights = PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.HIGHLIGHT_NEW_RESULTS)
    
    for _, r in ipairs(results) do
        local key = ResultKey(r)
        self.thisRound[key] = true
        local isNew = not self.lastRound[key]
        r.highlight = isNew and showHighlights
        r.isNew = isNew
    end
    
    -- Store results
    self.results = results
end

function PointBlankSniperDataProviderMixin:ReceiveEvent(eventName, results, ...)
    if eventName == PointBlankSniper.Events.SnipeSearchStart then
        if self.onSearchStarted then
            self.onSearchStarted()
        end
        self.thisRound = {}
        
    elseif eventName == PointBlankSniper.Events.SnipeSearchNewResults then
        if self.onPreserveScroll then
            self.onPreserveScroll()
        end
        if self.onSearchStarted then
            self.onSearchStarted()
        end
        self:ProcessThisScan(results, false)
        
    elseif eventName == PointBlankSniper.Events.SnipeSearchComplete then
        if self.onPreserveScroll then
            self.onPreserveScroll()
        end
        self:Reset()
        self:ProcessThisScan(results, true)
        self.lastRound = self.thisRound
        
    elseif eventName == PointBlankSniper.Events.SnipeSearchAbort then
        if self.onPreserveScroll then
            self.onPreserveScroll()
        end
        self.lastRound = self.thisRound
    end
end

function PointBlankSniperDataProviderMixin:GetResults()
    return self.results
end
