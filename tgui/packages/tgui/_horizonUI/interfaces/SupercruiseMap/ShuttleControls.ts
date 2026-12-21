import { useState, useEffect, useCallback, useRef } from 'react';

// [HORIZON-EDIT] orbital-flight-6dof
function setHeldTurns(
  keys: Record<string, boolean>,
  act: (action: string, payload: { enable: boolean }) => void,
  enable: boolean,
) {
  if (keys.w || keys.ц) act('toggle_rotate_pitch_up', { enable });
  if (keys.s || keys.ы) act('toggle_rotate_pitch_down', { enable });
  if (keys.a || keys.ф) act('toggle_rotate_left', { enable });
  if (keys.d || keys.в) act('toggle_rotate_right', { enable });
}
// [/HORIZON-EDIT]

export const useShuttleControls = (
  act: (action: string, payload?: any) => void,
  linkedToShuttle: boolean,
  isDocked: boolean,
  shuttleAngle: number,
  shuttlePitch: number,
  // [HORIZON-EDIT] orbital-flight-6dof
  shuttleThrust: number,
  threeScene = false,
  // [/HORIZON-EDIT]
  // [HORIZON-EDIT] orbital-signals
  initialZoom = 1,
  // [/HORIZON-EDIT]
) => {
  const [cameraYaw, setCameraYaw] = useState(45);
  const [cameraPitch, setCameraPitch] = useState(30);
  // [HORIZON-EDIT] orbital-signals
  const [zoomScale, setZoomScale] = useState(initialZoom);
  // [/HORIZON-EDIT]
  const [activeKeys, setActiveKeys] = useState<Record<string, boolean>>({});
  const keysRef = useRef<Record<string, boolean>>({});
  // [HORIZON-EDIT] orbital-flight-6dof
  // A throttle or telemetry update must not release a held roll command.
  const send = useRef(act);
  send.current = act;
  useEffect(() => {
    if (!threeScene || !linkedToShuttle || isDocked) return;
    const held = new Set<string>();
    const roll = (event: KeyboardEvent) => {
      const action = event.code === 'KeyZ' ? 'toggle_rotate_roll_left'
        : event.code === 'KeyC' ? 'toggle_rotate_roll_right' : null;
      if (!action) return;
      const enable = event.type === 'keydown';
      if (enable) {
        if (event.repeat || event.ctrlKey || event.altKey || event.metaKey || held.has(action)) return;
        if (document.activeElement?.matches('input, textarea, select, [contenteditable="true"]')) return;
        held.add(action);
      } else if (!held.delete(action)) {
        return;
      }
      event.preventDefault();
      send.current(action, { enable });
    };
    const release = () => {
      for (const action of held) send.current(action, { enable: false });
      held.clear();
      if (keysRef.current.shift) {
        send.current('set_rcs', { sx: 0, sy: 0, sz: 0, power: 0 });
      } else {
        setHeldTurns(keysRef.current, send.current, false);
      }
      keysRef.current = {};
      setActiveKeys({});
    };
    window.addEventListener('keydown', roll);
    window.addEventListener('keyup', roll);
    window.addEventListener('blur', release);
    return () => {
      window.removeEventListener('keydown', roll);
      window.removeEventListener('keyup', roll);
      window.removeEventListener('blur', release);
      release();
    };
  }, [threeScene, linkedToShuttle, isDocked]);
  // [/HORIZON-EDIT]
  const rcsKeys = ['w', 's', 'a', 'd', 'ц', 'ы', 'ф', 'в', ' ', 'control'];

  useEffect(() => {
    if (isDocked || !linkedToShuttle) {
      keysRef.current = {};
      setActiveKeys({});
    }
  }, [isDocked, linkedToShuttle]);

  // Хелпер: собирает и отправляет на сервер единый вектор стрейфа
  const calculateRcsVector = () => {
    let sx = 0, sy = 0, sz = 0;
    // Проверяем все возможные нажатия (if нужен, т.к. кнопки могут быть зажаты одновременно)
    if (keysRef.current['a'] || keysRef.current['ф']) sx -= 1;
    if (keysRef.current['d'] || keysRef.current['в']) sx += 1;
    if (keysRef.current[' ']) sy += 1; // Space = Up
    if (keysRef.current['control']) sy -= 1; // Ctrl = Down
    if (keysRef.current['w'] || keysRef.current['ц']) sz += 1;
    if (keysRef.current['s'] || keysRef.current['ы']) sz -= 1;

    if (sx === 0 && sy === 0 && sz === 0) {
      act('set_rcs', { sx: 0, sy: 0, sz: 0, power: 0 });
    } else {
      act('set_rcs', { sx, sy, sz, power: 10 });
    }
  };

  useEffect(() => {
    const handleKeyDown = (event: KeyboardEvent) => {
      if (!linkedToShuttle || isDocked || event.repeat) return;
      const target = document.activeElement;
      if (target && ['INPUT', 'TEXTAREA', 'SELECT'].includes(target.tagName)) return;
      const key = event.key.toLowerCase();
      if (keysRef.current[key]) return;
      keysRef.current[key] = true;
      setActiveKeys(prev => ({ ...prev, [key]: true }));

      // === РЕЖИМ RCS (Стрейф) ===
      if (keysRef.current['shift']) {
        // [HORIZON-EDIT] orbital-flight-6dof
        // Releasing a movement key during strafe won't send a turn release.
        if (threeScene && key === 'shift' && rcsKeys.some(k => keysRef.current[k])) {
          setHeldTurns(keysRef.current, act, false);
          calculateRcsVector();
          return;
        }
        // [/HORIZON-EDIT]
        if (rcsKeys.includes(key)) {
          event.preventDefault();
          calculateRcsVector();
        }
        return;
      }

      // === ОБЫЧНОЕ УПРАВЛЕНИЕ ===
      switch (key) {
        case 'w': case 'ц':
          event.preventDefault();
          act('toggle_rotate_pitch_up', { enable: true });
          break;
        case 's': case 'ы':
          event.preventDefault();
          act('toggle_rotate_pitch_down', { enable: true });
          break;
        case 'a': case 'ф':
          event.preventDefault();
          act('toggle_rotate_left', { enable: true });
          break;
        case 'd': case 'в':
          event.preventDefault();
          act('toggle_rotate_right', { enable: true });
          break;
        case 'q':
          event.preventDefault();
          act('set_thrust', { angle: shuttleAngle, power: Math.max(shuttleThrust - 10, 0), pitch: shuttlePitch || 0 });
          break;
        case 'e':
          event.preventDefault();
          act('set_thrust', { angle: shuttleAngle, power: Math.min(shuttleThrust + 10, 100), pitch: shuttlePitch || 0 });
          break;
        case 'x':
          event.preventDefault();
          act('kill_thrust');
          break;
      }
    };

    const handleKeyUp = (event: KeyboardEvent) => {
      if (!linkedToShuttle || isDocked) return;
      const key = event.key.toLowerCase();

      keysRef.current[key] = false;
      setActiveKeys(prev => ({ ...prev, [key]: false }));

      // === ВЫХОД ИЗ РЕЖИМА RCS ===
      if (key === 'shift') {
        act('set_rcs', { sx: 0, sy: 0, sz: 0, power: 0 });

        // [HORIZON-EDIT] orbital-flight-6dof
        setHeldTurns(keysRef.current, act, true);
        // [/HORIZON-EDIT]
        return;
      }

      // === ОБНОВЛЕНИЕ ВЕКТОРА RCS ===
      if (keysRef.current['shift']) {
        if (rcsKeys.includes(key)) {
          calculateRcsVector();
        }
        return;
      }

      // === ОБЫЧНОЕ УПРАВЛЕНИЕ (Отпускание) ===
      switch (key) {
        case 'w': case 'ц': act('toggle_rotate_pitch_up', { enable: false }); break;
        case 's': case 'ы': act('toggle_rotate_pitch_down', { enable: false }); break;
        case 'a': case 'ф': act('toggle_rotate_left', { enable: false }); break;
        case 'd': case 'в': act('toggle_rotate_right', { enable: false }); break;
      }
    };

    window.addEventListener('keydown', handleKeyDown);
    window.addEventListener('keyup', handleKeyUp);

    return () => {
      window.removeEventListener('keydown', handleKeyDown);
      window.removeEventListener('keyup', handleKeyUp);
    };
  // [HORIZON-EDIT] orbital-flight-6dof
  }, [linkedToShuttle, isDocked, act, shuttleAngle, shuttlePitch, shuttleThrust, threeScene]);
  // [/HORIZON-EDIT]

  const clampPitch = (value: number) => Math.max(5, Math.min(85, value));

  const rotateCamera = useCallback((dyaw: number, dpitch: number) => {
    setCameraYaw((prev) => (prev + dyaw + 360) % 360);
    setCameraPitch((prev) => clampPitch(prev + dpitch));
  }, []);

  // [HORIZON-EDIT] orbital-signals
  const handleZoom = useCallback((factor: number) => {
    setZoomScale((prev) => Math.max(threeScene ? 0.045 : 0.1, Math.min(10, prev * factor)));
  }, [threeScene]);
  // [/HORIZON-EDIT]

  return { cameraYaw, cameraPitch, zoomScale, rotateCamera, handleZoom, activeKeys };
};
