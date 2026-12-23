/**
 * The job state machine (SPEC §6). One module, one explicit transition table.
 *
 * `draft → quoted → requested → assigned → en_route_pickup → at_pickup → loaded →
 *  in_transit → at_dropoff → delivered → completed`, plus the terminal side states
 * `cancelled`, `expired` and `disputed`.
 *
 * Every state change in the app goes through `assertTransition`. There is no other
 * place that writes jobs.status.
 */
import { ApiError } from '../lib/errors.js';

export const JOB_STATES = [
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
  'cancelled',
  'expired',
  'disputed',
] as const;

export type JobState = (typeof JOB_STATES)[number];

export const TERMINAL_STATES: JobState[] = ['completed', 'cancelled', 'expired'];
export const TRANSPORT_STATES: JobState[] = [
  'en_route_pickup',
  'at_pickup',
  'loaded',
  'in_transit',
  'at_dropoff',
];

export type ActorRole = 'shipper' | 'driver' | 'ops' | 'admin' | 'system';

export interface TransitionRule {
  from: JobState;
  to: JobState;
  actors: ActorRole[];
  /** How this edge is triggered, for the audit trail and the docs. */
  trigger: string;
}

const T = (from: JobState, to: JobState, actors: ActorRole[], trigger: string): TransitionRule => ({
  from,
  to,
  actors,
  trigger,
});

export const TRANSITIONS: TransitionRule[] = [
  // The happy path.
  T('draft', 'quoted', ['shipper', 'system'], 'quote issued'),
  T('quoted', 'requested', ['shipper'], 'shipper books the quote'),
  T('requested', 'assigned', ['driver', 'ops', 'admin'], 'driver accepts, or ops dispatches'),
  T('assigned', 'assigned', ['ops', 'admin'], 'ops reassigns to another driver'),
  // A driver who vanishes must not leave the job stuck: ops can put it back on the board.
  T('assigned', 'requested', ['ops', 'admin'], 'ops releases the driver and re-offers the job'),
  T('en_route_pickup', 'requested', ['ops', 'admin'], 'ops releases a stalled trip before loading'),
  T('at_pickup', 'requested', ['ops', 'admin'], 'driver abandoned the pickup; ops re-offers the job'),
  T('assigned', 'en_route_pickup', ['driver'], 'driver heads to pickup'),
  T('en_route_pickup', 'at_pickup', ['driver'], 'driver arrives at pickup'),
  T('at_pickup', 'loaded', ['driver'], 'load secured on the vehicle'),
  T('loaded', 'in_transit', ['driver'], 'driver leaves for the dropoff'),
  // 'system' replays this edge when an offline proof drains before the status ping.
  T('in_transit', 'at_dropoff', ['driver', 'system'], 'driver arrives at the dropoff'),
  T('at_dropoff', 'delivered', ['driver'], 'proof of delivery accepted'),
  // Delivered is the driver's fact: the goods are at the door and he has the signature.
  // Completed is the customer's: he has the load in his hands and says so. The move used
  // to complete itself the instant the proof was accepted, which made the customer's
  // confirmation a button that called nothing (Hassan, decision 2). The ledger is still
  // written at delivery - money is settled on its own track - but the journey ends when
  // the person who owns the goods says it ended, or when ops closes it for him.
  T('delivered', 'completed', ['shipper', 'ops', 'admin'], 'customer confirmed receipt, or ops closed it'),

  // Cancellation. A shipper can cancel up to the dropoff, but after pickup the driver
  // has already driven for him: that cancel carries the driver's compensation and the
  // route writes it (see writeCancellationLedger).
  T('draft', 'cancelled', ['shipper', 'ops', 'admin'], 'shipper or ops cancels'),
  T('quoted', 'cancelled', ['shipper', 'ops', 'admin'], 'shipper or ops cancels'),
  T('requested', 'cancelled', ['shipper', 'ops', 'admin'], 'shipper or ops cancels'),
  T('assigned', 'cancelled', ['shipper', 'ops', 'admin'], 'shipper or ops cancels'),
  T('en_route_pickup', 'cancelled', ['shipper', 'ops', 'admin'], 'shipper or ops cancels'),
  T('at_pickup', 'cancelled', ['shipper', 'ops', 'admin'], 'shipper or ops cancels'),
  T('loaded', 'cancelled', ['shipper', 'ops', 'admin'], 'cancelled after loading'),
  T('in_transit', 'cancelled', ['shipper', 'ops', 'admin'], 'cancelled in transit'),
  T('at_dropoff', 'cancelled', ['shipper', 'ops', 'admin'], 'cancelled at the dropoff'),

  // Expiry when no driver takes the job.
  T('quoted', 'expired', ['system'], 'quote expired'),
  T('requested', 'expired', ['system'], 'no driver accepted in time'),

  // Disputes. A rating below 3 or a failed delivery raises one; ops resolves it.
  T('delivered', 'disputed', ['shipper', 'ops', 'admin', 'system'], 'delivery disputed'),
  T('completed', 'disputed', ['shipper', 'ops', 'admin', 'system'], 'job disputed after completion'),
  T('disputed', 'completed', ['ops', 'admin'], 'ops resolves the dispute'),
];

const byPair = new Map<string, TransitionRule[]>();
for (const rule of TRANSITIONS) {
  const key = `${rule.from}->${rule.to}`;
  const list = byPair.get(key) ?? [];
  list.push(rule);
  byPair.set(key, list);
}

export function isJobState(value: string): value is JobState {
  return (JOB_STATES as readonly string[]).includes(value);
}

export function ruleFor(from: JobState, to: JobState): TransitionRule | undefined {
  return byPair.get(`${from}->${to}`)?.[0];
}

/** Every state reachable from `from`, optionally limited to one actor. */
export function nextStates(from: JobState, actor?: ActorRole): JobState[] {
  return TRANSITIONS.filter((r) => r.from === from && (!actor || r.actors.includes(actor))).map(
    (r) => r.to,
  );
}

export function isLegal(from: JobState, to: JobState, actor: ActorRole): boolean {
  const rule = ruleFor(from, to);
  return Boolean(rule && rule.actors.includes(actor));
}

function describe(states: { to: JobState; actors: ActorRole[] }[]): string {
  if (!states.length) return 'nowhere (terminal state)';
  return states.map((s) => `${s.to} (${s.actors.join(', ')})`).join('; ');
}

/**
 * Throws 409 with a message that names both states and every legal move out of `from`.
 * Used by the API, and by the seed so seeded history cannot invent a state jump.
 */
export function assertTransition(from: JobState, to: JobState, actor: ActorRole): TransitionRule {
  const rule = ruleFor(from, to);
  if (!rule) {
    const out = TRANSITIONS.filter((r) => r.from === from).map((r) => ({
      to: r.to,
      actors: r.actors,
    }));
    throw new ApiError(
      409,
      'illegal_transition',
      `Illegal transition from "${from}" to "${to}": no such edge in the job state machine. ` +
        `From "${from}" a job can move to ${describe(out)}.`,
    );
  }
  if (!rule.actors.includes(actor)) {
    throw new ApiError(
      409,
      'illegal_transition',
      `Illegal transition from "${from}" to "${to}" for a ${actor}: that edge belongs to ` +
        `${rule.actors.join(', ')}. From "${from}" a ${actor} can move the job to ` +
        `${describe(
          TRANSITIONS.filter((r) => r.from === from && r.actors.includes(actor)).map((r) => ({
            to: r.to,
            actors: r.actors,
          })),
        )}.`,
    );
  }
  return rule;
}
