import { describe, expect, it } from "vitest";
import { calculateAppliedWithholdingTax, calculateClaimGrossTotals, calculateWithholdingRateBasis, calculateClaimsScheduleBalance } from "./claimsReportCalculations";

describe("claim report gross totals", () => {
  it("keeps rejected claims inside submitted gross and subtracts them once for net claims", () => {
    expect(calculateClaimGrossTotals([
      { claim_amount: 900, status: "submitted" },
      { claim_amount: 100, status: "rejected" },
    ])).toEqual({ submittedGross: 1000, rejectedGross: 100, netClaim: 900 });
  });

  it("does not subtract rejected claims when there are none", () => {
    expect(calculateClaimGrossTotals([
      { claim_amount: "750.25", status: "submitted" },
    ])).toEqual({ submittedGross: 750.25, rejectedGross: 0, netClaim: 750.25 });
  });
});

describe("withholding rate basis", () => {
  it("calculates actual WHT rate on insurer-approved gross", () => {
    expect(calculateWithholdingRateBasis({
      actualBasisAmount: 900,
      provisionalBasisAmount: 1000,
      provisionalTax: 50,
      actualTax: 22.5,
      hasActualAdvice: true,
      hasProvisionalApplied: false,
      hasTaxData: true,
    })).toEqual({ taxBasisLabel: "Approved gross", taxBasisAmount: 900, taxRate: 0.025 });
  });

  it("calculates provisional WHT rate on the submitted gross for periods with provisional advice", () => {
    expect(calculateWithholdingRateBasis({
      actualBasisAmount: null,
      provisionalBasisAmount: 1000,
      provisionalTax: 50,
      actualTax: 0,
      hasActualAdvice: false,
      hasProvisionalApplied: true,
      hasTaxData: true,
    })).toEqual({ taxBasisLabel: "Submitted gross", taxBasisAmount: 1000, taxRate: 0.05 });
  });

  it("does not invent one rate when periods mix actual and provisional WHT", () => {
    expect(calculateWithholdingRateBasis({
      actualBasisAmount: 900,
      provisionalBasisAmount: 1000,
      provisionalTax: 50,
      actualTax: 22.5,
      hasActualAdvice: true,
      hasProvisionalApplied: true,
      hasTaxData: true,
    })).toEqual({ taxBasisLabel: "Mixed", taxBasisAmount: null, taxRate: null });
  });

  it("does not infer an actual rate without approved gross", () => {
    expect(calculateWithholdingRateBasis({
      actualBasisAmount: null,
      provisionalBasisAmount: 1000,
      provisionalTax: 50,
      actualTax: 22.5,
      hasActualAdvice: true,
      hasProvisionalApplied: false,
      hasTaxData: true,
    })).toEqual({ taxBasisLabel: "Approved gross", taxBasisAmount: null, taxRate: null });
  });

  it("does not show a rate when no withholding data exists", () => {
    expect(calculateWithholdingRateBasis({
      actualBasisAmount: null,
      provisionalBasisAmount: 0,
      provisionalTax: 0,
      actualTax: 0,
      hasActualAdvice: false,
      hasProvisionalApplied: false,
      hasTaxData: false,
    })).toEqual({ taxBasisLabel: "—", taxBasisAmount: null, taxRate: null });
  });
});

describe("applied withholding tax by claims month", () => {
  it("uses actual WHT instead of adding provisional WHT in the same month", () => {
    expect(calculateAppliedWithholdingTax([
      { actual: 22.5, provisional: 50, actualCount: 1 },
      { actual: 0, provisional: 10, actualCount: 0 },
    ])).toBe(32.5);
  });
});


describe("claims schedule outstanding balance", () => {
  it("deducts rejected claims, cash and confirmed WHT from submitted gross", () => {
    expect(calculateClaimsScheduleBalance({
      submittedGross: 1000,
      rejectedGross: 100,
      cashReceived: 600,
      certifiedWithholdingTax: 22.5,
    })).toEqual({ approvedGross: 900, outstanding: 277.5 });
  });

  it("prefers the insurer-approved gross when it differs from submitted less rejected", () => {
    expect(calculateClaimsScheduleBalance({
      submittedGross: 1000,
      rejectedGross: 100,
      approvedGross: 850,
      cashReceived: 600,
      certifiedWithholdingTax: 21.25,
    })).toEqual({ approvedGross: 850, outstanding: 228.75 });
  });

  it("does not reduce outstanding until a WHT certificate credit is recorded", () => {
    expect(calculateClaimsScheduleBalance({
      submittedGross: 1000,
      rejectedGross: 100,
      cashReceived: 600,
      certifiedWithholdingTax: 0,
    }).outstanding).toBe(300);
  });

  it("reduces outstanding only by the WHT amount supported by certificates received", () => {
    expect(calculateClaimsScheduleBalance({
      submittedGross: 1000,
      rejectedGross: 100,
      cashReceived: 600,
      certifiedWithholdingTax: 30,
    }).outstanding).toBe(270);
  });
});


describe("certificate-backed schedule source readiness", () => {
  it("rejects an empty result instead of presenting missing data as zero", async () => {
    const { hasCompleteCertificateBackedScheduleSource } = await import("./claimsReportCalculations");
    expect(hasCompleteCertificateBackedScheduleSource([])).toBe(false);
  });

  it("rejects legacy rows without certificate fields", async () => {
    const { hasCompleteCertificateBackedScheduleSource } = await import("./claimsReportCalculations");
    expect(hasCompleteCertificateBackedScheduleSource([{
      approved_gross_amount: 900,
      outstanding_amount: 300,
    }])).toBe(false);
  });

  it("rejects rows without insurer-reported approved gross", async () => {
    const { hasCompleteCertificateBackedScheduleSource } = await import("./claimsReportCalculations");
    expect(hasCompleteCertificateBackedScheduleSource([{
      approved_gross_amount: null,
      certified_withholding_tax_amount: 0,
      certificate_entry_count: 0,
      outstanding_amount: 900,
    }])).toBe(false);
  });

  it("accepts a complete certificate-backed row including zero certificate credits", async () => {
    const { hasCompleteCertificateBackedScheduleSource, calculateCertificateBackedOutstanding } = await import("./claimsReportCalculations");
    const rows = [{
      approved_gross_amount: 900,
      certified_withholding_tax_amount: 0,
      certificate_entry_count: 0,
      outstanding_amount: 300,
    }];
    expect(hasCompleteCertificateBackedScheduleSource(rows)).toBe(true);
    expect(calculateCertificateBackedOutstanding(rows)).toBe(300);
  });

  it("sums only complete certificate-backed rows and rejects malformed amounts", async () => {
    const { calculateCertificateBackedOutstanding } = await import("./claimsReportCalculations");
    expect(calculateCertificateBackedOutstanding([
      { approved_gross_amount: 900, certified_withholding_tax_amount: 0, certificate_entry_count: 0, outstanding_amount: 300 },
      { approved_gross_amount: 500, certified_withholding_tax_amount: 20, certificate_entry_count: 1, outstanding_amount: 180 },
    ])).toBe(480);
    expect(calculateCertificateBackedOutstanding([
      { approved_gross_amount: "unknown", certified_withholding_tax_amount: 0, certificate_entry_count: 0, outstanding_amount: 300 },
    ])).toBeNull();
  });
});
