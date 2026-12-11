import { describe, expect, it } from "vitest";
import { parseConfiguredWhtRate } from "./configuredWhtRate";

describe("parseConfiguredWhtRate", () => {
  it("preserves an unset rate for the explicit no-facility-override case", () => {
    expect(parseConfiguredWhtRate(null)).toBeNull();
    expect(parseConfiguredWhtRate(undefined)).toBeNull();
  });

  it("accepts valid numeric rates including zero and one hundred", () => {
    expect(parseConfiguredWhtRate(7.5)).toBe(7.5);
    expect(parseConfiguredWhtRate("0")).toBe(0);
    expect(parseConfiguredWhtRate("100")).toBe(100);
  });

  it("rejects malformed, non-finite and out-of-range RPC values", () => {
    for (const value of ["", "   ", "not-a-rate", "NaN", "Infinity", -0.01, 100.01, true, {}]) {
      expect(() => parseConfiguredWhtRate(value)).toThrow();
    }
  });
});
