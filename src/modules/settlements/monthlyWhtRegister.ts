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

function finiteNumber(value: number | string | null | undefined): number | null {
  if (value == null || (typeof value === "string" && value.trim() === "")) return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
}

function parseDateOnly(value: string): { year: number; month: number; day: number } | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
  if (!match) return null;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  if (year < 1 || month < 1 || month > 12 || day < 1) return null;
  const leapYear = year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
  const daysInMonth = [31, leapYear ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1];
  return day <= daysInMonth ? { year, month, day } : null;
}

/** Build a single monthly view without treating advice WHT as a tax-credit asset. */
export function buildMonthlyWhtRegister(
  periods: readonly WhtRegisterPeriod[],
  receipts: readonly WhtCertificateReceipt[] = [],
): MonthlyWhtRegisterRow[] {
  const certifiedByPeriod = new Map<string, number>();
  for (const receipt of receipts) {
    if (!receipt.settlement_period_id) continue;
    const amount = finiteNumber(receipt.tax_amount);
    // Certificate receipts are positive assets. Invalid or negative source rows
    // must not inflate or silently reverse the certified-credit total.
    if (amount == null || amount < 0) continue;
    certifiedByPeriod.set(
      receipt.settlement_period_id,
      (certifiedByPeriod.get(receipt.settlement_period_id) ?? 0) + amount,
    );
  }

  return periods
    .filter((period) => (period.period_type ?? "month") === "month")
    .flatMap((period): MonthlyWhtRegisterRow[] => {
      const start = parseDateOnly(period.period_start);
      const end = parseDateOnly(period.period_end);
      if (!start || !end) return [];
      const leapYear = start.year % 4 === 0 && (start.year % 100 !== 0 || start.year % 400 === 0);
      const lastDay = [31, leapYear ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][start.month - 1];
      if (start.day !== 1 || end.year !== start.year || end.month !== start.month || end.day !== lastDay) return [];

      const submitted = period.total_claims_submitted == null ? 0 : finiteNumber(period.total_claims_submitted);
      const rate = period.withholding_tax_rate == null ? 0 : finiteNumber(period.withholding_tax_rate);
      if (submitted == null || submitted < 0 || rate == null || rate < 0 || rate > 100) return [];

      const provisional = period.provisional_withholding_tax == null
        ? money(submitted * rate / 100)
        : finiteNumber(period.provisional_withholding_tax);
      if (provisional == null || provisional < 0) return [];

      const approvedGross = period.approved_gross_amount == null ? null : finiteNumber(period.approved_gross_amount);
      if (period.approved_gross_amount != null && (approvedGross == null || approvedGross < 0)) return [];
      const expectedActual = approvedGross == null ? null : money(approvedGross * rate / 100);
      const hasAdvice = ["payment_advice_received", "reconciled"].includes(period.settlement_status)
        && period.actual_withholding_tax != null;
      const parsedActual = hasAdvice ? finiteNumber(period.actual_withholding_tax) : null;
      const actual = parsedActual != null && parsedActual >= 0 ? parsedActual : null;
      const certified = money(certifiedByPeriod.get(period.id) ?? 0);

      return [{
        id: period.id,
        insuranceCompanyId: period.insurance_company_id,
        periodStart: period.period_start,
        periodEnd: period.period_end,
        month: start.month,
        year: start.year,
        submitted,
        rate,
        provisional,
        approvedGross,
        expectedActual,
        actual,
        variance: actual == null || expectedActual == null ? null : money(actual - expectedActual),
        certified,
        uncertified: actual == null ? null : money(Math.max(0, actual - certified)),
        certificateExcess: actual == null ? 0 : money(Math.max(0, certified - actual)),
        status: period.settlement_status,
      }];
    })
    .sort((a, b) => b.periodStart.localeCompare(a.periodStart)
      || a.insuranceCompanyId.localeCompare(b.insuranceCompanyId));
}
