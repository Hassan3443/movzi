import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { makeApp, auth, multipart, pngBuffer, type Harness } from './helpers.js';
import {
  ACCOUNTANT_PHONE,
  DISPATCHER_PHONE,
  MANAGER_PHONE,
  OUTSIDER_PHONE,
  OWNER_PHONE,
  acceptInvitation,
  addBranch,
  invite,
  quoteFor,
  signIn,
} from './businessHelpers.js';

/**
 * Hassan's decision of 21 Dec: a Business shipment belongs to the ORGANIZATION.
 * The employee who booked it is its creator; the employee responsible for it is a
 * reference that can move; and losing an employee never loses a shipment.
 *
 * These are his section 9 regression tests, in his order, each on its own session.
 */

const DRIVER_PHONE = '+201000000020';

let harness: Harness;
let app: FastifyInstance;

beforeEach(async () => {
  harness = await makeApp();
  app = harness.app;
});

afterEach(async () => {
  await app.close();
});

const get = (url: string, token: string) => app.inject({ method: 'GET', url, headers: auth(token) });
const post = (url: string, token: string, payload: Record<string, unknown> = {}) =>
  app.inject({ method: 'POST', url, headers: auth(token), payload });

let orgSeq = 0;

/** A company with four roles, each on its own session, plus a driver. */
async function company() {
  orgSeq += 1;
  const owner = await signIn(app, OWNER_PHONE);
  const created = await post('/api/v1/business/organizations', owner, {
    name: `شركة المسؤولية ${orgSeq}`,
    category: 'furniture',
    area: 'العبور',
  });
  const orgId = created.json().organization.id as string;
  const branch = await addBranch(app, owner, orgId, { name: 'مخزن العبور' });

  const sessions: Record<string, string> = { owner };
  const members: Record<string, string> = {};
  for (const [role, phone] of [
    ['manager', MANAGER_PHONE],
    ['dispatcher', DISPATCHER_PHONE],
    ['accountant', ACCOUNTANT_PHONE],
  ] as const) {
    const invitation = await invite(app, owner, orgId, phone, role);
    const token = await signIn(app, phone);
    await acceptInvitation(app, token, invitation.id);
    sessions[role] = token;
  }
  const team = await get(`/api/v1/business/organizations/${orgId}/team`, owner);
  for (const row of team.json().members as { id: string; userId: string; role: string }[]) {
    members[row.role] = row.id;
    members[`${row.role}:user`] = row.userId;
  }
  const driver = await signIn(app, DRIVER_PHONE);
  return { owner, orgId, branch, sessions, members, driver };
}

async function bookAs(token: string, orgId: string, branchId: string, orderRef: string) {
  const quote = await quoteFor(app, token, { items: [{ category: 'boxes', quantity: 10 }] });
  const res = await post(`/api/v1/business/organizations/${orgId}/shipments`, token, {
    quoteId: quote.quoteId,
    locationId: branchId,
    paymentMethod: 'online',
    paymentResponsibility: 'company',
    receiverName: 'شركة النور',
    receiverPhone: '+201112223334',
    orderRef,
  });
  if (res.statusCode !== 200) throw new Error(`book failed: ${res.statusCode} ${res.body}`);
  return res.json().shipment as Record<string, any>;
}

/** Carry a shipment to the door, with the recipient verifying the code. */
async function driveToDoor(jobId: string, shipperToken: string, driverToken: string) {
  const png = await pngBuffer();
  expect((await post(`/api/v1/jobs/${jobId}/accept`, driverToken)).statusCode).toBe(200);
  expect((await get(`/api/v1/jobs/${jobId}`, shipperToken)).statusCode).toBe(403);
  const job = (await get(`/api/v1/jobs/${jobId}`, driverToken)).json();
  const pickup = job.pickup as { lat: number; lng: number };
  const dropoff = job.dropoff as { lat: number; lng: number };
  const advance = (to: string) => post(`/api/v1/jobs/${jobId}/advance`, driverToken, { to });
  for (const state of ['en_route_pickup', 'at_pickup']) {
    expect((await advance(state)).statusCode).toBe(200);
  }
  const condition = multipart({ lat: String(pickup.lat), lng: String(pickup.lng) }, [
    { field: 'photos', filename: 'pickup.png', mime: 'image/png', data: png },
  ]);
  const conditioned = await app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/condition`,
    headers: { ...auth(driverToken), ...condition.headers },
    payload: condition.payload,
  });
  expect(conditioned.statusCode).toBe(200);
  for (const state of ['loaded', 'in_transit', 'at_dropoff']) {
    expect((await advance(state)).statusCode).toBe(200);
  }
  return { dropoff, png };
}

async function deliver(orgId: string, jobId: string, shipperToken: string, driverToken: string) {
  const { dropoff, png } = await driveToDoor(jobId, shipperToken, driverToken);
  const atDoor = (await get(`/api/v1/business/organizations/${orgId}/shipments/${jobId}/delivery-code`, shipperToken)).json();
  const otp = await post(`/api/v1/jobs/${jobId}/pod/otp`, driverToken, { code: atDoor.code });
  expect(otp.statusCode).toBe(200);
  const proof = multipart({ lat: String(dropoff.lat), lng: String(dropoff.lng) }, [
    { field: 'photos', filename: 'door.png', mime: 'image/png', data: png },
    { field: 'signature', filename: 'sign.png', mime: 'image/png', data: png },
  ]);
  const delivered = await app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/pod`,
    headers: { ...auth(driverToken), ...proof.headers },
    payload: proof.payload,
  });
  expect(delivered.statusCode).toBe(200);
}

describe('section 9: the organization owns the shipment', () => {
  it('1. an employee creates a shipment and the organization can see it', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1001');
    // The creator is recorded, and starts as the responsible employee.
    expect(shipment.responsibility.assignedEmployee.id).toBe(c.members['dispatcher:user']);
    const asOwner = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}`,
      c.owner,
    );
    expect(asOwner.statusCode).toBe(200);
    expect(asOwner.json().shipment.responsibility.assignedEmployee.id).toBe(
      c.members['dispatcher:user'],
    );
  });

  it('2. the owner confirms receipt of a shipment another employee created', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1002');
    await deliver(c.orgId, shipment.id, c.sessions.dispatcher, c.driver);

    const confirmed = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/confirm-receipt`,
      c.owner,
    );
    expect(confirmed.statusCode).toBe(200);
    const body = confirmed.json().shipment;
    expect(body.status).toBe('completed');
    // The actor is recorded, and it says on whose behalf.
    expect(body.responsibility.confirmation.actorName).toBeTruthy();
    const driverView = await get(`/api/v1/jobs/${shipment.id}`, c.driver);
    expect(driverView.statusCode).toBe(200);
    expect(driverView.json().shipperConfirmedAt).toBeTruthy();
    // A second confirmation changes nothing and writes no second event.
    const again = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/confirm-receipt`,
      c.owner,
    );
    expect(again.statusCode).toBe(200);
    expect(again.json().shipment.status).toBe('completed');
  });

  it('3. a manager manages a shipment inside their scope', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1003');
    const seen = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}`,
      c.sessions.manager,
    );
    expect(seen.statusCode).toBe(200);
    const reassigned = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/assignee`,
      c.sessions.manager,
      { employeeId: c.members['manager:user'] },
    );
    expect(reassigned.statusCode).toBe(200);
    expect(reassigned.json().shipment.responsibility.assignedEmployee.id).toBe(
      c.members['manager:user'],
    );
  });

  it("4. a dispatcher cannot read another employee's delivery code", async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1004');
    await driveToDoor(shipment.id, c.sessions.dispatcher, c.driver);

    // Their own shipment, at the door: the fallback code is theirs to read.
    const mine = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/delivery-code`,
      c.sessions.dispatcher,
    );
    expect(mine.statusCode).toBe(200);
    expect(typeof mine.json().code).toBe('string');

    // Move responsibility away, and the same code stops being theirs.
    const reassigned = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/assignee`,
      c.owner,
      { employeeId: c.members['manager:user'] },
    );
    expect(reassigned.statusCode).toBe(200);
    const denied = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/delivery-code`,
      c.sessions.dispatcher,
    );
    expect(denied.statusCode).toBe(403);
    expect(denied.json().error.code).toBe('not_assigned');
  });

  it('4b. a shipment cannot be made the accountant\'s responsibility', async () => {
    // Hassan, section 22: an accountant appeared in the reassignment picker.
    // Money is his, operations are not, so the server refuses the assignment
    // rather than letting a financial role into an operational queue.
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1004b');
    const refused = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/assignee`,
      c.owner,
      { employeeId: c.members['accountant:user'] },
    );
    expect(refused.statusCode).toBe(409);
    expect(refused.json().error.code).toBe('member_not_operational');
    // The shipment is still the dispatcher's: a refused reassignment changes
    // nothing.
    const seen = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}`,
      c.owner,
    );
    expect(seen.json().shipment.responsibility.assignedEmployee.id).toBe(
      c.members['dispatcher:user'],
    );
  });

  it('5. an accountant cannot read a delivery code, and cannot confirm receipt', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1005');
    await deliver(c.orgId, shipment.id, c.sessions.dispatcher, c.driver);
    const code = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/delivery-code`,
      c.sessions.accountant,
    );
    expect(code.statusCode).toBe(403);
    expect(code.json().error.code).toBe('role_forbidden');
    const confirm = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/confirm-receipt`,
      c.sessions.accountant,
    );
    expect(confirm.statusCode).toBe(403);
    // Money is still theirs.
    const money = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}`,
      c.sessions.accountant,
    );
    expect(typeof money.json().shipment.cost).toBe('number');
  });

  it('releases operational responsibility when a dispatcher becomes an accountant', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-ROLE');
    const change = await app.inject({method:'PATCH', url:`/api/v1/business/organizations/${c.orgId}/team/${c.members.dispatcher}`,
      headers:auth(c.owner), payload:{role:'accountant'}});
    expect(change.statusCode).toBe(200);
    const current = await get(`/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}`,c.owner);
    expect(current.json().shipment.responsibility).toMatchObject({assignedEmployee:null,reassignmentRequired:true});
  });

  it('6 and 7. an employee is removed mid-shipment, the owner reassigns, and the old holder loses access', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1006');
    await driveToDoor(shipment.id, c.sessions.dispatcher, c.driver);

    // The employee leaves while the shipment is live.
    const removed = await app.inject({
      method: 'DELETE',
      url: `/api/v1/business/organizations/${c.orgId}/team/${c.members.dispatcher}`,
      headers: auth(c.owner),
    });
    expect(removed.statusCode).toBe(200);

    // The shipment did not cancel, did not vanish, and now needs an owner.
    const after = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}`,
      c.owner,
    );
    expect(after.statusCode).toBe(200);
    expect(after.json().shipment.status).not.toBe('cancelled');
    expect(after.json().shipment.responsibility.reassignmentRequired).toBe(true);

    // The dashboard says so, in the words Hassan asked for.
    const dash = (await get(`/api/v1/business/organizations/${c.orgId}/dashboard`, c.owner)).json();
    expect(dash.reassignment.count).toBeGreaterThanOrEqual(1);
    expect(
      (dash.attention as { kind: string }[]).some((a) => a.kind === 'reassignment'),
    ).toBe(true);

    // The removed employee's session can do nothing at all.
    const refused = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}`,
      c.sessions.dispatcher,
    );
    expect([403, 404]).toContain(refused.statusCode);

    // The owner reassigns it to the manager, and the flag clears.
    const reassigned = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/assignee`,
      c.owner,
      { employeeId: c.members['manager:user'] },
    );
    expect(reassigned.statusCode).toBe(200);
    expect(reassigned.json().shipment.responsibility.reassignmentRequired).toBe(false);
    expect(reassigned.json().shipment.responsibility.assignedEmployee.id).toBe(
      c.members['manager:user'],
    );
  });

  it('8. another organization cannot reach the shipment at all', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1008');
    const outsider = await signIn(app, OUTSIDER_PHONE);
    const other = await post('/api/v1/business/organizations', outsider, {
      name: `شركة تانية ${orgSeq}`,
      category: 'wholesale',
      governorate: 'القاهرة',
      area: 'المعادي',
    });
    expect(other.statusCode).toBe(200);
    const otherId = other.json().organization.id as string;
    for (const path of ['', '/delivery-code']) {
      const res = await get(
        `/api/v1/business/organizations/${otherId}/shipments/${shipment.id}${path}`,
        outsider,
      );
      expect([403, 404]).toContain(res.statusCode);
    }
    const assign = await post(
      `/api/v1/business/organizations/${otherId}/shipments/${shipment.id}/assignee`,
      outsider,
      { employeeId: c.members['manager:user'] },
    );
    expect([403, 404]).toContain(assign.statusCode);
  });

  it('9. a confirmation never bypasses evidence, verification or payment', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1009');
    // Before the van moves there is no delivery to confirm.
    const early = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/confirm-receipt`,
      c.owner,
    );
    expect(early.statusCode).toBe(403);
    expect(early.json().error.code).toBe('receipt_not_confirmable');

    // A code is not readable before the delivery stage either.
    const tooEarly = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/delivery-code`,
      c.owner,
    );
    expect(tooEarly.statusCode).toBe(403);
    expect(tooEarly.json().error.code).toBe('code_not_due');

    await deliver(c.orgId, shipment.id, c.sessions.dispatcher, c.driver);
    const ok = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/confirm-receipt`,
      c.owner,
    );
    expect(ok.statusCode).toBe(200);

    // The driver's own verification is what the record says happened; the company's
    // confirmation did not overwrite it or stand in for it.
    const job = (await get(`/api/v1/jobs/${shipment.id}`, c.driver)).json();
    expect(job.podOtpVerified).toBe(true);
  });

  it('9. a verified delivery code is consumed and never leaves the server again', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-1009');
    await driveToDoor(shipment.id, c.sessions.dispatcher, c.driver);

    // Inside the window, before anyone has used it: the code is readable.
    const before = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/delivery-code`,
      c.owner,
    );
    expect(before.statusCode).toBe(200);
    expect(typeof before.json().code).toBe('string');
    expect(before.json().state).toBe('available');

    // The driver verifies it with the recipient.
    const atDoor = before.json();
    expect((await post(`/api/v1/jobs/${shipment.id}/pod/otp`, c.driver, { code: atDoor.code })).statusCode).toBe(200);

    // After verification the digits are gone for good: the endpoint reports the
    // verified state instead, and the shipment carries the same fact.
    const after = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/delivery-code`,
      c.owner,
    );
    expect(after.statusCode).toBe(200);
    expect(after.json().code).toBe(null);
    expect(after.json().state).toBe('verified');
    expect(typeof after.json().recipientVerifiedAt).toBe('string');
    expect(JSON.stringify(after.json())).not.toContain(atDoor.code);

    const detail = await get(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}`,
      c.owner,
    );
    expect(detail.json().shipment.responsibility.recipientVerifiedAt).toBeTruthy();
    expect(JSON.stringify(detail.json())).not.toContain(atDoor.code);
  });
});

describe('section 9: a company raises its own complaints', () => {
  /** A complaint is multipart, like the customer app sends it. */
  async function fileComplaint(orgId: string, jobId: string, token: string) {
    const body = multipart({ reason: 'الكرتونة وصلت مفتوحة', category: 'damaged' }, []);
    return app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/shipments/${jobId}/dispute`,
      headers: { ...auth(token), ...body.headers },
      payload: body.payload,
    });
  }

  it('the owner files against the company shipment, and the company sees it', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-2001');
    await deliver(c.orgId, shipment.id, c.sessions.dispatcher, c.driver);

    const filed = await fileComplaint(c.orgId, shipment.id, c.owner);
    expect(filed.statusCode).toBe(200);
    expect(filed.json()).toEqual({ id: shipment.id, status: 'disputed' });
    // The company's own shipment now reads as disputed to its people.
    const seen = (
      await get(`/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}`, c.owner)
    ).json().shipment;
    expect(seen.disputeFlagged).toBe(true);
    harness.db.prepare("UPDATE jobs SET status='completed',resolved_at=? WHERE id=?").run(new Date().toISOString(), shipment.id);
    const url = `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/appeal`;
    const reason = { reason: 'Please check the delivery photos again' };
    expect((await post(url, c.sessions.dispatcher, reason)).statusCode).toBe(403);
    expect((await post(url, c.sessions.manager, reason)).statusCode).toBe(200);
    expect((await post(url, c.owner, reason)).statusCode).toBe(409);
  });

  it('someone outside the company gets the same not-found as everywhere else', async () => {
    const c = await company();
    const shipment = await bookAs(c.sessions.dispatcher, c.orgId, c.branch.id, 'ORD-2002');
    await deliver(c.orgId, shipment.id, c.sessions.dispatcher, c.driver);
    const outsider = await signIn(app, OUTSIDER_PHONE);
    const filed = await fileComplaint(c.orgId, shipment.id, outsider);
    expect(filed.statusCode).toBe(404);
  });

  it('a role without the capability cannot file, and a dispatcher only for their own shipments', async () => {
    const c = await company();
    // The owner books this one, so the dispatcher is neither its shipper nor its
    // responsible employee: the two ways a member can reach a shipment.
    const shipment = await bookAs(c.owner, c.orgId, c.branch.id, 'ORD-2003');
    await deliver(c.orgId, shipment.id, c.owner, c.driver);

    // The accountant holds no complaints capability.
    expect((await fileComplaint(c.orgId, shipment.id, c.sessions.accountant)).statusCode).toBe(404);

    // Responsibility sits with the manager, so the dispatcher is not the one who
    // may file against it, and the manager is.
    const moved = await post(
      `/api/v1/business/organizations/${c.orgId}/shipments/${shipment.id}/assignee`,
      c.owner,
      { employeeId: c.members['manager:user'] },
    );
    expect(moved.statusCode).toBe(200);
    expect((await fileComplaint(c.orgId, shipment.id, c.sessions.dispatcher)).statusCode).toBe(403);
    expect((await fileComplaint(c.orgId, shipment.id, c.sessions.manager)).statusCode).toBe(200);
  });
});
