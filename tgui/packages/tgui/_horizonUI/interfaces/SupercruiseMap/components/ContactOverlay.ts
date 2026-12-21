// [HORIZON-ADD] orbital-signals
import * as THREE from 'three';
import type { TrackView } from '../screens/ContactMemory';
import type { AimAngles, SensorPoint } from '../types';

export function dragSight([az, el]: AimAngles, dx: number, dy: number): AimAngles {
  return [((az - dx) % 360 + 360) % 360, Math.min(90, Math.max(-90, el - dy))];
}

// One real volume regardless of ship count. Other losses are single HUD marks
// with no scene entries, pick targets or animation towards unseen coordinates.
export function makeContactOverlay(host: HTMLElement) {
  const canvas = document.createElement('canvas');
  canvas.className = 'orbital-contact-overlay';
  canvas.setAttribute('aria-hidden', 'true');
  host.appendChild(canvas);
  const ctx = canvas.getContext('2d')!;
  const zone = new THREE.Group();
  const color = 0xffb45f;
  const fill = new THREE.MeshBasicMaterial({
    color, transparent: true, depthWrite: false, fog: false, toneMapped: false,
  });
  zone.add(new THREE.Mesh(new THREE.SphereGeometry(1, 36, 20), fill));
  const stroke = new THREE.LineDashedMaterial({
    color, transparent: true, depthWrite: false, fog: false, toneMapped: false,
    dashSize: 0.065, gapSize: 0.055,
  });
  const ring = new THREE.Line(new THREE.BufferGeometry().setFromPoints(
    Array.from({ length: 97 }, (_, i) => new THREE.Vector3(Math.cos(i * Math.PI / 48),
      Math.sin(i * Math.PI / 48), 0))), stroke);
  ring.computeLineDistances();
  const equator = ring.clone();
  equator.rotation.x = Math.PI / 2;
  zone.add(ring, equator);
  const normal = new THREE.Vector3(0, 0, 1);
  const direction = new THREE.Vector3();
  const v = new THREE.Vector3();
  let dirty = false;
  return {
    canvas, zone,
    draw(camera: THREE.PerspectiveCamera, track?: TrackView, sight?: AimAngles, halfAngle = 2) {
      const f = track?.forecast;
      zone.visible = !!(f && track?.prediction && track.zone);
      if (f && zone.visible) {
        const [x, y, z] = f.predicted;
        zone.position.set(x, z, -y);
        zone.scale.setScalar(f.radius);
        const distance = direction.subVectors(camera.position, zone.position).length();
        const ratio = f.radius / Math.max(0.001, distance);
        ring.visible = ratio < 1;
        if (ring.visible) {
          direction.normalize();
          ring.position.copy(direction).multiplyScalar(ratio);
          ring.quaternion.setFromUnitVectors(normal, direction);
          ring.scale.setScalar(Math.sqrt(1 - ratio * ratio));
        }
        fill.opacity = 0.026 * f.fade;
        stroke.opacity = 0.24 * f.fade;
      }
      const active = !!(sight || f || track?.marks.length || track?.path.length);
      if (!active && !dirty) return;
      const w = host.clientWidth;
      const h = host.clientHeight;
      const dpr = Math.min(window.devicePixelRatio || 1, 1.5);
      if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(h * dpr)) {
        canvas.width = Math.round(w * dpr);
        canvas.height = Math.round(h * dpr);
      }
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, w, h);
      dirty = active;
      if (!active) return;
      const project = ([x, y, z]: SensorPoint) => {
        v.set(x, z, -y).project(camera);
        if (!(v.z > -1 && v.z < 1)) return;
        return { x: (v.x + 1) * w / 2, y: (1 - v.y) * h / 2 };
      };
      const marker = (p: { x: number; y: number }, r: number) => {
        ctx.beginPath();
        ctx.moveTo(p.x - r, p.y);
        ctx.lineTo(p.x, p.y - r);
        ctx.lineTo(p.x + r, p.y);
        ctx.lineTo(p.x, p.y + r);
        ctx.closePath();
        ctx.stroke();
      };
      ctx.save();
      ctx.font = '11px Verdana, sans-serif';
      ctx.lineWidth = 1.3;
      ctx.strokeStyle = '#ffc077';
      ctx.fillStyle = '#ffd092';
      ctx.globalAlpha = 0.62;
      for (const mark of track?.marks ?? []) {
        if (mark.id === f?.last.id) continue;
        const point = project(mark.point);
        if (point) marker(point, 4);
      }
      if (track?.path.length) {
        ctx.beginPath();
        let pen = false;
        for (const sample of track.path) {
          const p = project(sample.point);
          if (p) {
            if (pen) ctx.lineTo(p.x, p.y);
            else ctx.moveTo(p.x, p.y);
          }
          pen = !!p;
        }
        const last = f && project(f.last.point);
        if (last && pen) ctx.lineTo(last.x, last.y);
        ctx.save();
        ctx.globalAlpha *= f?.fade ?? 1;
        ctx.strokeStyle = '#90cff7';
        ctx.stroke();
        ctx.restore();
      }
      if (f) {
        ctx.globalAlpha = f.fade;
        const last = project(f.last.point);
        const estimate = track?.prediction && project(f.predicted);
        if (last) {
          marker(last, 8);
          ctx.fillText('Last · ' + Math.floor(f.age) + ' s', last.x + 10, last.y - 11);
        }
        if (estimate) {
          ctx.setLineDash([5, 5]);
          if (last) {
            ctx.beginPath();
            ctx.moveTo(last.x, last.y);
            ctx.lineTo(estimate.x, estimate.y);
            ctx.stroke();
          }
          ctx.setLineDash([3, 2]);
          if (!last || Math.hypot(last.x - estimate.x, last.y - estimate.y) > 16) {
            marker(estimate, 7);
            ctx.fillText(f.age >= 20 ? 'Stale' : 'Estimate', estimate.x + 10, estimate.y + 18);
          }
        }
      }
      ctx.restore();
      if (sight) {
        ctx.save();
        ctx.translate(w / 2, h / 2);
        ctx.strokeStyle = '#ffcf67';
        const radius = h / 2 * camera.projectionMatrix.elements[5]
          * Math.tan(THREE.MathUtils.degToRad(halfAngle));
        ctx.save();
        ctx.strokeStyle = halfAngle === 2 ? '#ffcf6799' : '#75c3ffa8';
        ctx.setLineDash([5, 5]);
        ctx.beginPath();
        ctx.arc(0, 0, radius, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();
        ctx.beginPath();
        for (let i = 0; i < 4; i++) {
          ctx.moveTo(5, 0);
          ctx.lineTo(18, 0);
          ctx.moveTo(12 * Math.cos(0.32), 12 * Math.sin(0.32));
          ctx.arc(0, 0, 12, 0.32, 1.25);
          ctx.rotate(Math.PI / 2);
        }
        ctx.stroke();
        ctx.restore();
      }
    },
  };
}
// [/HORIZON-ADD]
