import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";

const migration = readFileSync(
  resolve(process.cwd(), "supabase/migrations/20261201160000_keep_provisional_wht_off_general_ledger.sql"),
  "utf8",
);

describe("provisional WHT ledger treatment migration", () => {
  it("keeps provisional WHT as a reconciliation estimate and removes expense/payable postings", () => {
    const rpc = migration.split("CREATE OR REPLACE FUNCTION security_internal.submit_monthly_claim_atomic")[1]
      ?.split("REVOKE ALL ON FUNCTION security_internal.submit_monthly_claim_atomic")[0] ?? "";
    expect(rpc).toMatch(/INSERT INTO public\.withholding_tax/i);
    expect(rpc).toMatch(/provisional_wht_amount/i);
    expect(rpc).toMatch(/INSERT INTO public\.ledger_entries/i);
    expect(rpc).toMatch(/'Accounts Receivable', 'Claims Revenue'/i);
    expect(rpc).not.toMatch(/'WHT Expense'/i);
    expect(rpc).not.toMatch(/'WHT Payable'/i);
    expect(rpc).not.toMatch(/provisional withholding tax on submitted claims/i);
  });

  it("preserves authenticated-only execution and invoker wrapper", () => {
    expect(migration).toMatch(/REVOKE ALL ON FUNCTION public\.submit_monthly_claim_atomic[\s\S]*FROM PUBLIC, anon/i);
    expect(migration).toMatch(/GRANT EXECUTE ON FUNCTION public\.submit_monthly_claim_atomic[\s\S]*TO authenticated/i);
    expect(migration).toMatch(/LANGUAGE SQL\s+SECURITY INVOKER/i);
  });
});
