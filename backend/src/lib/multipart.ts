import '@fastify/multipart';
import type { FastifyRequest } from 'fastify';
import { badRequest } from './errors.js';

export interface UploadedFile {
  field: string;
  filename: string;
  mime: string;
  buffer: Buffer;
}

export interface MultipartBody {
  files: UploadedFile[];
  fields: Record<string, string>;
}

const MAX_TOTAL_BYTES = 24 * 1024 * 1024;

/** Reads a multipart request into memory. Files are small (photos, signatures, IDs). */
export async function readMultipart(req: FastifyRequest): Promise<MultipartBody> {
  const files: UploadedFile[] = [];
  const fields: Record<string, string> = {};
  let total = 0;

  for await (const part of req.parts()) {
    if (part.type === 'file') {
      const chunks: Buffer[] = [];
      for await (const chunk of part.file) chunks.push(chunk as Buffer);
      const buffer = Buffer.concat(chunks);
      total += buffer.length;
      if (total > MAX_TOTAL_BYTES) throw badRequest('Upload is too large (24 MB total)');
      files.push({
        field: part.fieldname,
        filename: part.filename ?? '',
        mime: part.mimetype || 'application/octet-stream',
        buffer,
      });
    } else {
      const value = String(part.value ?? '');
      fields[part.fieldname] = value;
    }
  }
  return { files, fields };
}

/** Files whose field name matches `name`, tolerating the `name[]` form. */
export function filesFor(body: MultipartBody, name: string): UploadedFile[] {
  return body.files.filter((f) => f.field === name || f.field === `${name}[]`);
}
