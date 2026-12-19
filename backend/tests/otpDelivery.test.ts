import { describe, expect, it } from 'vitest';
import { login, makeApp } from './helpers';

/// Audit page 13: the screen said "we sent you a code" and nothing in the path
/// dispatched an SMS. The response now carries what actually happened, so the
/// client has something to say instead of assuming.
describe('OTP delivery honesty', () => {
  it('reports delivery none when no gateway is configured', async () => {
    const { app } = await makeApp();
    const res = await app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/request',
      payload: { phone: '+201000000001' },
    });
    expect(res.statusCode).toBe(200);
    const body = res.json() as { delivery?: string; requestId?: string };
    expect(body.requestId).toBeTruthy();
    expect(body.delivery).toBe('none');
    await app.close();
  });

  it('still signs a user in with the code the response carries', async () => {
    const { app } = await makeApp();
    const token = await login(app, '+201000000002');
    expect(token.length).toBeGreaterThan(10);
    await app.close();
  });
});
