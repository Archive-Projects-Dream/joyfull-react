# Arena Hub map

This map is based on the updated Arena Hub layout from the `arena-v4.1` branch.

When replacing or editing it, preserve both landmarks on walkable floor tiles:

- `/obj/effect/landmark/observer_start` is the anchor used by Arena to place players who are waiting between rounds and returning from a match.
- `/obj/effect/landmark/start/new_player` is retained as the normal new-player spawn fallback.

The map remains registered as `Arena Hub` in `_maps/map_jsons/arena_hub.json`.
