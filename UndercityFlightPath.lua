local addonName, ns = ...
ns = ns or {}

local NPC_NAME = "Michael Garrett"
local FLIGHT_MASTER_X = 0.633
local FLIGHT_MASTER_Y = 0.486
local TARGET_ZONE = "undercity"
local TARGET_SUBZONES = {
  ["trade quarter"] = true,
  ["trade district"] = true,
}

local DEFAULT_DB = {
  enabled = true,
  autoWaypoint = true,
  point = { "TOP", "UIParent", "TOP", 0, -140 },
}

local db = nil
local promptButton = nil
local weSetWaypoint = false
local inTargetArea = false
local dismissedForVisit = false
local pendingAction = nil -- "show" | "hide" | nil

local function isSecret(value)
  return type(issecretvalue) == "function" and issecretvalue(value)
end

local function safeLower(str)
  if type(str) ~= "string" or isSecret(str) then
    return ""
  end
  return string.lower(str)
end

local function printMsg(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[Undercity Flight Path]|r " .. tostring(msg))
end

local function ensureDefaults(saved)
  if type(saved) ~= "table" then
    saved = {}
  end
  if saved.enabled == nil then
    saved.enabled = DEFAULT_DB.enabled
  end
  if saved.autoWaypoint == nil then
    saved.autoWaypoint = DEFAULT_DB.autoWaypoint
  end
  if type(saved.point) ~= "table" or #saved.point < 5 then
    saved.point = {
      DEFAULT_DB.point[1],
      DEFAULT_DB.point[2],
      DEFAULT_DB.point[3],
      DEFAULT_DB.point[4],
      DEFAULT_DB.point[5],
    }
  end
  return saved
end

local function getCurrentMapID()
  if not C_Map or type(C_Map.GetBestMapForUnit) ~= "function" then
    return nil
  end
  local mapID = C_Map.GetBestMapForUnit("player")
  if isSecret(mapID) then
    return nil
  end
  return mapID
end

local function isInUndercityTradeQuarter()
  local zone = safeLower(GetRealZoneText and GetRealZoneText() or "")
  if zone == "" then
    zone = safeLower(GetZoneText and GetZoneText() or "")
  end

  if zone ~= TARGET_ZONE then
    local mapID = getCurrentMapID()
    if mapID and C_Map and type(C_Map.GetMapInfo) == "function" then
      local info = C_Map.GetMapInfo(mapID)
      if info and safeLower(info.name) == TARGET_ZONE then
        zone = TARGET_ZONE
      end
    end
  end

  if zone ~= TARGET_ZONE then
    return false
  end

  local subzone = safeLower(GetSubZoneText and GetSubZoneText() or "")
  return TARGET_SUBZONES[subzone] == true
end

local function setFlightMasterWaypoint()
  if not db or not db.autoWaypoint then
    return false
  end
  if not C_Map or type(C_Map.SetUserWaypoint) ~= "function" then
    return false
  end
  if not UiMapPoint or type(UiMapPoint.CreateFromCoordinates) ~= "function" then
    return false
  end

  local mapID = getCurrentMapID()
  if not mapID then
    return false
  end
  if type(C_Map.CanSetUserWaypointOnMap) == "function" and not C_Map.CanSetUserWaypointOnMap(mapID) then
    return false
  end

  local point = UiMapPoint.CreateFromCoordinates(mapID, FLIGHT_MASTER_X, FLIGHT_MASTER_Y)
  if not point then
    return false
  end

  C_Map.SetUserWaypoint(point)
  if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
  end
  weSetWaypoint = true
  return true
end

local function clearFlightMasterWaypoint()
  if not weSetWaypoint then
    return
  end
  weSetWaypoint = false
  if C_Map and type(C_Map.HasUserWaypoint) == "function" and C_Map.HasUserWaypoint() then
    if type(C_Map.ClearUserWaypoint) == "function" then
      C_Map.ClearUserWaypoint()
    end
  end
end

local function applyPosition(frame)
  if not frame or not db or not db.point then
    return
  end
  local p = db.point
  local relFrame = _G[p[2]] or UIParent
  frame:ClearAllPoints()
  frame:SetPoint(p[1], relFrame, p[3], p[4], p[5])
end

local function createPromptButton()
  if promptButton then
    return promptButton
  end

  local btn = CreateFrame(
    "Button",
    "UndercityFlightPathButton",
    UIParent,
    "SecureActionButtonTemplate,BackdropTemplate"
  )
  btn:SetSize(310, 58)
  btn:SetFrameStrata("DIALOG")
  btn:SetClampedToScreen(true)
  btn:SetMovable(true)
  btn:EnableMouse(true)
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  btn:RegisterForDrag("LeftButton")

  if type(btn.SetBackdrop) == "function" then
    btn:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
    })
    btn:SetBackdropColor(0.08, 0.07, 0.05, 0.94)
    btn:SetBackdropBorderColor(0.95, 0.78, 0.24, 0.95)
  end

  -- Secure macro attributes:
  -- Left-click: target Michael Garrett, assign Star (!1 avoids toggling off), and ping him.
  -- Right-click: open Yellow Star world marker placement reticle (when in a party/raid).
  local leftMacro = table.concat({
    "/targetexact " .. NPC_NAME,
    "/tm [@target,exists] !1",
    "/ping [@target,exists]",
  }, "\n")
  btn:SetAttribute("type1", "macro")
  btn:SetAttribute("macrotext1", leftMacro)
  btn:SetAttribute("type2", "macro")
  btn:SetAttribute("macrotext2", "/wm 5")

  -- Bat Handler icon
  local icon = btn:CreateTexture(nil, "ARTWORK")
  icon:SetSize(36, 36)
  icon:SetPoint("LEFT", btn, "LEFT", 11, 0)
  icon:SetTexture("Interface\\Icons\\Ability_Hunter_Pet_Bat")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

  -- Yellow Star raid marker badge
  local star = btn:CreateTexture(nil, "OVERLAY")
  star:SetSize(18, 18)
  star:SetPoint("TOPRIGHT", icon, "TOPRIGHT", 6, 6)
  star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")

  -- Title
  local title = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -2)
  title:SetPoint("RIGHT", btn, "RIGHT", -28, 0)
  title:SetJustifyH("LEFT")
  title:SetTextColor(1.0, 0.86, 0.32, 1.0)
  title:SetText("Undercity Flight Master")

  -- Subtitle
  local sub = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
  sub:SetPoint("RIGHT", btn, "RIGHT", -28, 0)
  sub:SetJustifyH("LEFT")
  sub:SetTextColor(0.88, 0.88, 0.90, 1.0)
  sub:SetText("Left-Click: Star & Ping  |  Right-Click: Star Marker")

  -- Subtle hover highlight
  btn:SetScript("OnEnter", function(self)
    if type(self.SetBackdropColor) == "function" then
      self:SetBackdropColor(0.14, 0.12, 0.07, 0.98)
      self:SetBackdropBorderColor(1.0, 0.88, 0.36, 1.0)
    end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Undercity Flight Path", 1.0, 0.84, 0.25)
    GameTooltip:AddLine("Target: " .. NPC_NAME .. " (Trade Quarter 63.3, 48.6)", 0.9, 0.9, 0.9)
    GameTooltip:AddLine("Left-Click: Target, Star-mark (!1), and Ping", 0.75, 0.95, 0.75)
    GameTooltip:AddLine("Right-Click: Place Yellow Star world marker (in group)", 0.75, 0.85, 1.0)
    GameTooltip:AddLine("Shift + Drag to move", 0.65, 0.65, 0.65)
    GameTooltip:Show()
  end)

  btn:SetScript("OnLeave", function(self)
    if type(self.SetBackdropColor) == "function" then
      self:SetBackdropColor(0.08, 0.07, 0.05, 0.94)
      self:SetBackdropBorderColor(0.95, 0.78, 0.24, 0.95)
    end
    GameTooltip:Hide()
  end)

  -- Shift + Drag to reposition
  btn:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() then
      self:StartMoving()
    end
  end)

  btn:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, xOfs, yOfs = self:GetPoint()
    if db and point and relPoint then
      db.point = { point, "UIParent", relPoint, math.floor((xOfs or 0) + 0.5), math.floor((yOfs or 0) + 0.5) }
    end
  end)

  -- Dismiss button
  local closeBtn = CreateFrame("Button", nil, btn)
  closeBtn:SetSize(20, 20)
  closeBtn:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -4, -4)

  local closeText = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  closeText:SetPoint("CENTER", 0, 0)
  closeText:SetText("x")
  closeText:SetTextColor(0.75, 0.75, 0.75, 1.0)

  closeBtn:SetScript("OnEnter", function()
    closeText:SetTextColor(1.0, 0.4, 0.4, 1.0)
  end)
  closeBtn:SetScript("OnLeave", function()
    closeText:SetTextColor(0.75, 0.75, 0.75, 1.0)
  end)
  closeBtn:SetScript("OnClick", function()
    dismissedForVisit = true
    clearFlightMasterWaypoint()
    if InCombatLockdown() then
      pendingAction = "hide"
    else
      btn:Hide()
    end
  end)

  applyPosition(btn)
  btn:Hide()
  promptButton = btn
  return btn
end

local function showPrompt()
  local btn = createPromptButton()
  if InCombatLockdown() then
    pendingAction = "show"
    return
  end
  pendingAction = nil
  btn:Show()
end

local function hidePrompt()
  if not promptButton then
    pendingAction = nil
    return
  end
  if InCombatLockdown() then
    pendingAction = "hide"
    return
  end
  pendingAction = nil
  promptButton:Hide()
end

local function updateLocationState()
  if not db or not db.enabled then
    if inTargetArea then
      inTargetArea = false
      dismissedForVisit = false
      clearFlightMasterWaypoint()
      hidePrompt()
    end
    return
  end

  local nowInArea = isInUndercityTradeQuarter()
  if nowInArea then
    if not inTargetArea then
      inTargetArea = true
      dismissedForVisit = false
      setFlightMasterWaypoint()
      showPrompt()
    elseif not dismissedForVisit and promptButton and not promptButton:IsShown() then
      showPrompt()
    end
  else
    if inTargetArea then
      inTargetArea = false
      dismissedForVisit = false
      clearFlightMasterWaypoint()
      hidePrompt()
    end
  end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("TAXIMAP_OPENED")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then
      return
    end
    UndercityFlightPathDB = ensureDefaults(UndercityFlightPathDB)
    db = UndercityFlightPathDB
    createPromptButton()
    updateLocationState()
    return
  end

  if event == "PLAYER_REGEN_ENABLED" then
    if pendingAction == "show" then
      showPrompt()
    elseif pendingAction == "hide" then
      hidePrompt()
    end
    return
  end

  if event == "TAXIMAP_OPENED" then
    if inTargetArea then
      dismissedForVisit = true
      clearFlightMasterWaypoint()
      hidePrompt()
    end
    return
  end

  updateLocationState()
end)

SLASH_UNDERCITYFLIGHTPATH1 = "/ucfp"
SlashCmdList["UNDERCITYFLIGHTPATH"] = function(msg)
  local cmd = safeLower(msg):match("^%s*(%S*)") or ""
  if cmd == "test" or cmd == "show" then
    dismissedForVisit = false
    if isInUndercityTradeQuarter() then
      setFlightMasterWaypoint()
    end
    showPrompt()
    printMsg("Showing Flight Master button (Shift+Drag to move).")
  elseif cmd == "hide" then
    dismissedForVisit = true
    clearFlightMasterWaypoint()
    hidePrompt()
    printMsg("Hidden.")
  elseif cmd == "reset" then
    if db then
      db.point = {
        DEFAULT_DB.point[1],
        DEFAULT_DB.point[2],
        DEFAULT_DB.point[3],
        DEFAULT_DB.point[4],
        DEFAULT_DB.point[5],
      }
      applyPosition(createPromptButton())
    end
    printMsg("Position reset to default.")
  elseif cmd == "waypoint" then
    if db then
      db.autoWaypoint = not db.autoWaypoint
      printMsg("Auto 3D waypoint: " .. (db.autoWaypoint and "ON" or "OFF"))
      if not db.autoWaypoint then
        clearFlightMasterWaypoint()
      elseif inTargetArea then
        setFlightMasterWaypoint()
      end
    end
  elseif cmd == "toggle" then
    if db then
      db.enabled = not db.enabled
      printMsg("Addon " .. (db.enabled and "ENABLED" or "DISABLED"))
      updateLocationState()
    end
  elseif cmd == "status" then
    local zone = GetRealZoneText and GetRealZoneText() or ""
    local subzone = GetSubZoneText and GetSubZoneText() or ""
    local mapID = getCurrentMapID()
    printMsg(string.format(
      "Enabled=%s | Waypoint=%s | Zone=%s | SubZone=%s | MapID=%s | Active=%s",
      tostring(db and db.enabled),
      tostring(db and db.autoWaypoint),
      tostring(isSecret(zone) and "<secret>" or zone),
      tostring(isSecret(subzone) and "<secret>" or subzone),
      tostring(mapID),
      tostring(inTargetArea)
    ))
  else
    printMsg("Commands: /ucfp test | hide | reset | waypoint | toggle | status")
  end
end
