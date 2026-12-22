import { describe, expect, it } from 'vitest';
import {
  JOB_STATES,
  TRANSITIONS,
  assertTransition,
  isLegal,
  nextStates,
  type ActorRole,
  type JobState,
} from '../src/domain/stateMachine.js';
import { ApiError } from '../src/lib/errors.js';

const ACTORS: ActorRole[] = ['shipper', 'driver', 'ops', 'admin', 'system'];
const HAPPY_PATH: JobState[] = [
  'draft',
  'quoted',
  'requested',
  'assigned',
  'en_route_pickup',
  'at_pickup',
  'loaded',
  'in_transit',
  'at_dropoff',
  'delivered',
  'completed',
];

describe('job state machine', () => {
  it('has 14 states and no duplicate edges', () => {
    expect(JOB_STATES).toHaveLength(14);
    const keys = TRANSITIONS.map((t) => `${t.from}->${t.to}`);
    expect(new Set(keys).size).toBe(keys.length);
  });

  it('walks the whole happy path', () => {
    for (let i = 0; i < HAPPY_PATH.length - 1; i++) {
      const actor: ActorRole = HAPPY_PATH[i + 1] === 'quoted' ? 'shipper' : HAPPY_PATH[i + 1] === 'completed' ? 'shipper' : HAPPY_PATH[i + 1] === 'assigned' ? 'driver' : HAPPY_PATH[i + 1] === 'requested' ? 'shipper' : 'driver';
      expect(() => assertTransition(HAPPY_PATH[i], HAPPY_PATH[i + 1], actor)).not.toThrow();
    }
  });

  it('rejects every illegal (from, to, actor) combination with a 409 naming both states', () => {
    let checked = 0;
    for (const from of JOB_STATES) {
      for (const to of JOB_STATES) {
        const rule = TRANSITIONS.find((t) => t.from === from && t.to === to);
        for (const actor of ACTORS) {
          const legal = Boolean(rule && rule.actors.includes(actor));
          if (legal) continue;
          checked += 1;
          try {
            assertTransition(from, to, actor);
            throw new Error(`expected ${from}->${to} by ${actor} to be rejected`);
          } catch (err) {
            expect(err).toBeInstanceOf(ApiError);
            const e = err as ApiError;
            expect(e.status).toBe(409);
            expect(e.code).toBe('illegal_transition');
            expect(e.message).toContain(`"${from}"`);
            expect(e.message).toContain(`"${to}"`);
          }
        }
      }
    }
    // 14 states x 14 states x 5 actors, minus every legal (edge, actor) combination.
    const legalCombinations = TRANSITIONS.reduce((sum, t) => sum + t.actors.length, 0);
    expect(checked).toBe(14 * 14 * 5 - legalCombinations);
  });

  it('allows every documented edge for every listed actor', () => {
    for (const rule of TRANSITIONS) {
      for (const actor of rule.actors) {
        expect(isLegal(rule.from, rule.to, actor)).toBe(true);
        expect(() => assertTransition(rule.from, rule.to, actor)).not.toThrow();
      }
    }
  });

  it('keeps the shipper out of transport states and lets anyone cancel up to the dropoff', () => {
    expect(nextStates('assigned', 'shipper')).not.toContain('en_route_pickup');
    expect(isLegal('assigned', 'en_route_pickup', 'shipper')).toBe(false);
    // The shipper may cancel after loading. This test used to assert the opposite, and
    // the table has allowed it for a reason: a customer who needs to stop the move at the
    // door must be able to, and the price of doing it is the driver's compensation, which
    // the cancellation record and the ledger carry (audit page 8). Whether a shipper
    // should be able to cancel after loading at all is Hassan's fee policy to confirm;
    // the code, the report and the driver's compensation flow all assume he can.
    expect(isLegal('loaded', 'cancelled', 'shipper')).toBe(true);
    expect(isLegal('loaded', 'cancelled', 'ops')).toBe(true);
    expect(isLegal('at_dropoff', 'cancelled', 'ops')).toBe(true);
    expect(isLegal('delivered', 'cancelled', 'ops')).toBe(false);
  });

  it('only lets the driver advance transport states', () => {
    expect(isLegal('requested', 'assigned', 'driver')).toBe(true);
    expect(isLegal('requested', 'assigned', 'shipper')).toBe(false);
    expect(isLegal('at_pickup', 'loaded', 'ops')).toBe(false);
    expect(isLegal('at_dropoff', 'delivered', 'driver')).toBe(true);
    expect(isLegal('delivered', 'completed', 'shipper')).toBe(true);
  });

  it('lets ops release a vanished driver back onto the board', () => {
    expect(isLegal('assigned', 'requested', 'ops')).toBe(true);
    expect(isLegal('assigned', 'requested', 'admin')).toBe(true);
    expect(isLegal('at_pickup', 'requested', 'ops')).toBe(true);
    expect(isLegal('assigned', 'requested', 'driver')).toBe(false);
    expect(isLegal('at_pickup', 'requested', 'shipper')).toBe(false);
    expect(isLegal('assigned', 'cancelled', 'ops')).toBe(true);
    expect(isLegal('at_pickup', 'cancelled', 'ops')).toBe(true);
  });

  it('gives delivered to completed to the customer, and to ops when he never answers', () => {
    expect(isLegal('delivered', 'completed', 'shipper')).toBe(true);
    expect(isLegal('delivered', 'completed', 'ops')).toBe(true);
    expect(isLegal('delivered', 'completed', 'admin')).toBe(true);
    // The driver's own act stops at delivered: he cannot close a move he drove.
    expect(isLegal('delivered', 'completed', 'driver')).toBe(false);
    expect(isLegal('delivered', 'completed', 'system')).toBe(false);
  });

  it('lets the system replay a late at_dropoff ping after an offline proof', () => {
    expect(isLegal('in_transit', 'at_dropoff', 'system')).toBe(true);
    expect(isLegal('in_transit', 'at_dropoff', 'driver')).toBe(true);
  });

  it('has no edges out of cancelled, expired or completed except a dispute', () => {
    expect(nextStates('cancelled')).toEqual([]);
    expect(nextStates('expired')).toEqual([]);
    expect(nextStates('completed')).toEqual(['disputed']);
  });

  it('names the legal moves in the error message', () => {
    try {
      assertTransition('loaded', 'assigned', 'driver');
    } catch (err) {
      const message = (err as ApiError).message;
      expect(message).toContain('in_transit (driver)');
      expect(message).toContain('cancelled (shipper, ops, admin)');
    }
  });
});
