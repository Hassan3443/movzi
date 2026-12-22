import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import {
  DRIVER_PHONE,
  OPS_PHONE,
  SHIPPER2_PHONE,
  SHIPPER_PHONE,
  auth,
  login,
  makeApp,
  makeJob,
  multipart,
  pngBuffer,
  type Harness,
} from './helpers.js';

/**
 * Decisions 7 and 9: a case has a holder, and ops can ask the customer a question.
 *
 * These are the two workflows the coverage report listed as missing. The tests are about
 * the edges that make them safe: one answer per request, no second complaint, notes that
 * do not leak, and a case that cannot be decided by someone who is not holding it.
 */
let h: Harness;
let shipper: string;
let shipper2: string;
let driver: string;
let ops: string;
let ops2: string;
let png: Buffer;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  shipper2 = await login(h.app, SHIPPER2_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  ops = await login(h.app, OPS_PHONE);
  // A second reviewer, so "assigned to someone else" is a real person and not the same
  // token wearing a different hat. Ops accounts are provisioned, not self-registered, so
  // this one is written straight into the database and then signs in normally.
  h.db
    .prepare(
      `INSERT INTO users (id, phone, name, role, company_name, is_b2b, created_at)
       VALUES ('usr_ops_second', '+201000000777', 'Second Reviewer', 'ops', NULL, 0, ?)`,
    )
    .run(new Date().toISOString());
  ops2 = await login(h.app, '+201000000777');
  png = await pngBuffer();
});

afterAll(async () => {
  await h.app.close();
});

/** A delivered move with a complaint raised on it, for whichever customer booked it. */
async function complaintFor(customer: string, reason: string): Promise<string> {
  const { job } = await makeJob(h.app, customer);
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
  const advance = (to: string) =>
    h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/advance`, headers: auth(driver), payload: { to } });
  await advance('en_route_pickup');
  await advance('at_pickup');
  const condition = multipart({ lat: String(job.pickup.lat), lng: String(job.pickup.lng) }, [
    { field: 'photos', filename: 'c.png', mime: 'image/png', data: png },
  ]);
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/condition`,
    headers: { ...auth(driver), ...condition.headers },
    payload: condition.payload,
  });
  for (const to of ['loaded', 'in_transit', 'at_dropoff']) await advance(to);
  const view = (await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(customer) })).json();
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod/otp`,
    headers: auth(driver),
    payload: { code: view.podOtp },
  });
  const body = multipart({ lat: String(view.dropoff.lat), lng: String(view.dropoff.lng) }, [
    { field: 'photos', filename: 'p.png', mime: 'image/png', data: png },
    { field: 'signature', filename: 's.png', mime: 'image/png', data: png },
  ]);
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
  const dispute = multipart({ reason }, [{ field: 'photos', filename: 'd.png', mime: 'image/png', data: png }]);
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/dispute`,
    headers: { ...auth(customer), ...dispute.headers },
    payload: dispute.payload,
  });
  return job.id as string;
}

const askInfo = (token: string, jobId: string, body: string) =>
  h.app.inject({ method: 'POST', url: `/api/v1/ops/disputes/${jobId}/request-info`, headers: auth(token), payload: { body } });

const answer = (token: string, jobId: string, text: string, withPhoto = false) => {
  const files = withPhoto ? [{ field: 'photos', filename: 'a.png', mime: 'image/png', data: png }] : [];
  const body = multipart({ body: text }, files);
  return h.app.inject({
    method: 'POST',
    url: `/api/v1/complaints/${jobId}/info`,
    headers: { ...auth(token), ...body.headers },
    payload: body.payload,
  });
};

describe('ops asks the customer for more information', () => {
  it('puts the complaint in a waiting-on-customer state with the question on it', async () => {
    const jobId = await complaintFor(shipper, 'The desk came apart in the move.');
    const asked = await askInfo(ops, jobId, 'Send a photo of the damaged corner, please.');
    expect(asked.statusCode).toBe(200);
    expect(asked.json().request.status).toBe('open');

    const detail = (await h.app.inject({ method: 'GET', url: `/api/v1/complaints/${jobId}`, headers: auth(shipper) })).json();
    expect(detail.complaint.state).toBe('awaiting_info');
    expect(detail.complaint.infoRequest.body).toContain('damaged corner');
    // The customer's notice is a row in the app, since there is no push channel.
    const notices = (await h.app.inject({ method: 'GET', url: '/api/v1/notifications', headers: auth(shipper) })).json();
    expect(notices.unread).toBeGreaterThan(0);
    expect(notices.notifications[0].reference).toMatch(/^CMP-\d{4}$/);
  });

  it('refuses a second request while the first is still open', async () => {
    const jobId = await complaintFor(shipper, 'One carton never arrived.');
    expect((await askInfo(ops, jobId, 'Which carton is missing?')).statusCode).toBe(200);
    const second = await askInfo(ops, jobId, 'And how many cartons did you send?');
    expect(second.statusCode).toBe(409);
    expect(second.json().error.code).toBe('info_request_open');
  });

  it('takes the answer, with a photo, and puts the case back in the queue', async () => {
    const jobId = await complaintFor(shipper, 'The table has a scratch across the top.');
    await askInfo(ops, jobId, 'A photo of the scratch would help.');
    const replied = await answer(shipper, jobId, 'Here it is, taken when the van left.', true);
    expect(replied.statusCode).toBe(200);
    expect(replied.json().request.status).toBe('answered');
    expect(replied.json().request.replies[0].photos.length).toBe(1);

    const detail = (await h.app.inject({ method: 'GET', url: `/api/v1/complaints/${jobId}`, headers: auth(shipper) })).json();
    // Back to open: the customer is no longer the one holding the case.
    expect(detail.complaint.state).toBe('open');
    expect(detail.complaint.infoRequest).toBeNull();
    expect(detail.infoRequests[0].status).toBe('answered');

    // The desk reads the same answer on the same complaint.
    const queue = (await h.app.inject({ method: 'GET', url: '/api/v1/ops/disputes?pageSize=100', headers: auth(ops) })).json();
    const row = (queue.disputes as Array<Record<string, any>>).find((d) => d.jobId === jobId);
    expect(row!.infoRequests[0].replies[0].body).toContain('when the van left');
  });

  it('refuses a second answer to the same question', async () => {
    const jobId = await complaintFor(shipper, 'The mirror came cracked.');
    await askInfo(ops, jobId, 'Send the photo of the crack.');
    expect((await answer(shipper, jobId, 'First answer')).statusCode).toBe(200);
    const again = await answer(shipper, jobId, 'Second answer');
    expect(again.statusCode).toBe(409);
    expect(again.json().error.code).toBe('no_info_request');
  });

  it('refuses an answer on a complaint that is not waiting, and on someone else\'s', async () => {
    const mine = await complaintFor(shipper, 'Nothing was asked here.');
    const notAsked = await answer(shipper, mine, 'Answering nothing');
    expect(notAsked.statusCode).toBe(409);

    const theirs = await complaintFor(shipper2, 'Their case, their question.');
    await askInfo(ops, theirs, 'Send the receipt.');
    // Another customer's complaint answers exactly like an id that does not exist.
    const foreign = await answer(shipper, theirs, 'Not mine to answer');
    expect(foreign.statusCode).toBe(404);
  });

  it('will not ask for information on a complaint that is already decided', async () => {
    const jobId = await complaintFor(shipper, 'Decided before anyone asked.');
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/jobs/${jobId}/resolve`,
      headers: auth(ops),
      payload: { outcome: 'upheld_shipper', note: 'Damage confirmed', amount: 80 },
    });
    const late = await askInfo(ops, jobId, 'Anything to add?');
    expect(late.statusCode).toBe(409);
  });
});

describe('notes stay on the side they were written for', () => {
  it('keeps an internal note off the customer screen and shows a shared one', async () => {
    const jobId = await complaintFor(shipper, 'A note test.');
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/disputes/${jobId}/notes`,
      headers: auth(ops),
      payload: { body: 'Driver has two previous complaints this month.', visibleToCustomer: false },
    });
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/disputes/${jobId}/notes`,
      headers: auth(ops),
      payload: { body: 'We are reviewing the photos you sent.', visibleToCustomer: true },
    });

    const customer = (await h.app.inject({ method: 'GET', url: `/api/v1/complaints/${jobId}`, headers: auth(shipper) })).json();
    const bodies = (customer.notes as Array<{ body: string }>).map((n) => n.body);
    expect(bodies).toContain('We are reviewing the photos you sent.');
    expect(bodies.join(' ')).not.toContain('two previous complaints');

    const desk = (await h.app.inject({ method: 'GET', url: `/api/v1/ops/cases/complaint/${jobId}`, headers: auth(ops) })).json();
    expect((desk.notes as Array<{ body: string }>).map((n) => n.body).join(' ')).toContain('two previous complaints');
  });
});

describe('a case has one holder', () => {
  it('assigns, filters to mine, and blocks a decision by someone else', async () => {
    const jobId = await complaintFor(shipper, 'Assignment test.');
    const assigned = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/cases/complaint/${jobId}/assign`,
      headers: auth(ops),
      payload: {},
    });
    expect(assigned.statusCode).toBe(200);
    expect(assigned.json().assignment.reviewerId).toBeTruthy();
    expect(assigned.json().assignment.assignedAt).toBeTruthy();

    const mine = (await h.app.inject({ method: 'GET', url: '/api/v1/ops/disputes?mine=mine&pageSize=100', headers: auth(ops) })).json();
    expect((mine.disputes as Array<Record<string, any>>).map((d) => d.jobId)).toContain(jobId);
    const notMine = (await h.app.inject({ method: 'GET', url: '/api/v1/ops/disputes?mine=unassigned&pageSize=100', headers: auth(ops) })).json();
    expect((notMine.disputes as Array<Record<string, any>>).map((d) => d.jobId)).not.toContain(jobId);

    // The second reviewer holds none of it and cannot decide it.
    const blocked = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/jobs/${jobId}/resolve`,
      headers: auth(ops2),
      payload: { outcome: 'upheld_shipper', note: 'Deciding someone else\'s case', amount: 50 },
    });
    expect(blocked.statusCode).toBe(409);
    expect(blocked.json().error.code).toBe('assigned_to_other');

    // Released, and now anyone at the desk can take it.
    const released = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/cases/complaint/${jobId}/release`,
      headers: auth(ops),
      payload: {},
    });
    expect(released.statusCode).toBe(200);
    const decided = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/jobs/${jobId}/resolve`,
      headers: auth(ops2),
      payload: { outcome: 'upheld_shipper', note: 'Reviewed and upheld', amount: 50 },
    });
    expect(decided.statusCode).toBe(200);

    // Both the assignment and the release are on the record.
    const history = (await h.app.inject({ method: 'GET', url: `/api/v1/ops/cases/complaint/${jobId}`, headers: auth(ops) })).json();
    const actions = (history.history as Array<{ action: string }>).map((e) => e.action);
    expect(actions).toContain('assigned');
    expect(actions).toContain('released');
  });

  it('hands a case to a named reviewer and records who moved it', async () => {
    const jobId = await complaintFor(shipper, 'Reassignment test.');
    const reviewers = (await h.app.inject({ method: 'GET', url: '/api/v1/ops/reviewers', headers: auth(ops) })).json();
    expect(reviewers.reviewers.length).toBeGreaterThan(1);
    const target = reviewers.reviewers.find((r: { id: string }) => r.id !== undefined);
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/cases/complaint/${jobId}/assign`,
      headers: auth(ops),
      payload: { reviewerId: target.id },
    });
    expect(res.statusCode).toBe(200);
    expect(res.json().assignment.reviewerId).toBe(target.id);
    expect(res.json().history[0].action).toBe('assigned');
    expect(res.json().history[0].actorId).toBeTruthy();
  });
});
