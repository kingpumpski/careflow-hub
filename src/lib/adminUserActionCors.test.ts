import { describe, expect, it } from "vitest";
import { isPrivateLanDevOrigin } from "../../supabase/functions/admin-user-action/privateLanOrigin";

describe("isPrivateLanDevOrigin", () => {
  it("allows private 192.168/16 Vite development origins on port 8080", () => {
    expect(isPrivateLanDevOrigin("http://192.168.0.185:8080")).toBe(true);
    expect(isPrivateLanDevOrigin("http://192.168.255.255:8080")).toBe(true);
  });

  it("rejects non-private, non-HTTP, invalid and unexpected-port origins", () => {
    for (const origin of [
      "http://10.0.0.4:8080",
      "http://172.16.0.4:8080",
      "http://127.0.0.1:8080",
      "https://192.168.0.185:8080",
      "http://192.168.0.185:3000",
      "http://192.168.999.1:8080",
      "http://192.168.0.185.evil.example:8080",
    ]) expect(isPrivateLanDevOrigin(origin)).toBe(false);
    expect(isPrivateLanDevOrigin(null)).toBe(false);
  });
});
