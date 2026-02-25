-- Item Key Cache Core - 3.3.5a compatible
PointBlankSniperDataCoreFrameMixin = {}

function PointBlankSniperDataCoreFrameMixin:OnLoad()
    self:RegisterEvent("ADDON_LOADED")
    
    Auctionator.EventBus:Register(self, {
        PointBlankSniper.Events.SetupKeysSearch,
        PointBlankSniper.Events.MergeKeys,
    })
    
    PointBlankSniper.ItemKeyCache.State.NotYetLoaded = true
end

function PointBlankSniperDataCoreFrameMixin:ReceiveEvent(eventName, eventData)
    if eventName == PointBlankSniper.Events.SetupKeysSearch then
        if PointBlankSniper.ItemKeyCache.State.NotYetLoaded then
            PointBlankSniper.ItemKeyCache.State.NotYetLoaded = false
            self:Initialize()
        end
        
        local newKeysCount = PointBlankSniper.ItemKeyCache.State.newKeys 
            and #PointBlankSniper.ItemKeyCache.State.newKeys.names or 0
        
        if newKeysCount > 0 and PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.SHOW_NEW_ITEMS_MESSAGES) then
            PointBlankSniper.Utilities.Message((POINT_BLANK_SNIPER_L_ITEMS_RECORDED or "Database has %s items not seen in database."):format(newKeysCount))
        end
        
    elseif eventName == PointBlankSniper.Events.MergeKeys then
        if PointBlankSniper.ItemKeyCache.State.NotYetLoaded then
            return
        end
        PointBlankSniper.ItemKeyCache.MergeKeys()
    end
end

function PointBlankSniperDataCoreFrameMixin:OnEvent(event, addonName)
    if event == "ADDON_LOADED" and addonName == "PointBlankSniper" then
        if POINT_BLANK_SNIPER_ITEM_CACHE == nil or POINT_BLANK_SNIPER_ITEM_CACHE.version ~= 5 then
            PointBlankSniper.ItemKeyCache.ClearCache()
        end
    end
end

function PointBlankSniperDataCoreFrameMixin:Initialize()
    -- Load from saved variables
    if POINT_BLANK_SNIPER_ITEM_CACHE.orderedKeys then
        -- In 3.3.5a, we store directly as a table (no CBOR)
        if type(POINT_BLANK_SNIPER_ITEM_CACHE.orderedKeys) == "table" then
            PointBlankSniper.ItemKeyCache.State.orderedKeys = POINT_BLANK_SNIPER_ITEM_CACHE.orderedKeys
        elseif type(POINT_BLANK_SNIPER_ITEM_CACHE.orderedKeys) == "string" then
            -- Try to deserialize from string (legacy support)
            local func = loadstring("return " .. POINT_BLANK_SNIPER_ITEM_CACHE.orderedKeys)
            if func then
                PointBlankSniper.ItemKeyCache.State.orderedKeys = func()
            end
        end
    end
    
    if not PointBlankSniper.ItemKeyCache.State.orderedKeys then
        PointBlankSniper.ItemKeyCache.State.orderedKeys = {
            itemKeyStrings = {},
            names = {},
        }
    end
    
    PointBlankSniper.ItemKeyCache.State.keysSeen = {}
    PointBlankSniper.ItemKeyCache.State.newKeys = POINT_BLANK_SNIPER_ITEM_CACHE.newKeys or {
        itemKeyStrings = {},
        names = {},
    }
    
    -- Build the keysSeen lookup
    for _, keys in ipairs(PointBlankSniper.ItemKeyCache.State.orderedKeys.itemKeyStrings) do
        for _, k in ipairs(keys) do
            PointBlankSniper.ItemKeyCache.State.keysSeen[k] = true
        end
    end
    for _, key in ipairs(PointBlankSniper.ItemKeyCache.State.newKeys.itemKeyStrings) do
        PointBlankSniper.ItemKeyCache.State.keysSeen[key] = true
    end
    
    POINT_BLANK_SNIPER_ITEM_CACHE.updateInProgress = false
    
    PointBlankSniper.ItemKeyCache.SetupHooks()
end
