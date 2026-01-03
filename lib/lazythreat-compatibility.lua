-- LazyThreat Compatibility Functions
-- Based on QoL_Core-TBC by Benjamin Bober

qualityoflife = qualityoflife or {};
local q = qualityoflife;

-- WOTLK new API patch - use local references to avoid global taint
local LT_ContainerIDToInventoryID, LT_GetContainerItemCooldown, LT_GetContainerItemLink;
local LT_GetContainerNumFreeSlots, LT_GetContainerNumSlots, LT_GetItemCooldown, LT_PickupContainerItem;

if C_Container then
    LT_ContainerIDToInventoryID = ContainerIDToInventoryID or C_Container.ContainerIDToInventoryID;
    LT_GetContainerItemCooldown = GetContainerItemCooldown or C_Container.GetContainerItemCooldown;
    LT_GetContainerItemLink = GetContainerItemLink or C_Container.GetContainerItemLink;
    LT_GetContainerNumFreeSlots = GetContainerNumFreeSlots or C_Container.GetContainerNumFreeSlots;
    LT_GetContainerNumSlots = GetContainerNumSlots or C_Container.GetContainerNumSlots;
    LT_GetItemCooldown = GetItemCooldown or C_Container.GetItemCooldown;
    LT_PickupContainerItem = PickupContainerItem or C_Container.PickupContainerItem;
else
    LT_ContainerIDToInventoryID = ContainerIDToInventoryID;
    LT_GetContainerItemCooldown = GetContainerItemCooldown;
    LT_GetContainerItemLink = GetContainerItemLink;
    LT_GetContainerNumFreeSlots = GetContainerNumFreeSlots;
    LT_GetContainerNumSlots = GetContainerNumSlots;
    LT_GetItemCooldown = GetItemCooldown;
    LT_PickupContainerItem = PickupContainerItem;
end

function q:ClearPushedTexture(frame)
    if frame.ClearPushedTexture then
        frame:ClearPushedTexture();
    else
        frame:SetPushedTexture();
    end
end

function q:SetMinResize(frame, min, max)
    if frame.SetMinResize then
        frame:SetMinResize(min, max);
    else
        frame:SetResizeBounds(min, max);
    end
end

function q:GetContainerItemInfo(bagId, slotId)
    if C_Container then
        local info = C_Container.GetContainerItemInfo(bagId, slotId);
        return info.iconFileID, info.stackCount, info.isLocked, info.quality, info.isReadable, info.hasLoot,
            info.hyperlink, info.isFiltered, info.hasNoValue, info.itemID, info.isBound;
    end
    return _G.GetContainerItemInfo(bagId, slotId)
end
