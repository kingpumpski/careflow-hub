import { describe, expect, it } from "vitest";
import { readFile } from "node:fs/promises";

describe("admin-user-action CORS contract", () => {
  it("permits only private 192.168/16 Vite origins on port 8080 in addition to configured origins", async () => {
    const source = await readFile(new URL("../../supabase/functions/admin-user-action/index.ts", import.meta.url), "utf8");
    expect(source).toContain('^http:\\/\\/192\\.168\\.');
    expect(source).toContain(":8080$/.test(origin)");
    expect(source).toContain("allowedOrigins.includes(origin)");
    expect(source).toContain('origin === "https://kingpumpski.github.io"');
  });

  it("handles preflight before requiring bearer authentication", async () => {
    const source = await readFile(new URL("../../supabase/functions/admin-user-action/index.ts", import.meta.url), "utf8");
    const options = source.indexOf('if (req.method === "OPTIONS")');
    const authorization = source.indexOf('const auth = req.headers.get("Authorization")');
    expect(options).toBeGreaterThanOrEqual(0);
    expect(authorization).toBeGreaterThan(options);
    expect(source).toContain('"Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type"');
    expect(source).toContain('"Access-Control-Allow-Methods": "POST, OPTIONS"');
  });
});
