/**
 * Build-time preview assets, by model id.
 *
 * kilo ships with Voidcrew's genuine dmm-tools render (ship_kilo_a.png, 24 x 13 tiles);
 * the other five hulls have the schematic renderer's output (16 px per tile). Geometry
 * follows the .dmm map sizes.
 */
import ship_box from './previews/ship_box.png';
import ship_dwayne from './previews/ship_dwayne.png';
import ship_honk from './previews/ship_honk.png';
import ship_kilo from './previews/ship_kilo.png';
import ship_meta from './previews/ship_meta.png';
import ship_pubby from './previews/ship_pubby.png';

export type Preview = {
  png: string;
  width: number;
  height: number;
};

export const PREVIEWS: Record<string, Preview> = {
  ship_box: { png: ship_box, width: 30, height: 17 },
  ship_dwayne: { png: ship_dwayne, width: 28, height: 17 },
  ship_honk: { png: ship_honk, width: 26, height: 24 },
  ship_kilo: { png: ship_kilo, width: 24, height: 13 },
  ship_meta: { png: ship_meta, width: 26, height: 17 },
  ship_pubby: { png: ship_pubby, width: 25, height: 12 },
};

export function getPreview(id: string): Preview | null {
  return PREVIEWS[id] || null;
}
