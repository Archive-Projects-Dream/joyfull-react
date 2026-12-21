// [HORIZON-EDIT] orbital-telecomms
import { useState } from 'react';
import type { FleetPreset } from '../types';

type Ship = {
  name: string;
  id: string;
  serverId?: string | null;
  member: boolean | number;
  revision: number;
};

export type FleetData = {
  faction: string;
  version: number;
  authorized: boolean | number;
  ships: Ship[];
  preset?: FleetPreset | null;
};

type Props = {
  data: FleetData;
  act: (action: string, params: Record<string, unknown>) => void;
};

export function FleetCodes({ data, act }: Props) {
  const { authorized, faction, version, ships, preset } = data;
  const [pending, setPending] = useState<{ version: number; ship?: Ship }>();
  const confirming = !!authorized && pending?.version === version;
  const target = confirming ? pending?.ship : undefined;
  const valid = !target || ships.some((s) => s.id === target.id && !!s.member && s.revision === target.revision);
  const confirm = () => {
    if (!confirming || !valid) return;
    if (target) {
      act('revoke', { id: target.id, revision: target.revision, version, confirm: 1 });
    } else {
      act('rotate', { version, confirm: 1 });
    }
    setPending(undefined);
  };
  return (
    <section className="orbital-hardware orbital-fleet" aria-label="Fleet codes">
      <div className="orbital-hud-heading">
        <h2>{faction} · Fleet codes</h2>
        <span>v{version}</span>
      </div>
      {!!preset && (
        <div className="orbital-device">
          <strong>Port frequency preset</strong>
          <div className="orbital-device-header">
            <span>Fleet radio</span>
            <strong>{(preset.carrier / 10).toFixed(1)} MHz</strong>
          </div>
          <div className="orbital-device-header">
            <span>Transponder</span>
            <strong>{(preset.transponder / 10).toFixed(1)} MHz</strong>
          </div>
          <small>Register the docked ship here. On board, tune Radio to the fleet preset, set the transponder in Hardware and program the personal keys in Keys.</small>
        </div>
      )}
      {!authorized ? (
        <div className="orbital-device">
          <strong className="is-warning">Command access locked</strong>
          <small>Hold or wear a {faction} fleet command ID.</small>
        </div>
      ) : (
        <div className="orbital-radio">
          {confirming ? (
            <div className="orbital-device" role="alert">
              <strong className="is-warning">
                {target ? `Revoke ${target.name}?` : `Rotate ${faction} to v${version + 1}?`}
              </strong>
              <small>
                {!valid ? 'Registration changed. Cancel and select the ship again.'
                  : target ? 'This ship loses fleet transmit and updates. Rotate the code to invalidate captured keys.'
                  : 'All fleet transmitters will stop until crews sync their servers and reprogram keys. Crew radio stays online.'}
              </small>
              <div className="orbital-device-header">
                <button type="button" onClick={() => setPending(undefined)}>Cancel</button>
                <button type="button" disabled={!valid} onClick={confirm}>
                  {target ? 'Confirm revocation' : 'Confirm rotation'}
                </button>
              </div>
            </div>
          ) : (
            <div className="orbital-device">
              <div className="orbital-device-header">
                <strong className="is-live">Command ID verified</strong>
                <button type="button" onClick={() => setPending({ version })}>Rotate code</button>
              </div>
              <small>Revoke captured ships before rotating the code.</small>
            </div>
          )}
          {[false, true].map((member) => {
            const group = ships.filter((ship) => !!ship.member === member);
            return (
              <div className="orbital-device" key={String(member)}>
                <strong>{member ? 'Registered ships' : 'Docked · unassigned'} ({group.length})</strong>
                {!group.length && <small>{member ? 'No registered servers' : 'No powered servers awaiting registration'}</small>}
                {group.map(({ id, name, revision, serverId }) => (
                  <div className="orbital-device-header" key={id}>
                    <span>{name} · ID {id.replace(/^orbital_/, '')}</span>
                    <button type="button" disabled={confirming}
                      onClick={() => member
                        ? setPending({ version, ship: { id, name, revision, member } })
                        : act('enroll', { id, serverId, revision, version })}>
                      {member ? 'Revoke' : 'Register'}
                    </button>
                  </div>
                ))}
              </div>
            );
          })}
        </div>
      )}
    </section>
  );
}
// [/HORIZON-EDIT]
