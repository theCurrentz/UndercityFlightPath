# Undercity Flight Path

A lightweight WoW Forever (`16001`) addon to help you locate **Michael Garrett** (`<Bat Handler>`) when entering Undercity's **Trade Quarter**.

## What It Does
- **Automatic 3D Waypoint**: Entering Undercity's Trade Quarter automatically sets a supertracked Blizzard map pin at `63.3, 48.6` (Michael Garrett) and clears it when you open the flight map or leave the area.
- **1-Click Mark & Ping Button**: Pops up a compact dark-chrome button (using `SecureActionButtonTemplate` to comply with WoW Forever's protected API restrictions):
  - **Left-Click**: `/targetexact Michael Garrett`, `/tm [@target,exists] !1` (Yellow Star, non-toggling), and `/ping [@target,exists]`.
  - **Right-Click**: `/wm 5` (opens the Yellow Star world marker placement reticle when in a party/raid).
  - **Shift + Drag**: Reposition the button anywhere on screen (saved per account in `UndercityFlightPathDB`).

## Slash Commands (`/ucfp`)
- `/ucfp test` — Preview/show the button anywhere (great for positioning).
- `/ucfp hide` — Hide the button and clear the addon waypoint.
- `/ucfp reset` — Reset the button position to default.
- `/ucfp waypoint` — Toggle the automatic 3D map waypoint on/off.
- `/ucfp toggle` — Enable/disable the addon.
- `/ucfp status` — Print current zone, subzone, map ID, and settings.
