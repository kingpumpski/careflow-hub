import { useMemo } from "react";
import { Shield, TrendingUp, TrendingDown } from "lucide-react";
import { useSupabaseQuery } from "@/hooks/useSupabaseQuery";
import SortableHeader, { useSort } from "@/components/shared/SortableHeader";
import { databaseCapabilities } from "@/config/databaseCapabilities";

type WhtEntry = {
  insurance_company_id: string;
  month: number;
  year: number;
  tax_amount: number | string | null;
  is_actual: boolean | null;
};

type ReceivableRow = {
  insurance_company_id: string;
  outstanding_amount: number | string | null;
  certified_withholding_tax_amount?: number | string | null;
  withholding_tax_amount?: number | string | null;
};

export default function InsurerScorecard() {
  const { data: insurers } = useSupabaseQuery("insurance_companies");
  const { data: claims } = useSupabaseQuery("claims");
  const { data: payments } = useSupabaseQuery("payments");
  const { data: withholdingTax } = useSupabaseQuery("withholding_tax");
  const { data: receivables, error: receivablesError, isLoading: receivablesLoading } = useSupabaseQuery("claims_outstanding_periods", {
    enabled: databaseCapabilities.withholdingTaxCertificateReceipts,
    missingSchemaBehavior: "error",
  });
  const receivableSourceAvailable = databaseCapabilities.withholdingTaxCertificateReceipts && !receivablesLoading && !receivablesError;
  const receivableRows = useMemo(() => (receivables || []) as ReceivableRow[], [receivables]);

  const rows = useMemo(() => {
    return (insurers || []).map((ins: any) => {
      const insClaims = (claims || []).filter((c: any) => c.insurance_company_id === ins.id);
      const insPayments = (payments || []).filter((p: any) => p.insurance_company_id === ins.id);
      const submitted = insClaims.reduce((s: number, c: any) => s + Number(c.claim_amount || 0), 0);
      const rejected = insClaims.filter((c: any) => c.status === "rejected").reduce((s: number, c: any) => s + Number(c.claim_amount || 0), 0);
      const paid = insPayments.reduce((s: number, p: any) => s + Number(p.amount_paid || 0), 0);
      const insurerReceivables = receivableRows.filter((row) => row.insurance_company_id === ins.id);
      const insurerWhtEntries = ((withholdingTax || []) as WhtEntry[]).filter((row) => row.insurance_company_id === ins.id);
      const whtByPeriod = new Map<string, WhtEntry[]>();
      insurerWhtEntries.forEach((row) => {
        const periodKey = String(row.year) + "-" + String(row.month);
        whtByPeriod.set(periodKey, [...(whtByPeriod.get(periodKey) || []), row]);
      });
      // Prefer advice-confirmed actual rows for a period; otherwise show its
      // provisional estimate. This avoids adding both versions together.
      const informationalWht = Array.from(whtByPeriod.values()).reduce((total, periodRows) => {
        const actualRows = periodRows.filter((row) => row.is_actual === true);
        const selectedRows = actualRows.length ? actualRows : periodRows.filter((row) => row.is_actual !== true);
        return total + selectedRows.reduce((sum, row) => sum + Number(row.tax_amount || 0), 0);
      }, 0);
      // Never treat advice-only or provisional WHT as a receivable credit.
      // The certificate-backed view is the sole source for this scorecard balance.
      const outstanding = receivableSourceAvailable
        ? insurerReceivables.reduce((sum, row) => sum + Number(row.outstanding_amount || 0), 0)
        : null;
      const certifiedWht = receivableSourceAvailable
        ? insurerReceivables.reduce((sum, row) => sum + Number(row.certified_withholding_tax_amount ?? row.withholding_tax_amount ?? 0), 0)
        : null;
      const denialRate = submitted > 0 ? (rejected / submitted) * 100 : 0;
      const recoveryRate = submitted > 0 ? (paid / submitted) * 100 : 0;

      // Avg days to pay
      const paidClaims = insClaims.filter((c: any) => c.paid_at && c.submitted_at);
      const avgDaysToPay = paidClaims.length > 0
        ? paidClaims.reduce((s: number, c: any) => s + (new Date(c.paid_at).getTime() - new Date(c.submitted_at).getTime()) / (1000 * 60 * 60 * 24), 0) / paidClaims.length
        : 0;

      // Risk score: 0–100 (lower = riskier)
      const riskScore = Math.max(0, Math.min(100, 100 - denialRate * 1.5 - Math.max(0, avgDaysToPay - 30) * 0.5));

      return {
        name: ins.company_name,
        claims_count: insClaims.length,
        submitted, rejected, paid, outstanding, certifiedWht, informationalWht,
        denialRate, recoveryRate, avgDaysToPay, riskScore,
      };
    }).filter((r: any) => r.claims_count > 0);
  }, [insurers, claims, payments, withholdingTax, receivableRows, receivableSourceAvailable]);

  const { sorted, sort, handleSort } = useSort(rows, "submitted");

  const totals = useMemo(() => ({
    submitted: rows.reduce((s, r) => s + r.submitted, 0),
    paid: rows.reduce((s, r) => s + r.paid, 0),
    informationalWht: rows.reduce((s, r) => s + r.informationalWht, 0),
    outstanding: receivableSourceAvailable ? rows.reduce((s, r) => s + (r.outstanding ?? 0), 0) : null,
    certifiedWht: receivableSourceAvailable ? rows.reduce((s, r) => s + (r.certifiedWht ?? 0), 0) : null,
  }), [rows, receivableSourceAvailable]);

  return (
    <div className="space-y-6">
      <div className="page-header">
        <h1 className="page-title flex items-center gap-2"><Shield className="w-6 h-6" /> Insurer Profitability Scorecard</h1>
        <p className="page-description">Per-insurer revenue, denial rate, recovery rate, payment turnaround, and composite risk score. Receivables use the certificate-backed outstanding source; provisional and advice-only WHT are not credits.</p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-5 gap-4">
        <div className="stat-card"><p className="text-sm text-muted-foreground">Total Submitted</p><p className="text-2xl font-bold mt-1">GH¢ {totals.submitted.toLocaleString()}</p></div>
        <div className="stat-card"><p className="text-sm text-muted-foreground">Total Collected</p><p className="text-2xl font-bold mt-1 text-success">GH¢ {totals.paid.toLocaleString()}</p></div>
        <div className="stat-card"><p className="text-sm text-muted-foreground">WHT Advice / Provisional</p><p className="text-2xl font-bold mt-1">GH¢ {totals.informationalWht.toLocaleString()}</p><p className="text-xs text-muted-foreground">Informational only; not a receivable credit.</p></div>
        <div className="stat-card"><p className="text-sm text-muted-foreground">WHT Certificate Credits</p><p className="text-2xl font-bold mt-1"> {totals.certifiedWht === null ? "Unavailable" : `GH¢ ${totals.certifiedWht.toLocaleString()}`}</p></div>
        <div className="stat-card"><p className="text-sm text-muted-foreground">Total Outstanding</p><p className="text-2xl font-bold mt-1 text-warning">{totals.outstanding === null ? "Unavailable" : `GH¢ ${totals.outstanding.toLocaleString()}`}</p><p className="text-xs text-muted-foreground">Only received tax certificates reduce this balance.</p></div>
      </div>

      <div className="stat-card overflow-x-auto">
        <table className="data-table">
          <thead>
            <tr>
              <SortableHeader label="Insurer" sortKey="name" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="Claims" sortKey="claims_count" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="Submitted" sortKey="submitted" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="Paid" sortKey="paid" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="WHT Advice / Provisional" sortKey="informationalWht" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="WHT Certificate Credit" sortKey="certifiedWht" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="Outstanding" sortKey="outstanding" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="Denial %" sortKey="denialRate" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="Recovery %" sortKey="recoveryRate" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="Avg Days→Pay" sortKey="avgDaysToPay" currentSort={sort} onSort={handleSort} />
              <SortableHeader label="Risk Score" sortKey="riskScore" currentSort={sort} onSort={handleSort} />
            </tr>
          </thead>
          <tbody>
            {sorted.map((r: any, i: number) => (
              <tr key={i}>
                <td className="font-medium">{r.name}</td>
                <td>{r.claims_count}</td>
                <td>{r.submitted.toLocaleString()}</td>
                <td className="text-success">{r.paid.toLocaleString()}</td>
                <td>{r.informationalWht.toLocaleString()}</td>
                <td>{r.certifiedWht === null ? "Unavailable" : r.certifiedWht.toLocaleString()}</td>
                <td className="text-warning">{r.outstanding === null ? "Unavailable" : r.outstanding.toLocaleString()}</td>
                <td><span className={`badge ${r.denialRate < 10 ? "badge-success" : r.denialRate < 25 ? "badge-warning" : "badge-error"}`}>{r.denialRate.toFixed(1)}%</span></td>
                <td><span className={`badge ${r.recoveryRate >= 80 ? "badge-success" : r.recoveryRate >= 50 ? "badge-warning" : "badge-error"}`}>{r.recoveryRate.toFixed(1)}%</span></td>
                <td>{r.avgDaysToPay > 0 ? `${r.avgDaysToPay.toFixed(0)} days` : "—"}</td>
                <td className="font-semibold flex items-center gap-1">
                  {r.riskScore >= 70 ? <TrendingUp className="w-3 h-3 text-success" /> : <TrendingDown className="w-3 h-3 text-destructive" />}
                  {r.riskScore.toFixed(0)}
                </td>
              </tr>
            ))}
            {sorted.length === 0 && (
              <tr><td colSpan={11} className="text-center py-8 text-muted-foreground">No insurer activity yet</td></tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}