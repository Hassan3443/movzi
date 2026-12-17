import { z } from 'zod';
import { ApiError } from './errors.js';

export function parse<S extends z.ZodTypeAny>(schema: S, data: unknown): z.infer<S> {
  const result = schema.safeParse(data);
  if (!result.success) {
    const issue = result.error.issues[0];
    const where = issue.path.length ? issue.path.join('.') : 'body';
    throw new ApiError(400, 'validation_error', `${where}: ${issue.message}`);
  }
  return result.data;
}

export const IsoDate = z.string().refine((v) => !Number.isNaN(Date.parse(v)), {
  message: 'must be an ISO-8601 date',
});

/** Accepts numbers sent as strings, which is what curl users do. */
export const zNum = (inner: z.ZodNumber) =>
  z.preprocess((v) => (typeof v === 'string' && v.trim() !== '' ? Number(v) : v), inner);

/** Accepts true/false and "true"/"false". */
export const zBool = (fallback?: boolean) =>
  z.preprocess((v) => {
    if (v === undefined && fallback !== undefined) return fallback;
    if (v === 'true' || v === '1' || v === 1) return true;
    if (v === 'false' || v === '0' || v === 0) return false;
    return v;
  }, z.boolean());
