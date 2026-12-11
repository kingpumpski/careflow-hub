import { describe, expect, it } from "vitest";
import { summarizePaymentsByReceiptMonth } from "./receiptMonthSummary";

describe("summarizePaymentsByReceiptMonth", () => {
  it("groups payment cash by insurer and recorded payment month", () => {
    const result = summarizePaymentsByReceiptMonth([
      { insurance_company_id: "insurer-a", payment_date: "2026-10-03", amount_paid: "120.50" },
      { insurance_company_id: "insurer-a", payment_date: "2026-10-29", amount_paid: 80 },
      { insurance_company_id: "insurer-a", payment_date: "2026-11-02", amount_paid: 50 },
      { insurance_company_id: "insurer-b", payment_date: "2026-10-04", amount_paid: 25 },
    ]);

    expect(result).toEqual([
      { insurance_company_id: "insurer-a", receipt_month: "2026-11-01", receipt_year: 2026, receipt_month_number: 11, net_cash_received: 50, payment_count: 1 },
      { insurance_company_id: "insurer-a", receipt_month: "2026-10-01", receipt_year: 2026, receipt_month_number: 10, net_cash_received: 200.5, payment_count: 2 },
      { insurance_company_id: "insurer-b", receipt_month: "2026-10-01", receipt_year: 2026, receipt_month_number: 10, net_cash_received: 25, payment_count: 1 },
    ]);
  });

  it("ignores missing dates, invalid months, and non-finite amounts", () => {
    const result = summarizePaymentsByReceiptMonth([
      { insurance_company_id: "insurer-a", payment_date: null, amount_paid: 10 },
      { insurance_company_id: "insurer-a", payment_date: "2026-13-01", amount_paid: 10 },
      { insurance_company_id: "insurer-a", payment_date: "2026-12-01", amount_paid: "not-a-number" },
      { insurance_company_id: null, payment_date: "2026-12-01", amount_paid: 10 },
    ]);
    expect(result).toEqual([]);
  });
  it("rejects impossible calendar dates while accepting leap days and timestamp dates", () => {
    const result = summarizePaymentsByReceiptMonth([
      { insurance_company_id: "insurer-a", payment_date: "2026-02-29", amount_paid: 10 },
      { insurance_company_id: "insurer-a", payment_date: "2026-02-31", amount_paid: 20 },
      { insurance_company_id: "insurer-a", payment_date: "2024-02-29", amount_paid: 30 },
      { insurance_company_id: "insurer-a", payment_date: "2024-04-30T14:30:00Z", amount_paid: 40 },
      { insurance_company_id: "insurer-a", payment_date: "2024-04-31T14:30:00Z", amount_paid: 50 },
      { insurance_company_id: "insurer-a", payment_date: "2024-04-30-invalid", amount_paid: 60 },
    ]);

    expect(result).toEqual([
      { insurance_company_id: "insurer-a", receipt_month: "2024-04-01", receipt_year: 2024, receipt_month_number: 4, net_cash_received: 40, payment_count: 1 },
      { insurance_company_id: "insurer-a", receipt_month: "2024-02-01", receipt_year: 2024, receipt_month_number: 2, net_cash_received: 30, payment_count: 1 },
    ]);
  });

  it("preserves negative receipt entries so reversals are not hidden", () => {
    const result = summarizePaymentsByReceiptMonth([
      { insurance_company_id: "insurer-a", payment_date: "2026-10-03", amount_paid: 100 },
      { insurance_company_id: "insurer-a", payment_date: "2026-10-05", amount_paid: -25 },
    ]);

    expect(result[0].net_cash_received).toBe(75);
    expect(result[0].payment_count).toBe(2);
  });

});
