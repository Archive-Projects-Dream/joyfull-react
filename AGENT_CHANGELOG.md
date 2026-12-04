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
