local addonName, ns = ...
ns = ns or {}

local NPC_NAME_LOWER = "michael garrett"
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
  autoMarker = true,
  autoSound = true,
}

local db = nil
local starMarkerFrame = nil
local markedUnit = nil
local weSetWaypoint = false
local inTargetArea = false
local dismissedForVisit = false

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
  if saved.autoMarker == nil then
    saved.autoMarker = DEFAULT_DB.autoMarker
  end
  if saved.autoSound == nil then
    saved.autoSound = DEFAULT_DB.autoSound
  end
  -- Clean up legacy popup position setting if present.
  saved.point = nil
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

local function playEntryPingSound()
  if not db or not db.autoSound then
    return
  end
  if type(PlaySound) ~= "function" then
    return
  end
  local soundID = SOUNDKIT and (SOUNDKIT.MAP_PING or SOUNDKIT.IG_MINIMAP_OPEN)
  if soundID then
    PlaySound(soundID, "SFX")
  end
end

local function ensureStarMarkerFrame()
  if starMarkerFrame then
    return starMarkerFrame
  end

  local frame = CreateFrame("Frame", "UndercityFlightPathStarMarker", UIParent)
  frame:SetSize(32, 32)
  frame:SetFrameStrata("LOW")
  frame:EnableMouse(false)

  local tex = frame:CreateTexture(nil, "OVERLAY")
  tex:SetAllPoints(frame)
  tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")

  local pulse = frame:CreateAnimationGroup()
  pulse:SetLooping("BOUNCE")

  local scale = pulse:CreateAnimation("Scale")
  scale:SetScaleFrom(0.92, 0.92)
  scale:SetScaleTo(1.15, 1.15)
  scale:SetDuration(0.65)
  scale:SetSmoothing("IN_OUT")

  frame.pulse = pulse
  frame:Hide()
  starMarkerFrame = frame
  return frame
end

local function hideStarMarker()
  markedUnit = nil
  if starMarkerFrame then
    if starMarkerFrame.pulse and starMarkerFrame.pulse:IsPlaying() then
      starMarkerFrame.pulse:Stop()
    end
    starMarkerFrame:ClearAllPoints()
    starMarkerFrame:Hide()
  end
end

local function isFlightMasterUnit(unit)
  if type(unit) ~= "string" or isSecret(unit) then
    return false
  end
  if type(UnitName) ~= "function" then
    return false
  end
  local name = UnitName(unit)
  return safeLower(name) == NPC_NAME_LOWER
end

local function attachStarToUnit(unit)
  if not db or not db.enabled or not db.autoMarker or not inTargetArea or dismissedForVisit then
    return false
  end
  if not isFlightMasterUnit(unit) then
    return false
  end
  if not C_NamePlate or type(C_NamePlate.GetNamePlateForUnit) ~= "function" then
    return false
  end

  local plate = C_NamePlate.GetNamePlateForUnit(unit, false)
  if not plate or (type(plate.IsForbidden) == "function" and plate:IsForbidden()) then
    return false
  end

  local frame = ensureStarMarkerFrame()
  frame:ClearAllPoints()
  frame:SetPoint("BOTTOM", plate, "TOP", 0, 8)
  frame:Show()
  if frame.pulse and not frame.pulse:IsPlaying() then
    frame.pulse:Play()
  end
  markedUnit = unit
  return true
end

local function scanExistingNameplates()
  if not db or not db.enabled or not db.autoMarker or not inTargetArea or dismissedForVisit then
    hideStarMarker()
    return
  end
  if not C_NamePlate or type(C_NamePlate.GetNamePlates) ~= "function" then
    return
  end

  local plates = C_NamePlate.GetNamePlates()
  if type(plates) ~= "table" then
    return
  end

  for _, plate in ipairs(plates) do
    if plate and (type(plate.IsForbidden) ~= "function" or not plate:IsForbidden()) then
      local unit = plate.namePlateUnitToken
      if not unit and plate.UnitFrame then
        unit = plate.UnitFrame.unit
      end
      if unit and attachStarToUnit(unit) then
        return
      end
    end
  end
end

local function updateLocationState()
  if not db or not db.enabled then
    if inTargetArea or markedUnit or weSetWaypoint then
      inTargetArea = false
      dismissedForVisit = false
      clearFlightMasterWaypoint()
      hideStarMarker()
    end
    return
  end

  local nowInArea = isInUndercityTradeQuarter()
  if nowInArea then
    if not inTargetArea then
      inTargetArea = true
      dismissedForVisit = false
      setFlightMasterWaypoint()
      playEntryPingSound()
      scanExistingNameplates()
    elseif not dismissedForVisit and not markedUnit then
      scanExistingNameplates()
    end
  else
    if inTargetArea or markedUnit or weSetWaypoint then
      inTargetArea = false
      dismissedForVisit = false
      clearFlightMasterWaypoint()
      hideStarMarker()
    end
  end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
eventFrame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
eventFrame:RegisterEvent("TAXIMAP_OPENED")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then
      return
    end
    UndercityFlightPathDB = ensureDefaults(UndercityFlightPathDB)
    db = UndercityFlightPathDB
    updateLocationState()
    return
  end

  if event == "NAME_PLATE_UNIT_ADDED" then
    if inTargetArea and not dismissedForVisit then
      attachStarToUnit(arg1)
    end
    return
  end

  if event == "NAME_PLATE_UNIT_REMOVED" then
    if arg1 and arg1 == markedUnit then
      hideStarMarker()
    end
    return
  end

  if event == "TAXIMAP_OPENED" then
    if inTargetArea then
      dismissedForVisit = true
      clearFlightMasterWaypoint()
      hideStarMarker()
    end
    return
  end

  updateLocationState()
end)

SLASH_UNDERCITYFLIGHTPATH1 = "/ucfp"
SlashCmdList["UNDERCITYFLIGHTPATH"] = function(msg)
  local cmd = safeLower(msg):match("^%s*(%S*)") or ""
  if cmd == "clear" or cmd == "hide" then
    dismissedForVisit = true
    clearFlightMasterWaypoint()
    hideStarMarker()
    printMsg("Cleared active waypoint and marker for this visit.")
  elseif cmd == "waypoint" then
    if db then
      db.autoWaypoint = not db.autoWaypoint
      printMsg("Auto 3D waypoint: " .. (db.autoWaypoint and "ON" or "OFF"))
      if not db.autoWaypoint then
        clearFlightMasterWaypoint()
      elseif inTargetArea and not dismissedForVisit then
        setFlightMasterWaypoint()
      end
    end
  elseif cmd == "marker" then
    if db then
      db.autoMarker = not db.autoMarker
      printMsg("Auto nameplate Star marker: " .. (db.autoMarker and "ON" or "OFF"))
      if not db.autoMarker then
        hideStarMarker()
      elseif inTargetArea and not dismissedForVisit then
        scanExistingNameplates()
      end
    end
  elseif cmd == "sound" then
    if db then
      db.autoSound = not db.autoSound
      printMsg("Entry ping sound: " .. (db.autoSound and "ON" or "OFF"))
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
      "Enabled=%s | Waypoint=%s | Marker=%s | Sound=%s | Zone=%s | SubZone=%s | MapID=%s | Active=%s",
      tostring(db and db.enabled),
      tostring(db and db.autoWaypoint),
      tostring(db and db.autoMarker),
      tostring(db and db.autoSound),
      tostring(isSecret(zone) and "<secret>" or zone),
      tostring(isSecret(subzone) and "<secret>" or subzone),
      tostring(mapID),
      tostring(inTargetArea)
    ))
  else
    printMsg("Commands: /ucfp toggle | waypoint | marker | sound | clear | status")
  end
end
