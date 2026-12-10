import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import fuelUrl from '../../../../../../../_horizon/assets/orbital/stations/fuel.glb';
import horizonUrl from '../../../../../../../_horizon/assets/orbital/stations/horizon.glb';
import miningUrl from '../../../../../../../_horizon/assets/orbital/stations/mining.glb';
import radarUrl from '../../../../../../../_horizon/assets/orbital/stations/radar.glb';
import shipyardUrl from '../../../../../../../_horizon/assets/orbital/stations/shipyard.glb';
import tradeUrl from '../../../../../../../_horizon/assets/orbital/stations/trade.glb';
import type { StationModel } from '../types';

const stationUrls: Record<StationModel, string> = {
  fuel: fuelUrl,
  horizon: horizonUrl,
  mining: miningUrl,
  radar: radarUrl,
  shipyard: shipyardUrl,
  trade: tradeUrl,
};

const stationTemplates = new Map<StationModel, Promise<THREE.Group>>();
const loader = new GLTFLoader();

export function loadStationTemplate(model?: StationModel) {
  const key = model && Object.hasOwn(stationUrls, model) ? model : 'trade';
  let template = stationTemplates.get(key);
  if (!template) {
    template = loader.loadAsync(stationUrls[key])
      .then(({ scene }) => scene)
      .catch((error) => {
        stationTemplates.delete(key);
        throw error;
      });
    stationTemplates.set(key, template);
  }
  return template;
}

export function makeStationFallback(color: THREE.Color) {
  return new THREE.Mesh(
    new THREE.CylinderGeometry(0.65, 0.79, 0.55, 8),
    new THREE.MeshStandardMaterial({ color, roughness: 0.8, metalness: 0.2 }),
  );
}
