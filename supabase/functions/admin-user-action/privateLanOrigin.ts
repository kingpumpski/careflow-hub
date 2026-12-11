/**
 * Development CORS exception for the Vite server on a private LAN.
 * Authentication and role authorization remain mandatory in the Edge Function.
 */
export function isPrivateLanDevOrigin(origin: string | null): boolean {
  if (!origin) return false;
  const octet = "(?:25[0-5]|2[0-4]\\d|1?\\d?\\d)";
  return new RegExp(`^http://192\\.168\\.${octet}\\.${octet}:8080$`).test(origin);
}
