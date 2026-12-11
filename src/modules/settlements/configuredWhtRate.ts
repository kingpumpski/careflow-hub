/** Parse the configured facility WHT rate without silently accepting corrupt RPC data. */
export function parseConfiguredWhtRate(value: unknown): number | null {
  if (value == null) return null;
  if (typeof value !== "number" && typeof value !== "string") {
    throw new Error("The configured facility WHT rate is not a valid number.");
  }
  if (typeof value === "string" && value.trim() === "") {
    throw new Error("The configured facility WHT rate is empty.");
  }
  const rate = Number(value);
  if (!Number.isFinite(rate) || rate < 0 || rate > 100) {
    throw new Error("The configured facility WHT rate must be between 0 and 100 percent.");
  }
  return rate;
}
