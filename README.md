# Undercity Flight Path

A lightweight, zero-interaction WoW Forever (`16001`) addon to help you locate **Michael Garrett** (`<Bat Handler>`) when entering Undercity's **Trade Quarter**.

## What It Does
Everything runs automatically upon entering Undercity's Trade Quarter (and clears automatically when you open the flight map or leave the area):

- **Automatic 3D Waypoint**: Sets a supertracked Blizzard map pin at `63.3, 48.6` (Michael Garrett) so the 3D world directional marker and minimap arrow guide you straight to him.
- **Automatic Nameplate Star Marker**: Attaches a pulsing client-side Yellow Star icon above Michael Garrett's nameplate when visible (requires friendly NPC nameplates enabled).
- **Entry Ping Sound**: Plays a subtle map ping sound upon entering the Trade Quarter.

> **Note:** Blizzard protects `TargetUnit`, `SetRaidTarget`, and `C_Ping.SendMacroPing` in WoW Forever (`16001`), so true raid target marks and `/ping` cannot be fired automatically without a hardware click. This addon uses unrestricted APIs so there is no popup or click required.

## Slash Commands (`/ucfp`)
- `/ucfp toggle` — Enable/disable the addon.
- `/ucfp waypoint` — Toggle the automatic 3D map waypoint on/off.
- `/ucfp marker` — Toggle the automatic nameplate Star marker on/off.
- `/ucfp sound` — Toggle the entry ping sound on/off.
- `/ucfp clear` — Clear the active waypoint and nameplate marker for this visit.
- `/ucfp status` — Print current zone, subzone, map ID, and settings.
