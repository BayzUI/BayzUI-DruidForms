local _, ns = ...
local type, tonumber, tostring, pcall, rawget, ipairs = type, tonumber, tostring, pcall, rawget, ipairs
local floor, max, min, sin = math.floor, math.max, math.min, math.sin
local format = string.format

local manaBar, eventFrame
local lowManaPulse = false
local pulsePhase = 0

local NORMAL_FILL = { 0.169, 0.478, 0.894 }
local LOW_FILL    = { 0.850, 0.300, 0.300 }
local BORDER_LOW  = { 0.900, 0.360, 0.360 }

local function formatCompact(val)
    if val >= 1000 then
        return format("%.1fk", val / 1000)
    end
    return tostring(floor(val + 0.5))
end

local function applyBarTexture(sb)
    if not sb or not sb.SetStatusBarTexture then return end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.FILL) == "string" and look.FILL ~= "" then
        sb:SetStatusBarTexture(look.FILL)
    else
        sb:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    end
end

local function lowManaOnUpdate(self, dt)
    if not lowManaPulse or not self:IsShown() then
        self:SetScript("OnUpdate", nil)
        return
    end
    pulsePhase = pulsePhase + (dt or 0) * 5.2
    local wave = 0.5 + 0.5 * sin(pulsePhase)
    local alpha = max(0.30, min(1.00, (tonumber(ns.db and ns.db.manaBarAlpha) or 95) / 100))
    local r = LOW_FILL[1] + 0.12 * wave
    local g = LOW_FILL[2] + 0.08 * wave
    local b = LOW_FILL[3] + 0.06 * wave
    self.bar:SetStatusBarColor(r, g, b, max(0.88, alpha))
    self:SetBackdropBorderColor(BORDER_LOW[1], BORDER_LOW[2], BORDER_LOW[3], 0.65 + 0.35 * wave)
end

local function updateManaDisplay()
    if not manaBar then return end
    local db = ns.db
    if not (db and ns.IsDruid() and db.showManaBar) then
        lowManaPulse = false
        manaBar:SetScript("OnUpdate", nil)
        manaBar:Hide()
        return
    end

    local curM = ns.SafePower and ns.SafePower(ns.MANA_POWER or 0)
    local maxM = ns.SafePowerMax and ns.SafePowerMax(ns.MANA_POWER or 0)
    if type(curM) ~= "number" or type(maxM) ~= "number" or maxM <= 0 then
        lowManaPulse = false
        manaBar:SetScript("OnUpdate", nil)
        manaBar:Hide()
        return
    end

    local state = ns.CurrentState and ns.CurrentState() or "caster"
    local isShifted = (state ~= "caster" and state ~= "mount")
    if db.manaBarOnlyShifted and not isShifted then
        lowManaPulse = false
        manaBar:SetScript("OnUpdate", nil)
        manaBar:Hide()
        return
    end
    if db.manaBarHideFull and curM >= maxM then
        lowManaPulse = false
        manaBar:SetScript("OnUpdate", nil)
        manaBar:Hide()
        return
    end

    local pct = floor(max(0, min(100, (curM / maxM) * 100)) + 0.5)
    local alpha = max(0.30, min(1.00, (tonumber(db.manaBarAlpha) or 95) / 100))
    local w = max(120, min(300, tonumber(db.manaBarWidth) or 180))

    manaBar.bar:SetMinMaxValues(0, maxM)
    manaBar.bar:SetValue(curM)

    local shiftCost = ns.GetPrimaryShiftCost and ns.GetPrimaryShiftCost() or nil
    local hasShiftCost = type(shiftCost) == "number" and shiftCost > 0
    local shiftsLeft = hasShiftCost and floor(curM / shiftCost) or nil
    local isLow = hasShiftCost and curM < shiftCost

    if isLow then
        if not lowManaPulse then
            lowManaPulse = true
            pulsePhase = 0
            manaBar:SetScript("OnUpdate", lowManaOnUpdate)
        end
        lowManaOnUpdate(manaBar, 0)
    else
        if lowManaPulse then
            lowManaPulse = false
            manaBar:SetScript("OnUpdate", nil)
        end
        manaBar.bar:SetStatusBarColor(NORMAL_FILL[1], NORMAL_FILL[2], NORMAL_FILL[3], max(0.85, alpha))
        local bd = ns.Style.border
        manaBar:SetBackdropBorderColor(bd[1], bd[2], bd[3], max(0.75, alpha))
    end

    local valStr
    if w < 165 then
        valStr = formatCompact(curM) .. "/" .. formatCompact(maxM)
    else
        valStr = floor(curM + 0.5) .. " / " .. floor(maxM + 0.5)
    end
    manaBar.valueText:SetText(valStr)
    manaBar.pctText:SetText(pct .. "%")

    local showBadge = db.manaBarShowShifts and shiftsLeft ~= nil
    if showBadge then
        local badgeStr = format(ns:L("shiftsBadge"), shiftsLeft)
        manaBar.shiftsText:SetText(badgeStr)
        local bw = max(24, floor((manaBar.shiftsText:GetStringWidth() or 20) + 10))
        manaBar.shiftsBg:SetWidth(bw)
        if shiftsLeft <= 0 then
            manaBar.shiftsBg:SetColorTexture(0.28, 0.08, 0.09, 0.90)
            manaBar.shiftsText:SetTextColor(1.00, 0.45, 0.45, 1)
        elseif shiftsLeft == 1 then
            manaBar.shiftsBg:SetColorTexture(0.24, 0.16, 0.06, 0.90)
            manaBar.shiftsText:SetTextColor(0.98, 0.72, 0.34, 1)
        else
            manaBar.shiftsBg:SetColorTexture(0.05, 0.11, 0.19, 0.88)
            manaBar.shiftsText:SetTextColor(0.62, 0.85, 1.00, 1)
        end
        manaBar.shiftsBg:Show()
        manaBar.shiftsText:Show()
        manaBar.pctText:ClearAllPoints()
        manaBar.pctText:SetPoint("RIGHT", manaBar.shiftsBg, "LEFT", -5, 0)
    else
        manaBar.shiftsBg:Hide()
        manaBar.shiftsText:Hide()
        manaBar.pctText:ClearAllPoints()
        manaBar.pctText:SetPoint("RIGHT", manaBar.bar, "RIGHT", -5, 0)
    end

    manaBar:Show()
end

local function applyManaBarLayout()
    if not manaBar or not ns.db then return end
    local db = ns.db
    local w = max(120, min(300, tonumber(db.manaBarWidth) or 180))
    local h = max(14, min(28, tonumber(db.manaBarHeight) or 18))
    local alpha = max(0.30, min(1.00, (tonumber(db.manaBarAlpha) or 95) / 100))

    manaBar:SetSize(w, h)
    manaBar:ClearAllPoints()
    if ns.IsValidPos and ns.IsValidPos(db.manaBarPos) then
        local p = db.manaBarPos
        manaBar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        manaBar:SetPoint("CENTER", UIParent, "CENTER", 0, -196)
    end

    manaBar:SetBackdropColor(0.055, 0.078, 0.110, 0.92 * alpha)
    local textAlpha = max(0.84, alpha)
    manaBar.valueText:SetAlpha(textAlpha)
    manaBar.pctText:SetAlpha(textAlpha)
    manaBar.shiftsText:SetAlpha(textAlpha)
    manaBar.shiftsBg:SetHeight(max(12, h - 4))

    local locked = db.manaBarLock and true or false
    manaBar:EnableMouse(not locked)
    updateManaDisplay()
end

local function createManaBar()
    if manaBar then return manaBar end
    local f = CreateFrame("Frame", "BayzUIDruidFormsManaBar", UIParent, "BackdropTemplate")
    f:SetSize(180, 18)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    ns.UIKit:ApplyBackdrop(f, 1, 0)
    f:SetBackdropColor(0.055, 0.078, 0.110, 0.92)
    f:SetBackdropBorderColor(ns.Style.border[1], ns.Style.border[2], ns.Style.border[3], 0.95)

    local sb = CreateFrame("StatusBar", nil, f)
    sb:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    sb:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    applyBarTexture(sb)
    sb:SetStatusBarColor(NORMAL_FILL[1], NORMAL_FILL[2], NORMAL_FILL[3], 0.95)
    sb:SetMinMaxValues(0, 100)
    sb:SetValue(100)
    f.bar = sb

    local gloss = sb:CreateTexture(nil, "ARTWORK")
    gloss:SetPoint("TOPLEFT", sb, "TOPLEFT", 0, 0)
    gloss:SetPoint("TOPRIGHT", sb, "TOPRIGHT", 0, 0)
    gloss:SetHeight(2)
    gloss:SetColorTexture(1, 1, 1, 0.14)
    f.gloss = gloss

    local textHost = CreateFrame("Frame", nil, sb)
    textHost:SetAllPoints(sb)
    textHost:SetFrameLevel(sb:GetFrameLevel() + 2)

    local valFS = textHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    valFS:SetPoint("LEFT", textHost, "LEFT", 6, 0)
    valFS:SetJustifyH("LEFT")
    valFS:SetTextColor(0.95, 0.97, 1.00, 1)
    if ns.ApplyOutline then ns.ApplyOutline(valFS) end
    f.valueText = valFS

    local badgeBg = textHost:CreateTexture(nil, "ARTWORK")
    badgeBg:SetPoint("RIGHT", textHost, "RIGHT", -2, 0)
    badgeBg:SetSize(28, 14)
    badgeBg:SetColorTexture(0.05, 0.11, 0.19, 0.88)
    f.shiftsBg = badgeBg

    local badgeFS = textHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badgeFS:SetPoint("CENTER", badgeBg, "CENTER", 0, 0)
    badgeFS:SetJustifyH("CENTER")
    if ns.ApplyOutline then ns.ApplyOutline(badgeFS) end
    f.shiftsText = badgeFS

    local pctFS = textHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pctFS:SetPoint("RIGHT", badgeBg, "LEFT", -5, 0)
    pctFS:SetJustifyH("RIGHT")
    pctFS:SetTextColor(0.84, 0.93, 1.00, 1)
    if ns.ApplyOutline then ns.ApplyOutline(pctFS) end
    f.pctText = pctFS

    f:SetScript("OnDragStart", function(self)
        if ns.db and ns.db.manaBarLock then return end
        self.moving = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self.moving = false
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint(1)
        if point and relPoint and type(x) == "number" and type(y) == "number" then
            local pos = { point, relPoint, floor(x + 0.5), floor(y + 0.5) }
            if ns.IsValidPos and ns.IsValidPos(pos) then
                ns.db.manaBarPos = pos
            end
        end
    end)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns:L("manaBarTitle"), ns.Style.accent[1], ns.Style.accent[2], ns.Style.accent[3])
        local curM = ns.SafePower and ns.SafePower(ns.MANA_POWER or 0)
        local maxM = ns.SafePowerMax and ns.SafePowerMax(ns.MANA_POWER or 0)
        if type(curM) == "number" and type(maxM) == "number" and maxM > 0 then
            local pct = floor(max(0, min(100, (curM / maxM) * 100)) + 0.5)
            GameTooltip:AddLine(format(ns:L("tipCasterMana"), curM, maxM, pct), 0.93, 0.96, 0.98, true)
            local cost, costKind = ns.GetPrimaryShiftCost and ns.GetPrimaryShiftCost()
            if type(cost) == "number" and cost > 0 then
                local fName = costKind and ns:L("form_" .. costKind) or ""
                GameTooltip:AddLine(format(ns:L("manaBarTipCost"), fName, cost), 0.58, 0.80, 1.00, true)
                local shifts = floor(curM / cost)
                if shifts <= 0 then
                    GameTooltip:AddLine(ns:L("manaBarTipLow"), 0.96, 0.44, 0.44, true)
                else
                    GameTooltip:AddLine(format(ns:L("manaBarTipShifts"), shifts), 0.34, 0.82, 0.60, true)
                end
            end
        end
        GameTooltip:AddLine(ns:L("manaBarTipDrag"), 0.66, 0.73, 0.78, true)
        GameTooltip:Show()
    end)
    f:SetScript("OnHide", function(self)
        if self.moving then
            self.moving = false
            self:StopMovingOrSizing()
        end
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)

    f:Hide()
    manaBar = f
    return f
end

function ns.RefreshManaBar()
    if not ns.IsDruid() then return end
    if not manaBar then
        if not (ns.db and ns.db.showManaBar) then return end
        createManaBar()
    end
    applyManaBarLayout()
end

function ns.ResetManaBarPos()
    if ns.db then ns.db.manaBarPos = nil end
    if manaBar then applyManaBarLayout() end
end

function ns.InitManaBar()
    if not ns.IsDruid() then return end
    if not manaBar then createManaBar() end
    if not eventFrame then
        local ev = CreateFrame("Frame")
        for _, name in ipairs({
            "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD",
            "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE",
        }) do
            pcall(ev.RegisterEvent, ev, name)
        end
        for _, name in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER" }) do
            if type(ev.RegisterUnitEvent) == "function" then
                pcall(ev.RegisterUnitEvent, ev, name, "player")
            else
                pcall(ev.RegisterEvent, ev, name)
            end
        end
        ev:SetScript("OnEvent", function(_, event, unit, powerToken)
            if not (ns.db and ns.db.showManaBar) then
                if manaBar and manaBar:IsShown() then manaBar:Hide() end
                return
            end
            if event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
                if ns.IsSecret(unit) or unit ~= "player" then return end
                if powerToken ~= nil and not ns.IsSecret(powerToken) and powerToken ~= "MANA" then return end
            end
            updateManaDisplay()
        end)
        eventFrame = ev
    end
    applyManaBarLayout()
end
