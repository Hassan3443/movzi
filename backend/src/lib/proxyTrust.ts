import { BlockList, isIPv4, isIPv6 } from 'node:net';

/**
 * Which hops in front of this process are ours.
 *
 * A hop count is the usual answer and it is fragile on Render: traffic passes through
 * Cloudflare and then Render's own load balancer, and the number of entries they append
 * is not documented as fixed. Counting too few hops lumps every user behind one edge
 * address into a single rate-limit bucket; counting too many hands the bucket key back
 * to the client, which is the hole this file exists to close.
 *
 * So instead of counting, trust the networks we know are in front of us: the private
 * ranges a platform load balancer uses, and Cloudflare's published edge ranges. The
 * client address is then the first address from the right that is not one of ours, at
 * any depth, and a header entry a client makes up on the left is never reached.
 *
 * Cloudflare ranges fetched from https://www.cloudflare.com/ips-v4 and /ips-v6.
 */
const CLOUDFLARE_V4 = [
  '173.245.48.0/20',
  '103.21.244.0/22',
  '103.22.200.0/22',
  '103.31.4.0/22',
  '141.101.64.0/18',
  '108.162.192.0/18',
  '190.93.240.0/20',
  '188.114.96.0/20',
  '197.234.240.0/22',
  '198.41.128.0/17',
  '162.158.0.0/15',
  '104.16.0.0/13',
  '104.24.0.0/14',
  '172.64.0.0/13',
  '131.0.72.0/22',
];

const CLOUDFLARE_V6 = [
  '2400:cb00::/32',
  '2606:4700::/32',
  '2803:f800::/32',
  '2405:b500::/32',
  '2405:8100::/32',
  '2a06:98c0::/29',
  '2c0f:f248::/32',
];

/** Loopback, RFC 1918 and link-local: the load balancer inside the platform. */
const PRIVATE: [address: string, prefix: number, type: 'ipv4' | 'ipv6'][] = [
  ['10.0.0.0', 8, 'ipv4'],
  ['172.16.0.0', 12, 'ipv4'],
  ['192.168.0.0', 16, 'ipv4'],
  ['127.0.0.0', 8, 'ipv4'],
  ['169.254.0.0', 16, 'ipv4'],
  ['::1', 128, 'ipv6'],
  ['fc00::', 7, 'ipv6'],
  ['fe80::', 10, 'ipv6'],
];

const trusted = new BlockList();
for (const cidr of [...CLOUDFLARE_V4, ...CLOUDFLARE_V6]) {
  const [address, prefix] = cidr.split('/');
  trusted.addSubnet(address, Number(prefix), isIPv4(address) ? 'ipv4' : 'ipv6');
}
for (const [address, prefix, type] of PRIVATE) trusted.addSubnet(address, prefix, type);

/** True for an address that belongs to the platform in front of the app. */
export function isTrustedProxy(address: string): boolean {
  if (!address) return false;
  const plain = address.startsWith('::ffff:') ? address.slice('::ffff:'.length) : address;
  if (isIPv4(plain)) return trusted.check(plain, 'ipv4');
  if (isIPv6(plain)) return trusted.check(plain, 'ipv6');
  return false;
}

export type TrustProxySetting = false | ((address: string, hop: number) => boolean);

/**
 * Reads MOVZI_TRUST_PROXY: `cloudflare` (default), `none`, or a hop count such as `2`.
 * A hop count is kept for hosts that document one; anything unrecognised fails loudly
 * rather than silently trusting every header.
 */
export function trustProxySetting(value: string): TrustProxySetting {
  const v = value.trim().toLowerCase();
  if (v === '' || v === 'none' || v === '0') return false;
  if (v === 'cloudflare') return (address: string) => isTrustedProxy(address);
  const hops = Number(v);
  // proxy-addr hands the hop index in from the socket peer outwards, so trusting the
  // first N addresses is exactly what a hop count means.
  if (Number.isInteger(hops) && hops > 0) return (_address: string, hop: number) => hop < hops;
  throw new Error(
    `MOVZI_TRUST_PROXY must be "cloudflare", "none" or a hop count, not "${value}"`,
  );
}
