import { Box, Button, Flex } from 'tgui-core/components';
// [HORIZON-EDIT] orbital-flight-6dof
import { OrbitStatus } from './OrbitControls';
// [/HORIZON-EDIT]

const holoPanelStyle = (color: string) => ({
  backgroundColor: `rgba(${color}, 0.1)`,
  border: `1px solid rgba(${color}, 0.4)`,
  boxShadow: `inset 0 0 15px rgba(${color}, 0.1), 0 0 5px rgba(${color}, 0.2)`,
  padding: '8px',
  marginBottom: '8px',
});

export const NavigationStatus = (props) => {
  const {
    isDocked, dockedStation, hasPendingTarget,
    pendingTargetX, pendingTargetY, pendingTargetZ,
    autopilotMode, targetObjectId,
    targetX, targetY, targetZ, act
  } = props;

  if (isDocked) {
    return (
      <Box style={holoPanelStyle('255, 50, 50')}>
        <Flex justify="space-between" align="center">
          <Box>
            {/* [HORIZON-EDIT] orbital-flight-6dof */}
            <Box fontSize="0.7em" color="red" style={{ letterSpacing: '2px' }}>STATUS: DOCKED</Box>
            {/* [/HORIZON-EDIT] */}
            <Box fontSize="1em" color="white" bold mt={0.5}>{dockedStation}</Box>
          </Box>
          <Button compact icon="anchor" color="red" onClick={() => act('undock')}>
            UNDOCK
          </Button>
        </Flex>
      </Box>
    );
  }

  // Состояние 1: Цель выбрана, ожидаем выбора режима автопилота
  if (hasPendingTarget) {
    const isObjectTarget = targetObjectId != null;

    return (
      <Box style={holoPanelStyle('255, 200, 0')}>
        {/* [HORIZON-EDIT] orbital-flight-6dof */}
        <Box fontSize="0.7em" color="yellow" style={{ letterSpacing: '2px' }} mb={0.5}>TARGET PENDING</Box>
        {/* [/HORIZON-EDIT] */}
        <Box fontFamily="monospace" fontSize="0.85em" color="#ffcc00" mb={1}>
          {isObjectTarget ? "OBJECT LOCKED" : `X: ${pendingTargetX?.toFixed(0)} | Y: ${pendingTargetY?.toFixed(0)} | Z: ${(pendingTargetZ || 0).toFixed(0)}`}
        </Box>
        <Flex direction="column" gap={1}>
          <Button fluid compact icon="check" color="green" onClick={() => act('setAutopilotMode', { mode: 1 })}>
            CONFIRM TRAVEL
          </Button>

          {/* Кнопки Орбиты и Удержания доступны только для объектов (планет/станций) */}
          {isObjectTarget && (
            <>
              {/* [HORIZON-EDIT] orbital-flight-6dof */}
              <Button fluid compact icon="sync" color="blue" onClick={props.onSetOrbit ?? (() => act('setAutopilotMode', { mode: 2, orbitRadius: 150 }))}>
                {props.onSetOrbit ? 'SET ORBIT…' : 'ENTER ORBIT (150km)'}
              </Button>
              {/* [/HORIZON-EDIT] */}
              <Button fluid compact icon="hand" color="purple" onClick={() => act('setAutopilotMode', { mode: 3 })}>
                HOLD POSITION
              </Button>
            </>
          )}

          <Button fluid compact icon="xmark" color="red" onClick={() => act('clearPendingTarget')}>ABORT</Button>
        </Flex>
      </Box>
    );
  }

  // Состояние 2: Автопилот включен и работает
  if (autopilotMode > 0) {
    // [HORIZON-EDIT] orbital-flight-6dof
    if (props.orbitPlan) {
      return <OrbitStatus plan={props.orbitPlan} onLeave={() => act('leave_orbit')} />;
    }
    // [/HORIZON-EDIT]
    let modeText = '';
    let modeColor = '50, 255, 50';

    if (autopilotMode === 1) modeText = 'AUTOPILOT: TRAVEL';
    if (autopilotMode === 2) modeText = 'AUTOPILOT: ORBIT';
    if (autopilotMode === 3) modeText = 'AUTOPILOT: HOLD';

    return (
      <Box style={holoPanelStyle(modeColor)}>
        {/* [HORIZON-EDIT] orbital-flight-6dof */}
        <Box fontSize="0.7em" color="green" style={{ letterSpacing: '2px' }} mb={0.5}>{modeText}</Box>
        {/* [/HORIZON-EDIT] */}
        <Box fontFamily="monospace" fontSize="0.85em" color="#33ff33" mb={1}>
          TGT: {targetX?.toFixed(0)} | {targetY?.toFixed(0)} | {(targetZ || 0).toFixed(0)}
        </Box>
        <Button fluid compact icon="xmark" color="red" onClick={() => act('clearPendingTarget')}>DISENGAGE AUTOPILOT</Button>
      </Box>
    );
  }

  // Состояние 3: Ничего не выбрано
  if (props.compact) {
    return <p className="orbital-hud-note">Right-click map to set course.</p>;
  }
  return (
    <Box style={holoPanelStyle('150, 150, 255')}>
      {/* [HORIZON-EDIT] orbital-flight-6dof */}
      <Box fontSize="0.7em" color="#aaaaff" style={{ letterSpacing: '2px' }}>NAVIGATION</Box>
      {/* [/HORIZON-EDIT] */}
      <Box fontSize="0.8em" color="#88ddff" mt={0.5}>Right-click map to set course.</Box>
    </Box>
  );
};
