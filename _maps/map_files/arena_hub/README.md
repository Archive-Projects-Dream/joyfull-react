# Arena Hub placeholder

This is a deliberately plain blockout so the Arena has a visible, valid waiting area between rounds.

## Replacing the map

Replace `arena_hub.dmm` with your own layout. Keep these landmarks on walkable floor tiles:

- `/obj/effect/landmark/observer_start` is required. Arena uses it as the anchor for returning players and players waiting between rounds.
- `/obj/effect/landmark/start/new_player` is retained as the normal new-player spawn fallback.

Keep the map name `Arena Hub` in `_maps/map_jsons/arena_hub.json`, unless you also update `ARENA_HUB_MAP_NAME`.

The current placeholder is a small plated room with a wall perimeter and space outside. It is not intended as final art or gameplay space.
