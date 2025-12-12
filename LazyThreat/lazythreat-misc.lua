-- scope stuff
qualityoflife = qualityoflife or {};
local q = qualityoflife;

q.modules = q.modules or {};
q.modules["LazyThreat"] = q.modules["LazyThreat"] or {};
local c = q.modules["LazyThreat"];

-- Minimap Button
local minimapButton = nil;
local minimapButtonAngle = 45; -- default angle in degrees

-- Bar color options
local barColorPresets = {
    { name = "Blue (Default)", r = 0.2, g = 0.2, b = 0.6 },
    { name = "Red", r = 0.6, g = 0.15, b = 0.15 },
    { name = "Green", r = 0.15, g = 0.5, b = 0.15 },
    { name = "Purple", r = 0.4, g = 0.15, b = 0.5 },
    { name = "Orange", r = 0.6, g = 0.35, b = 0.1 },
    { name = "Teal", r = 0.1, g = 0.45, b = 0.45 },
    { name = "Gold", r = 0.6, g = 0.5, b = 0.1 },
    { name = "Dark", r = 0.15, g = 0.15, b = 0.15 },
};

function c:GetBarColor()
    if QOL_OPTIONS and QOL_OPTIONS[c.name] and QOL_OPTIONS[c.name].barColor then
        return QOL_OPTIONS[c.name].barColor;
    end
    return barColorPresets[1]; -- Default blue
end

function c:SetBarColor(colorData)
    if QOL_OPTIONS and QOL_OPTIONS[c.name] then
        QOL_OPTIONS[c.name].barColor = colorData;
        -- Update all bar frames with new color
        c:UpdateBarFrameColors();
    end
end

function c:UpdateBarFrameColors()
    local color = c:GetBarColor();
    local barFrames = c:GetBarFrames();
    if barFrames then
        for id, frame in pairs(barFrames) do
            if frame.header then
                frame.header:SetBackdropColor(color.r, color.g, color.b, 0.9);
            end
        end
    end
end

local function CreateMinimapButton()
    if minimapButton then return minimapButton; end
    
    -- Load saved angle
    if QOL_OPTIONS and QOL_OPTIONS[c.name] and QOL_OPTIONS[c.name].minimapAngle then
        minimapButtonAngle = QOL_OPTIONS[c.name].minimapAngle;
    end
    
    minimapButton = CreateFrame("Button", "LazyThreat_MinimapButton", Minimap);
    minimapButton:SetSize(31, 31);
    minimapButton:SetFrameStrata("MEDIUM");
    minimapButton:SetFrameLevel(8);
    minimapButton:EnableMouse(true);
    minimapButton:SetMovable(true);
    minimapButton:RegisterForClicks("LeftButtonUp", "RightButtonUp");
    minimapButton:RegisterForDrag("LeftButton");
    
    -- Background circle
    minimapButton.bg = minimapButton:CreateTexture(nil, "BACKGROUND");
    minimapButton.bg:SetSize(25, 25);
    minimapButton.bg:SetPoint("CENTER", 0, 0);
    minimapButton.bg:SetTexture("Interface\\Buttons\\WHITE8x8");
    minimapButton.bg:SetVertexColor(0, 0, 0, 0.6);
    
    -- Mask the background to be circular
    local mask = minimapButton:CreateMaskTexture();
    mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE");
    mask:SetSize(25, 25);
    mask:SetPoint("CENTER", 0, 0);
    minimapButton.bg:AddMaskTexture(mask);
    
    -- Icon texture (Taunt ability icon)
    minimapButton.icon = minimapButton:CreateTexture(nil, "ARTWORK");
    minimapButton.icon:SetSize(20, 20);
    minimapButton.icon:SetPoint("CENTER", 0, 0);
    minimapButton.icon:SetTexture("Interface\\Icons\\Ability_Physical_Taunt");
    minimapButton.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); -- Trim icon edges
    
    -- Border overlay (minimap style)
    minimapButton.border = minimapButton:CreateTexture(nil, "OVERLAY");
    minimapButton.border:SetSize(53, 53);
    minimapButton.border:SetPoint("TOPLEFT", 0, 0);
    minimapButton.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder");
    
    -- Highlight
    minimapButton.highlight = minimapButton:CreateTexture(nil, "HIGHLIGHT");
    minimapButton.highlight:SetSize(25, 25);
    minimapButton.highlight:SetPoint("CENTER", 0, 0);
    minimapButton.highlight:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight");
    minimapButton.highlight:SetBlendMode("ADD");
    minimapButton.highlight:AddMaskTexture(mask);
    
    -- Position around minimap
    local function UpdatePosition()
        local angle = math.rad(minimapButtonAngle);
        local x = math.cos(angle) * 80;
        local y = math.sin(angle) * 80;
        minimapButton:ClearAllPoints();
        minimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y);
    end
    
    -- Dragging
    minimapButton:SetScript("OnDragStart", function(self)
        self.dragging = true;
    end);
    
    minimapButton:SetScript("OnDragStop", function(self)
        self.dragging = false;
        -- Save angle
        if QOL_OPTIONS and QOL_OPTIONS[c.name] then
            QOL_OPTIONS[c.name].minimapAngle = minimapButtonAngle;
        end
    end);
    
    minimapButton:SetScript("OnUpdate", function(self)
        if self.dragging then
            local mx, my = Minimap:GetCenter();
            local cx, cy = GetCursorPosition();
            local scale = Minimap:GetEffectiveScale();
            cx, cy = cx / scale, cy / scale;
            minimapButtonAngle = math.deg(math.atan2(cy - my, cx - mx));
            UpdatePosition();
        end
    end);
    
    -- Tooltip
    minimapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT");
        GameTooltip:AddLine("LazyThreat", 1, 0.82, 0);
        GameTooltip:AddLine(" ");
        GameTooltip:AddLine("|cffffffffLeft-click:|r Options", 0.8, 0.8, 0.8);
        GameTooltip:AddLine("|cffffffffRight-click:|r Toggle Frame", 0.8, 0.8, 0.8);
        GameTooltip:AddLine("|cffffffffDrag:|r Move Button", 0.8, 0.8, 0.8);
        GameTooltip:Show();
    end);
    
    minimapButton:SetScript("OnLeave", function(self)
        GameTooltip:Hide();
    end);
    
    -- Click handlers
    minimapButton:SetScript("OnClick", function(self, button)
        if button == "LeftButton" then
            ToggleDropDownMenu(1, nil, minimapButton.dropdown, self, 0, 0);
        elseif button == "RightButton" then
            local barFrames = c.GetBarFrames and c:GetBarFrames() or {};
            local anyVisible = false;
            for _, frame in pairs(barFrames) do
                if frame:IsVisible() then anyVisible = true; break; end
            end
            if anyVisible then
                for _, frame in pairs(barFrames) do frame:Hide(); end
            elseif c.ToggleActiveFrames then
                c:ToggleActiveFrames(true);
            end
        end
    end);
    
    -- Dropdown menu
    minimapButton.dropdown = CreateFrame("Frame", "LazyThreat_MinimapDropdown", minimapButton, "UIDropDownMenuTemplate");
    UIDropDownMenu_Initialize(minimapButton.dropdown, function(self, level)
        local info;
        level = level or 1;
        
        if level == 1 then
            -- Title
            info = UIDropDownMenu_CreateInfo();
            info.isTitle = true;
            info.notCheckable = true;
            info.text = "|cffffd700LazyThreat|r";
            UIDropDownMenu_AddButton(info, level);
            
            -- Spacer
            info = UIDropDownMenu_CreateInfo();
            info.isTitle = true;
            info.notCheckable = true;
            info.text = " ";
            UIDropDownMenu_AddButton(info, level);
            
            -- Tank Mode Toggle
            info = UIDropDownMenu_CreateInfo();
            info.text = "Tank Mode";
            info.checked = c.IsTankModeEnabled and c:IsTankModeEnabled() or false;
            info.func = function()
                if c.ToggleTankMode then c:ToggleTankMode(); end
            end;
            UIDropDownMenu_AddButton(info, level);
            
            -- Color submenu
            info = UIDropDownMenu_CreateInfo();
            info.notCheckable = true;
            info.text = "Frame Color";
            info.hasArrow = true;
            info.value = "COLOR";
            UIDropDownMenu_AddButton(info, level);
            
            -- Spacer
            info = UIDropDownMenu_CreateInfo();
            info.isTitle = true;
            info.notCheckable = true;
            info.text = " ";
            UIDropDownMenu_AddButton(info, level);
            
            -- Show Frames
            info = UIDropDownMenu_CreateInfo();
            info.notCheckable = true;
            info.text = "Show Frames";
            info.func = function()
                if c.ToggleActiveFrames then
                    c:ToggleActiveFrames(true);
                end
                CloseDropDownMenus();
            end;
            UIDropDownMenu_AddButton(info, level);
            
            -- Hide Frames
            info = UIDropDownMenu_CreateInfo();
            info.notCheckable = true;
            info.text = "Hide Frames";
            info.func = function()
                local barFrames = c.GetBarFrames and c:GetBarFrames() or {};
                for _, frame in pairs(barFrames) do frame:Hide(); end
                CloseDropDownMenus();
            end;
            UIDropDownMenu_AddButton(info, level);
            
            -- Spacer
            info = UIDropDownMenu_CreateInfo();
            info.isTitle = true;
            info.notCheckable = true;
            info.text = " ";
            UIDropDownMenu_AddButton(info, level);
            
            -- Close
            info = UIDropDownMenu_CreateInfo();
            info.notCheckable = true;
            info.text = "|cff888888Close|r";
            info.func = function() CloseDropDownMenus(); end;
            UIDropDownMenu_AddButton(info, level);
            
        elseif level == 2 and UIDROPDOWNMENU_MENU_VALUE == "COLOR" then
            -- Color presets
            local currentColor = c:GetBarColor();
            for i, preset in ipairs(barColorPresets) do
                info = UIDropDownMenu_CreateInfo();
                info.text = preset.name;
                info.checked = (currentColor.name == preset.name);
                info.func = function()
                    c:SetBarColor(preset);
                    CloseDropDownMenus();
                end;
                -- Show color swatch
                info.hasColorSwatch = true;
                info.r = preset.r;
                info.g = preset.g;
                info.b = preset.b;
                info.swatchFunc = function() end;
                info.cancelFunc = function() end;
                UIDropDownMenu_AddButton(info, level);
            end
        end
    end, "MENU");
    
    UpdatePosition();
    minimapButton:Show();
    
    return minimapButton;
end

function c:InitMinimapButton()
    pcall(CreateMinimapButton);
    -- Apply saved color to frames
    C_Timer.After(0.1, function()
        c:UpdateBarFrameColors();
    end);
end

function c:Println(str)
    if str then
        q:Println(str, "LazyThreat");
    end
end

function c:ShowResetDialog()
    local dialogName = c.name .. "_RESETDIALOG";
    StaticPopupDialogs[dialogName] = StaticPopupDialogs[dialogName] or {
        text = q:GetText("This will reset all LAZYTHREAT settings to defaults.\n\nAre you sure?"),
        button1 = q:GetText("Reset"),
        button2 = q:GetText("Cancel"),
        OnEscapePressed = function()
            self:Hide();
        end,
        OnAccept = function()
            QOL_OPTIONS[c.name] = {};
            c:InitOptions();
            c:ShowOptionsPanel();
            c:SaveSettingsChanges();
            c:ToggleBarFrame(true);
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3
    };
    StaticPopup_Show(dialogName);
end

function c:GetRaceIconName(unitId)
    local localizedClass, englishClass, classIndex = UnitClass(unitId);
    local raceName, raceFile, raceID = UnitRace(unitId);
    local genderCode, genderFile = UnitSex(unitId);
    if genderCode == 2 then
        genderFile = 1;
    else
        genderFile = 2;
    end
    if not raceFile then
        raceFile = "Human";
    end

    if not unitId or not UnitExists(unitId) then
        return "Interface\\Icons\\Inv_misc_questionmark"
    elseif UnitIsPlayer(unitId) and englishClass then
        if englishClass == "DEATHKNIGHT" then
            return "Interface\\Icons\\Spell_deathknight_classicon";
        end
        return "Interface\\Icons\\Classicon_" .. englishClass;
    else
        return "Interface\\Icons\\Inv_misc_head_" .. strlower(raceFile) .. "_0" .. genderFile;
    end
end
