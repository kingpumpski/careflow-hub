import { describe, expect, it } from "vitest";
import { calculateWhtReportSummary, sumProvisionalWhtMemo } from "./whtReportCalculations";

describe("calculateWhtReportSummary", () => {
  it("keeps provisional and advice-confirmed WHT out of recognized tax-credit assets", () => {
    const result = calculateWhtReportSummary(
      [{ id: "ins-a", provisionalTax: 75, actualTax: 67.5 }],
      [
        { insurance_company_id: "ins-a", account_debit: "WHT Expense", account_credit: "WHT Payable", amount: 75 },
      ],
      "all",
    );

    expect(result).toEqual({
      provisionalEstimate: 75,
      adviceConfirmedPendingCertificate: 67.5,
      taxCreditReceivable: 0,
    });
  });

  it("recognizes only certificate-backed WHT receivable journals net of reversals", () => {
    const result = calculateWhtReportSummary(
      [{ id: "ins-a", provisionalTax: 75, actualTax: 67.5 }],
      [
        { insurance_company_id: "ins-a", account_debit: "Withholding Tax Receivable", account_credit: "Accounts Receivable", amount: 30 },
        { insurance_company_id: "ins-a", account_debit: "Withholding Tax Receivable", account_credit: "Accounts Receivable", amount: 37.5 },
        { insurance_company_id: "ins-a", account_debit: "Accounts Receivable", account_credit: "Withholding Tax Receivable", amount: 5 },
      ],
      "all",
    );

    expect(result).toEqual({
      provisionalEstimate: 75,
      adviceConfirmedPendingCertificate: 67.5,
      taxCreditReceivable: 62.5,
    });
  });

  it("isolates the selected insurer", () => {
    const result = calculateWhtReportSummary(
      [
        { id: "ins-a", provisionalTax: 75, actualTax: 67.5 },
        { id: "ins-b", provisionalTax: 150, actualTax: 135 },
      ],
      [
        { insurance_company_id: "ins-a", account_debit: "Withholding Tax Receivable", amount: 30 },
        { insurance_company_id: "ins-b", account_debit: "Withholding Tax Receivable", amount: 60 },
      ],
      "ins-a",
    );

    expect(result).toEqual({
      provisionalEstimate: 75,
      adviceConfirmedPendingCertificate: 67.5,
      taxCreditReceivable: 30,
    });
  });
});


describe("sumProvisionalWhtMemo", () => {
  it("keeps estimates visible without provisional general-ledger journals", () => {
    expect(sumProvisionalWhtMemo([
      { id: "ins-a", provisionalTax: 75 },
      { id: "ins-b", provisionalTax: "150.00" },
      { id: "ins-c", provisionalTax: null },
    ])).toBe(225);
  });
});
