// [HORIZON-EDIT] orbital-signals
import { useEffect, useState } from 'react';
import type { AimAngles, SignalDevice, SupercruiseMapData } from '../types';

type Props = {
  data: Partial<SupercruiseMapData>;
  act: (action: string, payload: Record<string, unknown>) => void;
  focused?: SignalDevice;
  onFocus?: (device: SignalDevice) => void;
  contactAim?: AimAngles;
  following?: { id: string; name: string };
  lost?: boolean;
  aiming?: boolean;
  onManual?: () => void;
  onSight?: () => void;
};

const labels = {
  radar: ['Radar', 'Active', 'Standby'],
  transponder: ['Transponder', 'On air', 'Silent'],
  tightbeam: ['Tightbeam', 'Ready', 'Parked'],
};

function Tuner({ data, device, act }: Props & { device: SignalDevice }) {
  const { minChannel, maxChannel, canTune, tuningBypassed } = data;
  const current = ((device.channel ?? 0) / 10).toFixed(1);
  const [draft, setDraft] = useState(current);
  const channel = Number(draft.replace(',', '.')) * 10;
  const valid = /^\d{3}([.,]\d)?$/.test(draft) && Number.isInteger(channel)
    && minChannel !== undefined && maxChannel !== undefined
    && channel >= minChannel && channel <= maxChannel;
  const ready = device.state === 'Ready';
  const editable = ready && !!canTune;
  const apply = () => {
    if (editable && valid && channel !== device.channel) {
      act('tune_transponder', { id: device.id, previous: device.channel, channel });
    }
  };
  return (
    <>
      <div className="orbital-frequency">
        <input
          aria-label="Transponder frequency in MHz"
          inputMode="decimal"
          maxLength={5}
          disabled={!editable}
          value={editable ? draft : current}
          aria-invalid={editable && !valid}
          onChange={(event) => setDraft(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === 'Enter') apply();
            if (event.key === 'Escape') setDraft(current);
          }}
        />
        <span>MHz</span>
        <button type="button" disabled={!editable || !valid || channel === device.channel}
          onClick={apply}>Tune</button>
      </div>
      {ready && (
        <small className={tuningBypassed || (editable && !valid) ? 'is-warning' : ''}>
          {!canTune ? 'Owner or captain ID required'
            : !valid ? `Use ${Number(minChannel) / 10}–${Number(maxChannel) / 10} MHz · 0.1 step`
            : tuningBypassed ? 'Frequency lock bypassed'
            : device.enabled && !data.signalSilence ? 'Transmit & receive' : 'Receive only'}
        </small>
      )}
    </>
  );
}

export function pointingCommand(device: SignalDevice, [azimuth, elevation]: AimAngles, sector = true) {
  return { id: device.id, revision: device.revision, azimuth, elevation, sector: sector ? 1 : 0 };
}

function PointingPanel({ data, act, device, contactAim, onFocus, following,
  lost, aiming, onManual, onSight }: Props & { device: SignalDevice }) {
  const radar = device.kind === 'radar';
  const [draft, setDraft] = useState<{ az: string; el: string; revision?: number }>();
  const angles = draft && draft.revision === device.revision ? draft : {
    az: String(device.azimuth ?? 0), el: String(device.elevation ?? 0), revision: device.revision,
  };
  const az = Number(angles.az.replace(',', '.'));
  const el = Number(angles.el.replace(',', '.'));
  const valid = [angles.az, angles.el].every((v) => /^-?\d{1,3}([.,]\d)?$/.test(v))
    && az >= 0 && az <= 360 && Math.abs(el) <= 90;
  const dirty = !valid || az !== device.azimuth || el !== device.elevation;
  const point = (aim: AimAngles, sector = true) => {
    if (!radar) onManual?.();
    onFocus?.(device);
    act('point_instrument', pointingCommand(device, aim, sector));
  };
  const [message, setMessage] = useState('');
  // A disappearing or newly selected contact must never silently repurpose a draft.
  const [recipient, setRecipient] = useState<string>();
  const changed = !!message.trim() && recipient !== following?.id;
  const [submitted, setSubmitted] = useState('');
  const log = data.beamLog ?? [];
  const latest = log[log.length - 1];
  // A rejected or stale command must leave the draft available for retry.
  useEffect(() => {
    if (submitted && latest?.outgoing && latest.text === submitted && data.beamCooling) {
      setMessage((text) => text.trim() === submitted ? '' : text);
      setSubmitted('');
    }
  }, [latest?.outgoing, latest?.text, submitted, data.beamCooling]);
  const blocked = aiming ? 'Aiming' : lost ? 'Lost' : changed ? 'Changed'
    : data.signalSilence ? 'Silent' : data.isDocked ? 'Docked'
    : data.beamCooling ? 'Wait' : dirty && !following ? 'Set aim' : '';
  const send = () => {
    if (!message.trim() || blocked) return;
    setSubmitted(message.trim());
    act('send_tightbeam', { id: device.id, revision: device.revision, message: message.trim(),
      ...(following && { trackId: following.id }) });
  };
  return (
    <div className={radar ? 'orbital-pointing is-radar' : 'orbital-pointing is-tightbeam'}>
      <div className="orbital-device-header">
        <strong>{radar ? 'Radar sector' : 'Tightbeam'}</strong>
        <span>{radar ? '60°' : `${data.tightbeamRange} km`}</span>
      </div>
      {following && contactAim && <div className="orbital-beam-follow">
        <span>Tracking {following.name} · {contactAim[0]}° / {contactAim[1]}°</span>
        <button type="button" onClick={onManual}>Manual</button>
      </div>}
      {!following && <div className="orbital-angles">
        <label>AZ °<input aria-label="Azimuth" value={angles.az} inputMode="decimal"
          onChange={(e) => setDraft({ ...angles, az: e.target.value })} /></label>
        <label>EL °<input aria-label="Elevation" value={angles.el} inputMode="decimal"
          onChange={(e) => setDraft({ ...angles, el: e.target.value })} /></label>
        <button type="button" disabled={!valid || (!dirty && (!radar || !!device.sector))}
          onClick={() => point([az, el])}>{radar ? 'Sector' : 'Set aim'}</button>
      </div>}
      {!following && !valid && <small className="is-warning">AZ 0–360° · EL −90–90°</small>}
      <div className="orbital-device-header">
        {onSight && <button type="button" disabled={aiming} onClick={onSight}>Camera aim</button>}
        {onFocus && !following && <button type="button" disabled={!contactAim}
          onClick={() => contactAim && point(contactAim)}>Aim at contact</button>}
        {radar && <button type="button" aria-pressed={!device.sector}
          onClick={() => point([device.azimuth ?? 0, device.elevation ?? 0], false)}>360°</button>}
      </div>
      {onFocus && !following && !aiming && <small>RMB to aim · Ctrl + RMB for height</small>}
      {!radar && (
        <>
          {changed && !lost && <button type="button" onClick={() => setRecipient(following?.id)}>
            {following ? 'Use selected contact' : 'Use manual aim'}
          </button>}
          <div className="orbital-beam-compose">
            <input type="text" aria-label="Tightbeam message" placeholder="Directional text"
              maxLength={data.beamTextLimit} value={message}
              onChange={(e) => {
                if (!message.trim()) setRecipient(following?.id);
                setMessage(e.target.value);
              }}
              onKeyDown={(e) => { if (e.key === 'Enter') send(); }} />
            <button type="button" disabled={!!blocked || !message.trim()} onClick={send}>{blocked || 'Send'}</button>
          </div>
          <div className="orbital-beam-log" aria-label="Tightbeam history">
            {log.slice().reverse().map((entry, index) => (
              <div key={index}>
                <span>{entry.outgoing ? 'TX' : 'RX'} · {entry.azimuth}° / {entry.elevation}°</span>
                {!entry.outgoing && <button type="button" title="Point along return bearing"
                  onClick={() => point([entry.azimuth, entry.elevation])}>Aim back</button>}
                <div>{entry.text}</div>
              </div>
            ))}
          </div>
        </>
      )}
    </div>
  );
}

export function SignalHardware(props: Props) {
  const { data, act, focused, onFocus } = props;
  const devices = data.signalHardware ?? [];
  const counts = { radar: 0, transponder: 0, tightbeam: 0 };
  const active = onFocus ? focused : devices[0];
  const silent = !!data.signalSilence;
  return (
    <section className="orbital-hardware" aria-label="Ship hardware">
      <div className="orbital-hud-heading">
        <h2>Hardware</h2>
        {!!data.linkedToShuttle && (!!data.signalConsole || silent) && (
          <button type="button" className="orbital-silence" aria-pressed={silent}
            onClick={() => act('set_signal_silence', { shipId: data.signalShipId, enabled: silent ? 0 : 1 })}>
            {silent ? 'End silence' : 'Go silent'}
          </button>
        )}
      </div>
      {silent && <p className="is-warning">Silent · receive only</p>}
      {!devices.length && <p>{data.linkedToShuttle ? 'No devices installed' : 'No ship linked'}</p>}
      {devices.map((device) => {
        const [label, on, off] = labels[device.kind];
        const index = ++counts[device.kind];
        const ready = device.state === 'Ready';
        const name = index > 1 ? `${label} ${index}` : label;
        return (
          <div className={'orbital-device is-' + device.kind} key={device.id}>
            <div className="orbital-device-header">
              {onFocus && device.kind !== 'transponder' ? (
                <button type="button" className="orbital-mount" aria-label={'Aim ' + name}
                  aria-pressed={active?.id === device.id} disabled={!ready || !device.enabled}
                  onClick={() => onFocus(device)}>
                  <svg viewBox="0 0 16 16" width="14" height="14" aria-hidden="true">
                    <circle cx="8" cy="8" r="5" />
                    <path d="M8 0v5M8 11v5M0 8h5M11 8h5" />
                  </svg>
                  {name}
                </button>
              ) : <strong>{name}</strong>}
              <button type="button" aria-label={name} aria-pressed={ready && !!device.enabled}
                disabled={!ready} onClick={() => act('set_signal_device', {
                  id: device.id, enabled: device.enabled ? 0 : 1,
                })}>
                {!ready ? 'Offline' : device.enabled ? (silent && device.kind !== 'tightbeam' ? 'Muted' : on) : off}
              </button>
            </div>
            {!ready && <small className="is-warning">{device.state}</small>}
            {device.kind === 'transponder' && (
              <Tuner key={device.channel} device={device} data={data} act={act} />
            )}
            {ready && device.kind === 'radar' && (
              <small>{data.sensorRange} km · {device.enabled && !silent
                ? device.sector ? 'Sector 60°' : 'All directions' : 'No emission'}</small>
            )}
            {ready && device.kind === 'tightbeam' && (
              <small>{!device.enabled ? 'Gimbal disabled' :
                active?.id === device.id && props.following ? 'Following selected contact' :
                active?.id !== device.id && data.beamLog?.some((entry) => !entry.outgoing)
                  ? 'RX · Open message history' : `AZ ${device.azimuth}° · EL ${device.elevation}°`}</small>
            )}
          </div>
        );
      })}
      {active && active.kind !== 'transponder' && active.state === 'Ready' && !!active.enabled
        && <PointingPanel key={active.id} {...props} device={active} />}
    </section>
  );
}
// [/HORIZON-EDIT]
