-- LazyThreat Math Functions
-- Based on QoL_Core-TBC by Benjamin Bober

qualityoflife = qualityoflife or {};
local q = qualityoflife;

function q:MathSign(x)
    if x < 0 then
        return -1;
    elseif x > 0 then
        return 1;
    else
        return 0;
    end
end

function q:MathLerp(pos1, pos2, perc)
    return (1 - perc) * pos1 + perc * pos2;
end

function q:StrRound(x, decimals)
    decimals = decimals or 0;
    return tonumber(string.format("%." .. decimals .. "f", x));
end

function q:MathRound(x, decimals)
    if decimals and decimals > 0 then
        local mult = 10 ^ decimals
        return math.floor(x * mult + 0.5) / mult
    end
    return math.floor(x + 0.5);
end

function q:MathClamp(num, min, max)
    if num > max then
        return max;
    elseif num < min then
        return min;
    else
        return num;
    end
end
