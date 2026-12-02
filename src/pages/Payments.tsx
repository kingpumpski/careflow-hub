import { useState } from "react";
import { Search, Plus, AlertCircle, Upload } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Label } from "@/components/ui/label";
import { Skeleton } from "@/components/ui/skeleton";
import EntityDialog from "@/components/shared/EntityDialog";
import FilterBar from "@/components/shared/FilterBar";
import SortableHeader, { useSort } from "@/components/shared/SortableHeader";
import BulkImportDialog from "@/components/shared/BulkImportDialog";
import { useSupabaseQuery } from "@/hooks/useSupabaseQuery";
import { supabase } from "@/integrations/supabase/client";
import { toast } from "@/hooks/use-toast";
import { usePermissions } from "@/modules/security/usePermissions";
import { isFullCalendarMonth } from "@/features/settlements/domain/settlement";
import { databaseCapabilities } from "@/config/databaseCapabilities";
import { calculateCertificateBackedOutstanding } from "@/modules/reports/claimsReportCalculations";

const monthNames = ["", "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
type PaymentImportRow = {
  insurance_company_id: string;
  amount_paid: string;
  payment_method: string;
  reference_number: string | null;
  payment_date: string;
  claim_month: number;
  claim_year: number;
};
type ImportPaymentsWithLedger = (
  functionName: "import_payments_with_ledger",
  args: { p_rows: PaymentImportRow[] },
) => Promise<{ error: { message: string } | null }>;
type PaymentSettlementPeriod = {
  insurance_company_id: string;
  period_type: string;
  period_start: string;
  period_end: string;
  settlement_status: string;
  payment_received: number | null;
  provisional_withholding_tax: number | null;
  actual_withholding_tax: number | null;
};
type PaymentCertificateOutstandingPeriod = {
  insurance_company_id: string;
  approved_gross_amount: number | string | null;
  certified_withholding_tax_amount: number | string | null;
  certificate_entry_count: number | string | null;
  outstanding_amount: number | string | null;
};

export default function Payments() {
  const { can } = usePermissions();
  const canWritePayments = can("payments.write") && can("ledger.write");
  const { data: payments, isLoading } = useSupabaseQuery("payments");
  const { data: insurers } = useSupabaseQuery("insurance_companies");
  const { data: claims } = useSupabaseQuery("claims");
  const { data: withholdingTax } = useSupabaseQuery("withholding_tax");
  const { data: settlementPeriods } = useSupabaseQuery("claims_settlement_periods");
  const { data: certificateOutstandingPeriods, error: certificateOutstandingError } = useSupabaseQuery("claims_outstanding_periods", {
    select: "insurance_company_id,period_year,period_month,approved_gross_amount,certified_withholding_tax_amount,certificate_entry_count,outstanding_amount",
    enabled: can("claims.read") && databaseCapabilities.withholdingTaxCertificateReceipts,
  });
  const [search, setSearch] = useState("");
  const [filters, setFilters] = useState<any>({});
  const [addDialogOpen, setAddDialogOpen] = useState(false);
  const [importOpen, setImportOpen] = useState(false);
  const [savingPayment, setSavingPayment] = useState(false);
  const [detailInsurer, setDetailInsurer] = useState<any>(null);
  const [form, setForm] = useState({ insurance_company_id: "", amount_paid: "", payment_method: "Bank Transfer", reference_number: "", payment_date: new Date().toISOString().split("T")[0], claim_month: "", claim_year: String(new Date().getFullYear()) });

  const aggregated = (insurers || []).map((ins: any) => {
    const insPayments = (payments || []).filter((p: any) => p.insurance_company_id === ins.id);
    const cashByPeriod = new Map<string, number>();
    insPayments.forEach((payment: any) => {
      const key = `${payment.claim_month}|${payment.claim_year}`;
      cashByPeriod.set(key, (cashByPeriod.get(key) || 0) + Number(payment.amount_paid || 0));
    });
    ((settlementPeriods || []) as unknown as PaymentSettlementPeriod[]).filter((period) =>
      period.insurance_company_id === ins.id
      && period.period_type === "month"
      && isFullCalendarMonth(String(period.period_start || ""), String(period.period_end || ""))
      && ["payment_advice_received", "reconciled"].includes(period.settlement_status)
      && period.payment_received != null
    ).forEach((period) => {
      const [yearText, monthText] = period.period_start.slice(0, 7).split("-");
      cashByPeriod.set(`${Number(monthText)}|${Number(yearText)}`, Number(period.payment_received || 0));
    });
    const totalPaid = [...cashByPeriod.values()].reduce((sum, amount) => sum + amount, 0);
    const insClaims = (claims || []).filter((c: any) => c.insurance_company_id === ins.id && c.status !== "rejected");
    const totalSubmitted = insClaims.reduce((s: number, c: any) => s + Number(c.claim_amount || 0), 0);
    const totalRejected = (claims || []).filter((c: any) => c.insurance_company_id === ins.id && c.status === "rejected").reduce((s: number, c: any) => s + Number(c.claim_amount || 0), 0);
    const netClaim = totalSubmitted - totalRejected;
    const taxByPeriod = new Map<string, { provisional: number; actual: number; hasActual: boolean }>();
    (withholdingTax || []).filter((t: any) => t.insurance_company_id === ins.id).forEach((t: any) => {
      const key = `${t.month}|${t.year}`;
      const current = taxByPeriod.get(key) || { provisional: 0, actual: 0, hasActual: false };
      if (t.is_actual) {
        current.actual += Number(t.tax_amount || 0);
        current.hasActual = true;
      } else {
        current.provisional += Number(t.tax_amount || 0);
      }
      taxByPeriod.set(key, current);
    });
    ((settlementPeriods || []) as unknown as PaymentSettlementPeriod[]).filter((period) =>
      period.insurance_company_id === ins.id
      && period.period_type === "month"
      && isFullCalendarMonth(String(period.period_start || ""), String(period.period_end || ""))
    ).forEach((period: any) => {
      const [yearText, monthText] = String(period.period_start).slice(0, 7).split("-");
      const key = `${Number(monthText)}|${Number(yearText)}`;
      const confirmed = ["payment_advice_received", "reconciled"].includes(period.settlement_status)
        && period.actual_withholding_tax != null;
      taxByPeriod.set(key, {
        provisional: Number(period.provisional_withholding_tax || 0),
        actual: confirmed ? Number(period.actual_withholding_tax || 0) : 0,
        hasActual: confirmed,
      });
    });
    const totalTax = [...taxByPeriod.values()].reduce(
      (sum, tax) => sum + (tax.hasActual ? tax.actual : tax.provisional),
      0,
    );
    const certificateRows = (certificateOutstandingPeriods || []) as unknown as PaymentCertificateOutstandingPeriod[];
    const insurerCertificateRows = certificateRows.filter((period) => period.insurance_company_id === ins.id);
    const outstanding = !certificateOutstandingError && databaseCapabilities.withholdingTaxCertificateReceipts
      ? calculateCertificateBackedOutstanding(insurerCertificateRows)
      : null;
    const variance = outstanding;
    const refMap: Record<string, number> = {};
    insPayments.forEach((p: any) => { if (p.reference_number) refMap[p.reference_number] = (refMap[p.reference_number] || 0) + 1; });
    const duplicateRefs = Object.entries(refMap).filter(([, n]) => n > 1).map(([r]) => r);
    return { ...ins, totalPaid, totalSubmitted, totalTax, netClaim, outstanding, paymentCount: insPayments.length, hasSettlementCash: cashByPeriod.size > 0, payments: insPayments, variance, duplicateRefs };
  }).filter((a: any) => a.paymentCount > 0 || a.hasSettlementCash || search === "");

  let filtered = aggregated.filter((a: any) => a.company_name?.toLowerCase().includes(search.toLowerCase()));
  if (filters.company) filtered = filtered.filter((a: any) => a.id === filters.company);
  const { sorted, sort, handleSort } = useSort(filtered, "totalPaid");
  const grandPaid = aggregated.reduce((s: number, a: any) => s + a.totalPaid, 0);
  const grandNet = aggregated.reduce((s: number, a: any) => s + a.netClaim, 0);
  const grandTax = aggregated.reduce((s: number, a: any) => s + a.totalTax, 0);
  const grandOutstanding = aggregated.length > 0 && aggregated.every((ins) => ins.outstanding !== null)
    ? aggregated.reduce((sum: number, ins) => sum + Number(ins.outstanding), 0)
    : null;
  const formatOutstanding = (value: number | null) => value === null ? "Unavailable" : value.toLocaleString();

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canWritePayments) { toast({ title: "Permission required", description: "You need payment write permission to record a payment.", variant: "destructive" }); return; }
    const amountText = form.amount_paid.trim();
    const amount = Number(amountText);
    const month = Number(form.claim_month);
    const year = Number(form.claim_year);
    if (!form.insurance_company_id) { toast({ title: "Insurer required", description: "Select the insurance company for this payment.", variant: "destructive" }); return; }
    if (!/^\d+(?:\.\d{1,2})?$/.test(amountText) || !Number.isFinite(amount) || amount <= 0) { toast({ title: "Invalid payment amount", description: "Enter an amount greater than zero with no more than two decimal places.", variant: "destructive" }); return; }
    if (!Number.isInteger(month) || month < 1 || month > 12 || !Number.isInteger(year) || year < 1 || year > 9999) { toast({ title: "Invalid claim period", description: "Select a valid claim month and year.", variant: "destructive" }); return; }
    if (!form.payment_date) { toast({ title: "Payment date required", description: "Enter the date the payment was received.", variant: "destructive" }); return; }

    setSavingPayment(true);
    try {
      const importPaymentsWithLedger = supabase.rpc as unknown as ImportPaymentsWithLedger;
      const { error } = await importPaymentsWithLedger("import_payments_with_ledger", {
        p_rows: [{
          insurance_company_id: form.insurance_company_id,
          amount_paid: amountText,
          payment_method: form.payment_method,
          reference_number: form.reference_number.trim() || null,
          payment_date: form.payment_date,
          claim_month: month,
          claim_year: year,
        }],
      });
      if (error) throw error;
      toast({ title: "Payment recorded", description: "Payment and its matching ledger entry were saved together." });
      setAddDialogOpen(false);
      setForm({ insurance_company_id: "", amount_paid: "", payment_method: "Bank Transfer", reference_number: "", payment_date: new Date().toISOString().split("T")[0], claim_month: "", claim_year: String(new Date().getFullYear()) });
    } catch (err: unknown) { toast({ title: "Error", description: err instanceof Error ? err.message : "Unable to record payment.", variant: "destructive" }); }
    finally { setSavingPayment(false); }
  };

  if (detailInsurer) {
    const ins = aggregated.find((a: any) => a.id === detailInsurer);
    if (!ins) { setDetailInsurer(null); return null; }
    return (
      <div className="space-y-6 min-w-0">
        <div className="page-header flex flex-col gap-3 lg:flex-row lg:items-start lg:justify-between">
          <div className="flex items-start gap-3 min-w-0"><Button variant="ghost" size="sm" onClick={() => setDetailInsurer(null)} className="min-h-10 shrink-0">← Back</Button><h1 className="page-title min-w-0 flex items-center gap-2 break-words"><span className="w-3 h-3 rounded-full shrink-0" style={{ backgroundColor: ins.color || "#3b82f6" }} />{ins.company_name} — Payments</h1></div>
        </div>
        <div className="grid grid-cols-2 md:grid-cols-4 gap-3 min-w-0">
          <div className="stat-card min-w-0 text-center"><p className="text-base sm:text-2xl font-bold font-heading text-success break-words">GH¢ {ins.totalPaid.toLocaleString()}</p><p className="text-xs text-muted-foreground mt-1">Total Paid</p></div>
          <div className="stat-card min-w-0 text-center"><p className="text-base sm:text-2xl font-bold font-heading break-words">GH¢ {ins.netClaim.toLocaleString()}</p><p className="text-xs text-muted-foreground mt-1">Net Claim</p></div>
          <div className="stat-card min-w-0 text-center"><p className="text-base sm:text-2xl font-bold font-heading text-warning break-words">GH¢ {ins.totalTax.toLocaleString()}</p><p className="text-xs text-muted-foreground mt-1">WHT (advice/estimate)</p></div>
          <div className="stat-card min-w-0 text-center"><p className="text-base sm:text-2xl font-bold font-heading text-destructive break-words">GH¢ {formatOutstanding(ins.outstanding)}</p><p className="text-xs text-muted-foreground mt-1">Outstanding</p></div>
        </div>
        <div className="stat-card min-w-0">
          <h3 className="font-heading font-semibold mb-4">Payment History</h3>
          {ins.duplicateRefs.length > 0 && <div className="mb-3 p-3 rounded-md bg-warning/10 text-warning text-sm flex items-start gap-2"><AlertCircle className="w-4 h-4 mt-0.5 shrink-0" /><div className="min-w-0 break-words">Duplicate reference(s) detected: <span className="font-mono">{ins.duplicateRefs.join(", ")}</span></div></div>}
          <div className="table-scroll"><table className="data-table min-w-[720px]"><thead><tr><th>Date</th><th>Claim Period</th><th>Amount (GH¢)</th><th>Method</th><th>Reference</th><th>Flag</th></tr></thead><tbody>{ins.payments.sort((a: any, b: any) => new Date(b.payment_date).getTime() - new Date(a.payment_date).getTime()).map((p: any) => { const isDup = p.reference_number && ins.duplicateRefs.includes(p.reference_number); return <tr key={p.id} className="hover:bg-muted/50 transition-colors"><td className="font-medium whitespace-nowrap">{p.payment_date}</td><td className="text-sm whitespace-nowrap">{p.claim_month ? `${monthNames[p.claim_month]} ${p.claim_year}` : "—"}</td><td className="font-semibold text-success whitespace-nowrap">GH¢ {Number(p.amount_paid).toLocaleString()}</td><td><Badge variant="secondary">{p.payment_method || "—"}</Badge></td><td className="text-muted-foreground font-mono text-xs whitespace-nowrap">{p.reference_number || "—"}</td><td>{isDup ? <Badge variant="outline" className="bg-warning/10 text-warning border-warning/20">Duplicate</Badge> : <span className="text-muted-foreground text-xs">—</span>}</td></tr>; })}</tbody></table></div>
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-6 min-w-0">
      <div className="page-header flex flex-col gap-3 lg:flex-row lg:items-start lg:justify-between">
        <div className="min-w-0"><h1 className="page-title">Payment Tracking</h1><p className="page-description">Monitor payments received from insurance companies. WHT shown here is advice or estimate information; only verified certificate-backed credits reduce official outstanding balances.</p></div>
        {canWritePayments ? <div className="page-actions grid grid-cols-2 sm:flex sm:flex-wrap"><Button variant="outline" onClick={() => setImportOpen(true)} className="gap-2 min-h-10"><Upload className="w-4 h-4" />Import</Button><Button onClick={() => setAddDialogOpen(true)} className="gap-2 min-h-10"><Plus className="w-4 h-4" />Record Payment</Button></div> : <Badge variant="secondary">READ ONLY</Badge>}
      </div>
      {!databaseCapabilities.withholdingTaxCertificateReceipts && <div role="status" className="rounded-md border border-warning/30 bg-warning/5 p-3 text-sm text-warning">Official outstanding balances are unavailable until the certificate-backed receivables source is released and verified. Advice and provisional WHT remain informational and do not reduce receivables.</div>}
      {certificateOutstandingError && <div role="alert" className="rounded-md border border-destructive/30 bg-destructive/5 p-3 text-sm text-destructive">The certificate-backed outstanding source could not be read. Balances are withheld rather than inferred.</div>}
      <FilterBar filters={filters} onChange={setFilters} showCompany />
      <div className="grid grid-cols-2 md:grid-cols-4 gap-3 sm:gap-4 min-w-0">
        <div className="stat-card min-w-0 text-center"><p className="text-sm text-muted-foreground">Net Cash Received</p><p className="text-base sm:text-2xl font-bold font-heading text-success mt-1 break-words">GH¢ {grandPaid.toLocaleString()}</p></div>
        <div className="stat-card min-w-0 text-center"><p className="text-sm text-muted-foreground">Net Claims</p><p className="text-base sm:text-2xl font-bold font-heading mt-1 break-words">GH¢ {grandNet.toLocaleString()}</p></div>
        <div className="stat-card min-w-0 text-center"><p className="text-sm text-muted-foreground">WHT (advice/estimate)</p><p className="text-base sm:text-2xl font-bold font-heading text-warning mt-1 break-words">GH¢ {grandTax.toLocaleString()}</p></div>
        <div className="stat-card min-w-0 text-center"><p className="text-sm text-muted-foreground">Outstanding</p><p className="text-base sm:text-2xl font-bold font-heading text-destructive mt-1 break-words">GH¢ {formatOutstanding(grandOutstanding)}</p></div>
      </div>
      <div className="stat-card min-w-0">
        {isLoading ? <div className="space-y-3">{[1, 2, 3].map(i => <Skeleton key={i} className="h-12 w-full" />)}</div> : <div className="table-scroll"><table className="data-table min-w-[900px]"><thead><tr><SortableHeader label="Insurance Company" sortKey="company_name" currentSort={sort} onSort={handleSort} /><SortableHeader label="Payments" sortKey="paymentCount" currentSort={sort} onSort={handleSort} /><SortableHeader label="Net Cash Received" sortKey="totalPaid" currentSort={sort} onSort={handleSort} /><SortableHeader label="Net Claims" sortKey="netClaim" currentSort={sort} onSort={handleSort} /><SortableHeader label="WHT (advice/estimate)" sortKey="totalTax" currentSort={sort} onSort={handleSort} /><SortableHeader label="Outstanding" sortKey="outstanding" currentSort={sort} onSort={handleSort} /><th>Reconciliation</th></tr></thead><tbody>{sorted.map((a: any) => <tr key={a.id} className="hover:bg-muted/50 transition-colors cursor-pointer" onClick={() => setDetailInsurer(a.id)}><td className="font-medium"><div className="flex items-center gap-2 min-w-0"><span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ backgroundColor: a.color || "#3b82f6" }} /><span className="text-primary hover:underline whitespace-nowrap">{a.company_name}</span></div></td><td>{a.paymentCount}</td><td className="text-success font-semibold whitespace-nowrap">{a.totalPaid.toLocaleString()}</td><td className="whitespace-nowrap">{a.netClaim.toLocaleString()}</td><td className="text-warning whitespace-nowrap">{a.totalTax.toLocaleString()}</td><td className="text-destructive font-medium whitespace-nowrap">{formatOutstanding(a.outstanding)}</td><td className="text-xs">{a.duplicateRefs.length > 0 ? <Badge variant="outline" className="bg-warning/10 text-warning border-warning/20">Duplicate Refs</Badge> : a.outstanding === null ? <Badge variant="outline">Balance Unverified</Badge> : a.outstanding > 0.01 ? <Badge variant="outline" className="bg-destructive/10 text-destructive border-destructive/20">Outstanding</Badge> : <Badge variant="outline" className="bg-success/10 text-success border-success/20">Balanced</Badge>}</td></tr>)}{sorted.length === 0 && <tr><td colSpan={7} className="text-center text-muted-foreground py-8">No payments recorded.</td></tr>}</tbody>{sorted.length > 0 && <tfoot><tr className="font-bold bg-muted/30"><td>Grand Total</td><td>{aggregated.reduce((s: number, a: any) => s + a.paymentCount, 0)}</td><td className="text-success">{grandPaid.toLocaleString()}</td><td>{grandNet.toLocaleString()}</td><td className="text-warning">{grandTax.toLocaleString()}</td><td className="text-destructive">{formatOutstanding(grandOutstanding)}</td><td></td></tr></tfoot>}</table></div>}
      </div>
      {canWritePayments && <EntityDialog open={addDialogOpen} onOpenChange={setAddDialogOpen} title="Record Payment"><form onSubmit={handleSubmit} className="space-y-4"><div><Label>Insurance Company *</Label><select className="mt-1 w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={form.insurance_company_id} onChange={(e) => setForm({ ...form, insurance_company_id: e.target.value })} required><option value="">Select insurer...</option>{(insurers || []).filter((i: any) => i.is_active !== false).map((i: any) => <option key={i.id} value={i.id}>{i.company_name}</option>)}</select></div><div className="grid grid-cols-1 sm:grid-cols-2 gap-3"><div><Label>Claim Month *</Label><select className="mt-1 w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={form.claim_month} onChange={(e) => setForm({ ...form, claim_month: e.target.value })} required><option value="">Select...</option>{monthNames.slice(1).map((m, i) => <option key={i} value={i + 1}>{m}</option>)}</select></div><div><Label>Year *</Label><Input type="number" value={form.claim_year} onChange={(e) => setForm({ ...form, claim_year: e.target.value })} required className="mt-1" /></div></div><div><Label>Amount Paid (GH¢) *</Label><Input value={form.amount_paid} onChange={(e) => setForm({ ...form, amount_paid: e.target.value })} type="number" step="0.01" required className="mt-1" /></div><div><Label>Payment Date *</Label><Input type="date" value={form.payment_date} onChange={(e) => setForm({ ...form, payment_date: e.target.value })} required className="mt-1" /></div><div><Label>Payment Method</Label><select className="mt-1 w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={form.payment_method} onChange={(e) => setForm({ ...form, payment_method: e.target.value })}><option value="Bank Transfer">Bank Transfer</option><option value="Cheque">Cheque</option><option value="Mobile Money">Mobile Money</option><option value="Cash">Cash</option></select></div><div><Label>Reference / Cheque Number</Label><Input value={form.reference_number} onChange={(e) => setForm({ ...form, reference_number: e.target.value })} placeholder="e.g. CHQ-00123" className="mt-1" /></div><Button type="submit" className="w-full" disabled={savingPayment}>{savingPayment ? "Recording..." : "Record Payment"}</Button></form></EntityDialog>}
      {canWritePayments && <BulkImportDialog open={importOpen} onOpenChange={setImportOpen} title="Import Payments" description="Imported payments also create the corresponding cash-to-receivables ledger entries. Withholding tax and outstanding balances remain system-computed." columns={[{ key: "insurance_company_id", label: "Insurance Company", required: true, type: "lookup", options: (insurers || []).map((i: any) => ({ label: i.company_name, value: i.id })) },{ key: "amount_paid", label: "Amount Paid (GH¢)", required: true, type: "number" },{ key: "payment_date", label: "Payment Date", required: true, type: "date" },{ key: "claim_month", label: "Claim Month", required: true, type: "integer", example: 1 },{ key: "claim_year", label: "Claim Year", required: true, type: "integer", example: new Date().getFullYear() },{ key: "payment_method", label: "Payment Method", example: "Bank Transfer" },{ key: "reference_number", label: "Reference / Cheque Number" }]} onImport={async (rows) => { if (!canWritePayments) throw new Error("Payment write permission is required for imports."); const paymentsToInsert = rows.map((row) => ({ insurance_company_id: row.insurance_company_id, amount_paid: Number(row.amount_paid), payment_date: row.payment_date, claim_month: Number(row.claim_month), claim_year: Number(row.claim_year), payment_method: row.payment_method || "Bank Transfer", reference_number: row.reference_number || null })); const { error } = await (supabase.rpc as any)("import_payments_with_ledger", { p_rows: paymentsToInsert }); if (error) throw error; }} />}
    </div>
  );
}
