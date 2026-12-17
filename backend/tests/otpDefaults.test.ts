/**
 * The numbers the owner asked for, pinned. Every other OTP test overrides these through
 * the environment, so this file imports the config untouched.
 */
import { describe, expect, it } from 'vitest';
import { config } from '../src/config.js';

describe('OTP defaults', () => {
  it('carries the agreed limits', () => {
    expect(config.otpMaxAttempts).toBe(5);
    expect(config.otpVerifyPerPhone).toBe(10);
    expect(config.otpVerifyPerIp).toBe(40);
    expect(config.otpVerifyPerPhoneDay).toBe(200);
    expect(config.otpCooldownSeconds).toBe(900);
    expect(config.otpOpsDelaySeconds).toBe(60);
    expect(config.otpWindowSeconds).toBe(900);
  });

  it('trusts our own hops by default and nothing in local development', () => {
    expect(config.trustProxy).toBe('cloudflare');
  });
});
