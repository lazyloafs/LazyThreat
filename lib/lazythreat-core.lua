-- LazyThreat Core Library
-- Based on QoL_Core-TBC by Benjamin Bober
-- Adapted for standalone use with LazyThreat

qualityoflife = qualityoflife or {};
local q = qualityoflife;
q.modules = q.modules or {};
q.name = "LazyThreat";
q.version = 15;

q.META_LASTVERSION = "META_LASTVERSION";
q.VALUE_NONE = "NONE";

local lastPartyState, lastRaidState = IsInGroup(), IsInRaid();

-- init
local function UpdateAddon()
    if not QOL_OPTIONS[q.name][q.META_LASTVERSION] then
        QOL_OPTIONS[q.name][q.META_LASTVERSION] = 0;
    end

    if QOL_OPTIONS[q.name][q.META_LASTVERSION] < q.version then
        -- updates here
        QOL_OPTIONS[q.name][q.META_LASTVERSION] = q.version;
    end
    return true;
end

function q:Init()
    if not q.initFailed and not q.initFinished then
        QOL_OPTIONS = QOL_OPTIONS or {};
        QOL_OPTIONS[q.name] = QOL_OPTIONS[q.name] or {};

        if UpdateAddon() and q:InitOptions() then
            q.initFinished = true;
            return true;
        end
    end

    q.initFailed = true;
    q:Println(q:GetText("Error: Initialization failed."));
end

local function CheckPartyOrRaidStateChange()
    local raidState, partyState = IsInRaid(), IsInGroup();
    if lastPartyState ~= partyState then
        q:NotifyPartyStateListeners(partyState);
    end
    if lastRaidState ~= raidState then
        q:NotifyRaidStateListeners(raidState);
    end
    lastRaidState, lastPartyState = raidState, partyState;
end

-- event handling
local eventFrame;
function q:GetEventFrame()
    if not eventFrame then
        eventFrame = CreateFrame("Frame", "LazyThreatEventFrame");
        eventFrame:RegisterEvent("CHAT_MSG_ADDON");
        eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD");
        eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE");
        eventFrame:RegisterEvent("RAID_ROSTER_UPDATE");
        eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED");
        eventFrame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3, arg4)
            if event then
                if event == "ADDON_LOADED" and arg1 == q.name then
                    q:Init();
                elseif event == "CHAT_MSG_ADDON" and q:StartsWith(arg1, "LazyThreat") then
                    q:ProcessAddonMessage(arg1, arg2, arg3, arg4);
                elseif event == "GROUP_ROSTER_UPDATE" or event == "RAID_ROSTER_UPDATE" then
                    q:ResetMemberInfo();
                    CheckPartyOrRaidStateChange();
                elseif event == "PLAYER_ENTERING_WORLD" then
                    q:ResetSpecCache();
                    C_Timer.After(1000, function()
                        CheckPartyOrRaidStateChange();
                    end);
                end
            end
        end);
    end
    return eventFrame;
end

-- Create a separate frame just for ADDON_LOADED to minimize taint spread
local addonLoadFrame = CreateFrame("Frame");
addonLoadFrame:RegisterEvent("ADDON_LOADED");
addonLoadFrame:SetScript("OnEvent", function(self, event, addonName)
    if event == "ADDON_LOADED" and addonName == q.name then
        self:UnregisterEvent("ADDON_LOADED");
        q:Init();
    end
end);

function q:ProcessAddonMessage(addonName, message, channel, sender)
    if addonName == q.name then
        -- for future use
    elseif q.modules[addonName] and q.modules[addonName].ProcessAddonMessage then
        q.modules[addonName]:ProcessAddonMessage(message, channel, sender);
    end
end

function q:Reset(resolvedModuleName)
    local errors = false;

    if not resolvedModuleName or resolvedModuleName == q.name then
        QOL_OPTIONS = {};
        q:Println(q:GetText("%s has been reset to defaults.", q.name));

        q.initFinished = false;
        q.initFailed = false;
        errors = not q:Init();

        for name, addon in pairs(q.modules) do
            if not q:ResetModule(name) then
                errors = true;
            end
        end
    else
        errors = not q:ResetModule(resolvedModuleName);
    end

    if errors then
        q:Println(q:GetText("You might need to relog in order to finish the process."));
    end
end

function q:ResetModule(resolvedModuleName)
    if resolvedModuleName and q.modules[resolvedModuleName] then
        QOL_OPTIONS[resolvedModuleName] = {};
        q:Println(q:GetText("%s has been reset to defaults.", resolvedModuleName));

        q.modules[resolvedModuleName].initFinished = false;
        q.modules[resolvedModuleName].initFailed = false;
        return q.modules[resolvedModuleName]:Init();
    end
end

function q:ShowResetDialog(moduleName)
    StaticPopupDialogs["LAZYTHREAT_DIALOG_RESET"] = StaticPopupDialogs["LAZYTHREAT_DIALOG_RESET"] or {
        text = q:GetText("This will reset %s to defaults.\n\nAre you sure?", "%s"),
        button1 = q:GetText("Reset"),
        button2 = q:GetText("Cancel"),
        OnEscapePressed = function()
            self:Hide();
        end,
        OnAccept = function(self, data)
            q:Reset(data);
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3
    };

    moduleName = moduleName or q.name;
    local dialog = StaticPopup_Show("LAZYTHREAT_DIALOG_RESET", moduleName);
    if dialog then
        dialog.data = moduleName;
    end
end

-- core functions
function q:SetCrfVisible(value)
    if _G["CompactRaidFrameContainer"] and _G["CompactRaidFrameContainer"]:IsVisible() ~= value then
        if value then
            _G["CompactRaidFrameContainer"]:Show();
        else
            _G["CompactRaidFrameContainer"]:Hide();
        end
    end
end

function q:IsClassic()
    return WOW_PROJECT_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_CLASSIC;
end

function q:IsTbcClassic()
    return WOW_PROJECT_BURNING_CRUSADE_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_BURNING_CRUSADE_CLASSIC;
end

function q:IsWotlkClassic()
    return q:IsTbcClassic();
end

function q:GetHomeLatency(addFixed)
    local down, up, lagHome, lagWorld = GetNetStats();
    addFixed = addFixed or 0;
    return lagHome + addFixed;
end

function q:GetWorldLatency(addFixed)
    local down, up, lagHome, lagWorld = GetNetStats();
    addFixed = addFixed or 0;
    return lagWorld + addFixed;
end

function q:GetLatency(addFixed)
    local homeLatency, worldLatency = q:GetHomeLatency(addFixed), q:GetWorldLatency(addFixed);
    if homeLatency > worldLatency then
        return homeLatency;
    else
        return worldLatency;
    end
end
