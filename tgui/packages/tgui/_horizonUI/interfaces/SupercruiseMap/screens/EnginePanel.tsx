import { useState } from 'react';
import { Box, Button, Table, ProgressBar, Flex } from 'tgui-core/components';

// [HORIZON-EDIT] orbital-flight-6dof
import type { RcsInfo } from '../types';

const waterLabel = (value: number) =>
  value > 0 && value < 0.1 ? '<0.1' : String(Math.round(value * 10) / 10);

const RcsReadout = ({ info }: { info: RcsInfo }) => (
  <section className="orbital-rcs" aria-label="Reaction control">
    <header>
      <strong>RCS</strong>
      <span className={info.ready > 0 ? 'is-ready' : 'is-fault'}>
        {info.ready} / {info.pods.length} ready
      </span>
    </header>
    {info.pods.length === 0 ? (
      <div>No hull pods installed</div>
    ) : (
      <>
        <div className="orbital-rcs-water">
          <span>Water</span>
          <strong>{waterLabel(info.water)} / {waterLabel(info.capacity)} u</strong>
        </div>
        {info.lines.map((line, index) => (
          <div key={index} className="orbital-rcs-line">
            <span>Line {index + 1}</span>
            <meter
              min={0}
              max={Math.max(1, line.capacity)}
              value={line.water}
              aria-label={`Line ${index + 1} water`}
            />
            <span>{line.capacity ? `${waterLabel(line.water)} u` : 'No tank'}</span>
          </div>
        ))}
        {info.pods.map((pod, index) => (
          <div
            className="orbital-rcs-pod"
            key={index}
            title={`Distance from center of mass: ${pod.arm} tiles`}
          >
            <span>{pod.face} {index + 1}</span>
            <span>{pod.line ? `L${pod.line}` : '—'}</span>
            <span className={pod.status === 'Ready' ? 'is-ready' : 'is-fault'}>
              {pod.status}
            </span>
          </div>
        ))}
      </>
    )}
  </section>
);
// [/HORIZON-EDIT]

const ENGINES_PER_PAGE = 12;
const holoPanelStyle = {
  backgroundColor: 'rgba(10, 20, 40, 0.95)',
  border: '1px solid rgba(0, 255, 255, 0.4)',
  boxShadow: '0 0 15px rgba(0, 255, 255, 0.2)',
  borderRadius: '4px',
  padding: '12px',
  width: '360px',
};

export const EnginePanel = (props) => {
  const { engineInfo = [], estThrust = 0, act, isDocked, compact = false } = props;
  const [currentPage, setCurrentPage] = useState(0);

  const totalPages = Math.ceil(engineInfo.length / ENGINES_PER_PAGE);
  const startIndex = currentPage * ENGINES_PER_PAGE;
  const endIndex = startIndex + ENGINES_PER_PAGE;
  const currentEngines = engineInfo.slice(startIndex, endIndex);

  return (
    <Box style={compact ? undefined : holoPanelStyle}>
      {/* [HORIZON-EDIT] orbital-flight-6dof */}
      {compact && props.rcsInfo != null && <RcsReadout info={props.rcsInfo} />}
      {compact && props.thrustOffset != null && (
        <div
          className="orbital-engine-summary"
          title="Offset of available forward thrust from the center of mass, in tiles"
        >
          <span>Thrust axis</span>
          <span>{props.thrustOffset === 0
            ? 'Centered'
            : `${Math.abs(props.thrustOffset)} ${props.thrustOffset > 0 ? 'port' : 'stbd'}`}
          </span>
        </div>
      )}
      {/* [/HORIZON-EDIT] */}
      {compact ? (
        <div className="orbital-engine-summary">
          <span>{engineInfo.length} linked</span>
          {/* [HORIZON-EDIT] orbital-flight-6dof */}
          {engineInfo.some((eng) => !eng.fixed) && <span>Fuel / charge</span>}
          {/* [/HORIZON-EDIT] */}
        </div>
      ) : (
        <Flex justify="space-between" align="center" mb={1}>
          <Flex align="center">
            {/* [HORIZON-EDIT] orbital-flight-6dof */}
            <Box fontSize="0.8em" color="#88ddff" style={{ letterSpacing: '2px' }} bold>
              ENGINE CONTROL
            </Box>
            {/* [/HORIZON-EDIT] */}
          </Flex>
          <Box fontSize="0.7em" color="label">
            {engineInfo.length} LINKED
          </Box>
        </Flex>
      )}

      {engineInfo.length === 0 ? (
        <Box color="label" fontSize="0.8em" textAlign="center" py={2}>
          NO ENGINES DETECTED
        </Box>
      ) : (
        <>
          <Table className={compact ? 'orbital-engine-list' : undefined}>
            {!compact && (
              <Table.Row bold>
                <Table.Cell collapsing color="label" fontSize="0.8em">STATUS</Table.Cell>
                <Table.Cell color="label" fontSize="0.8em">NAME</Table.Cell>
                <Table.Cell color="label" fontSize="0.8em">FUEL / CHARGE</Table.Cell>
              </Table.Row>
            )}
            {currentEngines.map((eng) => {
              const fuelPct = eng.maxFuel > 0 ? (eng.fuel / eng.maxFuel) * 100 : 0;
              return (
                <Table.Row key={eng.ref} className="candystripe">
                  <Table.Cell collapsing>
                    {/* [HORIZON-EDIT] orbital-flight-6dof */}
                    {eng.fixed ? <Box color="label" fontSize="0.75em">FIXED</Box> : (
                      <Button
                        color={eng.enabled ? 'good' : 'bad'}
                        icon={compact ? undefined : eng.enabled ? 'toggle-on' : 'toggle-off'}
                        disabled={isDocked}
                        tooltip={isDocked ? "Cannot toggle while docked" : "Toggle Engine"}
                        tooltipPosition="right"
                        onClick={() => act('toggle_engine', { engine: eng.ref })}
                      >
                        {compact ? (eng.enabled ? 'ON' : 'OFF') : undefined}
                      </Button>
                    )}
                    {/* [/HORIZON-EDIT] */}
                  </Table.Cell>
                  <Table.Cell verticalAlign="middle">
                    <Box fontSize="0.85em" color="white" bold>
                      {compact || eng.name.length < 16 ? eng.name : eng.name.slice(0, 12) + '...'}
                    </Box>
                    {/* [HORIZON-EDIT] orbital-flight-6dof */}
                    {eng.face && <Box color="label" fontSize="0.75em">{eng.face} exhaust</Box>}
                    {!!eng.hasSmes && <Box fontSize="0.6em" color="cyan" bold>SMES LINK</Box>}
                    {eng.mount && eng.mount !== 'Clear' ? (
                      <Box color="orange" bold fontSize="0.8em">{eng.mount}</Box>
                    ) : !eng.connected && !!eng.enabled && (
                      <Box fontSize="0.7em" color="red" bold>OFFLINE</Box>
                    )}
                    {/* [/HORIZON-EDIT] */}
                  </Table.Cell>
                  <Table.Cell verticalAlign="middle">
                    {/* [HORIZON-EDIT] orbital-flight-6dof */}
                    {eng.fixed ? null : eng.maxFuel > 1 ? (
                      <ProgressBar
                        ranges={{ good: [50, Infinity], average: [25, 50], bad: [-Infinity, 25] }}
                        maxValue={100}
                        minValue={0}
                        value={fuelPct}
                      >
                        {Math.round(fuelPct)}%
                      </ProgressBar>
                    ) : (
                      <Box fontSize="0.7em" color="red" bold>NO CAPACITOR</Box>
                    )}
                    {/* [/HORIZON-EDIT] */}
                  </Table.Cell>
                </Table.Row>
              );
            })}
          </Table>

          {/* Пагинация */}
          {totalPages > 1 && (
            <Flex justify="space-between" align="center" mt={1}>
              <Button
                compact
                icon="chevron-left"
                color="transparent"
                disabled={currentPage === 0}
                onClick={() => setCurrentPage(p => p - 1)}
              >
                PREV
              </Button>
              <Box fontSize="0.7em" color="label" bold>
                PAGE {currentPage + 1} / {totalPages}
              </Box>
              <Button
                compact
                color="transparent"
                disabled={currentPage >= totalPages - 1}
                onClick={() => setCurrentPage(p => p + 1)}
              >
                NEXT
                <Box as="span" className="fa fa-chevron-right" ml={1} />
              </Button>
            </Flex>
          )}

          <Table mt={1}>
            <Table.Row>
              <Table.Cell colSpan={2} fontSize="0.8em" color="label" bold>
                {/* [HORIZON-EDIT] orbital-flight-6dof */}
                {compact ? 'Forward accel.' : 'FORWARD ACCELERATION'}
                {/* [/HORIZON-EDIT] */}
              </Table.Cell>
              <Table.Cell fontSize="0.9em" color="cyan" bold>
                {/* [HORIZON-EDIT] orbital-flight-6dof */}
                {estThrust.toFixed(2)} ou/s²
                {/* [/HORIZON-EDIT] */}
              </Table.Cell>
            </Table.Row>
          </Table>
        </>
      )}
    </Box>
  );
};
