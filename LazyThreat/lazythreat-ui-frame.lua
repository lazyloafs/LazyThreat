-- scope stuff
qualityoflife = qualityoflife or {};
local q = qualityoflife;

q.modules = q.modules or {};
q.modules["LazyThreat"] = q.modules["LazyThreat"] or {};
local c = q.modules["LazyThreat"];

local barFrames = {};

local barFrameDefaultBottom, barFrameDefaultLeft = 500, 500;
local barFrameDefaultWidth, barFrameDefaultHeight = 200, 100;

local minWidth, minHeight = 100, 50;
local minLeft, maxLeft, minBottom, maxBottom = 0, 1517, 0, 855;

local barHeight, barMarginX, barMarginY = 13, 4, 2;

local DYNAMIC_UNIT_IDS = {"target"}; -- currently "boss mode"

function c:GetBarFrameMinWidth()
    return minWidth;
end

function c:GetBarFrameMinHeight()
    return minHeight;
end

local function ConvertColor(colorTable)
    local colors = {};
    if colorTable.r and colorTable.g and colorTable.b then
        -- named properties
        colors = colorTable;
    else
        -- simple array
        colors.r = colorTable[1];
        colors.g = colorTable[2];
        colors.b = colorTable[3];
        colors.a = colorTable[4];
    end
    return colors.r, colors.g, colors.b, colors.a;
end

local function IsDynamicUnitId(unitId)
    for _, dynamicUnitId in ipairs(DYNAMIC_UNIT_IDS) do
        if dynamicUnitId == unitId then
            return true;
        end
    end
end

local function GetNextUnitId(barFrame)
    -- Safety check - if GetUnitId isn't defined yet, return "player"
    if not barFrame.GetUnitId then
        return "player";
    end
    
    local members, nextId = {unpack(DYNAMIC_UNIT_IDS), unpack(q:GetCurrentMemberNamesAlphabetically())};
    local isDynamicId = IsDynamicUnitId(barFrame:GetUnitId());

    for index, unitIdOrName in ipairs(members) do
        if (isDynamicId and unitIdOrName == barFrame:GetUnitId()) or
            (not isDynamicId and unitIdOrName == barFrame:GetUnitName()) then
            if table.getn(members) > index then
                nextId = members[index + 1];
            end
            break
        end
    end

    nextId = nextId or members[1];
    if IsDynamicUnitId(nextId) then
        return nextId;
    else
        return q:GetCurrentMembers()[nextId];
    end
end

local function GetUnitName(unitId, ignoreTarget)
    local unitName, raidTargetIndex = UnitName(unitId), GetRaidTargetIndex(unitId);

    if unitName then
        if UnitIsPlayer(unitId) then
            local unitRole = q:GetUnitRole(unitName);
            if unitRole == "MAINTANK" then
                unitName = "|TInterface\\GROUPFRAME\\UI-GROUP-MAINTANKICON:14:14:0:0|t " .. unitName;
            end
        elseif not ignoreTarget and UnitGUID("target") and UnitGUID("target") == UnitGUID(unitId) then
            unitName = "|TInterface\\LFGFrame\\LFGRole:14:14:0:0:64:16:16:32:0:16|t" .. unitName;
        end
        if raidTargetIndex then
            unitName = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. raidTargetIndex .. ":0|t " .. unitName;
        end
    end
    return unitName;
end

local function Header_OnClick(barFrame, button)
    if button == "LeftButton" then
        -- cycle team members
        barFrame:SetUnitId(GetNextUnitId(barFrame), true);
    elseif button == "RightButton" then
        -- context menu
        ToggleDropDownMenu(1, nil, barFrame.header.dropdown, barFrame.header, 3, -3);
    end
end

local function Data_OnScroll(barFrame, offset)
    if barFrame.slider:IsVisible() then
        local current, min, max = barFrame.slider:GetValue(), barFrame.slider:GetMinMaxValues();
        if offset < 0 and current < max then
            barFrame.slider:SetValue(current + max / 10);
        elseif (offset > 0) and (current > 1) then
            barFrame.slider:SetValue(current - max / 10);
        end
    end
end

function c:AddBarFrame(id)
    -- try show inactive/hidden if available
    for id, barFrame in pairs(barFrames) do
        if not barFrame:IsVisible() then
            barFrame:Show();
            return;
        end
    end

    -- try get existing inactive frame
    id = id or c:GetLatestUsedInactiveBarFrameId();

    -- create new frame
    local newFrame =
        CreateFrame("Frame", "LazyThreat_" .. id, UIParent, BackdropTemplateMixin and "BackdropTemplate");
    newFrame.id = id;
    
    -- Define GetId early so SaveBarFrame can use it
    newFrame.GetId = function(self)
        return self.id;
    end

    newFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", barFrameDefaultLeft, barFrameDefaultBottom);
    newFrame:SetSize(barFrameDefaultWidth, barFrameDefaultHeight);
    newFrame:SetFrameLevel(3);
    q:SetMinResize(newFrame, minWidth, minHeight);
    newFrame.bars = {};
    newFrame.locked = false;
    newFrame.active = true;
    newFrame.clicks = 0;

    newFrame:SetBackdrop({
        bgFile = [[Interface\Buttons\WHITE8x8]],
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        tile = true,
        tileSize = 10,
        edgeSize = 10,
        insets = {
            left = 2,
            right = 2,
            top = 2,
            bottom = 2
        }
    });
    newFrame:SetBackdropColor(0, 0, 0, 0.4);

    newFrame:SetClipsChildren(true);
    newFrame:SetClampedToScreen(true);
    newFrame:SetResizable(true);
    newFrame:SetMovable(true);
    newFrame:EnableMouse(true);
    newFrame:RegisterForDrag("LeftButton");
    newFrame:SetUserPlaced(true);

    -- Define IsLocked and SetLocked EARLY so they can be used by UI elements
    newFrame.IsLocked = function(self)
        return self.locked;
    end

    newFrame.SetLocked = function(self, value)
        self.locked = value;
        if self.resizeButton and self.resizeButton.text then
            if value then
                self.resizeButton.text:SetText("");
            else
                self.resizeButton.text:SetText("...");
            end
        end
        if self.lockButton and self.lockButton.text then
            if value then
                self.lockButton.text:SetText("|cff888888L|r");
            else
                self.lockButton.text:SetText("|cffffffffU|r");
            end
        end
    end

    newFrame:SetScript("OnDragStart", function(self)
        if not self:IsLocked() then
            self:StartMoving();
        end
    end);
    newFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing();
        c:SaveBarFrame(self);
    end);
    
    q:RegisterDoubleClick(newFrame, function()
        newFrame:SetLocked(not newFrame:IsLocked());
        c:SaveBarFrame(newFrame);
    end, "LeftButton");
    newFrame:HookScript("OnShow", function(self)
        self.active = true;
    end);

    newFrame.Move = function(self, targetLeft, targetBottom)
        self:ClearAllPoints();
        self:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", targetLeft, targetBottom);
    end

    -- header (title bar - draggable)
    newFrame.header = CreateFrame("Frame", newFrame:GetName() .. "_Header", newFrame,
        BackdropTemplateMixin and "BackdropTemplate");
    newFrame.header:SetPoint("TOPLEFT", 2, -2);
    newFrame.header:SetPoint("TOPRIGHT", -2, -2);
    newFrame.header:SetHeight(18);

    newFrame.header:SetBackdrop({
        bgFile = [[Interface\Buttons\WHITE8x8]],
        tile = true,
        tileSize = 10
    });
    -- Get color from settings or use default
    local color;
    if c.GetBarColor then
        color = c:GetBarColor();
    else
        color = {r = 0.2, g = 0.2, b = 0.6};
    end
    newFrame.header:SetBackdropColor(color.r, color.g, color.b, 0.9);

    -- Make header draggable for moving the frame
    newFrame.header:EnableMouse(true);
    newFrame.header:RegisterForDrag("LeftButton");
    newFrame.header:SetScript("OnDragStart", function(self)
        if not newFrame:IsLocked() then
            newFrame:StartMoving();
        end
    end);
    newFrame.header:SetScript("OnDragStop", function(self)
        newFrame:StopMovingOrSizing();
        c:SaveBarFrame(newFrame);
    end);

    -- Title text - "LazyThreat"
    newFrame.header.text = newFrame.header:CreateFontString(newFrame.header:GetName() .. "_Text", "ARTWORK",
        "GameFontNormalSmall");
    newFrame.header.text:SetTextColor(1, 1, 1, 1);
    newFrame.header.text:SetPoint("LEFT", newFrame.header, "LEFT", 5, 0);
    newFrame.header.text:SetText("LazyThreat");

    newFrame.header.text_hidden = newFrame.header:CreateFontString(newFrame.header:GetName() .. "_Text_Hidden",
        "ARTWORK", "GameFontNormalSmall");
    newFrame.header.text_hidden:SetTextColor(1, 1, 1, 1);
    newFrame.header.text_hidden:SetPoint("TOPLEFT", newFrame.header, -100, 0);
    newFrame.header.text_hidden:SetPoint("BOTTOMLEFT", newFrame.header, -100, 0);

    -- Lock button (bottom right, left of resize)
    newFrame.lockButton = CreateFrame("Button", newFrame:GetName() .. "_LockButton", newFrame);
    newFrame.lockButton:SetSize(14, 14);
    newFrame.lockButton:SetPoint("BOTTOMRIGHT", -22, 3);
    newFrame.lockButton:SetFrameLevel(100);
    
    newFrame.lockButton.text = newFrame.lockButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall");
    newFrame.lockButton.text:SetPoint("CENTER", 0, 0);
    newFrame.lockButton.text:SetText("|cffffffffU|r"); -- U = Unlocked
    
    newFrame.lockButton:SetScript("OnClick", function(self)
        newFrame:SetLocked(not newFrame:IsLocked());
        c:SaveBarFrame(newFrame);
    end);
    newFrame.lockButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP");
        if newFrame:IsLocked() then
            GameTooltip:SetText("Click to unlock frame");
        else
            GameTooltip:SetText("Click to lock frame");
        end
        GameTooltip:Show();
    end);
    newFrame.lockButton:SetScript("OnLeave", function(self)
        GameTooltip:Hide();
    end);

    -- data (scroll parent)
    newFrame.data = CreateFrame("ScrollFrame", newFrame:GetName() .. "_Data", newFrame); -- , "FauxScrollFrameTemplate");
    newFrame.data:SetPoint("TOPLEFT", 0, -newFrame.header:GetHeight());
    newFrame.data:SetPoint("TOPRIGHT", 0, -newFrame.header:GetHeight());
    newFrame.data:SetHeight(1000);
    newFrame.data:SetScript("OnMouseWheel", function(self, offset)
        Data_OnScroll(newFrame, offset);
    end);

    -- data (scroll child)
    newFrame.data.scrollchild = CreateFrame("Frame", newFrame:GetName() .. "_Data_ScrollChild", newFrame.data);
    newFrame.data.scrollchild:SetPoint("TOPLEFT", newFrame.data);
    newFrame.data:SetScrollChild(newFrame.data.scrollchild);

    -- slider
    newFrame.slider = CreateFrame("Slider", newFrame:GetName() .. "_Slider", newFrame, "OptionsSliderTemplate");
    newFrame.slider:SetOrientation('VERTICAL');
    newFrame.slider:SetPoint("TOPRIGHT", -4, -19);
    newFrame.slider:SetPoint("BOTTOMRIGHT", -4, 3);
    newFrame.slider:SetWidth(10);
    newFrame.slider.Low = _G[newFrame.slider:GetName() .. 'Low'];
    newFrame.slider.Low:SetText("");
    newFrame.slider.Text = _G[newFrame.slider:GetName() .. 'Text'];
    newFrame.slider.Text:SetText("");
    newFrame.slider.High = _G[newFrame.slider:GetName() .. 'High'];
    newFrame.slider.High:SetText("");
    newFrame.slider:SetValueStep(2);
    newFrame.slider:SetScript("OnValueChanged", function(self, value)
        newFrame.data:SetVerticalScroll(value);
    end);
    newFrame.slider:SetScript("OnMouseWheel", function(self, offset)
        Data_OnScroll(newFrame, offset);
    end)

    -- Create a backdrop frame for the slider (since sliders don't support SetBackdrop directly)
    newFrame.slider.backdrop = CreateFrame("Frame", nil, newFrame.slider, BackdropTemplateMixin and "BackdropTemplate");
    newFrame.slider.backdrop:SetAllPoints();
    newFrame.slider.backdrop:SetFrameLevel(newFrame.slider:GetFrameLevel() - 1);
    newFrame.slider.backdrop:SetBackdrop({
        bgFile = [[Interface\Buttons\WHITE8x8]],
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        tile = true,
        tileSize = 4,
        edgeSize = 4,
        insets = {
            left = 4,
            right = 4,
            top = 4,
            bottom = 4
        }
    });
    newFrame.slider.backdrop:SetBackdropColor(1, 1, 1, 0.3);

    newFrame.slider.thumbtexture = newFrame.slider:CreateTexture(newFrame.slider:GetName() .. "_Thumb_Texture", "ARTWORK");
    newFrame.slider.thumbtexture:SetPoint("TOPLEFT", 1, 4);
    newFrame.slider.thumbtexture:SetSize(8, 2);
    newFrame.slider.thumbtexture:SetTexture([[Interface\Buttons\WHITE8x8]]);
    newFrame.slider.thumbtexture:SetVertexColor(1, 1, 1, 0.6);
    newFrame.slider:SetThumbTexture(newFrame.slider.thumbtexture);

    -- close button (custom, no background)
    newFrame.closeButton = CreateFrame("Button", newFrame:GetName() .. "_CloseButton", newFrame);
    newFrame.closeButton:SetSize(16, 16);
    newFrame.closeButton:SetPoint("TOPRIGHT", -2, -2);
    newFrame.closeButton:SetFrameLevel(100);
    
    newFrame.closeButton.text = newFrame.closeButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall");
    newFrame.closeButton.text:SetPoint("CENTER", 0, 0);
    newFrame.closeButton.text:SetText("|cffffffffX|r");
    
    newFrame.closeButton:SetScript("OnEnter", function(self)
        self.text:SetText("|cffff4444X|r");
    end);
    newFrame.closeButton:SetScript("OnLeave", function(self)
        self.text:SetText("|cffffffffX|r");
    end);
    newFrame.closeButton:SetScript("OnClick", function(self)
        newFrame:Hide();
        if not c:IsBarFrameAutoOpenCloseEnabled() or (IsInGroup() or IsInRaid()) then
            newFrame:SetActive(false);
            c:SaveBarFrame(newFrame);
        end
    end);

    -- resize button
    newFrame.resizeButton = CreateFrame("Button", newFrame:GetName() .. "_ResizeButton", newFrame);
    newFrame.resizeButton:SetSize(19, 15);
    newFrame.resizeButton:SetPoint("BOTTOMRIGHT");
    newFrame.resizeButton:SetScript("OnMouseDown", function(self)
        if not newFrame:IsLocked() then
            newFrame:StartSizing();
        end
    end);
    newFrame.resizeButton:SetScript("OnMouseUp", function(self)
        newFrame:StopMovingOrSizing();
        newFrame.data.scrollchild:SetSize(newFrame:GetWidth(), newFrame:GetHeight() - newFrame.header:GetHeight());
        newFrame:Update(c:GetThreatCache());
        c:SaveBarFrame(newFrame);
    end)
    newFrame.resizeButton:SetFrameLevel(newFrame.slider:GetFrameLevel() + 1);

    newFrame.resizeButton.text = newFrame.resizeButton:CreateFontString(newFrame.resizeButton:GetName() .. "_Text",
        "ARTWORK", "GameFontNormalSmall");
    newFrame.resizeButton.text:SetTextColor(1, 1, 1, 1);
    newFrame.resizeButton.text:SetPoint("TOPLEFT", 1, 0);
    newFrame.resizeButton.text:SetPoint("BOTTOMRIGHT", 1, 0);

    -- functions
    newFrame.GetUnitId = function(self)
        return self.unitId;
    end

    newFrame.GetUnitName = function(self)
        return self.unitName;
    end

    newFrame.IsActive = function(self)
        return self.active;
    end

    newFrame.SetActive = function(self, value)
        self.active = value;
    end

    newFrame.Update = function(self, threatCache)
        -- set all bars as inactive (some will be set back to active in this process)
        for _, bar in ipairs(self.bars) do
            bar:SetPending(true);
            bar:SetTextLeft("");
        end

        local unitId = self:GetUnitId();
        local activeBars = {};
        local unitGuid = UnitGUID(unitId);

        -- Use nameplate threat list approach (WeakAura-style) for player view
        if unitId == "player" then
            local threatList = c:GetNameplateThreatList();
            for _, threatInfo in ipairs(threatList) do
                if threatInfo.threat > 0 then
                    local bar = self:GetBar(threatInfo.targetUnitGuid);
                    bar:Update(threatInfo, GetUnitName(threatInfo.targetUnitId) or threatInfo.targetName,
                        threatInfo.targetUnitGuid);
                    
                    -- prepare bar sorting (use unique key to avoid collisions)
                    local sortKey = threatInfo.threat + (math.random() * 0.001);
                    activeBars[sortKey] = activeBars[sortKey] or {};
                    tinsert(activeBars[sortKey], bar);
                end
            end
        elseif threatCache and unitGuid then
            local reaction = UnitReaction("player", unitId);
            if IsDynamicUnitId(unitId) and (not reaction or reaction <= 4) then
                for memberGuid, memberThreatInfo in pairs(threatCache) do
                    if memberGuid and memberThreatInfo then
                        local threatInfo = memberThreatInfo[unitGuid];
                        if threatInfo and threatInfo.threat > 0 then
                            -- get bar and set data
                            local bar = self:GetBar(threatInfo.testedUnitGuid);
                            bar:Update(threatInfo, GetUnitName(threatInfo.testedUnitId) or threatInfo.testedUnitName,
                                threatInfo.testedUnitGuid);

                            -- prepare bar sorting
                            activeBars[threatInfo.threat] = activeBars[threatInfo.threat] or {};
                            tinsert(activeBars[threatInfo.threat], bar);
                        end
                    end
                end
            elseif threatCache[unitGuid] then
                for targetUnitGuid, threatInfo in pairs(threatCache[unitGuid]) do
                    if threatInfo and threatInfo.threat > 0 then
                        -- get bar and set data
                        local bar = self:GetBar(targetUnitGuid);
                        bar:Update(threatInfo, GetUnitName(threatInfo.targetUnitId) or threatInfo.targetName,
                            threatInfo.targetUnitGuid);

                        -- prepare bar sorting
                        activeBars[threatInfo.threat] = activeBars[threatInfo.threat] or {};
                        tinsert(activeBars[threatInfo.threat], bar);
                    end
                end
            end
        end
        
        if next(activeBars) == nil then
            -- reset slider to 0 after combat
            self.slider:SetValue(0);
        end

        -- update scroll info
        self.data.scrollchild:SetSize(self:GetWidth(), self:GetHeight() - self.header:GetHeight());
        self.data:SetVerticalScroll(self.slider:GetValue());

        -- precalculate values
        local i, sortedBarKeys = 0, q:GetSortedTableKeys(activeBars, true);
        local noBars = table.getn(sortedBarKeys);
        local deltaH = noBars * (barHeight + barMarginY) - self.data.scrollchild:GetHeight();
        local isSliderVisible = deltaH >= 0;
        local sliderWidth = 0;
        if isSliderVisible then
            sliderWidth = self.slider:GetWidth() + 2;
        end
        local maxBarWidth = self.data:GetWidth() - 2 * barMarginX - sliderWidth;
        
        -- Find max threat value for bar width scaling (raw numbers instead of percentage)
        local maxThreatValue = 0;
        for _, key in ipairs(sortedBarKeys) do
            if key > maxThreatValue then
                maxThreatValue = key;
            end
        end
        if maxThreatValue == 0 then maxThreatValue = 1; end -- Avoid division by zero

        -- sort and align bars, track position for nameplate numbers
        local nameplateData = {}; -- guid -> { position, isTanking, status, differential }
        for _, key in ipairs(sortedBarKeys) do
            for _, bar in ipairs(activeBars[key]) do
                local position = i + 1;
                local top = 2 * barMarginY + i * (barHeight + barMarginY);
                -- Calculate bar width relative to max threat value (raw numbers)
                local threatValue = bar:GetThreatInfo().threat or 0;
                local width = (threatValue / maxThreatValue) * maxBarWidth;
                if width > maxBarWidth then
                    width = maxBarWidth;
                end
                if width < 10 then
                    width = 10; -- Minimum bar width so it's visible
                end

                if c:IsBarFrameAnimationsEnabled() then
                    q:TransitionResize(bar, width, barHeight, 10);
                    q:TransitionMove(bar, barMarginX, -top, 30);
                else
                    bar:Move(top, width);
                end

                -- Set position number and prepend to bar text (keep list order as-is)
                bar:SetPosition(position);
                local currentText = bar.textleft:GetText() or "";
                -- Remove any existing position number prefix
                currentText = currentText:gsub("^|cffffd700%d+|r ", "");
                bar:SetTextLeft("|cffffd700" .. position .. "|r " .. currentText);

                -- Track position and threat data for nameplate number display
                local threatInfo = bar:GetThreatInfo();
                if threatInfo and threatInfo.targetUnitGuid then
                    local myThreat = threatInfo.threatvalue or 0;
                    local targetUnitId = threatInfo.targetUnitId;
                    local threatLead = 0;
                    local threatDeficit = 0;
                    
                    if myThreat > 0 and targetUnitId then
                        -- Get actual first and second threat values (WeakAura style)
                        local _, firstThreat, _, secondThreat = c:GetTopTwoThreat(targetUnitId);
                        
                        if threatInfo.isTanking then
                            -- When tanking: our lead over 2nd place
                            threatLead = myThreat - (secondThreat or 0);
                        else
                            -- When NOT tanking: how far behind we are
                            threatDeficit = (firstThreat or 0) - myThreat;
                        end
                    end
                    
                    -- Store position and threat info
                    nameplateData[threatInfo.targetUnitGuid] = {
                        position = position,
                        isTanking = threatInfo.isTanking,
                        status = threatInfo.status,
                        threatLead = threatLead,
                        threatDeficit = threatDeficit,
                        threat = threatInfo.threat or 0,
                    };
                end

                i = i + 1;
            end
        end
        
        -- Invert nameplate positions so 1 = lowest threat (last on list)
        -- Find the mob with largest threat deficit (where we're furthest behind)
        local totalBars = i;
        local largestDeficitGuid = nil;
        local largestDeficit = 0;
        for guid, data in pairs(nameplateData) do
            data.position = totalBars - data.position + 1;
            -- Track mob where we have the largest threat deficit (not tanking, someone else way ahead)
            if not data.isTanking and data.threatDeficit and data.threatDeficit > largestDeficit then
                largestDeficit = data.threatDeficit;
                largestDeficitGuid = guid;
            end
        end
        
        -- Update nameplate numbers (pass largest deficit guid for green highlighting)
        c:UpdateNameplateNumbers(nameplateData, largestDeficitGuid);

        -- reset/hide inactive bars
        for _, bar in ipairs(self.bars) do
            if bar:IsPending() then
                -- print("reset:", bar:GetThreatInfo().targetName);
                bar:Reset();
            end
        end

        -- update slider
        if isSliderVisible then
            if self.slider:GetValue() > deltaH then
                self.slider:SetValue(deltaH);
            end
            self.slider:SetMinMaxValues(0, deltaH);
            self.slider:Show();
            self.slider.thumbtexture:Show();
            self.slider:SetValue(self.slider:GetValue());
        else
            self.slider:Hide();
        end
    end

    newFrame.SetUnitId = function(self, unitId, isMouseOver)
        if not unitId or (unitId ~= "target" and not UnitExists(unitId)) then
            unitId = "player";
        end

        -- old name transition
        self.header.text_hidden:Show();
        self.header.text_hidden:ClearAllPoints();
        self.header.text_hidden:SetPoint("TOPLEFT", self.header, 30, 0);
        self.header.text_hidden:SetPoint("BOTTOMLEFT", self.header, 30, 0);
        self.header.text_hidden:SetText(self.header.text:GetText());
        q:TransitionMove(self.header.text_hidden, self:GetWidth() + 50, 0, 10, function()
            self.header.text_hidden:Hide();
        end);

        -- new name transition
        self.header.text:ClearAllPoints();
        self.header.text:SetPoint("TOPLEFT", self.header, -100, 0);
        self.header.text:SetPoint("BOTTOMLEFT", self.header, -100, 0);
        if isMouseOver then
            q:TransitionMove(self.header.text, 30, 0, 10);
        else
            q:TransitionMove(self.header.text, 20, 0, 10);
        end

        -- new data
        self.unitId = unitId;
        self.unitName = "LazyThreat";
        self.header.text:SetText(self.unitName);

        -- header background color
        if unitId == "target" then
            if UnitExists("target") then
                local r, g, b = UnitSelectionColor("target");
                self.header:SetBackdropColor(r, g, b, 0.4);
            else
                self.header:SetBackdropColor(1, 1, 1, 0.4);
            end
        else
            local r, g, b, a = q:GetClassColorRGB(unitId);
            self.header:SetBackdropColor(r, g, b, 0.4);
        end

        -- slider thumb color
        -- self.slider.thumbtexture:SetVertexColor(self.header:GetBackdropColor());

        -- save new state
        c:SaveBarFrame(self);

        -- update/reset bars
        self:Update();
    end
    newFrame:SetUnitId("player");

    newFrame.GetBar = function(self, guid)
        -- get existing, active by guid
        for _, bar in ipairs(self.bars) do
            if bar:GetGuid() == guid then
                return bar;
            end
        end

        -- if failed: get inactive
        for _, bar in ipairs(self.bars) do
            if not bar:IsActive() then
                return bar;
            end
        end

        -- create new bar as a simple frame (nameplates are clickable for targeting)
        local index = table.getn(self.bars);
        local bar = CreateFrame("Frame", newFrame:GetName() .. "_Bar" .. index, newFrame.data.scrollchild,
            BackdropTemplateMixin and "BackdropTemplate");
        bar.frame = newFrame;
        bar:SetBackdrop({
            bgFile = [[Interface\Buttons\WHITE8x8]],
            edgeFile = [[Interface\Buttons\WHITE8x8]],
            edgeSize = 0.5
        });
        
        bar:EnableMouse(true);
        bar:SetScript("OnMouseWheel", function(self, offset)
            Data_OnScroll(newFrame, offset);
        end);
        bar:SetPoint("TOPLEFT", barMarginX, barMarginY);
        bar:SetHeight(barHeight);

        bar.textleft = bar:CreateFontString(bar:GetName() .. "_FontString", "ARTWORK", "GameFontNormalSmall");
        bar.textleft:SetTextColor(1, 1, 1, 1);
        bar.textleft:SetPoint("TOPLEFT", bar, 4, 0);
        bar.textleft:SetPoint("BOTTOMLEFT", bar, 4, 0);

        bar.textright = bar:CreateFontString(bar:GetName() .. "_FontString_Right", "ARTWORK", "GameFontNormalSmall");
        bar.textright:SetTextColor(1, 1, 1, 1);
        bar.textright:SetPoint("TOPRIGHT", bar, -4, 0);
        bar.textright:SetPoint("BOTTOMRIGHT", bar, -4, 0);

        -- Glow texture to highlight current target
        bar.glow = bar:CreateTexture(bar:GetName() .. "_Glow", "BACKGROUND");
        bar.glow:SetTexture("Interface\\Buttons\\WHITE8x8");
        bar.glow:SetPoint("TOPLEFT", bar, "TOPLEFT", -3, 3);
        bar.glow:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 3, -3);
        bar.glow:SetVertexColor(1, 1, 0, 0.6);
        bar.glow:SetBlendMode("ADD");
        bar.glow:Hide();

        bar.SetGlowVisible = function(self, visible)
            if visible then
                self.glow:Show();
            else
                self.glow:Hide();
            end
        end

        bar.GetFrame = function(self)
            return self.frame;
        end

        bar.SetThreatInfo = function(self, threatInfo)
            self.threatInfo = threatInfo;
        end

        bar.GetThreatInfo = function(self)
            return self.threatInfo;
        end

        bar.SetGuid = function(self, guid)
            self.guid = guid;
        end

        bar.GetGuid = function(self)
            return self.guid;
        end

        bar.SetColor = function(self, colorTable)
            self:SetBackdropColor(ConvertColor(colorTable));
        end

        bar.SetBorderColor = function(self, colorTable)
            self:SetBackdropBorderColor(ConvertColor(colorTable));
        end

        bar.GetTextLeft = function(self)
            return self.textleft:GetText();
        end

        bar.SetTextLeftColor = function(self, r, g, b, a)
            self.textleft:SetTextColor(r, g, b, a);
        end

        bar.SetTextLeft = function(self, text)
            self.textleft:SetText(text);
        end
        
        bar.SetPosition = function(self, position)
            self.position = position;
        end
        
        bar.GetPosition = function(self)
            return self.position;
        end

        bar.GetTextRight = function(self)
            return self.textright:GetText();
        end

        bar.SetTextRightColor = function(self, r, g, b, a)
            self.textright:SetTextColor(r, g, b, a);
        end

        bar.SetTextRight = function(self, text)
            self.textright:SetText(text);
        end

        bar.SetActive = function(self, value)
            self.active = value;
        end

        bar.IsActive = function(self)
            return self.active;
        end

        bar.SetPending = function(self, value)
            self.isPending = value;
        end

        bar.IsPending = function(self)
            return self.isPending;
        end

        bar.Move = function(self, targetTop, targetWidth)
            self:ClearAllPoints();
            self:SetPoint("TOPLEFT", barMarginX, -targetTop);
            self:SetSize(targetWidth, barHeight);
        end

        bar.Update = function(self, threatInfo, text, guid)
            self:SetActive(true);
            self:SetPending(false);

            -- Determine display info
            if IsDynamicUnitId(self:GetFrame():GetUnitId()) then
                -- target mode -> shows players
                self:SetTextLeft(q:FormatTextWithColor(text, q:GetClassColorHex(threatInfo.testedUnitId)));
            else
                -- fixed player mode -> shows npcs
                self:SetTextLeft(text);
            end

            if threatInfo.customStatus then
                self:SetTextRight(threatInfo.customStatus);
            else
                -- Calculate threat differential using WeakAura formula
                local myThreat = threatInfo.threatvalue or 0;
                local isTanking = threatInfo.isTanking;
                local targetUnitId = threatInfo.targetUnitId;
                local differential = 0;
                
                if myThreat > 0 and targetUnitId then
                    -- Get actual first and second threat values
                    local _, firstThreat, _, secondThreat = c:GetTopTwoThreat(targetUnitId);
                    
                    if isTanking then
                        -- We're tanking: our threat minus 2nd place
                        differential = myThreat - (secondThreat or 0);
                    else
                        -- Not tanking: our threat minus top threat
                        differential = myThreat - (firstThreat or 0);
                    end
                end
                
                -- Divide by 100 like WeakAura does, then abbreviate
                local displayVal = math.abs(differential) / 100;
                local displayValue;
                
                -- AbbreviateNumbers style formatting
                if displayVal >= 1000000 then
                    displayValue = string.format("%.1fM", displayVal / 1000000);
                elseif displayVal >= 1000 then
                    displayValue = string.format("%.1fK", displayVal / 1000);
                else
                    displayValue = tostring(math.floor(displayVal + 0.5));
                end
                
                -- Add sign and color (red = tanking, green = not tanking)
                if isTanking then
                    -- Tanking: show red "+" with our lead
                    displayValue = "|cffff4444+" .. displayValue .. "|r";
                elseif differential < 0 then
                    -- Not tanking: show green "-" for deficit
                    displayValue = "|cff00ff00-" .. displayValue .. "|r";
                else
                    displayValue = "0";
                end
                
                -- Ensure the differential number is aligned to the right of the panel
                -- Ensure textRight exists before setting properties
                if not self.textRight then
                    self.textRight = self:CreateFontString(nil, "OVERLAY", "GameFontNormal");
                end
                self.textRight:SetText(displayValue);
                self.textRight:SetPoint("RIGHT", self, "RIGHT", -5, 0); -- Adjust alignment to always be on the far right
            end

            -- Full alpha since colors already indicate status
            self:SetTextRightColor(1, 1, 1, 1);

            self:SetThreatInfo(threatInfo);
            self:SetGuid(guid);

            self.textleft:SetTextColor(1, 1, 1, 1);
            -- Simple two-color system: green = have aggro, red = don't have aggro
            if threatInfo.isTanking then
                -- Have aggro - red
                self:SetColor({
                    r = 0.6,
                    g = 0.2,
                    b = 0.2,
                    a = 0.6
                });
            else
                -- Don't have aggro - green
                self:SetColor({
                    r = 0.2,
                    g = 0.6,
                    b = 0.2,
                    a = 0.6
                });
            end
            self:SetBorderColor(c:GetThreatStatusColors(0));

            -- Show glow if this bar's unit is the current target
            local isCurrentTarget = false;
            if IsDynamicUnitId(self:GetFrame():GetUnitId()) then
                -- In target/dynamic mode, bars show players - check if player is targeted
                isCurrentTarget = (threatInfo.testedUnitGuid == UnitGUID("target"));
            else
                -- In static/player mode, bars show NPCs - check if NPC is targeted
                isCurrentTarget = (threatInfo.targetUnitGuid == UnitGUID("target"));
            end
            self:SetGlowVisible(isCurrentTarget);

            if not self:IsVisible() then
                self:Show();
            end
        end

        bar.Reset = function(self)
            self:SetPending(false);
            self:SetActive(false);
            self:SetTextLeft("");
            self:SetTextRight("");
            self:SetColor({
                r = 1,
                g = 1,
                b = 1,
                a = 0
            });
            self:SetBorderColor({
                r = 1,
                g = 1,
                b = 1,
                a = 0
            });
            self:SetGlowVisible(false);
            self:SetThreatInfo(nil);
            self:SetGuid(nil);
            self:SetSize(0, 0);
            self:Move(0, 0);
            self:Hide();
        end

        tinsert(self.bars, bar);
        bar:SetGuid(guid);
        return bar;
    end

    -- header context menu
    newFrame.header.dropdown = CreateFrame("Frame", newFrame.header:GetName() .. "_Dropdown", newFrame.header,
        "UIDropDownMenuTemplate");

    UIDropDownMenu_Initialize(newFrame.header.dropdown, function(self, level, menuList)
        if (level or 1) == 1 then
            -- boss mode
            local info = UIDropDownMenu_CreateInfo();
            info.isTitle = true;
            info.notCheckable = true;
            info.text = q:GetText("Dynamic");
            UIDropDownMenu_AddButton(info);

            -- target
            info = UIDropDownMenu_CreateInfo();
            info.func = function(self)
                newFrame:SetUnitId(self.value);
                c:SaveBarFrame(newFrame);
                CloseDropDownMenus();
            end;
            info.text = "|cffffffff" .. q:GetText("Target");
            info.value = "target";
            info.checked = (info.value == newFrame:GetUnitId());
            UIDropDownMenu_AddButton(info);

            -- member mode
            info = UIDropDownMenu_CreateInfo();
            info.isTitle = true;
            info.notCheckable = true;
            info.text = q:GetText("Static");
            UIDropDownMenu_AddButton(info);

            for _, unitName in ipairs(q:GetCurrentMemberNamesAlphabetically()) do
                info = UIDropDownMenu_CreateInfo();
                info.func = function(self)
                    if self.value ~= newFrame:GetUnitId() then
                        newFrame:SetUnitId(self.value);
                        c:SaveBarFrame(newFrame);
                    end
                    CloseDropDownMenus();
                end;

                local unitRole, text = q:GetUnitRole(unitName), "|cffffffff" .. unitName;
                if unitName then
                    if unitRole == "MAINTANK" then
                        text = "|TInterface\\GROUPFRAME\\UI-GROUP-MAINTANKICON:14:14:0:0|t " .. text;
                    end
                end

                info.text = text;
                info.value = q:GetCurrentMembers()[unitName];
                info.checked = (info.value == newFrame:GetUnitId());
                UIDropDownMenu_AddButton(info);
            end
        end
    end, "MENU");

    -- additional
    q:HandleElvUi(newFrame, function()
    end);

    -- restore last state from closed frames if available
    c:TryRestoreInactiveBarFrame(newFrame);
    if not newFrame:IsLocked() then
        newFrame.resizeButton.text:SetText("...");
    end
    newFrame:Show();

    -- Add to barFrames table now that frame is fully initialized
    barFrames[id] = newFrame;

    -- save frame and return
    c:SaveBarFrame(newFrame);

    return newFrame;
end

function c:GetBarFrames()
    return barFrames;
end

function c:UpdateBarFrames(threatCache, unitId)
    for id, barFrame in pairs(barFrames) do
        -- Safety check: ensure barFrame has required methods
        if barFrame.GetUnitId and barFrame.Update and barFrame:IsVisible() then
            if unitId == nil or barFrame:GetUnitId() == unitId then
                barFrame:Update(threatCache);
            end
        end
    end
end

function c:UpdateBarFrameTargets()
    for id, barFrame in pairs(barFrames) do
        -- Safety check: ensure barFrame has required methods
        if barFrame.GetUnitId and barFrame.SetUnitId and barFrame.GetUnitName and barFrame:IsVisible() then
            if IsDynamicUnitId(barFrame:GetUnitId()) then
                barFrame:SetUnitId(barFrame:GetUnitId()); -- triggers update
            else
                local unitId = q:GetCurrentMembers()[barFrame:GetUnitName()]; -- or "player";
                if unitId and unitId ~= barFrame:GetUnitId() then
                    barFrame:SetUnitId(unitId); -- triggers update
                end
            end
        end
    end
end

function c:ToggleActiveFrames(value)
    for id, barFrame in pairs(barFrames) do
        if barFrame:IsActive() then
            if value and not barFrame:IsVisible() then
                barFrame:Show();
            elseif not value and barFrame:IsVisible() then
                barFrame:Hide();
            end
        end
    end
end
