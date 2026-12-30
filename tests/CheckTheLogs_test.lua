-- Behavioral tests for addon/CheckTheLogs/CheckTheLogs.lua (runs under LuaJIT / Lua 5.1).

local frames = {}
local namedFrames = {}
local eventFrame = nil
local combatLogging = false
local reloadCount = 0
local envState = {
    inInstance = false,
    instanceType = "none",
    instanceName = "",
    instanceID = 0,
    realZone = "Stormwind City",
}

UIParent = { _name = "UIParent" }
UISpecialFrames = {}
SlashCmdList = {}
local chatMessages = {}
local registeredCategories = {}
local openedCategoryID = nil
Settings = {
    RegisterCanvasLayoutCategory = function(frame, name)
        local cat = {
            _frame = frame,
            _name = name,
            ID = "cat:" .. tostring(name),
        }
        function cat:GetID() return self.ID end
        return cat
    end,
    RegisterAddOnCategory = function(cat)
        table.insert(registeredCategories, cat)
    end,
    OpenToCategory = function(id)
        openedCategoryID = id
    end,
}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) table.insert(chatMessages, msg) end }
GameTooltip = {
    SetOwner = function() end,
    AddLine = function() end,
    Show = function() end,
    Hide = function() end,
}

function tinsert(t, v) table.insert(t, v) end
function time() return 1766800000 end
function GetTime() return 100 end
function UnitName() return "Tester" end
function UnitGUID() return "Player-1-0001" end
function GetRealmName() return "TestRealm" end
function InCombatLockdown() return false end
function IsInInstance() return envState.inInstance, envState.instanceType end
function GetInstanceInfo()
    return envState.instanceName, envState.instanceType, 1, "Normal", 5, 0, false, envState.instanceID
end
function GetRealZoneText() return envState.realZone end
function GetZoneText() return envState.realZone end
function LoggingCombat(val)
    if val ~= nil then combatLogging = val and true or false end
    return combatLogging
end
function ReloadUI() reloadCount = reloadCount + 1 end
function SetCVar() end

local function newAnimGroup(owner)
    local ag = {
        _owner = owner,
        _playing = false,
        _playCount = 0,
        _stopCount = 0,
        _anims = {},
        _scripts = {},
    }
    function ag:SetLooping(v) self._looping = v end
    function ag:SetToFinalAlpha(v) self._toFinalAlpha = v end
    function ag:CreateAnimation(kind)
        local a = { _kind = kind }
        function a:SetOrder(v) self._order = v end
        function a:SetFromAlpha(v) self._fromAlpha = v end
        function a:SetToAlpha(v) self._toAlpha = v end
        function a:SetDuration(v) self._duration = v end
        function a:SetSmoothing(v) self._smoothing = v end
        function a:SetStartDelay(v) self._startDelay = v end
        function a:SetOffset(x, y) self._ox, self._oy = x, y end
        table.insert(self._anims, a)
        return a
    end
    function ag:SetScript(name, fn) self._scripts[name] = fn end
    function ag:IsPlaying() return self._playing end
    function ag:Play()
        self._playing = true
        self._playCount = self._playCount + 1
    end
    function ag:Stop()
        if not self._playing then return end
        self._playing = false
        self._stopCount = self._stopCount + 1
        if self._scripts.OnStop then self._scripts.OnStop(self) end
    end
    function ag:Finish()
        if not self._playing then return end
        self._playing = false
        if self._scripts.OnFinished then self._scripts.OnFinished(self) end
    end
    return ag
end

local function newRegion(kind)
    local r = {
        _kind = kind,
        _shown = true,
        _alpha = 1,
        _text = "",
        _points = {},
        _scripts = {},
    }
    function r:SetPoint(p, rel, rp, x, y)
        if type(rel) == "number" then
            x, y, rel, rp = rel, rp, nil, p
        end
        self._points[1] = { p, rel or UIParent, rp or p, x or 0, y or 0 }
    end
    function r:GetPoint(idx)
        local pt = self._points[idx or 1]
        if not pt then return nil end
        return pt[1], pt[2], pt[3], pt[4], pt[5]
    end
    function r:ClearAllPoints() self._points = {} end
    function r:SetAllPoints() end
    function r:SetSize(w, h) self._w, self._h = w, h end
    function r:SetWidth(w) self._w = w end
    function r:SetHeight(h) self._h = h end
    function r:SetAlpha(a) self._alpha = a end
    function r:GetAlpha() return self._alpha end
    function r:SetTexture() end
    function r:SetTexCoord() end
    function r:SetVertexColor() end
    function r:SetColorTexture() end
    function r:SetFont() end
    function r:SetTextColor() end
    function r:SetJustifyH() end
    function r:SetShadowOffset() end
    function r:SetText(t) self._text = t or "" end
    function r:GetText() return self._text end
    function r:GetStringWidth() return #self._text * 6 end
    function r:Show() self._shown = true end
    function r:Hide()
        local wasShown = self._shown
        self._shown = false
        if wasShown and self._scripts.OnHide then self._scripts.OnHide(self) end
    end
    function r:IsShown() return self._shown end
    function r:CreateAnimationGroup() return newAnimGroup(self) end
    function r:SetScript(name, fn) self._scripts[name] = fn end
    function r:HookScript(name, fn)
        local prev = self._scripts[name]
        if prev then
            self._scripts[name] = function(...) prev(...); fn(...) end
        else
            self._scripts[name] = fn
        end
    end
    return r
end

function CreateFrame(kind, name, parent)
    local f = newRegion(kind)
    f._name = name
    f._parent = parent
    f._events = {}
    f._focused = false
    f._fontStrings = {}
    f._editBoxes = {}
    function f:SetFrameStrata() end
    function f:SetMovable() end
    function f:EnableMouse() end
    function f:RegisterForDrag() end
    function f:RegisterForClicks() end
    function f:StartMoving() end
    function f:StopMovingOrSizing() end
    function f:SetAutoFocus() end
    function f:SetMaxLetters() end
    function f:SetFocus()
        self._focused = true
        if self._scripts.OnEditFocusGained then self._scripts.OnEditFocusGained(self) end
    end
    function f:ClearFocus()
        self._focused = false
        if self._scripts.OnEditFocusLost then self._scripts.OnEditFocusLost(self) end
    end
    function f:HighlightText() end
    function f:CreateTexture() return newRegion("Texture") end
    function f:CreateFontString()
        local fs = newRegion("FontString")
        table.insert(self._fontStrings, fs)
        return fs
    end
    function f:RegisterEvent(ev)
        self._events[ev] = true
        eventFrame = self
    end
    if kind == "EditBox" and parent then
        table.insert(parent._editBoxes, f)
    end
    table.insert(frames, f)
    if name then namedFrames[name] = f end
    return f
end

local function fireEvent(ev, ...)
    assert(eventFrame and eventFrame._events[ev], "event not registered: " .. ev)
    eventFrame._scripts.OnEvent(eventFrame, ev, ...)
end

local function assertEq(got, want, label)
    if got ~= want then
        error(string.format("%s: got %q, want %q", label, tostring(got), tostring(want)), 2)
    end
end

-- Load addon auth + main file.
CheckTheLogsAuth = { connected = true, account = "tester" }
local chunk, err = loadfile("CheckTheLogs/CheckTheLogs.lua")
assert(chunk, err)
chunk("CheckTheLogs")

fireEvent("ADDON_LOADED", "CheckTheLogs")
local pill = assert(namedFrames["CheckTheLogsPill"], "pill frame created")
local dialog = assert(namedFrames["CheckTheLogsFrame"], "main dialog created")
local pillText = pill._fontStrings[1]

-- Find the report name EditBox (the one whose parent wrap is inside loggerBody, 2nd EditBox created).
local editBoxes = {}
for _, f in ipairs(frames) do
    if f._kind == "EditBox" then table.insert(editBoxes, f) end
end
local nameEdit = assert(editBoxes[2], "report name EditBox")

-- 1. Open world login: both pill and dialog remain hidden.
assertEq(pill:IsShown(), false, "pill hidden on ADDON_LOADED")
assertEq(dialog:IsShown(), false, "dialog hidden on ADDON_LOADED")
fireEvent("PLAYER_ENTERING_WORLD", true, false)
assertEq(pill:IsShown(), false, "pill stays hidden in open world")
assertEq(dialog:IsShown(), false, "dialog stays hidden in open world")

-- 2. PvP / Arena instances stay hidden too.
envState = { inInstance = true, instanceType = "pvp", instanceName = "Warsong Gulch", instanceID = 489, realZone = "Warsong Gulch" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(pill:IsShown(), false, "pill hidden in BG")
assertEq(dialog:IsShown(), false, "dialog hidden in BG")

-- 3. Entering a 5-man dungeon animates in pill + dialog, names both after the instance, without stealing focus.
envState = { inInstance = true, instanceType = "party", instanceName = "Dire Maul", instanceID = 429, realZone = "Dire Maul" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(pill:IsShown(), true, "pill shown on dungeon entry")
assertEq(dialog:IsShown(), true, "dialog presented on dungeon entry")
assertEq(pill._slideAnim._playCount, 1, "pill animated in once")
assertEq(dialog._slideAnim._playCount, 1, "dialog animated in once")
assertEq(pillText:GetText(), "Dire Maul", "idle pill reflects instance name")
assertEq(nameEdit:GetText(), "Dire Maul", "report name reflects instance name without timestamp")
assertEq(nameEdit._focused, false, "auto-present does not steal keyboard focus")

-- Finishing slide-in restores exact resting anchors and alpha 1.
local _, _, _, _, pillOffsetY = pill:GetPoint(1)
assertEq(pillOffsetY, 0, "pill shifted +18 from -18 during slide-in")
pill._slideAnim:Finish()
local _, _, _, _, pillRestY = pill:GetPoint(1)
assertEq(pillRestY, -18, "pill anchor restored after slide-in")
assertEq(pill:GetAlpha(), 1, "pill alpha restored")

-- Dismissing dialog mid-animation stops slide-in and restores resting anchor (no drift).
dialog:Hide()
local _, _, _, _, dialogRestY = dialog:GetPoint(1)
assertEq(dialogRestY, 0, "dialog anchor restored on mid-animation Hide")
assertEq(dialog:GetAlpha(), 1, "dialog alpha restored on mid-animation Hide")

-- 4. Duplicate ZONE_CHANGED_NEW_AREA inside same instance does NOT re-animate or re-pop closed dialog.
fireEvent("ZONE_CHANGED_NEW_AREA")
assertEq(pill._slideAnim._playCount, 1, "no duplicate pill animation on ZONE_CHANGED_NEW_AREA")
assertEq(dialog:IsShown(), false, "closed dialog stays closed in same instance")

-- 5. /reload inside instance shows pill without popping dialog.
fireEvent("PLAYER_ENTERING_WORLD", false, true)
assertEq(pill:IsShown(), true, "pill shown after /reload in instance")
assertEq(dialog:IsShown(), false, "dialog does not pop on /reload")
assertEq(pill._slideAnim._playCount, 1, "reload does not re-trigger entrance animation")

-- 6. Start live logging in Dire Maul, then move directly to Molten Core: name updates to Molten Core & pill re-animates.
SlashCmdList["CHECKTHELOGS"]("quick")
assertEq(LoggingCombat(), true, "quick start enabled combat logging")
assertEq(pillText:GetText(), "|cff56d364LIVE|r  Dire Maul", "live pill shows Dire Maul")

envState = { inInstance = true, instanceType = "raid", instanceName = "Molten Core", instanceID = 409, realZone = "Molten Core" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(pill._slideAnim._playCount, 2, "pill animates in when entering a different instance")
assertEq(dialog:IsShown(), false, "dialog skips auto-pop when already live logging")
assertEq(pillText:GetText(), "|cff56d364LIVE|r  Molten Core", "live pill updates to new instance name")
assertEq(CheckTheLogsDB.session.title, "Molten Core", "session title updates to new instance")
assertEq(nameEdit:GetText(), "Molten Core", "report name input updates to new instance")
pill._slideAnim:Finish()

-- 7. Leaving instance to open world hides both pill and dialog.
SlashCmdList["CHECKTHELOGS"]("")
assertEq(dialog:IsShown(), true, "/ctl opens dialog")
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Searing Gorge" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(pill:IsShown(), false, "pill hides when returning to open world")
assertEq(dialog:IsShown(), false, "dialog hides when returning to open world")

-- 8. Manual /ctl still works in open world while pill stays hidden.
SlashCmdList["CHECKTHELOGS"]("")
assertEq(dialog:IsShown(), true, "manual /ctl works in open world")
assertEq(pill:IsShown(), false, "pill stays hidden in open world after /ctl")
dialog:Hide()

-- 9. Auto-log on instance entry starts logging, animates pill with LIVE <Instance>, and does not pop dialog.
LoggingCombat(false)
CheckTheLogsDB.autoLogInstances = true
envState = { inInstance = true, instanceType = "raid", instanceName = "Karazhan", instanceID = 532, realZone = "Karazhan" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(LoggingCombat(), true, "auto-log started combat logging on Karazhan entry")
assertEq(pill:IsShown(), true, "pill shown in Karazhan")
assertEq(pill._slideAnim._playCount, 3, "pill animated in on Karazhan entry")
assertEq(dialog:IsShown(), false, "dialog skipped when auto-log started logging")
assertEq(pillText:GetText(), "|cff56d364LIVE|r  Karazhan", "pill shows LIVE Karazhan")

-- 10. Desktop CheckTheLogsAuth.autoLog = true syncs autoLogInstances and enables LoggingCombat on ZONE_CHANGED_NEW_AREA.
LoggingCombat(false)
chatMessages = {}
CheckTheLogsDB.autoLogInstances = false
CheckTheLogsDB.desktopAutoLogApplied = false
CheckTheLogsAuth.autoLog = true
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Deadwind Pass" }
fireEvent("ZONE_CHANGED_NEW_AREA")
envState = { inInstance = true, instanceType = "raid", instanceName = "Blackwing Lair", instanceID = 469, realZone = "Blackwing Lair" }
fireEvent("ZONE_CHANGED_NEW_AREA")
assertEq(CheckTheLogsDB.autoLogInstances, true, "CheckTheLogsAuth.autoLog synced into CheckTheLogsDB")
assertEq(LoggingCombat(), true, "desktop-synced autoLog started combat logging on ZONE_CHANGED_NEW_AREA")
assertEq(pillText:GetText(), "|cff56d364LIVE|r  Blackwing Lair", "pill shows LIVE Blackwing Lair")
assertEq(#chatMessages, 1, "auto-log announced logging start once in chat")
assert(chatMessages[1]:find("|TInterface\\AddOns\\CheckTheLogs\\Media\\icon:0|t CheckTheLogs", 1, true), "auto-log chat announcement includes inline icon prefix")
assert(chatMessages[1]:find("Logging state changed to|r |cff56d364ACTIVE|r.", 1, true), "auto-log chat announcement states Logging state changed to ACTIVE.")

-- 11. /ctl autolog off disables instance auto-logging (even with desktop autoLog still true) and announces in chat.
LoggingCombat(false)
chatMessages = {}
SlashCmdList["CHECKTHELOGS"]("autolog off")
assertEq(CheckTheLogsDB.autoLogInstances, false, "/ctl autolog off disables autoLogInstances")
assert(#chatMessages == 1 and chatMessages[1]:find("OFF", 1, true), "/ctl autolog off confirms OFF in chat")
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Silithus" }
fireEvent("ZONE_CHANGED_NEW_AREA")
envState = { inInstance = true, instanceType = "raid", instanceName = "Temple of Ahn'Qiraj", instanceID = 531, realZone = "Temple of Ahn'Qiraj" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(LoggingCombat(), false, "entering instance does not auto-log while autoLogInstances is off")

-- 12. /ctl autolog on re-enables auto-log and /ctl quick announces combat logging started.
chatMessages = {}
SlashCmdList["CHECKTHELOGS"]("autolog on")
assertEq(CheckTheLogsDB.autoLogInstances, true, "/ctl autolog on re-enables autoLogInstances")
assert(#chatMessages == 1 and chatMessages[1]:find("ON", 1, true), "/ctl autolog on confirms ON in chat")

chatMessages = {}
SlashCmdList["CHECKTHELOGS"]("quick")
assertEq(LoggingCombat(), true, "/ctl quick enables combat logging")
assert(#chatMessages == 1
    and chatMessages[1]:find("|TInterface\\AddOns\\CheckTheLogs\\Media\\icon:0|t CheckTheLogs", 1, true)
    and chatMessages[1]:find("Logging state changed to|r |cff56d364ACTIVE|r.", 1, true),
    "/ctl quick announces icon + ACTIVE logging state")

-- 13. Stale Railway /v1/reports/ baseUrl migrates to checkthelogs.app/reports/.
CheckTheLogsDB.baseUrl = "https://server-production-471ca36e.up.railway.app/v1/reports/"
SlashCmdList["CHECKTHELOGS"]("stop")
assertEq(CheckTheLogsDB.baseUrl, "https://checkthelogs.app/reports/", "stale Railway baseUrl migrated to checkthelogs.app/reports/")

-- 14. Blizzard Options -> AddOns -> CheckTheLogs settings page registers, syncs toggles, and opens via /ctl settings.
assertEq(#registeredCategories, 1, "one addon settings category registered")
assertEq(registeredCategories[1]._name, "CheckTheLogs", "settings category named CheckTheLogs")
local settingsPanel = assert(namedFrames["CheckTheLogsSettingsPanel"], "settings panel frame created")
assertEq(registeredCategories[1]._frame, settingsPanel, "settings category binds settings panel")

-- Auto-log toggle in Blizzard Settings syncs DB and main /ctl dialog toggle.
assertEq(settingsPanel.autoLogToggle._on, true, "settings auto-log toggle reflects current ON state")
settingsPanel.autoLogToggle._scripts.OnClick(settingsPanel.autoLogToggle)
assertEq(CheckTheLogsDB.autoLogInstances, false, "clicking settings auto-log toggle updates DB to false")
assertEq(dialog.autoLogToggle._on, false, "main /ctl dialog toggle synced to false")
settingsPanel.autoLogToggle._scripts.OnClick(settingsPanel.autoLogToggle)
assertEq(CheckTheLogsDB.autoLogInstances, true, "clicking settings auto-log toggle updates DB back to true")
assertEq(dialog.autoLogToggle._on, true, "main /ctl dialog toggle synced to true")

-- Chat announcement toggle silences and restores logging start/stop chat messages.
assertEq(settingsPanel.announceToggle._on, true, "chat announcements default ON")
settingsPanel.announceToggle._scripts.OnClick(settingsPanel.announceToggle)
assertEq(CheckTheLogsDB.announceChat, false, "clicking announce toggle disables announceChat")
chatMessages = {}
SlashCmdList["CHECKTHELOGS"]("quick")
assertEq(LoggingCombat(), true, "quick start still enables combat logging when announcements muted")
assertEq(#chatMessages, 0, "no chat notice printed while announceChat is OFF")
settingsPanel.announceToggle._scripts.OnClick(settingsPanel.announceToggle)
assertEq(CheckTheLogsDB.announceChat, true, "clicking announce toggle re-enables announceChat")
chatMessages = {}
SlashCmdList["CHECKTHELOGS"]("stop")
assert(#chatMessages == 1 and chatMessages[1]:find("Logging state changed to|r |cffff9a9cINACTIVE|r.", 1, true), "stop notice prints INACTIVE when announceChat is ON")

-- Default visibility selector on Settings page updates CheckTheLogsDB.visibility.
local publicBtn = settingsPanel.visButtons[3].btn
publicBtn._scripts.OnClick(publicBtn)
assertEq(CheckTheLogsDB.visibility, "public", "settings visibility selector updates CheckTheLogsDB.visibility")

-- /ctl settings opens the registered Blizzard Settings category ID.
openedCategoryID = nil
SlashCmdList["CHECKTHELOGS"]("settings")
assertEq(openedCategoryID, "cat:CheckTheLogs", "/ctl settings opens registered Blizzard Settings category")

-- 15. Wipe + release spirit to graveyard + run back resumes active session (manual mode) without re-prompting.
LoggingCombat(false)
CheckTheLogsDB.autoLogInstances = false
envState = { inInstance = true, instanceType = "raid", instanceName = "Barrow Deeps", instanceID = 3003, realZone = "Barrow Deeps" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
SlashCmdList["CHECKTHELOGS"]("quick Guild Prog Night")
dialog:Hide()
local origId = CheckTheLogsDB.session.id
CheckTheLogsDB.session.code = "PROG1234"
assertEq(LoggingCombat(), true, "manual quick start enabled logging")
assertEq(CheckTheLogsDB.session.instanceID, 3003, "session recorded instanceID")

-- Wipe -> Release Spirit to open-world graveyard, and LoggingCombat drops off outside instance.
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Mount Hyjal" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
LoggingCombat(false)
assertEq(pill:IsShown(), false, "pill hides at open-world graveyard")

-- Run back through the Barrow Deeps portal -> auto-resumes logging, preserves session, does NOT pop Start dialog.
chatMessages = {}
envState = { inInstance = true, instanceType = "raid", instanceName = "Barrow Deeps", instanceID = 3003, realZone = "Barrow Deeps" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(LoggingCombat(), true, "combat logging auto-resumed on run-back to same instance")
assertEq(CheckTheLogsDB.session.id, origId, "session id preserved across wipe run-back")
assertEq(CheckTheLogsDB.session.code, "PROG1234", "session report code preserved across wipe run-back")
assertEq(CheckTheLogsDB.session.title, "Guild Prog Night", "custom run title preserved across wipe run-back")
assertEq(dialog:IsShown(), false, "Start dialog does NOT pop up again after wipe run-back")
assertEq(pill:IsShown(), true, "pill shown again after wipe run-back")
assertEq(pillText:GetText(), "|cff56d364LIVE|r  Guild Prog Night", "pill restores LIVE custom title")
assert(#chatMessages == 1 and chatMessages[1]:find("Logging state changed to|r |cff56d364ACTIVE|r.", 1, true), "prints ACTIVE notice in chat on run-back resume")

-- 16. Auto-log ON + wipe run-back also preserves existing session instead of overwriting it.
CheckTheLogsDB.autoLogInstances = true
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Mount Hyjal" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
LoggingCombat(false)
envState = { inInstance = true, instanceType = "raid", instanceName = "Barrow Deeps", instanceID = 3003, realZone = "Barrow Deeps" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(LoggingCombat(), true, "auto-log run-back re-enabled combat logging")
assertEq(CheckTheLogsDB.session.id, origId, "auto-log run-back preserved original session id")
assertEq(CheckTheLogsDB.session.code, "PROG1234", "auto-log run-back preserved original report code")

-- 17. Explicit /ctl stop does NOT auto-resume on re-entry when autoLogInstances is off.
CheckTheLogsDB.autoLogInstances = false
SlashCmdList["CHECKTHELOGS"]("stop")
dialog:Hide()
assertEq(CheckTheLogsDB.session.action, "stop", "/ctl stop marks session stopped")
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Mount Hyjal" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
envState = { inInstance = true, instanceType = "raid", instanceName = "Barrow Deeps", instanceID = 3003, realZone = "Barrow Deeps" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(LoggingCombat(), false, "stopped session does NOT auto-resume on re-entry")
assertEq(dialog:IsShown(), true, "stopped session prompts normally on fresh entry")

-- 18. Alt character on same account does NOT hijack another character's unstopped session.
dialog:Hide()
CheckTheLogsDB.autoLogInstances = false
CheckTheLogsDB.session = {
    id = "other-char-1",
    code = "MAINCODE",
    action = "start",
    title = "Main's Raid",
    zone = "Barrow Deeps",
    instanceID = 3003,
    character = "OtherCharacter",
    realm = "TestRealm",
    timestamp = time(),
}
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Mount Hyjal" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
envState = { inInstance = true, instanceType = "raid", instanceName = "Barrow Deeps", instanceID = 3003, realZone = "Barrow Deeps" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(LoggingCombat(), false, "alt character must not auto-resume main's unstopped session")
assertEq(dialog:IsShown(), true, "alt character gets normal Start dialog")

-- 19. Legacy/corrupt session missing a valid timestamp does NOT auto-resume indefinitely.
dialog:Hide()
CheckTheLogsDB.session = {
    id = "no-ts-1",
    action = "start",
    title = "Legacy Run",
    zone = "Barrow Deeps",
    instanceID = 3003,
    character = "Tester",
    realm = "TestRealm",
    timestamp = nil,
}
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Mount Hyjal" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
envState = { inInstance = true, instanceType = "raid", instanceName = "Barrow Deeps", instanceID = 3003, realZone = "Barrow Deeps" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(LoggingCombat(), false, "session without valid timestamp must not auto-resume")
assertEq(dialog:IsShown(), true, "session without valid timestamp shows Start dialog")

-- 20. Auto-log still starts a CheckTheLogs session and announces ACTIVE even when
-- another addon (e.g. !ArchonLogger) already flipped LoggingCombat(true) before us,
-- and does not double-announce on subsequent zone events in the same instance.
CheckTheLogsDB.autoLogInstances = true
CheckTheLogsDB.announceChat = true
CheckTheLogsDB.session = { action = "stop", timestamp = time() }
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Tanaris" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
LoggingCombat(true) -- Simulate !ArchonLogger enabling combat logging first
chatMessages = {}
envState = { inInstance = true, instanceType = "party", instanceName = "Zul'Farrak", instanceID = 209, realZone = "Zul'Farrak" }
fireEvent("ZONE_CHANGED_NEW_AREA")
assertEq(CheckTheLogsDB.session.action, "start", "auto-log creates CheckTheLogs session even when LoggingCombat was already true")
assertEq(CheckTheLogsDB.session.zone, "Zul'Farrak", "auto-log records instance zone")
assert(#chatMessages == 1
    and chatMessages[1]:find("|TInterface\\AddOns\\CheckTheLogs\\Media\\icon:0|t CheckTheLogs", 1, true)
    and chatMessages[1]:find("Logging state changed to|r |cff56d364ACTIVE|r.", 1, true),
    "auto-log prints icon + ACTIVE notice even if another logger enabled LoggingCombat first")

chatMessages = {}
fireEvent("ZONE_CHANGED_NEW_AREA")
assertEq(#chatMessages, 0, "subsequent zone event inside the same active instance does not double-announce")

-- 21. PLAYER_LOGOUT outside an instance (e.g. hearthed to Ironforge after raid) marks session stopped
-- before WoW flushes SavedVariables to disk, even if LoggingCombat() was still on.
CheckTheLogsDB.session = {
    id = "hearth-logout-1",
    code = "HYJAL001",
    action = "start",
    title = "Hyjal Summit",
    zone = "Hyjal Summit",
    instanceID = 534,
    character = "Tester",
    realm = "TestRealm",
    timestamp = time(),
    resumeAfterReload = false,
}
LoggingCombat(true)
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Ironforge" }
fireEvent("PLAYER_LOGOUT")
assertEq(CheckTheLogsDB.session.action, "stop", "PLAYER_LOGOUT outside an instance marks session stopped")
assert(type(CheckTheLogsDB.session.stoppedAt) == "number" and CheckTheLogsDB.session.stoppedAt > 0, "PLAYER_LOGOUT records stoppedAt")

-- 22. Intentional /ctl start reload (resumeAfterReload = true) keeps session active across PLAYER_LOGOUT
-- even outside an instance, and resumes LoggingCombat on PLAYER_ENTERING_WORLD.
LoggingCombat(false)
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Ironforge" }
SlashCmdList["CHECKTHELOGS"]("start World Boss Night")
assertEq(CheckTheLogsDB.session.action, "start", "/ctl start sets action=start")
assertEq(CheckTheLogsDB.session.resumeAfterReload, true, "/ctl start sets resumeAfterReload=true")
fireEvent("PLAYER_LOGOUT")
assertEq(CheckTheLogsDB.session.action, "start", "PLAYER_LOGOUT preserves action=start when resumeAfterReload=true")
fireEvent("PLAYER_ENTERING_WORLD", false, true)
assertEq(LoggingCombat(), true, "PLAYER_ENTERING_WORLD resumes combat logging after /ctl start reload")
assertEq(CheckTheLogsDB.session.resumeAfterReload, false, "resumeAfterReload clears after reload completes")

-- 23. Mid-raid /reload (inside instance + LoggingCombat active + fresh session) preserves session across PLAYER_LOGOUT.
CheckTheLogsDB.session = {
    id = "mid-raid-reload-1",
    code = "HYJAL002",
    action = "start",
    title = "Hyjal Summit",
    zone = "Hyjal Summit",
    instanceID = 534,
    character = "Tester",
    realm = "TestRealm",
    timestamp = time(),
    resumeAfterReload = false,
}
LoggingCombat(true)
envState = { inInstance = true, instanceType = "raid", instanceName = "Hyjal Summit", instanceID = 534, realZone = "Hyjal Summit" }
fireEvent("PLAYER_LOGOUT")
assertEq(CheckTheLogsDB.session.action, "start", "mid-raid /reload inside instance with active logging keeps action=start")

-- 24. Fresh login outside an instance (e.g. after crash/unstopped raid) scrubs leftover start session in memory.
LoggingCombat(false)
CheckTheLogsDB.session = {
    id = "crash-leftover-1",
    code = "HYJAL003",
    action = "start",
    title = "Hyjal Summit",
    zone = "Hyjal Summit",
    instanceID = 534,
    character = "Tester",
    realm = "TestRealm",
    timestamp = time() - 60,
    resumeAfterReload = false,
}
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Ironforge" }
fireEvent("PLAYER_ENTERING_WORLD", true, false)
assertEq(CheckTheLogsDB.session.action, "stop", "fresh login outside an instance scrubs unstopped session")

-- 25. Expired session (> 6h old) scrubs to stop even on non-initial zone events, while a fresh
-- wipe run-back (isInitialLogin = false) with LoggingCombat already off still preserves action=start.
LoggingCombat(false)
CheckTheLogsDB.session = {
    id = "expired-3d-1",
    action = "start",
    title = "Hyjal Summit",
    zone = "Hyjal Summit",
    instanceID = 534,
    character = "Tester",
    realm = "TestRealm",
    timestamp = time() - (7 * 3600),
    resumeAfterReload = false,
}
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Ironforge" }
fireEvent("ZONE_CHANGED_NEW_AREA")
assertEq(CheckTheLogsDB.session.action, "stop", "expired session scrubs to stop outside instance")

CheckTheLogsDB.session = {
    id = "fresh-wipe-runback-1",
    action = "start",
    title = "Hyjal Summit",
    zone = "Hyjal Summit",
    instanceID = 534,
    character = "Tester",
    realm = "TestRealm",
    timestamp = time() - 300,
    resumeAfterReload = false,
}
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(CheckTheLogsDB.session.action, "start", "fresh wipe run-back (isInitialLogin=false) preserves action=start even if LoggingCombat dropped")

-- 26. With autoLogInstances = false and CheckTheLogs stopped, an external addon
-- (e.g. !ArchonLogger) enabling LoggingCombat(true) shows EXT LOG instead of
-- CheckTheLogs LIVE, does not overwrite stopped session metadata, and pill
-- right-click does not kill the external logger's combat log.
CheckTheLogsDB.autoLogInstances = false
CheckTheLogsDB.session = {
    id = "stopped-prev-1",
    action = "stop",
    title = "Old Raid",
    zone = "Hyjal Summit",
    instanceID = 534,
    character = "Tester",
    realm = "TestRealm",
    timestamp = time() - 3600,
    stoppedAt = time() - 1800,
}
envState = { inInstance = false, instanceType = "none", instanceName = "", instanceID = 0, realZone = "Searing Gorge" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
LoggingCombat(true) -- Simulate !ArchonLogger enabling combat logging on instance entry
chatMessages = {}
envState = { inInstance = true, instanceType = "party", instanceName = "Blackrock Spire", instanceID = 229, realZone = "Blackrock Spire" }
fireEvent("PLAYER_ENTERING_WORLD", false, false)
assertEq(CheckTheLogsDB.session.action, "stop", "external logger does not turn stopped session into start")
assertEq(CheckTheLogsDB.session.title, "Old Raid", "external logger does not overwrite stopped session title")
assertEq(CheckTheLogsDB.session.zone, "Hyjal Summit", "external logger does not overwrite stopped session zone")
assertEq(pillText:GetText(), "|cfff2b84bEXT LOG|r  Blackrock Spire", "pill shows EXT LOG instead of CheckTheLogs LIVE")
assertEq(#chatMessages, 0, "external logger does not emit CheckTheLogs ACTIVE chat message")
pill._scripts.OnClick(pill, "RightButton")
assertEq(LoggingCombat(), true, "right-clicking EXT LOG pill does not disable external addon combat log")

-- Clicking /ctl quick claims the session in CheckTheLogs and switches pill to LIVE.
chatMessages = {}
SlashCmdList["CHECKTHELOGS"]("quick")
assertEq(CheckTheLogsDB.session.action, "start", "/ctl quick claims session in CheckTheLogs")
assertEq(pillText:GetText(), "|cff56d364LIVE|r  Blackrock Spire", "pill switches to LIVE once CheckTheLogs owns session")
assert(#chatMessages == 1 and chatMessages[1]:find("ACTIVE", 1, true), "/ctl quick announces ACTIVE")

print("OK: all CheckTheLogs addon instance tests passed")
