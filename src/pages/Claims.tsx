import { useState } from "react";
import { Download, Plus, AlertTriangle, Upload } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { useSupabaseQuery } from "@/hooks/useSupabaseQuery";
import { Label } from "@/components/ui/label";
import EntityDialog from "@/components/shared/EntityDialog";
import FilterBar from "@/components/shared/FilterBar";
import SortableHeader, { useSort } from "@/components/shared/SortableHeader";
import { toast } from "@/hooks/use-toast";
import { exportClaimsPDF, exportClaimsExcel } from "@/lib/exportUtils";
import DownloadTemplate from "@/components/shared/DownloadTemplate";
import type { ImportColumn } from "@/lib/importUtils";
import { buildMonthlyClaimSubmissionArgs, buildClaimRejectionSubmissionArgs } from "@/modules/claims/monthlyClaimSubmission";
import { useMonthlyClaimSubmission } from "@/modules/claims/useMonthlyClaimSubmission";
import { useClaimRejectionSubmission } from "@/modules/claims/useClaimRejectionSubmission";
import { getStoredFacilityId } from "@/features/preauth/services/preauthFacility.service";
import { databaseCapabilities } from "@/config/databaseCapabilities";
import { createIdempotencyKey } from "@/lib/idempotencyKey";

const monthNames = ["", "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];

export default function Claims() {
  const { data: claims, isLoading: claimsLoading } = useSupabaseQuery("claims");
  const { data: insurers, isLoading: insurersLoading } = useSupabaseQuery("insurance_companies");
  const { data: payments } = useSupabaseQuery("payments");
  const { data: withholdingTax } = useSupabaseQuery("withholding_tax");
  const { data: outstandingRows, error: outstandingError } = useSupabaseQuery("claims_outstanding_periods", { enabled: databaseCapabilities.withholdingTaxCertificateReceipts, missingSchemaBehavior: "error" });
  const submitMonthlyClaim = useMonthlyClaimSubmission();
  const submitClaimRejection = useClaimRejectionSubmission();
  const [search, setSearch] = useState("");
  const [filters, setFilters] = useState<any>({});
  const [addDialogOpen, setAddDialogOpen] = useState(false);
  const [rejectDialogOpen, setRejectDialogOpen] = useState(false);
  const [detailInsurer, setDetailInsurer] = useState<any>(null);
  const [form, setForm] = useState({ insurance_company_id: "", claim_amount: "", claim_month: "", claim_year: String(new Date().getFullYear()) });
  const [monthlySubmissionKey, setMonthlySubmissionKey] = useState(() => createIdempotencyKey());
  const [rejectForm, setRejectForm] = useState({ insurance_company_id: "", rejected_amount: "", claim_month: "", claim_year: String(new Date().getFullYear()) });
  const [denialMeta, setDenialMeta] = useState({ denial_category: "", denial_reason: "", root_cause: "", denial_notes: "" });

  const isLoading = claimsLoading || insurersLoading;
  const settlementUnavailable = !databaseCapabilities.withholdingTaxCertificateReceipts || Boolean(outstandingError);
  const formatSettlementNumber = (value: number) => settlementUnavailable ? "—" : Number(value).toLocaleString();
  const formatSettlementCurrency = (value: number) => settlementUnavailable ? "—" : `GH¢ ${formatSettlementNumber(Number(value))}`;

  const claimImportColumns: ImportColumn[] = [
    { key: "insurance_company_id", label: "Insurance Company", required: true, type: "lookup", options: (insurers || []).map((i: any) => ({ label: i.company_name, value: i.id })), hint: "Must match a registered insurance company name" },
    { key: "claim_amount", label: "Claim Amount", required: true, type: "number" },
    { key: "claim_month", label: "Claim Month", required: true, type: "integer", example: 1, hint: "1-12 or month name" },
    { key: "claim_year", label: "Claim Year", required: true, type: "integer", example: new Date().getFullYear() },
    { key: "submission_date", label: "Submission Date", type: "date", hint: "Defaults to the first day of the claim month" },
    { key: "status", label: "Status", type: "text", example: "submitted", hint: "submitted, approved, paid, rejected, partial" },
  ];

  const authoritativeRows = (outstandingRows || []).filter((row: any) => (!filters.company || row.insurance_company_id === filters.company) && (!filters.year || Number(row.period_year) === Number(filters.year)) && (!filters.month || Number(row.period_month) === Number(filters.month)));
  const aggregated = (insurers || []).map((ins: any) => {
    const insClaims = (claims || []).filter((c: any) => c.insurance_company_id === ins.id);
    const rows = authoritativeRows.filter((r: any) => r.insurance_company_id === ins.id);
    const totalSubmitted = rows.reduce((s: number, r: any) => s + Number(r.submitted_amount || 0), 0);
    const totalRejected = rows.reduce((s: number, r: any) => s + Number(r.rejected_amount || 0), 0);
    const netClaim = rows.reduce((s: number, r: any) => s + Number(r.net_claim_amount || 0), 0);
    const totalPaid = rows.reduce((s: number, r: any) => s + Number(r.paid_amount || 0), 0);
    const totalTax = rows.reduce((s: number, r: any) => s + Number(r.withholding_tax_amount || 0), 0);
    const outstanding = rows.reduce((s: number, r: any) => s + Number(r.outstanding_amount || 0), 0);
    let paymentStatus = settlementUnavailable ? "Unavailable" : "Good";
    let paymentStatusColor = settlementUnavailable ? "bg-muted text-muted-foreground border-border" : "bg-success/10 text-success border-success/20";
    if (!settlementUnavailable && outstanding > netClaim * 0.5) { paymentStatus = "Defaulting"; paymentStatusColor = "bg-destructive/10 text-destructive border-destructive/20"; }
    else if (!settlementUnavailable && outstanding > netClaim * 0.2) { paymentStatus = "Slow"; paymentStatusColor = "bg-warning/10 text-warning border-warning/20"; }
    return { ...ins, totalSubmitted, totalPaid, totalTax, totalRejected, netClaim, outstanding, claimCount: insClaims.length, paymentStatus, paymentStatusColor, claims: insClaims, payments: (payments || []).filter((p: any) => p.insurance_company_id === ins.id), taxRecords: (withholdingTax || []).filter((t: any) => t.insurance_company_id === ins.id), settlementRows: rows };
  }).filter((a: any) => a.claimCount > 0 || search === "");
  let filteredAggregated = aggregated.filter((a: any) => a.company_name?.toLowerCase().includes(search.toLowerCase()));
  if (filters.company) filteredAggregated = filteredAggregated.filter((a: any) => a.id === filters.company);
  const { sorted: sortedAggregated, sort, handleSort } = useSort(filteredAggregated, "totalSubmitted");
  const grandTotalSubmitted = authoritativeRows.reduce((s: number, r: any) => s + Number(r.submitted_amount || 0), 0);
  const grandTotalPaid = authoritativeRows.reduce((s: number, r: any) => s + Number(r.paid_amount || 0), 0);
  const grandTotalTax = authoritativeRows.reduce((s: number, r: any) => s + Number(r.withholding_tax_amount || 0), 0);
  const grandRejected = authoritativeRows.reduce((s: number, r: any) => s + Number(r.rejected_amount || 0), 0);
  const grandNetClaim = authoritativeRows.reduce((s: number, r: any) => s + Number(r.net_claim_amount || 0), 0);
  const grandOutstanding = authoritativeRows.reduce((s: number, r: any) => s + Number(r.outstanding_amount || 0), 0);

  const handleSubmitClaim = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const args = buildMonthlyClaimSubmissionArgs(form, getStoredFacilityId(), monthlySubmissionKey);
      const result = await submitMonthlyClaim.mutateAsync(args);
      toast({
        title: "Claim submitted",
        description: `WHT of GH¢ ${Number(result.tax_amount).toLocaleString()} auto-calculated at ${Number(result.tax_rate)}%`,
      });
      setAddDialogOpen(false);
      setForm({ insurance_company_id: "", claim_amount: "", claim_month: "", claim_year: String(new Date().getFullYear()) });
      setMonthlySubmissionKey(createIdempotencyKey());
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : "The monthly claim could not be submitted.";
      toast({ title: "Error", description: message, variant: "destructive" });
    }
  };
  const handleSubmitRejection = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const args = buildClaimRejectionSubmissionArgs({ ...rejectForm, ...denialMeta }, getStoredFacilityId());
      const result = await submitClaimRejection.mutateAsync(args);
      toast({
        title: "Rejection recorded",
        description: `Rejected amount of GH¢ ${Number(result.rejected_amount ?? args.p_rejected_amount).toLocaleString()} recorded separately. The original provisional WHT estimate is unchanged; actual WHT will be recorded from payment advice.`,
      });
      setRejectDialogOpen(false);
      setRejectForm({ insurance_company_id: "", rejected_amount: "", claim_month: "", claim_year: String(new Date().getFullYear()) });
      setDenialMeta({ denial_category: "", denial_reason: "", root_cause: "", denial_notes: "" });
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : "The claim rejection could not be recorded.";
      toast({ title: "Error", description: message, variant: "destructive" });
    }
  };

  if (detailInsurer) {
    const ins = aggregated.find((a: any) => a.id === detailInsurer); if (!ins) { setDetailInsurer(null); return null; }
    const monthlyRows = [...ins.settlementRows].sort((a: any, b: any) => Number(b.period_year) - Number(a.period_year) || Number(b.period_month) - Number(a.period_month));
    return <div className="space-y-6 min-w-0">
      <div className="page-header flex flex-col gap-3 lg:flex-row lg:items-start lg:justify-between"><div className="flex min-w-0 items-start gap-3"><Button variant="ghost" size="sm" className="self-start shrink-0 min-h-10" onClick={() => setDetailInsurer(null)}>← Back</Button><div className="min-w-0"><h1 className="page-title flex min-w-0 items-center gap-2"><span className="w-3 h-3 rounded-full shrink-0" style={{ backgroundColor: ins.color || "#3b82f6" }} /><span className="min-w-0 break-words">{ins.company_name}</span></h1><p className="page-description">Claims profile &amp; account details</p></div></div></div>
      <div className="grid grid-cols-2 md:grid-cols-6 gap-3 min-w-0">{[[ins.totalSubmitted,"Submitted",""],[ins.totalRejected,"Rejected","text-destructive"],[ins.netClaim,"Net Claim",""],[ins.totalPaid,"Paid","text-success"],[ins.totalTax,"WHT","text-warning"],[ins.outstanding,"Outstanding","text-destructive"]].map(([value,label,color]) => <div key={label as string} className="stat-card text-center min-w-0"><p className={`text-base sm:text-xl font-bold font-heading break-words leading-tight ${color}`}>{formatSettlementCurrency(Number(value))}</p><p className="text-xs text-muted-foreground mt-1">{label}</p></div>)}</div>
      <div className="stat-card min-w-0"><h3 className="font-heading font-semibold mb-4">Monthly Claims Breakdown</h3><div className="table-scroll"><table className="data-table"><thead><tr><th>Period</th><th>Submitted</th><th>Rejected</th><th>Net Claim</th><th>WHT</th><th>Paid</th><th>Outstanding</th><th>Status</th></tr></thead><tbody>{monthlyRows.map((m: any) => <tr key={`${m.period_year}-${m.period_month}`} className="hover:bg-muted/50 transition-colors"><td className="font-medium whitespace-nowrap">{monthNames[Number(m.period_month)] || "—"} {m.period_year}</td><td className="whitespace-nowrap">{formatSettlementCurrency(Number(m.submitted_amount || 0))}</td><td className="text-destructive whitespace-nowrap">{formatSettlementCurrency(Number(m.rejected_amount || 0))}</td><td className="font-medium whitespace-nowrap">{formatSettlementCurrency(Number(m.net_claim_amount || 0))}</td><td className="text-warning whitespace-nowrap">{formatSettlementCurrency(Number(m.withholding_tax_amount || 0))}</td><td className="text-success whitespace-nowrap">{formatSettlementCurrency(Number(m.paid_amount || 0))}</td><td className="font-semibold text-destructive whitespace-nowrap">{formatSettlementCurrency(Number(m.outstanding_amount || 0))}</td><td><Badge variant="outline" className={m.outstanding_status === "actual" ? "bg-success/10 text-success border-success/20" : "bg-warning/10 text-warning border-warning/20"}>{m.outstanding_status === "actual" ? "Actual" : "Provisional"}</Badge></td></tr>)}{monthlyRows.length === 0 && <tr><td colSpan={8} className="text-center text-muted-foreground py-6">{settlementUnavailable ? "Settlement data is unavailable; this is not a zero balance." : "No settlement data for this selection."}</td></tr>}</tbody></table></div></div>
      <div className="stat-card min-w-0"><h3 className="font-heading font-semibold mb-2">Contact Information</h3><div className="grid gap-3 sm:grid-cols-2 text-sm"><div className="min-w-0"><span className="text-muted-foreground">Email:</span> <span className="break-all">{ins.email || "—"}</span></div><div className="min-w-0"><span className="text-muted-foreground">Phone:</span> <span className="break-words">{ins.phone || "—"}</span></div><div className="min-w-0 sm:col-span-2"><span className="text-muted-foreground">Address:</span> <span className="break-words">{ins.address || "—"}</span></div><div className="min-w-0"><span className="text-muted-foreground">Contact:</span> <span className="break-words">{ins.contact_person || "—"}</span></div></div></div>
    </div>;
  }

  return <div className="space-y-6 min-w-0">
    <div className="page-header flex flex-col gap-4 lg:flex-row lg:items-start lg:justify-between"><div className="min-w-0"><h1 className="page-title">Claims Management</h1><p className="page-description">Settlement receivables are reduced by cash received and WHT certificates received; provisional and advice-only WHT do not reduce the balance.</p></div><div className="page-actions grid grid-cols-2 sm:flex sm:flex-wrap lg:justify-end">{<DownloadTemplate columns={claimImportColumns} fileName="claims-import-template" />}<Button variant="outline" disabled title="Historical import will be re-enabled after atomic financial import is implemented." className="gap-2 min-h-10"><Upload className="w-4 h-4" />Historical Import Paused</Button><Button variant="destructive" onClick={() => setRejectDialogOpen(true)} className="gap-2 min-h-10"><AlertTriangle className="w-4 h-4" />Submit Rejection</Button><Button onClick={() => setAddDialogOpen(true)} className="gap-2 min-h-10"><Plus className="w-4 h-4" />Submit Claim</Button><Button variant="outline" className="gap-2 min-h-10" disabled={settlementUnavailable} title={settlementUnavailable ? "Settlement totals are unavailable; export is disabled to avoid presenting incomplete figures." : undefined} onClick={() => exportClaimsPDF(filteredAggregated, { grandTotalSubmitted, grandTotalPaid, grandTotalTax, grandOutstanding, grandRejected })}><Download className="w-4 h-4" />PDF</Button><Button variant="outline" className="gap-2 min-h-10" disabled={settlementUnavailable} title={settlementUnavailable ? "Settlement totals are unavailable; export is disabled to avoid presenting incomplete figures." : undefined} onClick={() => exportClaimsExcel(filteredAggregated, { grandTotalSubmitted, grandTotalPaid, grandTotalTax, grandOutstanding, grandRejected })}><Download className="w-4 h-4" />Excel</Button></div></div>
    {settlementUnavailable && <div role="alert" className="rounded-md border border-destructive/30 bg-destructive/5 p-4 text-sm text-destructive"><p className="font-semibold">Claims settlement totals are unavailable</p><p>{!databaseCapabilities.withholdingTaxCertificateReceipts ? "Certificate-backed outstanding balances have not passed the production release gate." : outstandingError instanceof Error ? outstandingError.message : "The claims outstanding summary data source is unavailable."}</p><p className="mt-1 text-muted-foreground">The financial summary below may be incomplete. Do not interpret missing settlement data as zero outstanding.</p></div>}
    <div className="min-w-0"><FilterBar filters={filters} onChange={setFilters} showCompany /></div>
    <div className="grid grid-cols-2 md:grid-cols-6 gap-3 min-w-0">{[[grandTotalSubmitted,"Submitted",""],[grandRejected,"Rejected","text-destructive"],[grandNetClaim,"Net Claim",""],[grandTotalPaid,"Paid","text-success"],[grandTotalTax,"WHT","text-warning"],[grandOutstanding,"Outstanding","text-destructive"]].map(([value,label,color]) => <div key={label as string} className="stat-card text-center min-w-0"><p className={`text-base sm:text-xl font-bold font-heading break-words leading-tight ${color}`}>{formatSettlementCurrency(Number(value))}</p><p className="text-xs text-muted-foreground mt-1">{label}</p></div>)}</div>
    <div className="stat-card min-w-0">{isLoading ? <div className="space-y-3">{[1,2,3].map(i => <Skeleton key={i} className="h-14 w-full" />)}</div> : <div className="table-scroll"><table className="data-table"><thead><tr><SortableHeader label="Insurance Company" sortKey="company_name" currentSort={sort} onSort={handleSort} /><SortableHeader label="Claims" sortKey="claimCount" currentSort={sort} onSort={handleSort} /><SortableHeader label="Submitted" sortKey="totalSubmitted" currentSort={sort} onSort={handleSort} /><SortableHeader label="Rejected" sortKey="totalRejected" currentSort={sort} onSort={handleSort} /><SortableHeader label="Net Claim" sortKey="netClaim" currentSort={sort} onSort={handleSort} /><SortableHeader label="Paid" sortKey="totalPaid" currentSort={sort} onSort={handleSort} /><SortableHeader label="WHT" sortKey="totalTax" currentSort={sort} onSort={handleSort} /><SortableHeader label="Outstanding" sortKey="outstanding" currentSort={sort} onSort={handleSort} /><th>Status</th></tr></thead><tbody>{sortedAggregated.map((a: any) => <tr key={a.id} className="hover:bg-muted/50 transition-colors cursor-pointer" onClick={() => setDetailInsurer(a.id)}><td className="font-medium"><div className="flex items-center gap-2 min-w-0"><span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ backgroundColor: a.color || "#3b82f6" }} /><span className="text-primary hover:underline break-words">{a.company_name}</span></div></td><td className="font-semibold">{a.claimCount}</td><td>{formatSettlementNumber(a.totalSubmitted)}</td><td className="text-destructive">{formatSettlementNumber(a.totalRejected)}</td><td className="font-medium">{formatSettlementNumber(a.netClaim)}</td><td className="text-success font-medium">{formatSettlementNumber(a.totalPaid)}</td><td className="text-warning font-medium">{formatSettlementNumber(a.totalTax)}</td><td className="text-destructive font-medium">{formatSettlementNumber(a.outstanding)}</td><td><Badge variant="outline" className={a.paymentStatusColor}>{a.paymentStatus}</Badge></td></tr>)}{sortedAggregated.length === 0 && <tr><td colSpan={9} className="text-center text-muted-foreground py-8">No claims data.</td></tr>}</tbody>{sortedAggregated.length > 0 && <tfoot><tr className="font-bold bg-muted/30"><td>Grand Total</td><td>{aggregated.reduce((s: number, a: any) => s + a.claimCount, 0)}</td><td>{formatSettlementNumber(grandTotalSubmitted)}</td><td className="text-destructive">{formatSettlementNumber(grandRejected)}</td><td>{formatSettlementNumber(grandNetClaim)}</td><td className="text-success">{formatSettlementNumber(grandTotalPaid)}</td><td className="text-warning">{formatSettlementNumber(grandTotalTax)}</td><td className="text-destructive">{formatSettlementNumber(grandOutstanding)}</td><td></td></tr></tfoot>}</table></div>}</div>
    <EntityDialog open={addDialogOpen} onOpenChange={setAddDialogOpen} title="Submit Monthly Claim"><form onSubmit={handleSubmitClaim} className="space-y-4"><div><Label>Insurance Company *</Label><select className="mt-1 w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={form.insurance_company_id} onChange={(e) => setForm({ ...form, insurance_company_id: e.target.value })} required><option value="">Select insurer...</option>{(insurers || []).filter((i: any) => i.is_active !== false).map((i: any) => <option key={i.id} value={i.id}>{i.company_name}</option>)}</select></div><div className="grid grid-cols-1 sm:grid-cols-2 gap-3"><div><Label>Month *</Label><select className="mt-1 w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={form.claim_month} onChange={(e) => setForm({ ...form, claim_month: e.target.value })} required><option value="">Select...</option>{monthNames.slice(1).map((m, i) => <option key={i} value={i + 1}>{m}</option>)}</select></div><div><Label>Year *</Label><Input type="number" value={form.claim_year} onChange={(e) => setForm({ ...form, claim_year: e.target.value })} required className="mt-1" /></div></div><div><Label>Claim Amount (GH¢) *</Label><Input type="number" step="0.01" value={form.claim_amount} onChange={(e) => setForm({ ...form, claim_amount: e.target.value })} required className="mt-1" /></div>{form.claim_amount && <div className="p-3 bg-muted rounded-lg text-sm space-y-1"><p>Provisional WHT and outstanding amounts will use this facility’s approved rate when the claim is submitted.</p></div>}<Button type="submit" className="w-full" disabled={submitMonthlyClaim.isPending}>{submitMonthlyClaim.isPending ? "Submitting..." : "Submit Claim"}</Button></form></EntityDialog>
    <EntityDialog open={rejectDialogOpen} onOpenChange={setRejectDialogOpen} title="Submit Rejection"><form onSubmit={handleSubmitRejection} className="space-y-4"><div><Label>Insurance Company *</Label><select className="mt-1 w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={rejectForm.insurance_company_id} onChange={(e) => setRejectForm({ ...rejectForm, insurance_company_id: e.target.value })} required><option value="">Select insurer...</option>{(insurers || []).filter((i: any) => i.is_active !== false).map((i: any) => <option key={i.id} value={i.id}>{i.company_name}</option>)}</select></div><div className="grid grid-cols-1 sm:grid-cols-2 gap-3"><div><Label>Month *</Label><select className="mt-1 w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={rejectForm.claim_month} onChange={(e) => setRejectForm({ ...rejectForm, claim_month: e.target.value })} required><option value="">Select...</option>{monthNames.slice(1).map((m, i) => <option key={i} value={i + 1}>{m}</option>)}</select></div><div><Label>Year *</Label><Input type="number" value={rejectForm.claim_year} onChange={(e) => setRejectForm({ ...rejectForm, claim_year: e.target.value })} required className="mt-1" /></div></div><div><Label>Rejected Amount (GH¢) *</Label><Input type="number" step="0.01" value={rejectForm.rejected_amount} onChange={(e) => setRejectForm({ ...rejectForm, rejected_amount: e.target.value })} required className="mt-1" /></div><div className="grid grid-cols-1 sm:grid-cols-2 gap-3"><div><Label>Denial Category</Label><select className="mt-1 w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={denialMeta.denial_category} onChange={(e) => setDenialMeta({ ...denialMeta, denial_category: e.target.value })}><option value="">Select...</option><option value="coding_error">Coding Error</option><option value="missing_authorization">Missing Authorization</option><option value="missing_documentation">Missing Documentation</option><option value="not_covered">Service Not Covered</option><option value="duplicate_claim">Duplicate Claim</option><option value="tariff_dispute">Tariff Dispute</option><option value="eligibility">Eligibility Issue</option><option value="late_submission">Late Submission</option><option value="other">Other</option></select></div><div><Label>Root Cause</Label><select className="mt-1 w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={denialMeta.root_cause} onChange={(e) => setDenialMeta({ ...denialMeta, root_cause: e.target.value })}><option value="">Select...</option><option value="front_office">Front Office</option><option value="clinical">Clinical Documentation</option><option value="coding">Coding Team</option><option value="claims_officer">Claims Officer</option><option value="insurer">Insurer</option><option value="system">System / Process</option></select></div></div><div><Label>Denial Reason / Notes</Label><Input value={denialMeta.denial_reason} onChange={(e) => setDenialMeta({ ...denialMeta, denial_reason: e.target.value })} placeholder="Short reason from insurer" className="mt-1" /></div><Button type="submit" variant="destructive" className="w-full" disabled={submitClaimRejection.isPending}>{submitClaimRejection.isPending ? "Recording..." : "Record Rejection"}</Button></form></EntityDialog>
  </div>;
}
