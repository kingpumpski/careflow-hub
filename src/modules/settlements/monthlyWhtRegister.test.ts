import { describe, expect, it } from "vitest";
import { buildMonthlyWhtRegister } from "./monthlyWhtRegister";

describe("buildMonthlyWhtRegister", () => {
  it("keeps provisional, expected, actual and certificate-backed WHT distinct", () => {
    const [row] = buildMonthlyWhtRegister([
      {
        id: "period-1",
        insurance_company_id: "insurer-1",
        period_start: "2026-03-01",
        period_end: "2026-03-31",
        period_type: "month",
        total_claims_submitted: 1000,
        withholding_tax_rate: 7.5,
        provisional_withholding_tax: 75,
        approved_gross_amount: 900,
        actual_withholding_tax: 68.2,
        settlement_status: "payment_advice_received",
      },
    ], [
      { settlement_period_id: "period-1", tax_amount: 30 },
      { settlement_period_id: "period-1", tax_amount: "20.20" },
    ]);

    expect(row).toMatchObject({
      submitted: 1000,
      rate: 7.5,
      provisional: 75,
      approvedGross: 900,
      expectedActual: 67.5,
      actual: 68.2,
      variance: 0.7,
      certified: 50.2,
      uncertified: 18,
      certificateExcess: 0,
    });
  });

  it("does not present awaiting-advice estimates as actual WHT", () => {
    const [row] = buildMonthlyWhtRegister([{
      id: "period-2",
      insurance_company_id: "insurer-1",
      period_start: "2026-04-01",
      period_end: "2026-04-30",
      period_type: "month",
      total_claims_submitted: 2000,
      withholding_tax_rate: 7.5,
      provisional_withholding_tax: 150,
      approved_gross_amount: null,
      actual_withholding_tax: null,
      settlement_status: "awaiting_payment",
    }]);

    expect(row).toMatchObject({
      provisional: 150,
      expectedActual: null,
      actual: null,
      variance: null,
      certified: 0,
      uncertified: null,
    });
  });

  it("does not silently hide certificates exceeding insurer-confirmed WHT", () => {
    const [row] = buildMonthlyWhtRegister([{
      id: "period-3",
      insurance_company_id: "insurer-1",
      period_start: "2026-05-01",
      period_end: "2026-05-31",
      period_type: "month",
      total_claims_submitted: 1000,
      withholding_tax_rate: 5,
      provisional_withholding_tax: 50,
      approved_gross_amount: 900,
      actual_withholding_tax: 45,
      settlement_status: "reconciled",
    }], [{ settlement_period_id: "period-3", tax_amount: 50 }]);

    expect(row.uncertified).toBe(0);
    expect(row.certificateExcess).toBe(5);
  });

  it("excludes quarterly and custom periods from the monthly register", () => {
    expect(buildMonthlyWhtRegister([{
      id: "quarter",
      insurance_company_id: "insurer-1",
      period_start: "2026-01-01",
      period_end: "2026-03-31",
      period_type: "quarter",
      total_claims_submitted: 3000,
      withholding_tax_rate: 5,
      provisional_withholding_tax: 150,
      approved_gross_amount: null,
      actual_withholding_tax: null,
      settlement_status: "awaiting_payment",
    }])).toEqual([]);
  });

  it("rejects invalid dates and ranges that are not complete calendar months", () => {
    const base = {
      insurance_company_id: "insurer-1",
      period_type: "month",
      total_claims_submitted: 1000,
      withholding_tax_rate: 5,
      provisional_withholding_tax: 50,
      approved_gross_amount: 900,
      actual_withholding_tax: 45,
      settlement_status: "reconciled",
    };
    expect(buildMonthlyWhtRegister([
      { ...base, id: "impossible-start", period_start: "2026-02-30", period_end: "2026-02-28" },
      { ...base, id: "partial-range", period_start: "2026-02-01", period_end: "2026-02-27" },
      { ...base, id: "timestamp", period_start: "2026-02-01T00:00:00Z", period_end: "2026-02-28" },
    ])).toEqual([]);
  });

  it("rejects invalid financial inputs instead of emitting NaN or misleading totals", () => {
    const base = {
      insurance_company_id: "insurer-1",
      period_type: "month",
      period_start: "2026-03-01",
      period_end: "2026-03-31",
      total_claims_submitted: 1000,
      withholding_tax_rate: 5,
      provisional_withholding_tax: 50,
      approved_gross_amount: 900,
      actual_withholding_tax: 45,
      settlement_status: "reconciled",
    };
    expect(buildMonthlyWhtRegister([
      { ...base, id: "bad-submitted", total_claims_submitted: "not-a-number" },
      { ...base, id: "bad-rate", withholding_tax_rate: 101 },
      { ...base, id: "bad-provisional", provisional_withholding_tax: "NaN" },
      { ...base, id: "bad-approved", approved_gross_amount: "-1" },
    ])).toEqual([]);
  });

  it("ignores invalid certificate amounts without allowing them to inflate the certified total", () => {
    const [row] = buildMonthlyWhtRegister([{
      id: "period-4",
      insurance_company_id: "insurer-1",
      period_start: "2026-06-01",
      period_end: "2026-06-30",
      period_type: "month",
      total_claims_submitted: 1000,
      withholding_tax_rate: 5,
      provisional_withholding_tax: 50,
      approved_gross_amount: 900,
      actual_withholding_tax: 45,
      settlement_status: "reconciled",
    }], [
      { settlement_period_id: "period-4", tax_amount: 20 },
      { settlement_period_id: "period-4", tax_amount: "not-a-number" },
      { settlement_period_id: "period-4", tax_amount: -10 },
    ]);
    expect(row.certified).toBe(20);
    expect(row.uncertified).toBe(25);
  });
});
