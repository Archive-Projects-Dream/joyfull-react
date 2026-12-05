# Agent change log

This file is the shared handoff ledger for AI-assisted work in this repository. It is intended for both Codex and Claude (and any other contributor).

## Working agreement

- Read this file before starting work on an existing branch.
- Append a new dated entry after each completed change set. Do not rewrite or remove older entries.
- Record the target branch, what changed, why it changed, the files touched, and what was actually tested.
- Clearly separate verified behavior from assumptions and unverified follow-up work.
- Do not overwrite user changes, reset a branch, or replace map content while doing unrelated work.
- Keep fixes small and traceable. If a change is reverted or superseded, append a note explaining that instead of erasing history.
- The commit containing an entry is the authoritative Git reference for that entry.

## 2026-12-04

### Arena fall handling and droppable class weapons

- **Branch:** `ArenaRedux`
- **Purpose:** Prevent ordinary falls from causing TeamFight instant eliminations and stop loadout switching from leaving duplicate class weapons on the map.
- **Changes:**
  - Confirmed the TeamFight elimination rule treats every knockdown as an elimination; this also caught knockdowns produced by normal Z-level landings.
  - Added an Arena TeamFight-only Z-impact context flag. Fall damage is halved while that context is active, and a knockdown caused by that landing no longer triggers the instant-elimination rule. Combat knockdowns remain eliminations.
  - Removed `delete_on_drop` from Arena guns so players can deliberately drop their firearms. Spare magazines keep their existing drop cleanup.
  - Added a per-player list of items issued by the current class. On a class change, all previous kit items are deleted, including guns already dropped on the floor, before the next outfit is issued.
  - Captures nested belt/pocket items as well as held and equipped items through `get_all_gear(..., recursive = TRUE)`.
- **Files:**
  - `_horizon/code/modules/arena/arena_loadouts.dm`
  - `_horizon/code/modules/arena/arena_player.dm`
  - `_horizon/code/modules/arena/arena_match.dm`
  - `code/modules/mob/living/living.dm`
  - `AGENT_CHANGELOG.md`
- **Verification:** Source-level anchors checked before editing. The behavior of `Knockdown()` was confirmed to emit its signal synchronously, so the fall context is active when the TeamFight signal handler runs. DreamMaker compile and in-game tests were not run here.
- **Follow-up:** Test one-level and multi-level falls in TeamFight; verify primary and sidearm drops; switch classes repeatedly after dropping a gun and confirm the prior kit disappears with no duplicates.
### Arena Info chat, dynamic-tier guards, and 12g magazine materials

- **Branch:** `ArenaRedux`
- **Changes:**
  - Routed Arena announcements and player-facing Arena messages through the built-in `MESSAGE_TYPE_INFO` chat type.
  - Guarded the dynamic advisory report when Arena has no active dynamic tier.
  - Made round-start communications treat a missing dynamic tier as a greenshift/no-threat tier.
  - Made the round-end report display `Arena` when there is no dynamic tier.
  - Increased the base iron material on the 8-shell `m12g` drum to 17 sheets. Eight two-sheet shells consume 16 sheets, leaving positive iron for the magazine.
- **Files:**
  - `_horizon/code/modules/arena/arena_match.dm`
  - `_horizon/code/modules/arena/arena_subsystem.dm`
  - `code/controllers/subsystem/dynamic/dynamic.dm`
  - `code/datums/communications.dm`
  - `code/__HELPERS/roundend.dm`
  - `code/modules/projectiles/boxes_magazines/external/shotgun.dm`
  - `AGENT_CHANGELOG.md`
- **Verification:** Confirmed the source-level `current_tier` dereferences and the 8 × `SHEET_MATERIAL_AMOUNT * 2` casing material calculation. GitHub source checks only; DreamMaker compilation and live server tests were not run.
### Dynamic Z-level lighting and atmosphere queue cleanup

- **Branch:** `ArenaRedux`
- **Changes:**
  - Areas now extend their base-lighting overlay arrays when mapping creates new plane offsets, and unregister the mapping signal when deleted.
  - Multiz light-sheet cache keys now include the current maximum plane offset, preventing reuse of a too-shallow cached sheet after an Arena stack increases Z depth.
  - Added bounds checks when transferring area-light overlays during area/turf changes.
  - Atmosphere queues and cached processing lists now skip null or deleted turfs/groups instead of invoking work on stale references.
- **Files:**
  - `code/modules/lighting/lighting_area.dm`
  - `code/game/area/areas.dm`
  - `code/modules/lighting/lighting_source.dm`
  - `code/modules/lighting/lighting_turf.dm`
  - `code/game/turfs/change_turf.dm`
  - `code/controllers/subsystem/air.dm`
  - `AGENT_CHANGELOG.md`
- **Verification:** Confirmed the source-level cause: plane-offset growth previously left existing area overlay arrays and cached multiz lighting sheets at their old depth. Source-level queue guards were added. DreamMaker compilation and live server tests were not run.
### Deleted turf, thrown item, storage HUD, and progress-bar guards

- **Branch:** `ArenaRedux`
- **Changes:**
  - Open turfs remove themselves from atmosphere queues and active caches before their replacement; surviving adjacent turfs are reactivated.
  - LINDA skips deleted adjacent/deferred turfs and checks excited-group references before resetting group cooldowns.
  - A stale deleted item passed to `safe_throw_at` or `throw_at` now fails safely instead of raising a runtime.
  - Storage cleanup tolerates a body whose HUD or screen-group list is already gone.
  - Progress-bar destruction invalidates asynchronous updates, and the worker checks the bar datum before updating or ending it.
- **Files:**
  - `code/modules/atmospherics/environmental/LINDA_turf_tile.dm`
  - `code/controllers/subsystem/air.dm`
  - `code/game/atoms_movable.dm`
  - `code/datums/storage/storage.dm`
  - `_horizon/code/progress_bar/screen_objects.dm`
  - `AGENT_CHANGELOG.md`
- **Verification:** Source-level anchors and async lifetime guards were checked before writing. DreamMaker compilation and live server tests were not run.
### Follow-up: stale LINDA excited-group references

- **Branch:** `ArenaRedux`
- **Changes:**
  - Completed the null/deleted checks around the remaining excited-group fast path and group selection in LINDA turf sharing.
  - This prevents a qdeleted group datum from being reused when adjacent turfs are replaced during Arena map rotation.
- **Files:** `code/modules/atmospherics/environmental/LINDA_turf_tile.dm`, `AGENT_CHANGELOG.md`.
- **Verification:** Re-read the modified macro and adjacent/deferred sharing paths on GitHub. DreamMaker compilation and live server tests were not run.
### Complete Arena Info routing and LINDA group selection guard

- **Branch:** `ArenaRedux`
- **Changes:**
  - Routed the remaining Arena CTF beacon, TeamFight loadout, UI warning, and music-track chat messages to the Info tab.
  - Replaced the compact excited-group ternary with explicit live-datum checks before reusing a group reference.
  - Guarded the final LINDA idle-turf check against a deleted excited group.
- **Files:**
  - `_horizon/code/modules/arena/arena_ctf.dm`
  - `_horizon/code/modules/arena/arena_loadouts.dm`
  - `_horizon/code/modules/arena/arena_music.dm`
  - `_horizon/code/modules/arena/arena_ui.dm`
  - `code/modules/atmospherics/environmental/LINDA_turf_tile.dm`
  - `AGENT_CHANGELOG.md`
- **Verification:** Confirmed the remaining Arena chat call sites and LINDA group-reference flow at source level. DreamMaker compilation and live server tests were not run.


### ArenaRedux: 100-HP fighters, slip protection, timed dropped guns, blood-loss kits, and revolver class

- **Branch:** `ArenaRedux`
- **Changes:**
  - Enforced a 100-point maximum/current health pool on every spawned Arena body, including CTF respawns.
  - Kept the existing TeamFight Z-impact exception and added a separate synchronous slip context, so routine sliding knockdowns do not trigger elimination. Combat knockdowns remain lethal.
  - Added a 60-second cleanup timer to Arena-issued guns when dropped. Picking a gun up or putting it into storage cancels the timer; dropping it again starts a fresh interval.
  - Delete issued loadout guns immediately when their owner dies. The existing full-kit cleanup on class change remains unchanged.
  - Added one `/obj/item/reagent_containers/hypospray/medipen/blood_loss` to every existing kit and the new Revolver kit.
  - Added a .38 Nova Revolver class, two reserve stacks of .38 ammunition, red/blue outfit variants, and the class-picker entry.
- **Files:** `_horizon/code/__DEFINES/arena.dm`, `_horizon/code/modules/arena/arena_loadouts.dm`, `_horizon/code/modules/arena/arena_match.dm`, `_horizon/code/modules/arena/arena_player.dm`, `_horizon/code/modules/arena/arena_subsystem.dm`, `AGENT_CHANGELOG.md`.
- **Verification:** GitHub source anchors and referenced type paths were checked. DreamMaker compilation and live in-game tests were not run.
- **Follow-up:** Verify that human fighters spawn at 100 health; test slip knockdowns on slick floors, Z-level falls, dropped-gun pickup/re-drop timers, gun cleanup on death, and Revolver equipment on both teams.


### ArenaRedux follow-up: isolate dropped-gun timers per weapon

- **Branch:** `ArenaRedux`
- **Changes:** `/datum/element/arena_weapon` is a shared singleton. Changed dropped-gun timer storage to a source-keyed list so several players' guns have independent timers and cannot cancel or overwrite one another's cleanup.
- **Files:** `_horizon/code/modules/arena/arena_loadouts.dm`, `AGENT_CHANGELOG.md`.
- **Verification:** Confirmed the singleton-element behavior in `code/datums/elements/_element.dm`; checked drop, pickup/move, detach, and expiry paths against the timer belonging to the same weapon. DreamMaker compilation and live in-game tests were not run.


### ArenaRedux follow-up: allow blood-loss medipens in Arena webbing

- **Branch:** `ArenaRedux`
- **Changes:** Standard security webbing does not allow hyposprays. Added an Arena-only security webbing/storage subtype with the same six-slot security item whitelist plus medipens, then assigned it to the shared Arena outfit. Regular security webbing remains unchanged.
- **Files:** `_horizon/code/modules/arena/arena_loadouts.dm`, `AGENT_CHANGELOG.md`.
- **Verification:** Confirmed the standard security-belt whitelist excludes hyposprays and the Arena subtype includes `/obj/item/reagent_containers/hypospray/medipen`. DreamMaker compilation and live in-game loadout checks were not run.


## 2026-12-05

### ArenaRedux: dropped gear dust cleanup, Dual-Rev, map-placed beacons, and categorized random maps

- **Branch:** `ArenaRedux`
- **Changes:**
  - Added a 60-second floor lifetime to wearable equipment issued by Arena kits. If the item is picked up or moved into storage, its timer is cancelled; if it remains on the floor, it uses the standard `dust()` animation before deletion. Each item has an independent timer. Guns, ammunition, medipens, and grenades keep their existing cleanup behavior.
  - Extended Arena outfits to support a second primary weapon and changed the seventh preset to **Dual-Rev**, with two .38 Nova revolvers and the existing reserve ammunition.
  - Removed automatic TeamFight beacon placement and deletion. The match now validates beacons already placed inside the loaded map reservation. Generic beacons infer their team from the nearest spawn landmark, with same-Z spawns preferred; `/red` and `/blue` subtypes resolve ambiguous placements. Generic beacons update their name and icon after assignment.
  - Added automatic map-category filtering in the Arena admin menu: all maps, CTF only, or Deathmatch only. Random selection respects the selected category; a manually queued map overrides the filter. Existing per-series / per-round rotation behavior is unchanged.
- **Files:**
  - `_horizon/code/__DEFINES/arena.dm`
  - `_horizon/code/modules/arena/arena_loadouts.dm`
  - `_horizon/code/modules/arena/arena_match.dm`
  - `_horizon/code/modules/arena/arena_player.dm`
  - `_horizon/code/modules/arena/arena_subsystem.dm`
  - `_horizon/code/modules/arena/arena_ui.dm`
  - `tgui/packages/tgui/_horizonUI/interfaces/ArenaAdminMenu.tsx`
  - `AGENT_CHANGELOG.md`
- **Verification:** Checked the updated source paths, map-template mode values, beacon validation flow, timer cancellation paths, preset definitions, and admin UI actions on GitHub. DreamMaker compilation and live server tests were not run.
- **Follow-up:** Test generic red/blue beacons on every Deathmatch map, including multi-Z maps; use explicit red/blue subtypes if a beacon is equidistant from both teams. Test each automatic map category with rotation enabled and disabled, plus manual map override. Verify two revolvers equip on both teams and dropped armor fades after 60 seconds unless recovered.


### ArenaRedux: allow bullets to damage map structures

- **Branch:** `ArenaRedux`
- **Changes:** Replaced the Arena guns' use of the shared CTF projectile filter with an Arena-specific filter. Arena shots still damage active Arena fighters normally, pass through non-participating living mobs, and do not damage arbitrary non-structure map atoms; `/obj/structure` targets now retain the projectile's normal damage instead of having it zeroed.
- **Files:** `_horizon/code/modules/arena/arena_loadouts.dm`, `AGENT_CHANGELOG.md`.
- **Verification:** Confirmed the old CTF projectile element set projectile damage to zero for all targets other than CTF/Arena players, including structures. Checked the new Arena pre-hit allowlist and signal attach/detach path at source level. DreamMaker compilation and live firearm/structure tests were not run.
