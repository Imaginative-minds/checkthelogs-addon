local ADDON_NAME = ...
local MEDIA = "Interface\\AddOns\\CheckTheLogs\\Media\\"
local PREFIX = "|cfff2b84b[|T" .. MEDIA .. "icon:0|t CheckTheLogs]|r "
local DEFAULT_BASE_URL = "https://checkthelogs.app/reports/"
local BASE62 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"

---------------------------------------------------------------------------
-- RaidDebrief "Command" Theme Tokens (apps/web/src/app/themes/command.css)
---------------------------------------------------------------------------
local function hex(h, a)
    return {
        tonumber(h:sub(1, 2), 16) / 255,
        tonumber(h:sub(3, 4), 16) / 255,
        tonumber(h:sub(5, 6), 16) / 255,
        a or 1,
    }
end

local C = {
    -- Surfaces (darkest -> lightest: nav < bg < card < raised)
    nav            = hex("0a0d12"),
    bg             = hex("0d1117"),
    card           = hex("121820"),
    raised         = hex("1a212b"),
    raisedHover    = hex("222b38"),
    raisedPress    = hex("2a3444"),
    transparent    = hex("000000", 0),

    -- Lines & tracks
    border         = hex("222a35"),
    inputBorder    = hex("2b3442"),
    track          = hex("1d2530"),

    -- Text
    fg             = hex("e6eaf0"),
    muted          = hex("a3adbb"),
    subtle         = hex("6e7887"),

    -- Brand & primary CTA (Amber: brand, ONE main button, focus ring)
    primary        = hex("f2b84b"),
    primaryHover   = hex("f7c96e"),
    primaryPress   = hex("d9a036"),
    primaryFg      = hex("1a1206"),
    primaryBg      = hex("f2b84b", 0.14),
    primaryBorder  = hex("f2b84b", 0.45),

    -- Semantic status
    up             = hex("56d364"),
    upBg           = hex("56d364", 0.14),
    upBorder       = hex("56d364", 0.45),

    -- Destructive (WCAG AA split: surface tint + light foreground)
    danger         = hex("f2555a"),
    dangerBg       = hex("f2555a", 0.14),
    dangerHover    = hex("f2555a", 0.24),
    dangerPress    = hex("f2555a", 0.34),
    dangerBorder   = hex("f2555a", 0.45),
    dangerFg       = hex("ff9a9c"),
}

local FONT = "Fonts\\ARIALN.TTF"

local VISIBILITIES = {
    { key = "private",  label = "Private",  hint = "Only your guild & scoped API keys can view this report." },
    { key = "unlisted", label = "Unlisted", hint = "Hidden from search; anyone with the direct link can view." },
    { key = "public",   label = "Public",   hint = "Openly viewable and edge-cached via Cloudflare CDN." },
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function rgb(c, alpha)
    return c[1] or 1, c[2] or 1, c[3] or 1, alpha or c[4] or 1
end

local function setFill(tex, c, alpha)
    local r, g, b, a = rgb(c, alpha)
    if tex.SetColorTexture then
        tex:SetColorTexture(r, g, b, a)
    else
        tex:SetTexture("Interface\\Buttons\\WHITE8X8")
        tex:SetVertexColor(r, g, b, a)
    end
end

local function playClick()
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
        pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end
end

local function printMsg(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
    end
end

local function printLogMsg(msg)
    if CheckTheLogsDB and CheckTheLogsDB.announceChat == false then return end
    printMsg(msg)
end

local function printLoggingState(active, extra)
    local state = active and "|cff56d364ACTIVE|r." or "|cffff9a9cINACTIVE|r."
    local suffix = (extra and extra ~= "") and (" " .. extra) or ""
    printLogMsg("|cfff2b84bLogging state changed to|r " .. state .. suffix)
end

local function trim(s)
    if type(s) ~= "string" then return "" end
    return s:match("^%s*(.-)%s*$") or ""
end

local function truncateText(s, maxLen)
    if type(s) ~= "string" then return "" end
    if #s > maxLen then
        return s:sub(1, maxLen - 1) .. "..."
    end
    return s
end

local function getInstanceState()
    if not IsInInstance then return false, "", nil end
    local inInst, instType = IsInInstance()
    if not inInst or (instType ~= "party" and instType ~= "raid") then
        return false, "", nil
    end
    local instName, _, _, _, _, _, _, instanceID
    if GetInstanceInfo then
        instName, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    end
    if type(instName) ~= "string" or instName == "" then
        instName = GetRealZoneText and GetRealZoneText() or ""
        if instName == "" and GetZoneText then instName = GetZoneText() or "" end
    end
    return true, instName or "", instanceID
end

local function currentZoneName()
    local inInst, instName = getInstanceState()
    if inInst and instName ~= "" then
        return instName
    end
    local zone = GetRealZoneText and GetRealZoneText() or ""
    if zone == "" and GetZoneText then zone = GetZoneText() or "" end
    return zone
end

local function defaultTitle()
    local zone = currentZoneName()
    return zone ~= "" and zone or "Live Run"
end

local function ensureDB()
    if type(CheckTheLogsDB) ~= "table" then CheckTheLogsDB = {} end
    if type(CheckTheLogsDB.visibility) ~= "string" then CheckTheLogsDB.visibility = "private" end
    if type(CheckTheLogsAuth) == "table" and type(CheckTheLogsAuth.autoLog) == "boolean" then
        if CheckTheLogsDB.desktopAutoLogApplied ~= CheckTheLogsAuth.autoLog then
            CheckTheLogsDB.autoLogInstances = CheckTheLogsAuth.autoLog
            CheckTheLogsDB.desktopAutoLogApplied = CheckTheLogsAuth.autoLog
        end
    end
    if CheckTheLogsDB.autoLogInstances == nil then CheckTheLogsDB.autoLogInstances = false end
    if CheckTheLogsDB.announceChat == nil then CheckTheLogsDB.announceChat = true end
    if type(CheckTheLogsDB.baseUrl) ~= "string"
        or CheckTheLogsDB.baseUrl == ""
        or CheckTheLogsDB.baseUrl:find("server%-production%-471ca36e%.up%.railway%.app/v1/reports", 1) then
        CheckTheLogsDB.baseUrl = DEFAULT_BASE_URL
    end
    if type(CheckTheLogsDB.session) ~= "table" then CheckTheLogsDB.session = {} end
    if type(CheckTheLogsDB.snapshots) ~= "table" then CheckTheLogsDB.snapshots = {} end
end

local function generateCode()
    local chars = {}
    local seed = (time and time() or 1) + math.floor((GetTime and GetTime() or 0) * 1000)
    for i = 1, 16 do
        local idx = ((math.random(1, #BASE62) + seed + i * 31) % #BASE62) + 1
        chars[i] = BASE62:sub(idx, idx)
    end
    return table.concat(chars)
end

local function isConnected()
    return type(CheckTheLogsAuth) == "table" and CheckTheLogsAuth.connected == true
end

local function authConnectURL()
    if type(CheckTheLogsAuth) == "table" then
        if type(CheckTheLogsAuth.connectUrl) == "string" and CheckTheLogsAuth.connectUrl ~= "" then
            return CheckTheLogsAuth.connectUrl
        end
        if type(CheckTheLogsAuth.connectCommand) == "string" and CheckTheLogsAuth.connectCommand ~= "" then
            return CheckTheLogsAuth.connectCommand
        end
    end
    return "https://checkthelogs.app/connect-uploader"
end

local function reportURLFor(code)
    ensureDB()
    if type(code) ~= "string" or code == "" then return "" end
    local base = CheckTheLogsDB.baseUrl or DEFAULT_BASE_URL
    if type(CheckTheLogsAuth) == "table" and type(CheckTheLogsAuth.reportBaseUrl) == "string" and CheckTheLogsAuth.reportBaseUrl ~= "" then
        base = CheckTheLogsAuth.reportBaseUrl
    end
    if base:sub(-1) ~= "/" then base = base .. "/" end
    return base .. code
end

local function makePulse(region)
    if not region or not region.CreateAnimationGroup then return nil end
    local ag = region:CreateAnimationGroup()
    ag:SetLooping("REPEAT")
    local outAnim = ag:CreateAnimation("Alpha")
    outAnim:SetOrder(1)
    outAnim:SetFromAlpha(1)
    outAnim:SetToAlpha(0.18)
    outAnim:SetDuration(0.65)
    outAnim:SetSmoothing("IN_OUT")
    local inAnim = ag:CreateAnimation("Alpha")
    inAnim:SetOrder(2)
    inAnim:SetFromAlpha(0.18)
    inAnim:SetToAlpha(1)
    inAnim:SetDuration(0.65)
    inAnim:SetSmoothing("IN_OUT")
    return ag
end

local function setPulsing(ag, region, on)
    if not ag then return end
    if on then
        if not ag:IsPlaying() then ag:Play() end
    else
        if ag:IsPlaying() then ag:Stop() end
        if region then region:SetAlpha(1) end
    end
end

local function restoreSlideAnchor(frame)
    local r = frame and frame._slideRestore
    if not r then return end
    frame._slideRestore = nil
    frame:ClearAllPoints()
    frame:SetPoint(r[1], r[2], r[3], r[4], r[5])
    frame:SetAlpha(1)
end

local function stopSlideIn(frame)
    if not frame then return end
    if frame._slideAnim and frame._slideAnim:IsPlaying() then
        frame._slideAnim:Stop()
    end
    restoreSlideAnchor(frame)
end

local function attachSlideIn(frame, startOffsetY, duration, startDelay)
    if not frame or not frame.CreateAnimationGroup then return end
    local ag = frame:CreateAnimationGroup()
    if ag.SetToFinalAlpha then ag:SetToFinalAlpha(true) end

    local alpha = ag:CreateAnimation("Alpha")
    alpha:SetOrder(1)
    alpha:SetFromAlpha(0)
    alpha:SetToAlpha(1)
    alpha:SetDuration(duration or 0.3)
    alpha:SetSmoothing("OUT")
    if startDelay and startDelay > 0 then alpha:SetStartDelay(startDelay) end

    local move = ag:CreateAnimation("Translation")
    move:SetOrder(1)
    move:SetOffset(0, -startOffsetY)
    move:SetDuration(duration or 0.3)
    move:SetSmoothing("OUT")
    if startDelay and startDelay > 0 then move:SetStartDelay(startDelay) end

    ag:SetScript("OnFinished", function() restoreSlideAnchor(frame) end)
    ag:SetScript("OnStop", function() restoreSlideAnchor(frame) end)
    if frame.HookScript then
        frame:HookScript("OnHide", function(self) stopSlideIn(self) end)
    end

    frame._slideAnim = ag
    frame._slideOffsetY = startOffsetY
end

local function playSlideIn(frame)
    if not frame then return end
    stopSlideIn(frame)
    local ag = frame._slideAnim
    if not ag then
        frame:SetAlpha(1)
        frame:Show()
        return
    end
    local p, rel, rp, x, y = frame:GetPoint(1)
    if p then
        frame._slideRestore = { p, rel or UIParent, rp or p, x or 0, y or 0 }
        frame:ClearAllPoints()
        frame:SetPoint(p, rel or UIParent, rp or p, x or 0, (y or 0) + (frame._slideOffsetY or 0))
    end
    frame:SetAlpha(0)
    frame:Show()
    ag:Play()
end

local function enableCombatLogging()
    if SetCVar then pcall(SetCVar, "advancedCombatLogging", 1) end
    if LoggingCombat and not LoggingCombat() then LoggingCombat(true) end
end

local function disableCombatLogging()
    if LoggingCombat and LoggingCombat() then LoggingCombat(false) end
end

local function isOwnLoggingActive()
    local logging = LoggingCombat and LoggingCombat() or false
    if not logging then return false end
    local sess = CheckTheLogsDB and CheckTheLogsDB.session
    return type(sess) == "table" and sess.action == "start"
end

local function triggerReload()
    if C_UI and C_UI.Reload then
        C_UI.Reload()
    elseif ReloadUI then
        ReloadUI()
    end
end

---------------------------------------------------------------------------
-- Wuber-inspired rounded 9-slice, pill, and circle primitives
---------------------------------------------------------------------------
local function makeText(parent, size, colour, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size or 13, "")
    fs:SetTextColor(rgb(colour or C.fg))
    if justify then fs:SetJustifyH(justify) end
    fs:SetShadowOffset(0, 0)
    return fs
end

local function makeLine(parent, colour, alpha, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    setFill(t, colour or C.border, alpha)
    return t
end

local function makeCircle(parent, size, colour, layer, sub)
    local t = parent:CreateTexture(nil, layer or "OVERLAY", nil, sub or 0)
    t:SetTexture(MEDIA .. "circle")
    t:SetSize(size or 8, size or 8)
    t:SetVertexColor(rgb(colour or C.fg))
    return t
end

local NINE = {
    TL = { 0, 0.25, 0, 0.25 },    T = { 0.25, 0.75, 0, 0.25 },    TR = { 0.75, 1, 0, 0.25 },
    L  = { 0, 0.25, 0.25, 0.75 }, M = { 0.25, 0.75, 0.25, 0.75 }, R  = { 0.75, 1, 0.25, 0.75 },
    BL = { 0, 0.25, 0.75, 1 },    B = { 0.25, 0.75, 0.75, 1 },    BR = { 0.75, 1, 0.75, 1 },
}

local function makeRoundedSlice(frame, radius, colour, layer, sub, inset)
    inset = inset or 0
    radius = math.max(2, radius or 8)
    local parts = {}
    for k, tc in pairs(NINE) do
        local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
        t:SetTexture(MEDIA .. "rounded")
        t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        parts[k] = t
    end
    parts.TL:SetSize(radius, radius)
    parts.TL:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
    parts.TR:SetSize(radius, radius)
    parts.TR:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -inset)
    parts.BL:SetSize(radius, radius)
    parts.BL:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, inset)
    parts.BR:SetSize(radius, radius)
    parts.BR:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)

    parts.T:SetPoint("TOPLEFT", parts.TL, "TOPRIGHT")
    parts.T:SetPoint("BOTTOMRIGHT", parts.TR, "BOTTOMLEFT")
    parts.B:SetPoint("TOPLEFT", parts.BL, "TOPRIGHT")
    parts.B:SetPoint("BOTTOMRIGHT", parts.BR, "BOTTOMLEFT")
    parts.L:SetPoint("TOPLEFT", parts.TL, "BOTTOMLEFT")
    parts.L:SetPoint("BOTTOMRIGHT", parts.BL, "TOPRIGHT")
    parts.R:SetPoint("TOPLEFT", parts.TR, "BOTTOMLEFT")
    parts.R:SetPoint("BOTTOMRIGHT", parts.BR, "TOPRIGHT")
    parts.M:SetPoint("TOPLEFT", parts.TL, "BOTTOMRIGHT")
    parts.M:SetPoint("BOTTOMRIGHT", parts.BR, "TOPLEFT")

    local s = { parts = parts }
    function s:SetColor(c, a)
        local r, g, b, al = rgb(c, a)
        for _, t in pairs(self.parts) do t:SetVertexColor(r, g, b, al) end
    end
    function s:SetShown(on)
        for _, t in pairs(self.parts) do
            if on then t:Show() else t:Hide() end
        end
    end
    s:SetColor(colour or C.card)
    return s
end

-- Rounded surface with optional 1px rounded border (outer slice + 1px inset inner slice)
local function makeRoundedBox(frame, fillCol, borderCol, radius, layer)
    radius = radius or 8
    layer = layer or "BACKGROUND"
    local borderSlice
    if borderCol then
        borderSlice = makeRoundedSlice(frame, radius, borderCol, layer, 0, 0)
        local fillSlice = makeRoundedSlice(frame, math.max(2, radius - 1), fillCol, layer, 1, 1)
        frame._fill = fillSlice
        frame._border = borderSlice
        return fillSlice, borderSlice
    end
    local fillSlice = makeRoundedSlice(frame, radius, fillCol, layer, 0, 0)
    frame._fill = fillSlice
    return fillSlice, nil
end

-- Full capsule pill (3-slice pill.tga) with optional 1px rounded border
local function makePillSlice(frame, h, colour, layer, sub, inset)
    inset = inset or 0
    local capW = math.max(2, (h - inset * 2) / 2)
    local coords = { { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }
    local parts = {}
    for i = 1, 3 do
        local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
        t:SetTexture(MEDIA .. "pill")
        t:SetTexCoord(coords[i][1], coords[i][2], 0, 1)
        parts[i] = t
    end
    local l, m, r = parts[1], parts[2], parts[3]
    l:SetWidth(capW)
    l:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
    l:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, inset)
    r:SetWidth(capW)
    r:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -inset)
    r:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
    m:SetPoint("TOPLEFT", l, "TOPRIGHT")
    m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")

    local s = { parts = parts }
    function s:SetColor(c, a)
        local rc, gc, bc, al = rgb(c, a)
        for _, t in ipairs(self.parts) do t:SetVertexColor(rc, gc, bc, al) end
    end
    s:SetColor(colour or C.card)
    return s
end

local function makePillBox(frame, h, fillCol, borderCol, layer)
    layer = layer or "BACKGROUND"
    if borderCol then
        local borderPill = makePillSlice(frame, h, borderCol, layer, 0, 0)
        local fillPill = makePillSlice(frame, h, fillCol, layer, 1, 1)
        frame._fill = fillPill
        frame._border = borderPill
        return fillPill, borderPill
    end
    local fillPill = makePillSlice(frame, h, fillCol, layer, 0, 0)
    frame._fill = fillPill
    return fillPill, nil
end

local BUTTON_STYLES = {
    primary = {
        rest = C.primary, hover = C.primaryHover, press = C.primaryPress,
        border = C.primary, text = C.primaryFg,
    },
    secondary = {
        rest = C.raised, hover = C.raisedHover, press = C.raisedPress,
        border = C.inputBorder, text = C.fg,
    },
    danger = {
        rest = C.dangerBg, hover = C.dangerHover, press = C.dangerPress,
        border = C.dangerBorder, text = C.dangerFg,
    },
    ghost = {
        rest = C.transparent, hover = C.raised, press = C.raisedPress,
        border = nil, text = C.muted,
    },
}

local function createButton(parent, labelText, styleName, w, h, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local st = BUTTON_STYLES[styleName or "secondary"]
    local fill, border = makeRoundedBox(b, st.rest, st.border, 7, "BACKGROUND")
    local lbl = makeText(b, styleName == "ghost" and 15 or 13, st.text, "CENTER")
    lbl:SetPoint("CENTER", 0, 0)
    lbl:SetText(labelText)
    b._style = st
    b._fill = fill
    b._border = border
    b.label = lbl

    b:SetScript("OnEnter", function(self)
        self._hovered = true
        self._fill:SetColor(self._style.hover)
        if styleName == "primary" and self._border then self._border:SetColor(self._style.hover) end
        if styleName == "ghost" then self.label:SetTextColor(rgb(C.fg)) end
    end)
    b:SetScript("OnLeave", function(self)
        self._hovered = false
        self._fill:SetColor(self._style.rest)
        if self._border then self._border:SetColor(self._style.border) end
        self.label:SetTextColor(rgb(self._style.text))
    end)
    b:SetScript("OnMouseDown", function(self)
        self._fill:SetColor(self._style.press)
        if styleName == "primary" and self._border then self._border:SetColor(self._style.press) end
        playClick()
    end)
    b:SetScript("OnMouseUp", function(self)
        local c = self._hovered and self._style.hover or self._style.rest
        self._fill:SetColor(c)
        if styleName == "primary" and self._border then self._border:SetColor(c) end
    end)
    if onClick then
        b:SetScript("OnClick", onClick)
    end
    return b
end

-- Rounded inset input well with amber focus ring & muted placeholder
local function createField(parent, w, h, placeholder, onEnter, onEscape)
    local wrap = CreateFrame("Frame", nil, parent)
    wrap:SetSize(w, h)
    local _, border = makeRoundedBox(wrap, C.nav, C.inputBorder, 7, "BACKGROUND")

    local eb = CreateFrame("EditBox", nil, wrap)
    eb:SetPoint("TOPLEFT", wrap, "TOPLEFT", 11, 0)
    eb:SetPoint("BOTTOMRIGHT", wrap, "BOTTOMRIGHT", -11, 0)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(96)
    eb:SetFont(FONT, 13, "")
    eb:SetTextColor(rgb(C.fg))
    eb:SetJustifyH("LEFT")

    local hint = makeText(wrap, 13, C.subtle, "LEFT")
    hint:SetPoint("TOPLEFT", eb, "TOPLEFT", 0, 0)
    hint:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", 0, 0)
    hint:SetText(placeholder or "")

    local function syncHint()
        if trim(eb:GetText()) == "" and not wrap._focused then
            hint:Show()
        else
            hint:Hide()
        end
    end

    eb:SetScript("OnEditFocusGained", function(self)
        wrap._focused = true
        hint:Hide()
        border:SetColor(C.primary)
        pcall(self.HighlightText, self)
    end)
    eb:SetScript("OnEditFocusLost", function()
        wrap._focused = false
        border:SetColor(C.inputBorder)
        syncHint()
    end)
    eb:SetScript("OnTextChanged", syncHint)
    eb:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if onEnter then onEnter(self:GetText()) end
    end)
    eb:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        if onEscape then onEscape() end
    end)

    wrap.edit = eb
    function wrap:GetText() return eb:GetText() or "" end
    function wrap:SetText(t) eb:SetText(t or ""); syncHint() end
    function wrap:Focus() eb:SetFocus(); pcall(eb.HighlightText, eb) end
    return wrap
end

-- Fully rounded capsule toggle switch with circular thumb knob
local function createToggle(parent, onToggle)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(40, 22)
    local fill, border = makePillBox(b, 22, C.track, C.inputBorder, "BACKGROUND")
    local knob = makeCircle(b, 14, C.muted, "OVERLAY", 2)

    local function render(on)
        b._on = on and true or false
        knob:ClearAllPoints()
        if b._on then
            fill:SetColor(C.primary)
            border:SetColor(C.primary)
            knob:SetVertexColor(rgb(C.primaryFg))
            knob:SetPoint("RIGHT", b, "RIGHT", -4, 0)
        else
            fill:SetColor(C.track)
            border:SetColor(C.inputBorder)
            knob:SetVertexColor(rgb(C.muted))
            knob:SetPoint("LEFT", b, "LEFT", 4, 0)
        end
    end

    b.SetChecked = function(_, on) render(on) end
    b:SetScript("OnClick", function(self)
        playClick()
        render(not self._on)
        if onToggle then onToggle(self._on) end
    end)
    render(false)
    return b
end

---------------------------------------------------------------------------
-- Application State & UI
---------------------------------------------------------------------------
local mainFrame, pillFrame, pillDot, pillDotPulse, pillText, pillFill, pillBorder
local nameField, visHintText, autoToggle, statusChip, statusChipFill, statusChipBorder, statusChipDot, statusChipPulse, statusChipLabel
local loggerBody, authWall, authCmdField
local urlSection, urlField
local startSyncBtn, quickStartBtn, stopBtn, newRunBtn
local segButtons = {}
local settingsPanel, settingsCategory, settingsAutoToggle, settingsAnnounceToggle, settingsVisHint, settingsConnText
local settingsVisButtons = {}

local DIALOG_W = 376
local DIALOG_H_AUTH = 310
local DIALOG_H_IDLE = 330
local DIALOG_H_LIVE = 398

local function refreshSettingsUI(connected)
    if settingsConnText then
        if connected then
            local acct = type(CheckTheLogsAuth) == "table" and type(CheckTheLogsAuth.account) == "string" and CheckTheLogsAuth.account or ""
            settingsConnText:SetText(acct ~= "" and ("Connected as " .. acct) or "Connected to CheckTheLogs Desktop")
            settingsConnText:SetTextColor(rgb(C.up))
        else
            settingsConnText:SetText("Not connected — open CheckTheLogs Desktop to sign in")
            settingsConnText:SetTextColor(rgb(C.primary))
        end
    end
    if settingsAutoToggle then
        settingsAutoToggle:SetChecked(CheckTheLogsDB.autoLogInstances and true or false)
    end
    if settingsAnnounceToggle then
        settingsAnnounceToggle:SetChecked(CheckTheLogsDB.announceChat ~= false)
    end
    local vis = CheckTheLogsDB.visibility or "private"
    for _, item in ipairs(settingsVisButtons) do
        if item.key == vis then
            item.fill:SetColor(C.raised)
            item.fill:SetShown(true)
            item.label:SetTextColor(rgb(C.fg))
        else
            item.fill:SetShown(false)
            item.label:SetTextColor(rgb(C.muted))
        end
    end
    if settingsVisHint then
        for _, v in ipairs(VISIBILITIES) do
            if v.key == vis then
                settingsVisHint:SetText(v.hint)
                break
            end
        end
    end
end

local function refreshUI()
    ensureDB()
    local connected = isConnected()
    local inInst, instName = getInstanceState()
    refreshSettingsUI(connected)

    if not connected then
        if pillDot then pillDot:SetVertexColor(rgb(C.primary)) end
        setPulsing(pillDotPulse, pillDot, false)
        if pillBorder then pillBorder:SetColor(C.primaryBorder) end
        if pillText then
            local signInLabel = (inInst and instName ~= "")
                and (truncateText(instName, 20) .. "  |cfff2b84bSign In|r")
                or "CTL  |cfff2b84bSign In|r"
            pillText:SetText(signInLabel)
            pillText:SetTextColor(rgb(C.fg))
        end
        if pillFrame and pillText then
            pillFrame:SetWidth(math.max(122, math.min(264, (pillText:GetStringWidth() or 86) + 38)))
        end

        if statusChip then statusChip:SetWidth(72) end
        if statusChipFill then
            statusChipFill:SetColor(C.primaryBg)
            statusChipBorder:SetColor(C.primaryBorder)
            statusChipDot:SetVertexColor(rgb(C.primary))
            setPulsing(statusChipPulse, statusChipDot, false)
            statusChipLabel:SetText("SIGN IN")
            statusChipLabel:SetTextColor(rgb(C.primary))
        end
        if authCmdField then authCmdField:SetText(authConnectURL()) end
        if loggerBody then loggerBody:Hide() end
        if authWall then authWall:Show() end
        if mainFrame then mainFrame:SetHeight(DIALOG_H_AUTH) end
        return
    end

    if authWall then authWall:Hide() end
    if loggerBody then loggerBody:Show() end
    if statusChip then statusChip:SetWidth(58) end

    local logging = LoggingCombat and LoggingCombat() or false
    local active = isOwnLoggingActive()
    local externalLogging = logging and not active
    local sess = CheckTheLogsDB.session
    local vis = CheckTheLogsDB.visibility or "private"

    for _, item in ipairs(segButtons) do
        if item.key == vis then
            item.fill:SetColor(C.raised)
            item.fill:SetShown(true)
            item.label:SetTextColor(rgb(C.fg))
        else
            item.fill:SetShown(false)
            item.label:SetTextColor(rgb(C.muted))
        end
    end

    if visHintText then
        for _, v in ipairs(VISIBILITIES) do
            if v.key == vis then
                visHintText:SetText(v.hint)
                break
            end
        end
    end

    if autoToggle then
        autoToggle:SetChecked(CheckTheLogsDB.autoLogInstances and true or false)
    end

    local liveURL = (sess and sess.code and sess.code ~= "") and reportURLFor(sess.code) or ""
    if active then
        local activeTitle = (sess and sess.title and sess.title ~= "") and sess.title or defaultTitle()
        if inInst and instName ~= "" and (not sess or sess.zone ~= instName) then
            activeTitle = instName
        end
        local shortTitle = truncateText(activeTitle, 24)

        if pillDot then pillDot:SetVertexColor(rgb(C.up)) end
        setPulsing(pillDotPulse, pillDot, true)
        if pillBorder then pillBorder:SetColor(C.upBorder) end
        if pillText then
            pillText:SetText("|cff56d364LIVE|r  " .. shortTitle)
            pillText:SetTextColor(rgb(C.fg))
        end
        if pillFrame and pillText then
            local w = math.max(114, math.min(264, (pillText:GetStringWidth() or 80) + 38))
            pillFrame:SetWidth(w)
        end

        if statusChipFill then
            statusChipFill:SetColor(C.upBg)
            statusChipBorder:SetColor(C.upBorder)
            statusChipDot:SetVertexColor(rgb(C.up))
            setPulsing(statusChipPulse, statusChipDot, true)
            statusChipLabel:SetText("LIVE")
            statusChipLabel:SetTextColor(rgb(C.up))
        end
        if urlSection and urlField and mainFrame then
            if liveURL ~= "" then
                urlField:SetText(liveURL)
                urlSection:Show()
                mainFrame:SetHeight(DIALOG_H_LIVE)
            else
                urlSection:Hide()
                mainFrame:SetHeight(DIALOG_H_IDLE)
            end
        end
        if startSyncBtn then startSyncBtn:Hide() end
        if quickStartBtn then quickStartBtn:Hide() end
        if stopBtn then stopBtn:Show() end
        if newRunBtn then newRunBtn:Show() end
    else
        local hasInstName = inInst and instName ~= ""
        if pillDot then pillDot:SetVertexColor(rgb(C.primary)) end
        setPulsing(pillDotPulse, pillDot, false)
        if pillBorder then pillBorder:SetColor(externalLogging and C.primaryBorder or C.border) end
        if pillText then
            if externalLogging then
                local zoneLabel = hasInstName and ("  " .. truncateText(instName, 20)) or ""
                pillText:SetText("|cfff2b84bEXT LOG|r" .. zoneLabel)
                pillText:SetTextColor(rgb(C.fg))
            else
                pillText:SetText(hasInstName and truncateText(instName, 24) or "CheckTheLogs")
                pillText:SetTextColor(rgb(hasInstName and C.fg or C.muted))
            end
        end
        if pillFrame and pillText then
            pillFrame:SetWidth(math.max(120, math.min(264, (pillText:GetStringWidth() or 84) + 38)))
        end

        if statusChipFill then
            if externalLogging then
                statusChipFill:SetColor(C.primaryBg)
                statusChipBorder:SetColor(C.primaryBorder)
                statusChipDot:SetVertexColor(rgb(C.primary))
                setPulsing(statusChipPulse, statusChipDot, false)
                statusChipLabel:SetText("EXT")
                statusChipLabel:SetTextColor(rgb(C.primary))
            else
                statusChipFill:SetColor(C.raised)
                statusChipBorder:SetColor(C.border)
                statusChipDot:SetVertexColor(rgb(C.subtle))
                setPulsing(statusChipPulse, statusChipDot, false)
                statusChipLabel:SetText("IDLE")
                statusChipLabel:SetTextColor(rgb(C.muted))
            end
        end
        if urlSection and mainFrame then
            urlSection:Hide()
            mainFrame:SetHeight(DIALOG_H_IDLE)
        end
        if startSyncBtn then startSyncBtn:Show() end
        if quickStartBtn then quickStartBtn:Show() end
        if stopBtn then stopBtn:Hide() end
        if newRunBtn then newRunBtn:Hide() end
    end
end

local function setAutoLogInstances(on, announce)
    ensureDB()
    CheckTheLogsDB.autoLogInstances = on and true or false
    refreshUI()
    if announce then
        if CheckTheLogsDB.autoLogInstances then
            printMsg("Auto-log when entering instances: |cff56d364ON|r.")
        else
            printMsg("Auto-log when entering instances: |cffff9a9cOFF|r.")
        end
    end
end

local function setAnnounceChat(on, announce)
    ensureDB()
    CheckTheLogsDB.announceChat = on and true or false
    refreshUI()
    if announce then
        if CheckTheLogsDB.announceChat then
            printMsg("Chat announcements: |cff56d364ON|r.")
        else
            printMsg("Chat announcements: |cffff9a9cOFF|r.")
        end
    end
end

local function startSession(title, visibility, withReload)
    ensureDB()
    if not isConnected() then
        printMsg("|cfff2b84bSign in required:|r open " .. authConnectURL() .. " in your browser, then click Reload UI.")
        refreshUI()
        if mainFrame then mainFrame:Show() end
        if authCmdField then authCmdField:Focus() end
        return
    end
    title = trim(title)
    if title == "" then title = defaultTitle() end
    visibility = visibility or CheckTheLogsDB.visibility or "private"
    local code = withReload and generateCode() or ""
    local url = code ~= "" and reportURLFor(code) or ""
    local _, _, instID = getInstanceState()
    CheckTheLogsDB.visibility = visibility
    CheckTheLogsDB.session = {
        id = string.format("%d-%d", time(), math.random(1000, 9999)),
        code = code,
        url = url,
        action = "start",
        title = title,
        visibility = visibility,
        zone = currentZoneName(),
        instanceID = (instID and instID ~= 0) and instID or nil,
        character = UnitName and UnitName("player") or "",
        realm = GetRealmName and GetRealmName() or "",
        timestamp = time(),
        resumeAfterReload = withReload and true or false,
    }

    if withReload then
        if InCombatLockdown and InCombatLockdown() then
            CheckTheLogsDB.session.resumeAfterReload = false
            enableCombatLogging()
            printLoggingState(true)
            refreshUI()
            return
        end
        printLoggingState(true, url)
        triggerReload()
    else
        enableCombatLogging()
        printLoggingState(true)
        refreshUI()
    end
end

local function stopSession(withReload)
    ensureDB()
    disableCombatLogging()
    CheckTheLogsDB.session.action = "stop"
    CheckTheLogsDB.session.resumeAfterReload = false
    CheckTheLogsDB.session.stoppedAt = time()
    printLoggingState(false)
    refreshUI()
    if withReload and not (InCombatLockdown and InCombatLockdown()) then
        triggerReload()
    end
end

local function syncNameField(forceInstance)
    if not nameField then return end
    local inInst, instName = getInstanceState()
    local active = isOwnLoggingActive()
    local sess = CheckTheLogsDB and CheckTheLogsDB.session
    if forceInstance and inInst and instName ~= "" then
        nameField:SetText(instName)
    elseif active and sess and type(sess.title) == "string" and sess.title ~= ""
        and (not inInst or instName == "" or sess.zone == instName) then
        nameField:SetText(sess.title)
    else
        nameField:SetText(defaultTitle())
    end
end

local function openPanel(animate, autoFocus)
    if autoFocus == nil then autoFocus = true end
    if not isConnected() then
        refreshUI()
        if animate then
            playSlideIn(mainFrame)
        else
            stopSlideIn(mainFrame)
            mainFrame:Show()
        end
        if autoFocus and authCmdField then authCmdField:Focus() end
        return
    end
    syncNameField(animate)
    refreshUI()
    if animate then
        playSlideIn(mainFrame)
    else
        stopSlideIn(mainFrame)
        mainFrame:Show()
    end
    if autoFocus then
        local active = isOwnLoggingActive()
        if active and urlSection and urlSection:IsShown() then
            urlField:Focus()
        else
            nameField:Focus()
        end
    end
end

local function togglePanel()
    if mainFrame:IsShown() then
        stopSlideIn(mainFrame)
        mainFrame:Hide()
    else
        openPanel(false, true)
    end
end

local function buildUI()
    -----------------------------------------------------------------------
    -- 1. Draggable Rounded Capsule HUD Pill
    -----------------------------------------------------------------------
    pillFrame = CreateFrame("Button", "CheckTheLogsPill", UIParent)
    pillFrame:SetSize(122, 28)
    pillFrame:SetFrameStrata("MEDIUM")
    pillFrame:SetMovable(true)
    pillFrame:EnableMouse(true)
    pillFrame:RegisterForDrag("LeftButton")
    pillFrame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pillFill, pillBorder = makePillBox(pillFrame, 28, C.nav, C.border, "BACKGROUND")

    local pos = CheckTheLogsDB.pillPos
    if type(pos) == "table" and pos.point and pos.x and pos.y then
        pillFrame:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x, pos.y)
    else
        pillFrame:SetPoint("TOP", UIParent, "TOP", 0, -18)
    end

    pillDot = makeCircle(pillFrame, 8, C.primary, "OVERLAY", 1)
    pillDot:SetPoint("LEFT", pillFrame, "LEFT", 12, 0)
    pillDotPulse = makePulse(pillDot)

    pillText = makeText(pillFrame, 12, C.muted, "LEFT")
    pillText:SetPoint("LEFT", pillDot, "RIGHT", 7, 0)
    pillText:SetText("CheckTheLogs")

    pillFrame:SetScript("OnEnter", function()
        pillFill:SetColor(C.card)
        GameTooltip:SetOwner(pillFrame, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("CheckTheLogs", rgb(C.primary))
        GameTooltip:AddLine("Left-click: Open live logger (/ctl)", rgb(C.fg))
        if isOwnLoggingActive() then
            GameTooltip:AddLine("Right-click: Stop live logging", rgb(C.dangerFg))
        elseif LoggingCombat and LoggingCombat() then
            GameTooltip:AddLine("Logging active via another addon", rgb(C.primary))
        end
        GameTooltip:AddLine("Drag to move", rgb(C.muted))
        GameTooltip:Show()
    end)
    pillFrame:SetScript("OnLeave", function()
        pillFill:SetColor(C.nav)
        GameTooltip:Hide()
    end)
    pillFrame:SetScript("OnDragStart", function(self)
        stopSlideIn(self)
        self:StartMoving()
    end)
    pillFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        CheckTheLogsDB.pillPos = { point = point, relPoint = relPoint, x = math.floor(x), y = math.floor(y) }
    end)
    pillFrame:SetScript("OnClick", function(_, button)
        playClick()
        if button == "RightButton" and isOwnLoggingActive() then
            stopSession(false)
            return
        end
        togglePanel()
    end)
    attachSlideIn(pillFrame, 18, 0.32, 0)
    pillFrame:Hide()

    -----------------------------------------------------------------------
    -- 2. Main Rounded Command Dialog (/ctl)
    -----------------------------------------------------------------------
    local W, H = DIALOG_W, DIALOG_H_IDLE
    mainFrame = CreateFrame("Frame", "CheckTheLogsFrame", UIParent)
    mainFrame:SetSize(W, H)
    mainFrame:SetPoint("CENTER")
    mainFrame:SetFrameStrata("DIALOG")
    mainFrame:SetMovable(true)
    mainFrame:EnableMouse(true)
    mainFrame:RegisterForDrag("LeftButton")
    mainFrame:SetScript("OnDragStart", function(self)
        stopSlideIn(self)
        self:StartMoving()
    end)
    mainFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    makeRoundedBox(mainFrame, C.bg, C.border, 10, "BACKGROUND")
    attachSlideIn(mainFrame, -16, 0.32, 0.08)
    mainFrame:Hide()
    tinsert(UISpecialFrames, "CheckTheLogsFrame")

    -- Header bar (clean divider inside rounded window)
    local headerBar = CreateFrame("Frame", nil, mainFrame)
    headerBar:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 1, -1)
    headerBar:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -1, -1)
    headerBar:SetHeight(48)

    local headerDivider = makeLine(headerBar, C.border, 1, "ARTWORK")
    headerDivider:SetPoint("BOTTOMLEFT", headerBar, "BOTTOMLEFT", 0, 0)
    headerDivider:SetPoint("BOTTOMRIGHT", headerBar, "BOTTOMRIGHT", 0, 0)
    headerDivider:SetHeight(1)

    local brandTitle = makeText(headerBar, 15, C.fg, "LEFT")
    brandTitle:SetPoint("LEFT", headerBar, "LEFT", 18, 1)
    brandTitle:SetText("CheckTheLogs")

    local brandSub = makeText(headerBar, 10, C.muted, "LEFT")
    brandSub:SetPoint("LEFT", brandTitle, "RIGHT", 8, 0)
    brandSub:SetText("LIVE LOGGER")

    local closeBtn = createButton(headerBar, "x", "ghost", 26, 26, function()
        mainFrame:Hide()
    end)
    closeBtn:SetPoint("RIGHT", headerBar, "RIGHT", -12, 0)

    -- Rounded capsule status chip inside header
    statusChip = CreateFrame("Frame", nil, headerBar)
    statusChip:SetSize(58, 22)
    statusChip:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    statusChipFill, statusChipBorder = makePillBox(statusChip, 22, C.raised, C.border, "BACKGROUND")
    statusChipDot = makeCircle(statusChip, 6, C.subtle, "OVERLAY", 1)
    statusChipDot:SetPoint("LEFT", statusChip, "LEFT", 9, 0)
    statusChipPulse = makePulse(statusChipDot)
    statusChipLabel = makeText(statusChip, 10, C.muted, "LEFT")
    statusChipLabel:SetPoint("LEFT", statusChipDot, "RIGHT", 5, 0)
    statusChipLabel:SetText("IDLE")

    -- Body area (18px outer padding)
    local pad = 18
    local innerW = W - pad * 2

    -- Shared footer divider
    local footerDivider = makeLine(mainFrame, C.border, 1, "ARTWORK")
    footerDivider:SetPoint("BOTTOMLEFT", mainFrame, "BOTTOMLEFT", 1, 60)
    footerDivider:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -1, 60)
    footerDivider:SetHeight(1)

    -----------------------------------------------------------------------
    -- 2A. Auth Wall (shown until CheckTheLogsAuth.connected == true)
    -----------------------------------------------------------------------
    authWall = CreateFrame("Frame", nil, mainFrame)
    authWall:SetAllPoints(mainFrame)
    authWall:Hide()

    local authCard = CreateFrame("Frame", nil, authWall)
    authCard:SetSize(innerW, 82)
    authCard:SetPoint("TOPLEFT", authWall, "TOPLEFT", pad, -62)
    makeRoundedBox(authCard, C.card, C.border, 8, "BACKGROUND")

    local authTitle = makeText(authCard, 14, C.fg, "LEFT")
    authTitle:SetPoint("TOPLEFT", authCard, "TOPLEFT", 14, -14)
    authTitle:SetText("Connect CheckTheLogs Account")

    local authDesc = makeText(authCard, 11, C.muted, "LEFT")
    authDesc:SetPoint("TOPLEFT", authTitle, "BOTTOMLEFT", 0, -6)
    authDesc:SetWidth(innerW - 28)
    authDesc:SetText("Download the companion app once and sign in — live logs and consumables sync to your account automatically.")

    local authCmdEyebrow = makeText(authWall, 10, C.muted, "LEFT")
    authCmdEyebrow:SetPoint("TOPLEFT", authCard, "BOTTOMLEFT", 0, -14)
    authCmdEyebrow:SetText("OPEN IN YOUR BROWSER")

    local authCopyHint = makeText(authWall, 10, C.subtle, "RIGHT")
    authCopyHint:SetPoint("TOPRIGHT", authCard, "BOTTOMRIGHT", 0, -14)
    authCopyHint:SetText("Cmd+C / Ctrl+C")

    authCmdField = createField(authWall, innerW - 72, 34, "", nil, function() mainFrame:Hide() end)
    authCmdField:SetPoint("TOPLEFT", authCmdEyebrow, "BOTTOMLEFT", 0, -6)
    authCmdField.edit:SetMaxLetters(256)
    authCmdField.edit:SetFont(FONT, 11, "")
    authCmdField:SetText(authConnectURL())
    authCmdField.edit:HookScript("OnChar", function()
        authCmdField:SetText(authConnectURL())
        authCmdField:Focus()
    end)

    local selectCmdBtn = createButton(authWall, "Select", "secondary", 64, 34, function()
        authCmdField:Focus()
    end)
    selectCmdBtn:SetPoint("LEFT", authCmdField, "RIGHT", 8, 0)

    local authStepHint = makeText(authWall, 11, C.subtle, "LEFT")
    authStepHint:SetPoint("TOPLEFT", authCmdField, "BOTTOMLEFT", 0, -8)
    authStepHint:SetWidth(innerW)
    authStepHint:SetText("1. Open companion   2. Click Authorize   3. Click Reload UI")

    local reloadAuthBtn = createButton(authWall, "I've Signed In (Reload UI)", "primary", innerW, 34, function()
        triggerReload()
    end)
    reloadAuthBtn:SetPoint("BOTTOMLEFT", authWall, "BOTTOMLEFT", pad, 13)

    -----------------------------------------------------------------------
    -- 2B. Logger Body (shown when connected to RaidDebrief)
    -----------------------------------------------------------------------
    loggerBody = CreateFrame("Frame", nil, mainFrame)
    loggerBody:SetAllPoints(mainFrame)

    -- Section 1: REPORT NAME (rounded inset field)
    local nameEyebrow = makeText(loggerBody, 10, C.muted, "LEFT")
    nameEyebrow:SetPoint("TOPLEFT", loggerBody, "TOPLEFT", pad, -64)
    nameEyebrow:SetText("REPORT NAME")

    nameField = createField(loggerBody, innerW, 36, "e.g. Scholomance Run",
        function(val) startSession(val, CheckTheLogsDB.visibility, true) end,
        function() mainFrame:Hide() end
    )
    nameField:SetPoint("TOPLEFT", nameEyebrow, "BOTTOMLEFT", 0, -6)

    -- Section 2: VISIBILITY rounded segmented control (clean pill selection, no top border)
    local visEyebrow = makeText(loggerBody, 10, C.muted, "LEFT")
    visEyebrow:SetPoint("TOPLEFT", nameField, "BOTTOMLEFT", 0, -14)
    visEyebrow:SetText("VISIBILITY")

    local segTrack = CreateFrame("Frame", nil, loggerBody)
    segTrack:SetSize(innerW, 34)
    segTrack:SetPoint("TOPLEFT", visEyebrow, "BOTTOMLEFT", 0, -6)
    makeRoundedBox(segTrack, C.nav, C.border, 7, "BACKGROUND")

    local segW = math.floor((innerW - 8) / #VISIBILITIES)
    for i, v in ipairs(VISIBILITIES) do
        local sb = CreateFrame("Button", nil, segTrack)
        sb:SetSize(segW, 26)
        sb:SetPoint("LEFT", segTrack, "LEFT", 4 + (i - 1) * segW, 0)
        local sfill = makeRoundedSlice(sb, 5, C.raised, "BACKGROUND", 2, 0)
        sfill:SetShown(false)

        local lbl = makeText(sb, 12, C.muted, "CENTER")
        lbl:SetPoint("CENTER", 0, 0)
        lbl:SetText(v.label)

        sb:SetScript("OnEnter", function()
            if CheckTheLogsDB.visibility ~= v.key then
                sfill:SetColor(C.card)
                sfill:SetShown(true)
                lbl:SetTextColor(rgb(C.fg))
            end
        end)
        sb:SetScript("OnLeave", function()
            refreshUI()
        end)
        sb:SetScript("OnClick", function()
            playClick()
            CheckTheLogsDB.visibility = v.key
            refreshUI()
        end)
        segButtons[i] = { key = v.key, btn = sb, fill = sfill, label = lbl }
    end

    visHintText = makeText(loggerBody, 11, C.subtle, "LEFT")
    visHintText:SetPoint("TOPLEFT", segTrack, "BOTTOMLEFT", 0, -6)
    visHintText:SetWidth(innerW)

    -- Section 3: Rounded auto-log option card + rounded capsule switch
    local optCard = CreateFrame("Frame", nil, loggerBody)
    optCard:SetSize(innerW, 42)
    optCard:SetPoint("TOPLEFT", visHintText, "BOTTOMLEFT", 0, -12)
    makeRoundedBox(optCard, C.card, C.border, 8, "BACKGROUND")

    local optLabel = makeText(optCard, 12, C.fg, "LEFT")
    optLabel:SetPoint("LEFT", optCard, "LEFT", 12, 0)
    optLabel:SetText("Auto-log when entering dungeons & raids")

    autoToggle = createToggle(optCard, function(on)
        setAutoLogInstances(on, true)
    end)
    autoToggle:SetPoint("RIGHT", optCard, "RIGHT", -12, 0)

    -- Section 4 (shown while LIVE): selectable LIVE REPORT URL box + Select button
    urlSection = CreateFrame("Frame", nil, loggerBody)
    urlSection:SetSize(innerW, 54)
    urlSection:SetPoint("TOPLEFT", optCard, "BOTTOMLEFT", 0, -14)
    urlSection:Hide()

    local urlEyebrow = makeText(urlSection, 10, C.muted, "LEFT")
    urlEyebrow:SetPoint("TOPLEFT", urlSection, "TOPLEFT", 0, 0)
    urlEyebrow:SetText("LIVE REPORT URL")

    local urlCopyHint = makeText(urlSection, 10, C.subtle, "RIGHT")
    urlCopyHint:SetPoint("TOPRIGHT", urlSection, "TOPRIGHT", 0, 0)
    urlCopyHint:SetText("Cmd+C / Ctrl+C to copy")

    urlField = createField(urlSection, innerW - 72, 34, "", nil, function() mainFrame:Hide() end)
    urlField:SetPoint("TOPLEFT", urlEyebrow, "BOTTOMLEFT", 0, -6)
    urlField.edit:SetMaxLetters(256)
    urlField.edit:SetFont(FONT, 11, "")
    -- Keep read-only by snapping text back if the user accidentally types while highlighted
    urlField.edit:HookScript("OnChar", function()
        local sess = CheckTheLogsDB and CheckTheLogsDB.session
        if sess and sess.code then
            urlField:SetText(reportURLFor(sess.code))
            urlField:Focus()
        end
    end)

    local selectUrlBtn = createButton(urlSection, "Select", "secondary", 64, 34, function()
        urlField:Focus()
    end)
    selectUrlBtn:SetPoint("LEFT", urlField, "RIGHT", 8, 0)

    -- Footer action area (rounded buttons matching RaidDebrief)
    startSyncBtn = createButton(loggerBody, "Start & Sync (Reload)", "primary", 206, 34, function()
        startSession(nameField:GetText(), CheckTheLogsDB.visibility, true)
    end)
    startSyncBtn:SetPoint("BOTTOMLEFT", loggerBody, "BOTTOMLEFT", pad, 13)

    quickStartBtn = createButton(loggerBody, "Quick Start", "secondary", innerW - 216, 34, function()
        startSession(nameField:GetText(), CheckTheLogsDB.visibility, false)
        mainFrame:Hide()
    end)
    quickStartBtn:SetPoint("BOTTOMRIGHT", loggerBody, "BOTTOMRIGHT", -pad, 13)
    quickStartBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Quick Start (No Reload)", rgb(C.fg))
        GameTooltip:AddLine("Starts LoggingCombat immediately without reloading UI.\nWatcher auto-names the run from your dungeon zone.", rgb(C.muted), true)
        GameTooltip:Show()
    end)
    quickStartBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    stopBtn = createButton(loggerBody, "Stop Logging", "danger", 206, 34, function()
        stopSession(false)
    end)
    stopBtn:SetPoint("BOTTOMLEFT", loggerBody, "BOTTOMLEFT", pad, 13)
    stopBtn:Hide()

    newRunBtn = createButton(loggerBody, "New Run", "secondary", innerW - 216, 34, function()
        startSession(nameField:GetText(), CheckTheLogsDB.visibility, true)
    end)
    newRunBtn:SetPoint("BOTTOMRIGHT", loggerBody, "BOTTOMRIGHT", -pad, 13)
    newRunBtn:Hide()

    mainFrame.autoLogToggle = autoToggle
end

local function buildSettingsPage()
    settingsPanel = CreateFrame("Frame", "CheckTheLogsSettingsPanel", UIParent)
    settingsPanel.name = "CheckTheLogs"
    settingsPanel:Hide()

    local padX = 16
    local contentW = 540

    local title = makeText(settingsPanel, 18, C.primary, "LEFT")
    title:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", padX, -16)
    title:SetText("CheckTheLogs")

    local subtitle = makeText(settingsPanel, 12, C.muted, "LEFT")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText("Live combat logging settings — synced with /ctl and CheckTheLogs Desktop.")

    settingsConnText = makeText(settingsPanel, 11, C.up, "LEFT")
    settingsConnText:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -8)

    local autoCard = CreateFrame("Frame", nil, settingsPanel)
    autoCard:SetSize(contentW, 56)
    autoCard:SetPoint("TOPLEFT", settingsConnText, "BOTTOMLEFT", 0, -16)
    makeRoundedBox(autoCard, C.card, C.border, 8, "BACKGROUND")

    local autoTitle = makeText(autoCard, 13, C.fg, "LEFT")
    autoTitle:SetPoint("TOPLEFT", autoCard, "TOPLEFT", 14, -11)
    autoTitle:SetText("Auto-log when entering dungeons & raids")

    local autoDesc = makeText(autoCard, 11, C.muted, "LEFT")
    autoDesc:SetPoint("TOPLEFT", autoTitle, "BOTTOMLEFT", 0, -4)
    autoDesc:SetText("Starts combat logging automatically on 5-man dungeon and raid entry.")

    settingsAutoToggle = createToggle(autoCard, function(on)
        setAutoLogInstances(on, true)
    end)
    settingsAutoToggle:SetPoint("RIGHT", autoCard, "RIGHT", -14, 0)

    local announceCard = CreateFrame("Frame", nil, settingsPanel)
    announceCard:SetSize(contentW, 56)
    announceCard:SetPoint("TOPLEFT", autoCard, "BOTTOMLEFT", 0, -10)
    makeRoundedBox(announceCard, C.card, C.border, 8, "BACKGROUND")

    local announceTitle = makeText(announceCard, 13, C.fg, "LEFT")
    announceTitle:SetPoint("TOPLEFT", announceCard, "TOPLEFT", 14, -11)
    announceTitle:SetText("Announce logging in chat")

    local announceDesc = makeText(announceCard, 11, C.muted, "LEFT")
    announceDesc:SetPoint("TOPLEFT", announceTitle, "BOTTOMLEFT", 0, -4)
    announceDesc:SetText("Prints a chat notice when combat logging starts or stops.")

    settingsAnnounceToggle = createToggle(announceCard, function(on)
        setAnnounceChat(on, true)
    end)
    settingsAnnounceToggle:SetPoint("RIGHT", announceCard, "RIGHT", -14, 0)

    local visLabel = makeText(settingsPanel, 10, C.muted, "LEFT")
    visLabel:SetPoint("TOPLEFT", announceCard, "BOTTOMLEFT", 0, -16)
    visLabel:SetText("DEFAULT REPORT VISIBILITY")

    local segTrack = CreateFrame("Frame", nil, settingsPanel)
    segTrack:SetSize(contentW, 34)
    segTrack:SetPoint("TOPLEFT", visLabel, "BOTTOMLEFT", 0, -6)
    makeRoundedBox(segTrack, C.nav, C.border, 7, "BACKGROUND")

    local segW = math.floor((contentW - 8) / #VISIBILITIES)
    for i, v in ipairs(VISIBILITIES) do
        local sb = CreateFrame("Button", nil, segTrack)
        sb:SetSize(segW, 26)
        sb:SetPoint("LEFT", segTrack, "LEFT", 4 + (i - 1) * segW, 0)
        local sfill = makeRoundedSlice(sb, 5, C.raised, "BACKGROUND", 2, 0)
        sfill:SetShown(false)

        local lbl = makeText(sb, 12, C.muted, "CENTER")
        lbl:SetPoint("CENTER", 0, 0)
        lbl:SetText(v.label)

        sb:SetScript("OnEnter", function()
            if CheckTheLogsDB.visibility ~= v.key then
                sfill:SetColor(C.card)
                sfill:SetShown(true)
                lbl:SetTextColor(rgb(C.fg))
            end
        end)
        sb:SetScript("OnLeave", function()
            refreshUI()
        end)
        sb:SetScript("OnClick", function()
            playClick()
            CheckTheLogsDB.visibility = v.key
            refreshUI()
        end)
        settingsVisButtons[i] = { key = v.key, btn = sb, fill = sfill, label = lbl }
    end

    settingsVisHint = makeText(settingsPanel, 11, C.subtle, "LEFT")
    settingsVisHint:SetPoint("TOPLEFT", segTrack, "BOTTOMLEFT", 0, -6)
    settingsVisHint:SetWidth(contentW)

    local openPanelBtn = createButton(settingsPanel, "Open CheckTheLogs Panel", "secondary", 190, 32, function()
        openPanel(false, true)
    end)
    openPanelBtn:SetPoint("TOPLEFT", settingsVisHint, "BOTTOMLEFT", 0, -18)

    local cmdHint = makeText(settingsPanel, 11, C.subtle, "LEFT")
    cmdHint:SetPoint("LEFT", openPanelBtn, "RIGHT", 12, 0)
    cmdHint:SetText("Slash commands: /ctl   /ctl autolog [on|off]   /ctl settings")

    settingsPanel.autoLogToggle = settingsAutoToggle
    settingsPanel.announceToggle = settingsAnnounceToggle
    settingsPanel.visButtons = settingsVisButtons
    settingsPanel:SetScript("OnShow", refreshUI)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        settingsCategory = Settings.RegisterCanvasLayoutCategory(settingsPanel, "CheckTheLogs")
        Settings.RegisterAddOnCategory(settingsCategory)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(settingsPanel)
    end
end

local function openSettingsPage()
    if InCombatLockdown and InCombatLockdown() then
        printMsg("Cannot open WoW Settings while in combat — use /ctl or wait until combat ends.")
        return
    end
    if Settings and Settings.OpenToCategory and settingsCategory then
        local id = settingsCategory.GetID and settingsCategory:GetID() or settingsCategory.ID or settingsCategory
        Settings.OpenToCategory(id)
    elseif InterfaceOptionsFrame_OpenToCategory and settingsPanel then
        InterfaceOptionsFrame_OpenToCategory(settingsPanel)
        InterfaceOptionsFrame_OpenToCategory(settingsPanel)
    else
        openPanel(false, true)
    end
end

---------------------------------------------------------------------------
-- Bag & Weapon Temp Enchant Snapshots (+ PARTY/RAID Addon Comms)
---------------------------------------------------------------------------
local SNAP_PREFIX = "CTL_SNAP"
local MAX_SAVED_SNAPSHOTS = 80
local pendingSnapParts = {}

local function registerSnapPrefix()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, SNAP_PREFIX)
    elseif RegisterAddonMessagePrefix then
        pcall(RegisterAddonMessagePrefix, SNAP_PREFIX)
    end
end

local function sendSnapMessage(payload, channel)
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        pcall(C_ChatInfo.SendAddonMessage, SNAP_PREFIX, payload, channel)
    elseif SendAddonMessage then
        pcall(SendAddonMessage, SNAP_PREFIX, payload, channel)
    end
end

local function scanPlayerBags()
    local counts = {}
    local maxBag = NUM_BAG_SLOTS or 4
    for bag = 0, maxBag do
        local slots = 0
        if C_Container and C_Container.GetContainerNumSlots then
            slots = C_Container.GetContainerNumSlots(bag) or 0
        elseif GetContainerNumSlots then
            slots = GetContainerNumSlots(bag) or 0
        end
        for slot = 1, slots do
            local itemID, stackCount
            if C_Container and C_Container.GetContainerItemInfo then
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info then
                    itemID = info.itemID
                    stackCount = info.stackCount
                end
            elseif GetContainerItemInfo then
                local _, cnt, _, _, _, _, _, _, _, id = GetContainerItemInfo(bag, slot)
                itemID = id or (GetContainerItemID and GetContainerItemID(bag, slot))
                stackCount = cnt
            end
            if itemID and itemID > 0 then
                counts[itemID] = (counts[itemID] or 0) + (stackCount and stackCount > 0 and stackCount or 1)
            end
        end
    end

    local ids = {}
    for id in pairs(counts) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    local parts = {}
    for _, id in ipairs(ids) do
        parts[#parts + 1] = tostring(id) .. ":" .. tostring(counts[id])
    end
    return table.concat(parts, ";")
end

local function scanWeaponEnchants()
    if not GetWeaponEnchantInfo then return "0:0,0:0" end
    local hasMH, mhExp, _, mhID, hasOH, ohExp, _, ohID = GetWeaponEnchantInfo()
    local mh = (hasMH and mhID and mhID > 0) and (tostring(mhID) .. ":" .. tostring(math.max(0, math.floor(mhExp or 0)))) or "0:0"
    local oh = (hasOH and ohID and ohID > 0) and (tostring(ohID) .. ":" .. tostring(math.max(0, math.floor(ohExp or 0)))) or "0:0"
    return mh .. "," .. oh
end

local function trimSnapshots()
    local keys = {}
    for k in pairs(CheckTheLogsDB.snapshots) do
        keys[#keys + 1] = k
    end
    if #keys <= MAX_SAVED_SNAPSHOTS then return end
    table.sort(keys)
    local drop = #keys - MAX_SAVED_SNAPSHOTS
    for i = 1, drop do
        CheckTheLogsDB.snapshots[keys[i]] = nil
    end
end

local function storeSnapshot(encounterID, phase, guid, playerName, enchStr, itemsStr)
    ensureDB()
    local ts = time and time() or 0
    local code = (CheckTheLogsDB.session and type(CheckTheLogsDB.session.code) == "string") and CheckTheLogsDB.session.code or ""
    local cleanName = (playerName or ""):gsub("[|\r\n]", "")
    local cleanGuid = (guid or ""):gsub("[|\r\n]", "")
    local key = string.format("%d|%d|%s|%s", ts, tonumber(encounterID) or 0, phase, cleanGuid ~= "" and cleanGuid or cleanName)
    CheckTheLogsDB.snapshots[key] = string.format("%s|%s|%s|%s", code, cleanName, enchStr or "0:0,0:0", itemsStr or "")
    trimSnapshots()
end

local function broadcastSnapshot(encounterID, phase, guid, enchStr, itemsStr)
    local channel
    if IsInRaid and IsInRaid() then
        channel = "RAID"
    elseif IsInGroup and IsInGroup() then
        channel = "PARTY"
    else
        return
    end

    local headerBase = string.format("v1|%d|%s|%s|%s|", tonumber(encounterID) or 0, phase, guid or "", enchStr or "0:0,0:0")
    local maxBody = math.max(40, 235 - #headerBase - 8)
    local chunks = {}
    if itemsStr == "" then
        chunks[1] = ""
    else
        local cur = ""
        for entry in itemsStr:gmatch("[^;]+") do
            local nextVal = cur == "" and entry or (cur .. ";" .. entry)
            if #nextVal > maxBody and cur ~= "" then
                chunks[#chunks + 1] = cur
                cur = entry
            else
                cur = nextVal
            end
        end
        if cur ~= "" then chunks[#chunks + 1] = cur end
    end

    local total = #chunks
    for i = 1, total do
        local msg = string.format("v1|%d|%s|%d/%d|%s|%s|%s",
            tonumber(encounterID) or 0, phase, i, total, guid or "", enchStr or "0:0,0:0", chunks[i])
        sendSnapMessage(msg, channel)
    end
end

local function captureEncounterSnapshot(encounterID, phase)
    local guid = (UnitGUID and UnitGUID("player")) or ""
    local name = (UnitName and UnitName("player")) or ""
    local itemsStr = scanPlayerBags()
    local enchStr = scanWeaponEnchants()

    -- Always broadcast in party/raid so a teammate logging with CheckTheLogs receives our consumes.
    broadcastSnapshot(encounterID, phase, guid, enchStr, itemsStr)

    -- Store locally when connected and logging combat.
    if isConnected() and LoggingCombat and LoggingCombat() then
        storeSnapshot(encounterID, phase, guid, name, enchStr, itemsStr)
    end
end

local function findGroupUnitGUID(senderShort)
    if not senderShort or senderShort == "" then return nil end
    if IsInRaid and IsInRaid() then
        local n = (GetNumGroupMembers and GetNumGroupMembers()) or 40
        for i = 1, n do
            local unit = "raid" .. i
            local uName = UnitName and UnitName(unit)
            if uName == senderShort then
                return UnitGUID and UnitGUID(unit) or nil
            end
        end
    elseif IsInGroup and IsInGroup() then
        for i = 1, 4 do
            local unit = "party" .. i
            local uName = UnitName and UnitName(unit)
            if uName == senderShort then
                return UnitGUID and UnitGUID(unit) or nil
            end
        end
    end
    return nil
end

local function handleSnapAddonMessage(text, channel, sender)
    if channel ~= "RAID" and channel ~= "PARTY" then return end
    if not (isConnected() and LoggingCombat and LoggingCombat()) then return end
    local myName = UnitName and UnitName("player") or ""
    local senderShort = (sender or ""):match("^([^%-]+)") or sender or ""
    if senderShort == "" or senderShort == myName then return end

    -- Bind GUID from the live party/raid roster rather than trusting the sender's payload.
    local verifiedGuid = findGroupUnitGUID(senderShort)
    if not verifiedGuid or verifiedGuid == "" then return end

    local ver, encStr, phase, partStr, _, enchStr, body = text:match("^([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]*)|([^|]*)|(.*)$")
    if ver ~= "v1" or (phase ~= "pull" and phase ~= "end") then return end
    local part, total = partStr:match("^(%d+)/(%d+)$")
    part, total = tonumber(part), tonumber(total)
    if not part or not total or part < 1 or total < 1 or part > total or total > 20 then return end

    local encID = tonumber(encStr) or 0
    if total == 1 then
        storeSnapshot(encID, phase, verifiedGuid, senderShort, enchStr, body)
        return
    end

    local aggKey = senderShort .. "|" .. tostring(encID) .. "|" .. phase
    local rec = pendingSnapParts[aggKey]
    if not rec or rec.total ~= total then
        rec = { total = total, count = 0, parts = {}, guid = verifiedGuid, ench = enchStr }
        pendingSnapParts[aggKey] = rec
    end
    if not rec.parts[part] then
        rec.parts[part] = body
        rec.count = rec.count + 1
    end
    if rec.count >= rec.total then
        local merged = {}
        for i = 1, rec.total do
            if rec.parts[i] and rec.parts[i] ~= "" then
                merged[#merged + 1] = rec.parts[i]
            end
        end
        pendingSnapParts[aggKey] = nil
        storeSnapshot(encID, phase, rec.guid, senderShort, rec.ench, table.concat(merged, ";"))
    end
end

---------------------------------------------------------------------------
-- Events & Slash Commands
---------------------------------------------------------------------------
local ACTIVE_SESSION_MAX_AGE = 6 * 3600

local function isSessionFresh(sess)
    if type(sess) ~= "table" or sess.action ~= "start" then return false end
    local now = time and time() or 0
    if now > 0 then
        if type(sess.timestamp) ~= "number" or sess.timestamp <= 0 or (now - sess.timestamp) > ACTIVE_SESSION_MAX_AGE then
            return false
        end
    end
    return true
end

local function markSessionStopped(sess)
    sess.action = "stop"
    sess.resumeAfterReload = false
    sess.stoppedAt = time and time() or 0
end

local function isActiveSessionForInstance(sess, instName, instID)
    if not isSessionFresh(sess) then return false end
    local player = UnitName and UnitName("player") or ""
    if type(sess.character) == "string" and sess.character ~= "" and player ~= "" and sess.character ~= player then
        return false
    end
    local realm = GetRealmName and GetRealmName() or ""
    if type(sess.realm) == "string" and sess.realm ~= "" and realm ~= "" and sess.realm ~= realm then
        return false
    end
    if instID and instID ~= 0 and type(sess.instanceID) == "number" and sess.instanceID ~= 0 then
        return sess.instanceID == instID
    end
    return instName ~= "" and type(sess.zone) == "string" and sess.zone == instName
end

local lastInInstance = false
local lastInstanceKey = nil
local lastInstanceName = ""

local function updateInstancePresence(isEnteringWorld, isReloadingUi, isInitialLogin)
    ensureDB()
    local sess = CheckTheLogsDB.session
    local resumed = false
    if isEnteringWorld and isConnected() and sess and sess.resumeAfterReload then
        sess.resumeAfterReload = false
        resumed = true
        enableCombatLogging()
        local liveURL = (sess.code and sess.code ~= "") and reportURLFor(sess.code) or ""
        printLoggingState(true, liveURL)
    end

    local inInst, instName, instID = getInstanceState()
    if not resumed and type(sess) == "table" and sess.action == "start" and not sess.resumeAfterReload then
        local active = LoggingCombat and LoggingCombat() or false
        if not active and (not isSessionFresh(sess) or (not inInst and isInitialLogin)) then
            markSessionStopped(sess)
        end
    end

    if not inInst then
        local wasInInstance = lastInInstance
        lastInInstance = false
        lastInstanceKey = nil
        lastInstanceName = ""

        if pillFrame then
            stopSlideIn(pillFrame)
            pillFrame:Hide()
        end

        if mainFrame and (wasInInstance or isEnteringWorld) then
            stopSlideIn(mainFrame)
            mainFrame:Hide()
        end
        refreshUI()
        setPulsing(pillDotPulse, pillDot, false)
        if mainFrame and not mainFrame:IsShown() then
            setPulsing(statusChipPulse, statusChipDot, false)
        end
        return
    end

    -- If the player wiped, released spirit to the graveyard, and ran back into
    -- the same instance, restore combat logging & keep the active session intact
    -- instead of losing state or popping up the Start dialog again.
    if not resumed and isConnected() and isActiveSessionForInstance(sess, instName, instID) then
        if not (LoggingCombat and LoggingCombat()) then
            enableCombatLogging()
            printLoggingState(true)
        end
        sess.timestamp = time and time() or sess.timestamp
        resumed = true
    end

    if instName ~= "" then
        if sess and isOwnLoggingActive() then
            if not resumed or type(sess.title) ~= "string" or sess.title == "" or sess.title == "Live Run" then
                sess.zone = instName
                sess.title = instName
            else
                sess.zone = instName
            end
            if instID and instID ~= 0 then
                sess.instanceID = instID
            end
        end
        if nameField and not nameField._focused and (instName ~= lastInstanceName or trim(nameField:GetText()) == "") then
            nameField:SetText(instName)
        end
        lastInstanceName = instName
    end

    local instanceKey = (instID and instID ~= 0) and tostring(instID) or instName
    local enteredInstance = (not lastInInstance) or (instanceKey ~= "" and lastInstanceKey ~= nil and instanceKey ~= lastInstanceKey)
    lastInInstance = true
    if instanceKey ~= "" then lastInstanceKey = instanceKey end

    if (isEnteringWorld or enteredInstance) and not resumed and isConnected() and CheckTheLogsDB.autoLogInstances then
        if not (LoggingCombat and LoggingCombat()) or not isActiveSessionForInstance(sess, instName, instID) then
            startSession(instName ~= "" and instName or defaultTitle(), CheckTheLogsDB.visibility, false)
        end
    end

    refreshUI()

    if isReloadingUi then
        if pillFrame then
            stopSlideIn(pillFrame)
            pillFrame:Show()
        end
    elseif enteredInstance then
        if pillFrame then
            playSlideIn(pillFrame)
        end
        if not resumed and not isOwnLoggingActive() then
            openPanel(true, false)
        end
    elseif pillFrame and not pillFrame:IsShown() then
        stopSlideIn(pillFrame)
        pillFrame:Show()
    end
end

local evt = CreateFrame("Frame")
evt:RegisterEvent("ADDON_LOADED")
evt:RegisterEvent("PLAYER_ENTERING_WORLD")
evt:RegisterEvent("PLAYER_LOGOUT")
evt:RegisterEvent("ZONE_CHANGED_NEW_AREA")
evt:RegisterEvent("ENCOUNTER_START")
evt:RegisterEvent("ENCOUNTER_END")
evt:RegisterEvent("CHAT_MSG_ADDON")
evt:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        ensureDB()
        registerSnapPrefix()
        buildUI()
        buildSettingsPage()
        refreshUI()
    elseif event == "PLAYER_ENTERING_WORLD" then
        updateInstancePresence(true, arg2 and true or false, arg1 and true or false)
    elseif event == "PLAYER_LOGOUT" then
        ensureDB()
        local sess = CheckTheLogsDB.session
        if type(sess) == "table" and sess.action == "start" and not sess.resumeAfterReload then
            local inInst = getInstanceState()
            local active = LoggingCombat and LoggingCombat() or false
            if (not inInst) or (not active) or (not isSessionFresh(sess)) then
                markSessionStopped(sess)
            end
        end
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        updateInstancePresence(false, false, false)
    elseif event == "ENCOUNTER_START" then
        captureEncounterSnapshot(arg1, "pull")
    elseif event == "ENCOUNTER_END" then
        captureEncounterSnapshot(arg1, "end")
    elseif event == "CHAT_MSG_ADDON" and arg1 == SNAP_PREFIX then
        handleSnapAddonMessage(arg2, arg3, arg4)
    end
end)

SLASH_CHECKTHELOGS1 = "/ctl"
SLASH_CHECKTHELOGS2 = "/checkthelogs"
SlashCmdList["CHECKTHELOGS"] = function(msg)
    ensureDB()
    local cmd, rest = trim(msg):match("^(%S+)%s*(.*)$")
    cmd = cmd and cmd:lower() or ""

    if cmd == "start" then
        startSession(rest, CheckTheLogsDB.visibility, true)
    elseif cmd == "quick" then
        startSession(rest, CheckTheLogsDB.visibility, false)
    elseif cmd == "stop" then
        stopSession(false)
    elseif cmd == "autolog" then
        local arg = trim(rest):lower()
        if arg == "on" or arg == "true" or arg == "1" then
            setAutoLogInstances(true, true)
        elseif arg == "off" or arg == "false" or arg == "0" then
            setAutoLogInstances(false, true)
        else
            setAutoLogInstances(not CheckTheLogsDB.autoLogInstances, true)
        end
    elseif cmd == "settings" or cmd == "options" then
        openSettingsPage()
    elseif cmd == "help" then
        printMsg("Commands: /ctl (toggle panel), /ctl start [name], /ctl quick [name], /ctl stop, /ctl autolog [on|off], /ctl settings")
    else
        togglePanel()
    end
end
