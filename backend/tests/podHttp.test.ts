import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import {
  DRIVER_PHONE,
  OPS_PHONE,
  SHIPPER_PHONE,
  auth,
  login,
  makeApp,
  makeJob,
  multipart,
  pngBuffer,
  type Harness,
  confirmReceipt,
} from './helpers.js';

let h: Harness;
let shipper: string;
let driver: string;
let ops: string;
let png: Buffer;

beforeEach(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  ops = await login(h.app, OPS_PHONE);
  png = await pngBuffer();
});

afterEach(async () => {
  await h.app.close();
});

const advance = (jobId: string, to: string) =>
  h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/advance`,
    headers: auth(driver),
    payload: { to },
  });

/** The goods at pickup, captured before loading: the baseline the proof checks. */
async function captureCondition(jobId: string, lat: number, lng: number, capturedAt?: string) {
  const body = multipart(
    { lat: String(lat), lng: String(lng), ...(capturedAt ? { capturedAt } : {}) },
    [{ field: 'photos', filename: 'pickup.png', mime: 'image/png', data: png }],
  );
  return h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/condition`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
}

async function atDropoff(withCondition = true) {
  const { job } = await makeJob(h.app, shipper);
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
  await advance(job.id, 'en_route_pickup');
  await advance(job.id, 'at_pickup');
  const atPickup = await h.app.inject({
    method: 'GET',
    url: `/api/v1/jobs/${job.id}`,
    headers: auth(shipper),
  });
  if (withCondition) {
    const captured = await captureCondition(job.id, atPickup.json().pickup.lat, atPickup.json().pickup.lng);
    expect(captured.statusCode).toBe(200);
  }
  for (const to of ['loaded', 'in_transit']) await advance(job.id, to);
  if (withCondition) {
    await advance(job.id, 'at_dropoff');
  } else {
    // A job that reached the dropoff before the pickup-evidence check existed: the state
    // is written directly, because the advance route now refuses that move without one.
    h.db.prepare("UPDATE jobs SET status = 'at_dropoff' WHERE id = ?").run(job.id);
  }
  const fresh = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
  const view = fresh.json();
  return { jobId: job.id as string, otp: view.podOtp as string, lat: view.dropoff.lat, lng: view.dropoff.lng };
}

function podPost(
  jobId: string,
  fields: Record<string, string>,
  photos: number,
  signature?: Buffer,
  condition = 0,
) {
  const files = Array.from({ length: photos }, (_, i) => ({
    field: 'photos',
    filename: `p${i}.png`,
    mime: 'image/png',
    data: png,
  }));
  for (let i = 0; i < condition; i++) {
    files.push({ field: 'conditionPhotos', filename: `c${i}.png`, mime: 'image/png', data: png });
  }
  if (signature !== undefined) {
    files.push({ field: 'signature', filename: 'sig.png', mime: 'image/png', data: signature });
  }
  const body = multipart(fields, files);
  return h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/pod`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
}

describe('proof of delivery over HTTP', () => {
  it('rejects proof before the OTP is verified', async () => {
    const { jobId, lat, lng } = await atDropoff();
    const res = await podPost(jobId, { lat: String(lat), lng: String(lng) }, 2, png);
    expect(res.statusCode).toBe(422);
    expect(res.json().error.code).toBe('pod_otp');
    const job = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${jobId}`, headers: auth(driver) });
    expect(job.json().status).toBe('at_dropoff');
  });

  it('requires an operator to replace a locked code and still requires verification', async () => {
    const {jobId,otp} = await atDropoff();
    const verify = (code:string) => h.app.inject({method:'POST',url:`/api/v1/jobs/${jobId}/pod/otp`,headers:auth(driver),payload:{code}});
    const rotate = (who:string) => h.app.inject({method:'POST',url:`/api/v1/ops/jobs/${jobId}/rotate-code`,headers:auth(who),payload:{reason:'Recipient contacted support'}});
    for(let i=0;i<5;i++) expect((await verify('0000')).statusCode).toBe(422);
    expect((await verify(otp)).statusCode).toBe(429);
    expect((await rotate(driver)).statusCode).toBe(403);
    expect((await rotate(ops)).json()).toEqual({rotated:true});
    expect((await verify(otp)).statusCode).toBe(422);
    const current = await h.app.inject({method:'GET',url:`/api/v1/jobs/${jobId}`,headers:auth(shipper)});
    expect((await verify(current.json().podOtp)).statusCode).toBe(200);
    expect((await rotate(ops)).statusCode).toBe(409);
  });

  it('rejects a wrong receiver OTP', async () => {
    const { jobId } = await atDropoff();
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: '0000' },
    });
    expect(res.statusCode).toBe(422);
    expect(res.json().error.code).toBe('pod_otp');
  });

  it('rejects proof with no photos', async () => {
    const { jobId, otp, lat, lng } = await atDropoff();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: otp },
    });
    const res = await podPost(jobId, { lat: String(lat), lng: String(lng) }, 0, png);
    expect(res.statusCode).toBe(422);
    expect(res.json().error.code).toBe('pod_photos');
  });

  it('rejects proof with a bad signature', async () => {
    const { jobId, otp, lat, lng } = await atDropoff();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: otp },
    });
    const res = await podPost(jobId, { lat: String(lat), lng: String(lng) }, 2, Buffer.from('not-a-png'));
    expect(res.statusCode).toBe(422);
    expect(res.json().error.code).toBe('pod_signature');
  });

  it('rejects proof outside the 500 m geofence and names the distance', async () => {
    const { jobId, otp } = await atDropoff();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: otp },
    });
    const res = await podPost(jobId, { lat: '30.2', lng: '31.6' }, 2, png);
    expect(res.statusCode).toBe(422);
    expect(res.json().error.code).toBe('pod_geofence');
    expect(res.json().error.message).toContain('limit is 500 m');

    const job = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${jobId}`, headers: auth(ops) });
    const rejection = job.json().events.filter((e: { type: string }) => e.type === 'pod_rejected');
    expect(rejection).toHaveLength(1);
  });

  it('accepts a complete proof, completes the job and writes the ledger', async () => {
    const { jobId, otp, lat, lng } = await atDropoff();
    const verified = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: otp },
    });
    expect(verified.statusCode).toBe(200);
    expect(verified.json().ok).toBe(true);

    const before = h.db.prepare('SELECT count(*) AS n FROM ledger_entries WHERE job_id = ?').get(jobId).n;
    expect(before).toBe(0);

    const res = await podPost(jobId, { lat: String(lat), lng: String(lng) }, 3, png);
    expect(res.statusCode).toBe(200);
    const proof = res.json();
    expect(proof.otpVerified).toBe(true);
    expect(proof.photos).toHaveLength(3);
    expect(proof.signatureUrl).toContain('/uploads/');
    expect(proof.distanceM).toBeLessThanOrEqual(500);
    // The proof leaves the move at delivered: the customer's confirmation completes it.
    expect(proof.job.status).toBe('delivered');
    expect(proof.job.proof.id).toBe(proof.id);

    const rows = h.db
      .prepare('SELECT kind, amount, status, channel FROM ledger_entries WHERE job_id = ? ORDER BY kind')
      .all(jobId) as { kind: string; amount: number; status: string; channel: string }[];
    expect(rows).toHaveLength(2);
    const commission = rows.find((r) => r.kind === 'commission')!;
    const payout = rows.find((r) => r.kind === 'payout')!;
    expect(commission.amount + payout.amount).toBe(proof.job.pricing.total);
    expect(commission.amount).toBe(Math.round(proof.job.pricing.total * 0.15));
    expect(payout.amount).toBe(proof.job.pricing.driverPayout);

    const wallet = await h.app.inject({ method: 'GET', url: '/api/v1/driver/wallet', headers: auth(driver) });
    expect(wallet.json().pendingPayout + wallet.json().balance).toBeGreaterThan(0);

    // Rating is the customer's verdict on a finished move, and a move is finished when
    // he confirms he has the goods (decision 2).
    await confirmReceipt(h.app, shipper, jobId);
    const rating = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/rating`,
      headers: auth(shipper),
      payload: { stars: 5, tags: ['careful'], comment: 'Good job' },
    });
    expect(rating.statusCode).toBe(200);
    expect(rating.json().stars).toBe(5);

    const again = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/rating`,
      headers: auth(shipper),
      payload: { stars: 4 },
    });
    expect(again.statusCode).toBe(409);
  });

  it('flags a low rating for ops', async () => {
    const { jobId, otp, lat, lng } = await atDropoff();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: otp },
    });
    await podPost(jobId, { lat: String(lat), lng: String(lng) }, 1, png);
    await confirmReceipt(h.app, shipper, jobId);
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/rating`,
      headers: auth(shipper),
      payload: { stars: 2, tags: ['late'], comment: 'Late and rough' },
    });
    expect(res.statusCode).toBe(200);
    expect(res.json().flaggedForOps).toBe(true);

    const disputes = await h.app.inject({ method: 'GET', url: '/api/v1/ops/disputes', headers: auth(ops) });
    const ids = disputes.json().disputes.map((d: { jobId: string }) => d.jobId);
    expect(ids).not.toContain(jobId);
    expect(h.db.prepare("SELECT status, dispute_flagged FROM jobs WHERE id=?").get(jobId))
      .toMatchObject({status: 'completed', dispute_flagged: 0});
    expect(h.db.prepare("SELECT id FROM job_events WHERE job_id=? AND type='flagged_low_rating'").get(jobId)).toBeTruthy();
  });

  it('rejects a proof when nothing was captured at pickup', async () => {
    const { jobId, otp, lat, lng } = await atDropoff(false);
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: otp },
    });
    const res = await podPost(jobId, { lat: String(lat), lng: String(lng) }, 2, png);
    expect(res.statusCode).toBe(422);
    expect(res.json().error.code).toBe('pod_condition');
    expect(res.json().error.message).toContain('/condition');
    const job = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${jobId}`, headers: auth(driver) });
    expect(job.json().status).toBe('at_dropoff');
  });

  it('refuses condition photos sent with the proof instead of at pickup', async () => {
    const { jobId, otp, lat, lng } = await atDropoff(false);
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: otp },
    });
    const res = await podPost(jobId, { lat: String(lat), lng: String(lng) }, 2, png, 1);
    expect(res.statusCode).toBe(422);
    expect(res.json().error.code).toBe('pod_condition');
    expect(res.json().error.message).toContain('captured at pickup');
  });

  it('stores the pickup baseline as the proof condition photos', async () => {
    const { jobId, otp, lat, lng } = await atDropoff();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: otp },
    });
    const res = await podPost(jobId, { lat: String(lat), lng: String(lng) }, 2, png);
    expect(res.statusCode).toBe(200);
    expect(res.json().conditionPhotos).toHaveLength(1);
    expect(res.json().conditionPhotos[0]).toContain('/uploads/cnd_');
  });

  it('accepts a proof that arrives before the at_dropoff ping, within the grace window', async () => {
    const { job } = await makeJob(h.app, shipper);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    // Driver is still in_transit: the proof was captured offline and the queue drained first.
    await advance(job.id, 'en_route_pickup');
    await advance(job.id, 'at_pickup');
    const atPickup = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${job.id}`,
      headers: auth(shipper),
    });
    await captureCondition(job.id, atPickup.json().pickup.lat, atPickup.json().pickup.lng);
    for (const to of ['loaded', 'in_transit']) await advance(job.id, to);
    const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
    const { podOtp, dropoff } = view.json();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod/otp`,
      headers: auth(driver),
      payload: { code: podOtp },
    });
    const res = await podPost(
      job.id,
      { lat: String(dropoff.lat), lng: String(dropoff.lng), capturedAt: new Date().toISOString() },
      2,
      png,
    );
    expect(res.statusCode).toBe(200);
    expect(res.json().job.status).toBe('delivered');
    expect(res.json().capturedAt).toBeTruthy();
    const states = res.json().job.events.map((e: { to: string | null }) => e.to).filter(Boolean);
    expect(states).toContain('at_dropoff');
    // The replayed proof ends at delivered: completion is the customer's word now.
    expect(states.slice(-2)).toEqual(['at_dropoff', 'delivered']);
  });

  it('refuses a queued proof whose capture is older than the grace window', async () => {
    const { job } = await makeJob(h.app, shipper);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    for (const to of ['en_route_pickup', 'at_pickup', 'loaded', 'in_transit']) {
      await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/advance`,
        headers: auth(driver),
        payload: { to },
      });
    }
    const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
    const { podOtp, dropoff } = view.json();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod/otp`,
      headers: auth(driver),
      payload: { code: podOtp },
    });
    const old = new Date(Date.now() - 3 * 60 * 60 * 1000).toISOString();
    const res = await podPost(
      job.id,
      { lat: String(dropoff.lat), lng: String(dropoff.lng), capturedAt: old },
      2,
      png,
    );
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('pod_stale');
  });

  it('only lets the assigned driver submit proof', async () => {
    const { jobId, otp, lat, lng } = await atDropoff();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driver),
      payload: { code: otp },
    });
    const body = multipart({ lat: String(lat), lng: String(lng) }, [
      { field: 'photos', filename: 'p.png', mime: 'image/png', data: png },
      { field: 'signature', filename: 's.png', mime: 'image/png', data: png },
    ]);
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod`,
      headers: { ...auth(shipper), ...body.headers },
      payload: body.payload,
    });
    expect(res.statusCode).toBe(403);
  });
});
