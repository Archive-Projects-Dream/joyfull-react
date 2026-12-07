/**
 * ## Ship assembly gate
 *
 * Core integration point: shuttle blueprints refuse to register a custom shuttle
 * unless at least one engine is welded to the deck of the frame. This lives in core
 * because it changes the shared blueprint UI action; the helper proc itself is
 * defined in _horizon/code/modules/shipyard/assembly.dm.
 */
