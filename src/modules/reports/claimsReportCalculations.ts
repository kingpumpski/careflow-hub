export interface ClaimReportInput {
  claim_amount?: number | string | null;
  status?: string | null;
}

export function calculateClaimGrossTotals(claims: readonly ClaimReportInput[]) {
  const submittedGross = claims.reduce((sum, claim) => sum + Number(claim.claim_amount || 0), 0);
  const rejectedGross = claims
    .filter((claim) => String(claim.status || "").toLowerCase() === "rejected")
    .reduce((sum, claim) => sum + Number(claim.claim_amount || 0), 0);

  return {
    submittedGross,
    rejectedGross,
    netClaim: submittedGross - rejectedGross,
  };
}

export interface WithholdingRateBasisInput {
  actualBasisAmount: number | null;
  provisionalBasisAmount: number;
  provisionalTax: number;
  actualTax: number;
  hasActualAdvice: boolean;
  hasProvisionalApplied: boolean;
  hasTaxData: boolean;
}

export function calculateWithholdingRateBasis(input: WithholdingRateBasisInput) {
  if (!input.hasTaxData) {
    return { taxBasisLabel: "—", taxBasisAmount: null, taxRate: null };
  }

  if (input.hasActualAdvice && input.hasProvisionalApplied) {
    return { taxBasisLabel: "Mixed", taxBasisAmount: null, taxRate: null };
  }

  if (input.hasActualAdvice) {
    const taxBasisAmount = input.actualBasisAmount;
    return {
      taxBasisLabel: "Approved gross",
      taxBasisAmount,
      taxRate: taxBasisAmount != null && taxBasisAmount > 0
        ? input.actualTax / taxBasisAmount
        : null,
    };
  }

  const taxBasisAmount = input.provisionalBasisAmount;
  return {
    taxBasisLabel: "Submitted gross",
    taxBasisAmount,
    taxRate: taxBasisAmount > 0 ? input.provisionalTax / taxBasisAmount : null,
  };
}

export interface WithholdingPeriodAmounts {
  actual: number;
  provisional: number;
  actualCount: number;
}

/**
 * Apply actual WHT in a claims month when insurer advice exists; otherwise
 * apply the provisional estimate. Never add both for the same month.
 */
export function calculateAppliedWithholdingTax(periods: readonly WithholdingPeriodAmounts[]): number {
  return periods.reduce(
    (sum, period) => sum + (period.actualCount > 0 ? period.actual : period.provisional),
    0,
  );
}


export interface ClaimsScheduleBalanceInput {
  cashReceived: number;
  certifiedWithholdingTax: number;
  approvedGross: number | null;
}

/**
 * Calculate outstanding only from insurer-confirmed approved gross.
 * Submitted less rejected is not a substitute for an insurer advice amount.
 * A missing approved amount keeps both official figures unavailable.
 */
export function calculateClaimsScheduleBalance(input: ClaimsScheduleBalanceInput) {
  if (input.approvedGross == null || !Number.isFinite(input.approvedGross)) {
    return { approvedGross: null, outstanding: null };
  }
  const approvedGross = Math.max(input.approvedGross, 0);
  const cashReceived = Number.isFinite(input.cashReceived) ? Math.max(input.cashReceived, 0) : 0;
  const certifiedWithholdingTax = Number.isFinite(input.certifiedWithholdingTax)
    ? Math.max(input.certifiedWithholdingTax, 0)
    : 0;
  const outstanding = Math.max(approvedGross - cashReceived - certifiedWithholdingTax, 0);
  return { approvedGross, outstanding };
}


export interface CertificateBackedScheduleSourceRow {
  approved_gross_amount?: number | string | null;
  certified_withholding_tax_amount?: number | string | null;
  certificate_entry_count?: number | string | null;
  outstanding_amount?: number | string | null;
}

/**
 * An official schedule requires explicit insurer-approved gross and the
 * certificate-backed view contract. Empty or legacy/incomplete rows are not
 * interpreted as zero balances.
 */
export function hasCompleteCertificateBackedScheduleSource(
  rows: readonly CertificateBackedScheduleSourceRow[],
): boolean {
  const isFiniteNonNegative = (value: number | string | null | undefined) =>
    value != null && value !== "" && Number.isFinite(Number(value)) && Number(value) >= 0;
  return rows.length > 0 && rows.every((row) =>
    isFiniteNonNegative(row.approved_gross_amount)
    && "certified_withholding_tax_amount" in row
    && isFiniteNonNegative(row.certified_withholding_tax_amount)
    && "certificate_entry_count" in row
    && row.certificate_entry_count != null
    && Number.isInteger(Number(row.certificate_entry_count))
    && Number(row.certificate_entry_count) >= 0
    && isFiniteNonNegative(row.outstanding_amount)
  );
}

export function calculateCertificateBackedOutstanding(
  rows: readonly CertificateBackedScheduleSourceRow[],
): number | null {
  if (!hasCompleteCertificateBackedScheduleSource(rows)) return null;
  return rows.reduce((sum, row) => sum + Number(row.outstanding_amount), 0);
}
