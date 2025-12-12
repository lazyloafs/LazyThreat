-- LazyThreat Localization System
-- Based on QoL_Core-TBC by Benjamin Bober

qualityoflife = qualityoflife or {};
qualityoflife.localizations = qualityoflife.localizations or {};

local LOCALE_GERMAN = "deDE";
local currentLocale = GetLocale();

function qualityoflife:GetText(key, ...)
    if qualityoflife.localizations[currentLocale] and qualityoflife.localizations[currentLocale][key] then
        return string.format(qualityoflife.localizations[currentLocale][key], ...);
    end
    return string.format(key, ...);
end
