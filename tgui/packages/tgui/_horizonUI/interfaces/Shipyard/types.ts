/**
 * Data contracts for the shipyard terminal (the spaceport sales.dm ui_data / ui_static_data,
 * shaped after Voidcrew's LobbyTerminal types).
 */
import type { BooleanLike } from 'tgui-core/react';

/** [job title, slots] */
export type CrewLine = [string, number];

export type FittingOption = {
  id: string;
  name: string;
  description: string;
};

export type SectionData = {
  id: string;
  name: string;
  options: FittingOption[];
};

/** A hull as the catalog sends it (Voidcrew's Hull, cost in credits). */
export type Hull = {
  id: string;
  name: string;
  short: string;
  desc: string;
  /** Credits. */
  cost: number;
  width: number;
  height: number;
  berths: number;
  jobs: CrewLine[];
  sections: SectionData[];
};

export type Dock = {
  id: string;
  name: string;
  width: number;
  height: number;
  ship: string | null;
  available: BooleanLike;
};

export type YardData = {
  catalog?: Hull[];
  /** The ID's bank balance, or null with no account (LEDGER OFFLINE). */
  balance: number | null;
  ledger: 'ok' | 'off';
  busy: BooleanLike;
  docks?: Dock[];
  /** The last commission's result line. */
  result?: string | null;
};

/** The bill the page built from the shelf; the server works it out again on commission. */
export type BillLine = {
  id: string;
  kind: string;
  name: string;
  cost?: number;
  word?: string;
};

export type Bill = {
  lines: BillLine[];
  total: number;
};
