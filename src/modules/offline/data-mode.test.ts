import { describe, expect, it } from "vitest";
import { hasSupabaseConfiguration, isSupabaseHealthResponseReachable, resolveCareFlowDataMode } from "./data-mode";

describe("Supabase environment configuration", () => {
  it("requires a valid URL and publishable key instead of relying on baked-in defaults", () => {
    expect(hasSupabaseConfiguration("https://project.supabase.co", "publishable-key")).toBe(true);
    expect(hasSupabaseConfiguration("http://localhost:54321", "local-key")).toBe(true);
    expect(hasSupabaseConfiguration("ftp://localhost:54321", "local-key")).toBe(false);
    expect(hasSupabaseConfiguration("http://project.supabase.co", "publishable-key")).toBe(false);
    expect(hasSupabaseConfiguration("", "publishable-key")).toBe(false);
    expect(hasSupabaseConfiguration("https://project.supabase.co", " ")).toBe(false);
    expect(hasSupabaseConfiguration("not a url", "publishable-key")).toBe(false);
  });
});

describe("Supabase health response", () => {
  it("only treats successful health checks as a usable backend", () => {
    expect(isSupabaseHealthResponseReachable(200)).toBe(true);
    expect(isSupabaseHealthResponseReachable(204)).toBe(true);
    expect(isSupabaseHealthResponseReachable(401)).toBe(false);
    expect(isSupabaseHealthResponseReachable(403)).toBe(false);
    expect(isSupabaseHealthResponseReachable(503)).toBe(false);
  });
});

describe("resolveCareFlowDataMode", () => {
  it("keeps explicitly configured offline mode authoritative", () => {
    expect(resolveCareFlowDataMode("offline", true, true, true)).toBe("offline");
  });

  it("does not allow explicit Supabase mode to bypass missing configuration or connectivity", () => {
    expect(resolveCareFlowDataMode("supabase", true, false, null)).toBe("offline");
    expect(resolveCareFlowDataMode("supabase", true, true, false)).toBe("offline");
    expect(resolveCareFlowDataMode("supabase", false, true, true)).toBe("offline");
    expect(resolveCareFlowDataMode("supabase", true, true, null)).toBe("supabase");
  });

  it("does not treat an uncompleted reachability probe as offline authorization", () => {
    expect(resolveCareFlowDataMode("hybrid", true, true, null)).toBe("supabase");
  });

  it("falls back to offline only after a failed probe or unavailable connection", () => {
    expect(resolveCareFlowDataMode("hybrid", true, true, false)).toBe("offline");
    expect(resolveCareFlowDataMode("hybrid", false, true, null)).toBe("offline");
    expect(resolveCareFlowDataMode("hybrid", true, false, null)).toBe("offline");
  });

  it("returns to Supabase mode after a successful probe", () => {
    expect(resolveCareFlowDataMode("hybrid", true, true, true)).toBe("supabase");
  });
});
