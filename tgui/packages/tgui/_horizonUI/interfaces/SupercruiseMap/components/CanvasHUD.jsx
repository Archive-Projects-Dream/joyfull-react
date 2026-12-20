import { DEG2RAD } from './MapUtils';

/**
 * Отрисовка 3D стрелки в виде пирамиды (для компаса)
 */
function drawArrowAsPyramid(ctx, projectWorld, tipDir, color, baseSize = 0.06, height = 0.2, baseAtCenter = false) {
  const tipPoint = baseAtCenter
    ? { x: tipDir.x * height, y: tipDir.y * height, z: tipDir.z * height }
    : { x: tipDir.x * (1 + height), y: tipDir.y * (1 + height), z: tipDir.z * (1 + height) };

  let perp1;
  perp1 = Math.abs(tipDir.x) < 0.9
    ? { x: 0, y: -tipDir.z, z: tipDir.y }
    : { x: -tipDir.z, y: 0, z: tipDir.x };

  const len1 = Math.hypot(perp1.x, perp1.y, perp1.z);
  perp1 = { x: perp1.x / len1, y: perp1.y / len1, z: perp1.z / len1 };
  const perp2 = {
    x: tipDir.y * perp1.z - tipDir.z * perp1.y,
    y: tipDir.z * perp1.x - tipDir.x * perp1.z,
    z: tipDir.x * perp1.y - tipDir.y * perp1.x
  };

  const baseSides = 3;
  const basePoints = [];
  for (let i = 0; i < baseSides; i++) {
    const angle = (i / baseSides) * Math.PI * 2;
    const cosA = Math.cos(angle) * baseSize;
    const sinA = Math.sin(angle) * baseSize;
    const baseX = perp1.x * cosA + perp2.x * sinA;
    const baseY = perp1.y * cosA + perp2.y * sinA;
    const baseZ = perp1.z * cosA + perp2.z * sinA;
    const pt = baseAtCenter ? { x: baseX, y: baseY, z: baseZ } : { x: tipDir.x + baseX, y: tipDir.y + baseY, z: tipDir.z + baseZ };
    basePoints.push(projectWorld(pt));
  }

  const tipProj = projectWorld(tipPoint);
  ctx.lineWidth = 1;

  for (let i = 0; i < baseSides; i++) {
    const next = (i + 1) % baseSides;

    ctx.fillStyle = color;
    ctx.globalAlpha = 0.7;
    ctx.beginPath();
    ctx.moveTo(tipProj.x, tipProj.y);
    ctx.lineTo(basePoints[i].x, basePoints[i].y);
    ctx.lineTo(basePoints[next].x, basePoints[next].y);
    ctx.closePath();
    ctx.fill();

    ctx.strokeStyle = color;
    ctx.globalAlpha = 0.9;
    ctx.stroke();
  }
  ctx.globalAlpha = 1;
}

/**
 * Отрисовка диска (окружности) на сфере компаса
 */
function drawDisk(ctx, projectWorld, strokeColor, pointFn) {
  ctx.strokeStyle = strokeColor;
  ctx.lineWidth = 1;
  ctx.beginPath();

  const firstPt = projectWorld(pointFn(0, 1));
  ctx.moveTo(firstPt.x, firstPt.y);

  for (let a = 5; a <= 360; a += 5) {
    const pt = projectWorld(pointFn(a * DEG2RAD, 1));
    ctx.lineTo(pt.x, pt.y);
  }
  ctx.closePath();
  ctx.stroke();
  ctx.setLineDash([]);
}

/**
 * Отрисовка подписей (0°, 90° и т.д.) на экваторе компаса
 */
// [HORIZON-EDIT] orbital-flight-6dof
function drawDiskGraduations(ctx, projectWorld, cx, cy, pointFn, labels, upright = false) {
  const labelRadius = upright ? 1.23 : 1.4;
  // [/HORIZON-EDIT]
  const normalize2 = (v) => {
    const len = Math.hypot(v.x, v.y);
    return len > 0 ? { x: v.x / len, y: v.y / len } : { x: 1, y: 0 };
  };

  ctx.font = '8px sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillStyle = 'rgba(200, 220, 255, 0.9)';

  for (let i = 0; i < 4; i++) {
    const angleRad = i * 90 * DEG2RAD;
    const labelPos = projectWorld(pointFn(angleRad, labelRadius));
    // [HORIZON-EDIT] orbital-flight-6dof
    if (upright) {
      // The projected equator reverses winding below the orbital plane.
      if (Math.hypot(labelPos.x - cx, labelPos.y - cy) > 14) {
        const dx = labelPos.x - cx;
        const dy = labelPos.y - cy;
        const length = Math.hypot(dx, dy);
        ctx.fillText(labels[i], labelPos.x + 13 * dy / length, labelPos.y - 9 * dx / length);
      }
      continue;
    }
    // [/HORIZON-EDIT]
    const screenTangent = projectWorld(pointFn(angleRad + 0.05, labelRadius));
    const screenRadial = projectWorld(pointFn(angleRad, labelRadius - 0.1));
    const tangentDir = normalize2({ x: screenTangent.x - labelPos.x, y: screenTangent.y - labelPos.y });
    const radialDir = normalize2({ x: labelPos.x - screenRadial.x, y: labelPos.y - screenRadial.y });

    ctx.save();
    ctx.translate(labelPos.x, labelPos.y);
    ctx.transform(tangentDir.x, tangentDir.y, radialDir.x, radialDir.y, 0, 0);
    ctx.fillText(labels[i], 0, 0);
    ctx.restore();
  }
}

/**
 * Отрисовка сегментов экватора
 */
function drawEquatorSegments(ctx, projectWorld, pointFn) {
  const arcHalfAngle = 10;
  const offset = 0.12;
  ctx.lineWidth = 1;
  ctx.lineCap = 'round';

  for (const centerDeg of [0, 90, 180, 270]) {
    const pointsUpper = [];
    const pointsLower = [];
    const steps = 6;

    for (let s = -steps; s <= steps; s++) {
      const angleRad = (centerDeg + (s / steps) * arcHalfAngle) * DEG2RAD;
      const base = pointFn(angleRad, 1);
      pointsUpper.push(projectWorld({ x: base.x, y: base.y, z: base.z + offset }));
      pointsLower.push(projectWorld({ x: base.x, y: base.y, z: base.z - offset }));
    }

    ctx.strokeStyle = 'rgba(200, 220, 255, 0.8)';
    ctx.beginPath();
    pointsUpper.forEach((pt, idx) => idx === 0 ? ctx.moveTo(pt.x, pt.y) : ctx.lineTo(pt.x, pt.y));
    ctx.stroke();

    ctx.strokeStyle = 'rgba(140, 160, 200, 0.5)';
    ctx.beginPath();
    pointsLower.forEach((pt, idx) => idx === 0 ? ctx.moveTo(pt.x, pt.y) : ctx.lineTo(pt.x, pt.y));
    ctx.stroke();
  }
}

/**
 * Отрисовка 3D компаса и индикаторов скорости/тяги
 */
// [HORIZON-EDIT] orbital-flight-6dof
/** @param {import('../types').MapObject | null} [ship] */
export function drawSphereCompass(ctx, cx, cy, radius, cameraYaw, cameraPitch, shipHeading, shipHeadingPitch, shuttleThrust, shuttleAngle, velMag, velX, velY, velZ, maxSpeed, ship) {
  // Three maps (x,y,z) to (x,z,-y). Its orbit starts on +X, so screen
  // right is (sin yaw, cos yaw, 0). The canvas fallback keeps its own basis.
  const yaw = (cameraYaw - (ship === undefined ? 0 : 90)) * DEG2RAD;
  const cosY = Math.cos(yaw);
  const sinY = Math.sin(yaw);
  // [/HORIZON-EDIT]
  const cosP = Math.cos(cameraPitch * DEG2RAD);
  const sinP = Math.sin(cameraPitch * DEG2RAD);
  const sphereScale = radius * 0.85;

  const rotateToCamera = ({ x, y, z }) => {
    const x1 = x * cosY - y * sinY;
    const y1 = x * sinY + y * cosY;
    return { x: x1, y: y1 * cosP - z * sinP, z: y1 * sinP + z * cosP };
  };

  const project = ({ x, y, z }) => ({ x: cx + x * sphereScale, y: cy - z * sphereScale, depth: y });
  const projectWorld = (point) => project(rotateToCamera(point));
  const normalize = (v) => {
    const len = Math.hypot(v.x, v.y, v.z);
    return len > 0 ? { x: v.x / len, y: v.y / len, z: v.z / len } : { x: 0, y: 0, z: 0 };
  };

  // Сфера компаса
  ctx.fillStyle = 'rgba(50, 100, 255, 0.2)';
  ctx.beginPath();
  ctx.arc(cx, cy, sphereScale, 0, Math.PI * 2);
  ctx.fill();

  const diskStrokeColor = 'rgba(150, 200, 255, 0.6)';
  const diskLineColor = 'rgba(150, 200, 255, 0.08)';

  drawDisk(ctx, projectWorld, diskStrokeColor, (angle, mult = 1) => ({ x: Math.cos(angle) * mult, y: Math.sin(angle) * mult, z: 0 }));
  drawDisk(ctx, projectWorld, diskLineColor, (angle, mult = 1) => ({ x: Math.cos(angle) * mult, y: 0, z: Math.sin(angle) * mult }));
  drawDisk(ctx, projectWorld, diskLineColor, (angle, mult = 1) => ({ x: 0, y: Math.cos(angle) * mult, z: Math.sin(angle) * mult }));
  drawEquatorSegments(ctx, projectWorld, (angle, mult = 1) => ({ x: Math.cos(angle) * mult, y: Math.sin(angle) * mult, z: 0 }));
  // [HORIZON-EDIT] orbital-flight-6dof
  drawDiskGraduations(ctx, projectWorld, cx, cy, (angle, mult = 1) => ({ x: Math.cos(angle) * mult, y: Math.sin(angle) * mult, z: 0 }), ['0°', '90°', '180°', '270°'], ship !== undefined);
  // [/HORIZON-EDIT]

  // Оси
  ctx.strokeStyle = diskLineColor;
  ctx.lineWidth = 1;
  const drawAxisLine = (p1, p2) => {
    ctx.beginPath();
    ctx.moveTo(p1.x, p1.y);
    ctx.lineTo(p2.x, p2.y);
    ctx.stroke();
  };
  drawAxisLine(projectWorld({ x: -1.15, y: 0, z: 0 }), projectWorld({ x: 1.15, y: 0, z: 0 }));
  drawAxisLine(projectWorld({ x: 0, y: -1.15, z: 0 }), projectWorld({ x: 0, y: 1.15, z: 0 }));

  // Направление корабля
  const headingRad = shipHeading * DEG2RAD;
  const pitchHeadingRad = shipHeadingPitch * DEG2RAD;
  // [HORIZON-EDIT] orbital-flight-6dof
  const [w, x, y, z] = ship?.attitude ?? [];
  const shipDir = normalize(ship?.attitude ? {
    x: 1 - 2 * (y * y + z * z),
    y: 2 * (x * y + w * z),
    z: 2 * (x * z - w * y),
  } : {
    x: Math.cos(pitchHeadingRad) * Math.cos(headingRad),
    y: Math.cos(pitchHeadingRad) * Math.sin(headingRad),
    z: Math.sin(pitchHeadingRad),
  });
  // [/HORIZON-EDIT]

  drawArrowAsPyramid(ctx, projectWorld, shipDir, '#00ff80', 0.06, 0.25, true);
  const noseEnd = projectWorld(shipDir);

  ctx.strokeStyle = '#00ff80';
  ctx.globalAlpha = 0.3;
  ctx.setLineDash([4, 3]);
  ctx.beginPath();
  ctx.moveTo(cx, cy);
  ctx.lineTo(noseEnd.x, noseEnd.y);
  ctx.stroke();
  ctx.setLineDash([]);
  ctx.globalAlpha = 1;

  // Вектор скорости
  if (velMag > 0.5) {
    const velDir = normalize({ x: velX, y: velY, z: velZ });
    drawArrowAsPyramid(ctx, projectWorld, velDir, '#00ffff', 0.06, 0.34, false);
  }

  // Вектор тяги
  if (shuttleThrust > 0) {
    const thrustYawRad = shuttleAngle * DEG2RAD;
    // [HORIZON-EDIT] orbital-flight-6dof
    const thrDir = normalize(ship?.thrust_x !== undefined ? {
      x: ship.thrust_x, y: ship.thrust_y, z: ship.thrust_z,
    } : {
      x: Math.cos(pitchHeadingRad) * Math.cos(thrustYawRad),
      y: Math.cos(pitchHeadingRad) * Math.sin(thrustYawRad),
      z: Math.sin(pitchHeadingRad),
    });
    // [/HORIZON-EDIT]
    const thrEnd = projectWorld(thrDir);

    ctx.strokeStyle = '#ffff00';
    ctx.globalAlpha = 0.5;
    ctx.lineWidth = 2;
    ctx.setLineDash([4, 3]);
    ctx.beginPath();
    ctx.moveTo(cx, cy);
    ctx.lineTo(thrEnd.x, thrEnd.y);
    ctx.stroke();
    ctx.setLineDash([]);
    ctx.globalAlpha = 1;
  }

  // === ИНДИКАТОРЫ СКОРОСТИ И ТЯГИ ===
  const barHeight = sphereScale * 1.8;
  const barLength = 28;
  const barTopY = cy - barHeight / 2;
  const barBotY = cy + barHeight / 2;
  const barWidth = 4;

  ctx.lineCap = 'round';
  ctx.lineWidth = barWidth;

  // 1. Левая шкала (Скорость)
  const velBarX = cx - sphereScale - barLength;
  const velPct = Math.min(100, (velMag / (maxSpeed || 50)) * 100);
  const velFillTop = barBotY - (barHeight) * (velPct / 100);

  ctx.strokeStyle = 'rgba(255, 255, 255, 0.15)';
  ctx.beginPath();
  ctx.moveTo(velBarX, barTopY);
  ctx.lineTo(velBarX, barBotY);
  ctx.stroke();

  ctx.strokeStyle = '#00ffff';
  ctx.beginPath();
  ctx.moveTo(velBarX, barBotY);
  ctx.lineTo(velBarX, velFillTop);
  ctx.stroke();

  ctx.fillStyle = '#00ffff';
  ctx.beginPath();
  ctx.moveTo(velBarX - 2, velFillTop);
  ctx.lineTo(velBarX - 8, velFillTop - 4);
  ctx.lineTo(velBarX - 8, velFillTop + 4);
  ctx.closePath();
  ctx.fill();

  ctx.font = 'bold 10px monospace';
  ctx.textAlign = 'right';
  ctx.fillText(`${Math.round(velMag * 10)}`, velBarX - 12, barTopY + 4);
  ctx.font = '8px monospace';
  ctx.fillStyle = 'rgba(0, 255, 255, 0.7)';
  ctx.fillText('км/с', velBarX - 12, barTopY + 14);

  // 2. Правая шкала (Ускорение/Тяга)
  const thrX = cx + sphereScale + barLength;
  const thrPct = Math.min(100, shuttleThrust);
  const thrFillTop = barBotY - (barHeight) * (thrPct / 100);

  ctx.strokeStyle = 'rgba(255, 255, 255, 0.15)';
  ctx.beginPath();
  ctx.moveTo(thrX, barTopY);
  ctx.lineTo(thrX, barBotY);
  ctx.stroke();

  ctx.strokeStyle = '#ffff00';
  ctx.beginPath();
  ctx.moveTo(thrX, barBotY);
  ctx.lineTo(thrX, thrFillTop);
  ctx.stroke();

  ctx.fillStyle = '#ffff00';
  ctx.beginPath();
  ctx.moveTo(thrX + 2, thrFillTop);
  ctx.lineTo(thrX + 8, thrFillTop - 4);
  ctx.lineTo(thrX + 8, thrFillTop + 4);
  ctx.closePath();
  ctx.fill();

  ctx.font = 'bold 10px monospace';
  ctx.textAlign = 'left';
  ctx.fillStyle = '#ffff00';
  ctx.fillText(`${Math.round(thrPct)}`, thrX + 12, barTopY + 4);
  ctx.font = '8px monospace';
  ctx.fillStyle = 'rgba(255, 255, 0, 0.7)';
  ctx.fillText('тяга %', thrX + 12, barTopY + 14);
}

/**
 * Главная функция отрисовки HUD
 */
export function drawHUD(ctx, props, canvasWidth, canvasHeight) {
  const {
    shuttleAngle = 0, shuttleThrust = 0, shuttleHeading = 0, shuttleHeadingPitch = 0,
    shuttleVelX = 0, shuttleVelY = 0, shuttleVelZ = 0,
    shuttleMaxSpeed = 50,
    cameraYaw = 45, cameraPitch = 30, isDocked = false, autopilotEnabled = false, hasPendingTarget = false,
  } = props;

  const velMag = Math.hypot(shuttleVelX, shuttleVelY, shuttleVelZ);

  // --- ВЕРХНИЙ ЦЕНТР: Статус (Автопилот / Докинг) ---
  let statusText = '';
  let statusColor = '';

  switch (true) {
    case isDocked:
      statusText = 'DOCKED';
      statusColor = 'rgba(255, 80, 80, 1)';
      break;
    case autopilotEnabled:
      statusText = 'AUTOPILOT ENGAGED';
      statusColor = 'rgba(50, 255, 50, 1)';
      break;
    case hasPendingTarget:
      statusText = 'COURSE PENDING';
      statusColor = 'rgba(255, 200, 0, 1)';
      break;
    default:
      break;
  }

  if (statusText) {
    ctx.font = 'bold 13px monospace';
    const textWidth = ctx.measureText(statusText).width;
    const boxW = textWidth + 30;
    const boxX = canvasWidth / 2 - boxW / 2;
    const boxY = 20;

    // Тонкая полупрозрачная плашка
    ctx.fillStyle = 'rgba(10, 15, 30, 0.85)';
    ctx.fillRect(boxX, boxY, boxW, 24);
    ctx.strokeStyle = statusColor.replace('1)', '0.5)');
    ctx.lineWidth = 1;
    ctx.strokeRect(boxX, boxY, boxW, 24);

    ctx.fillStyle = statusColor;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(statusText, canvasWidth / 2, boxY + 12);
    ctx.textBaseline = 'alphabetic';
  }

  // --- НИЖНИЙ ЦЕНТР: Компас ---
  const compassRadius = 60;
  const compassY = canvasHeight - 75;
  const compassX = canvasWidth / 2;

  drawSphereCompass(ctx, compassX, compassY, compassRadius, cameraYaw, cameraPitch,
    shuttleHeading, shuttleHeadingPitch, shuttleThrust, shuttleAngle, velMag, shuttleVelX, shuttleVelY, shuttleVelZ, shuttleMaxSpeed);
}
