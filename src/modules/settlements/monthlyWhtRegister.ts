export type WhtRegisterPeriod = {
  id: string;
  insurance_company_id: string;
  period_start: string;
  period_end: string;
  period_type?: string | null;
  total_claims_submitted: number | string | null;
  withholding_tax_rate: number | string | null;
  provisional_withholding_tax?: number | string | null;
  approved_gross_amount: number | string | null;
  actual_withholding_tax: number | string | null;
  settlement_status: string;
};

export type WhtCertificateReceipt = {
  settlement_period_id: string;
  tax_amount: number | string | null;
};

export type MonthlyWhtRegisterRow = {
  id: string;
  insuranceCompanyId: string;
  periodStart: string;
  periodEnd: string;
  month: number;
  year: number;
  submitted: number;
  rate: number;
  provisional: number;
  approvedGross: number | null;
  expectedActual: number | null;
  actual: number | null;
  variance: number | null;
  certified: number;
  uncertified: number | null;
  certificateExcess: number;
  status: string;
};

const money = (value: number) => Math.round((value + Number.EPSILON) * 100) / 100;

/** Build a single monthly view without treating advice WHT as a tax-credit asset. */
export function buildMonthlyWhtRegister(
  periods: readonly WhtRegisterPeriod[],
  receipts: readonly WhtCertificateReceipt[] = [],
): MonthlyWhtRegisterRow[] {
  return periods
    .filter((period) => (period.period_type ?? "month") === "month")
    .map((period) => {
      const start = new Date(`${period.period_start}T00:00:00Z`);
      const submitted = Number(period.total_claims_submitted || 0);
      const rate = Number(period.withholding_tax_rate || 0);
      const provisionalValue = period.provisional_withholding_tax == null
        ? money(submitted * rate / 100)
        : Number(period.provisional_withholding_tax);
      const approvedGross = period.approved_gross_amount == null ? null : Number(period.approved_gross_amount);
      const expectedActual = approvedGross == null ? null : money(approvedGross * rate / 100);
      const hasAdvice = ["payment_advice_received", "reconciled"].includes(period.settlement_status)
        && period.actual_withholding_tax != null;
      const actual = hasAdvice ? Number(period.actual_withholding_tax) : null;
      const certificateRows = receipts.filter((receipt) => receipt.settlement_period_id === period.id);
      const certified = money(certificateRows.reduce((sum, receipt) => sum + Number(receipt.tax_amount || 0), 0));
      return {
        id: period.id,
        insuranceCompanyId: period.insurance_company_id,
        periodStart: period.period_start,
        periodEnd: period.period_end,
        month: Number.isNaN(start.getTime()) ? 0 : start.getUTCMonth() + 1,
        year: Number.isNaN(start.getTime()) ? 0 : start.getUTCFullYear(),
        submitted,
        rate,
        provisional: provisionalValue,
        approvedGross,
        expectedActual,
        actual,
        variance: actual == null || expectedActual == null ? null : money(actual - expectedActual),
        certified,
        uncertified: actual == null ? null : money(Math.max(0, actual - certified)),
        certificateExcess: actual == null ? 0 : money(Math.max(0, certified - actual)),
        status: period.settlement_status,
      };
    })
    .sort((a, b) => b.periodStart.localeCompare(a.periodStart)
      || a.insuranceCompanyId.localeCompare(b.insuranceCompanyId));
}
