import zlib from 'node:zlib';

/** Minimal PNG encoder (RGB, 8-bit) so seeded evidence is a real image, not a stub. */

const CRC_TABLE = (() => {
  const table = new Int32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c;
  }
  return table;
})();

function crc32(buf: Buffer): number {
  let c = -1;
  for (const byte of buf) c = CRC_TABLE[(c ^ byte) & 0xff] ^ (c >>> 8);
  return (c ^ -1) >>> 0;
}

function chunk(type: string, data: Buffer): Buffer {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const typeBuf = Buffer.from(type, 'ascii');
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([len, typeBuf, data, crc]);
}

export function encodePng(width: number, height: number, pixel: (x: number, y: number) => [number, number, number]): Buffer {
  const raw = Buffer.alloc(height * (width * 3 + 1));
  let o = 0;
  for (let y = 0; y < height; y++) {
    raw[o++] = 0;
    for (let x = 0; x < width; x++) {
      const [r, g, b] = pixel(x, y);
      raw[o++] = r;
      raw[o++] = g;
      raw[o++] = b;
    }
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8;
  ihdr[9] = 2;
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw, { level: 6 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

const clamp = (n: number) => Math.max(0, Math.min(255, Math.round(n)));

/** A soft gradient with a couple of geometric bands: reads as a photo thumbnail. */
export function scenePhoto(width: number, height: number, tint: [number, number, number], seed: number): Buffer {
  const [tr, tg, tb] = tint;
  return encodePng(width, height, (x, y) => {
    const v = 0.72 + 0.22 * (y / height) + 0.06 * Math.sin((x + seed * 37) / 41);
    const band = y > height * 0.55 && y < height * 0.72 ? 0.82 : 1;
    const box =
      x > width * (0.24 + 0.05 * (seed % 3)) && x < width * 0.74 && y > height * 0.3 && y < height * 0.74
        ? 0.9
        : 1;
    return [clamp(tr * v * band * box), clamp(tg * v * band * box), clamp(tb * v * band * box)];
  });
}

/** A white page with a black signature stroke. */
export function signaturePng(width: number, height: number, seed: number): Buffer {
  const pts: [number, number][] = [];
  for (let i = 0; i <= 400; i++) {
    const t = i / 400;
    const x = width * (0.08 + 0.84 * t);
    const y =
      height * 0.58 +
      Math.sin(t * 9 + seed) * height * 0.12 +
      Math.sin(t * 23 + seed * 2) * height * 0.05 -
      t * height * 0.06;
    pts.push([x, y]);
  }
  return encodePng(width, height, (x, y) => {
    for (const [px, py] of pts) {
      if ((x - px) ** 2 + (y - py) ** 2 < 7) return [24, 30, 28];
    }
    return [252, 252, 250];
  });
}

/** A document card: header bar, photo box and text lines. */
export function documentPng(width: number, height: number, tint: [number, number, number]): Buffer {
  const [tr, tg, tb] = tint;
  return encodePng(width, height, (x, y) => {
    const margin = width * 0.06;
    if (x < margin || x > width - margin || y < margin || y > height - margin) return [236, 238, 233];
    if (y < margin + height * 0.16) return [tr, tg, tb];
    const inPhoto = x > margin + width * 0.05 && x < margin + width * 0.35 && y > margin + height * 0.24 && y < margin + height * 0.62;
    if (inPhoto) return [clamp(tr * 0.9 + 20), clamp(tg * 0.9 + 20), clamp(tb * 0.9 + 20)];
    const line = Math.floor((y - margin - height * 0.24) / (height * 0.07));
    const lineY = (y - margin - height * 0.24) % (height * 0.07);
    if (line >= 0 && line < 6 && lineY < height * 0.022 && x > margin + width * 0.42 && x < width - margin - width * 0.08) {
      return [180, 186, 180];
    }
    return [250, 250, 247];
  });
}
