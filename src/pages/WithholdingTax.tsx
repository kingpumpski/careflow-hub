import { useEffect, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Badge } from "@/components/ui/badge";
import { useSupabaseQuery } from "@/hooks/useSupabaseQuery";
import FilterBar from "@/components/shared/FilterBar";
import { usePermissions } from "@/modules/security/usePermissions";
import { getStoredFacilityId } from "@/features/preauth/services/preauthFacility.service";
import { databaseCapabilities } from "@/config/databaseCapabilities";
import { supabase } from "@/integrations/supabase/client";
import { toast } from "@/hooks/use-toast";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { buildMonthlyWhtRegister, type WhtCertificateReceipt, type WhtRegisterPeriod } from "@/modules/settlements/monthlyWhtRegister";
import { parseConfiguredWhtRate } from "@/modules/settlements/configuredWhtRate";
import { useCareFlowDataMode } from "@/modules/offline/data-mode";

const monthNames = ["", "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
type WhtCertificateReceiptRow = {
  id: string;
  settlement_period_id: string;
  insurance_company_id: string;
  certificate_reference: string;
  certificate_date: string;
  received_date: string;
  tax_amount: number | string;
};
type WhtCertificateCorrectionRow = {
  id: string;
  receipt_id: string;
  correction_amount: number | string;
  correction_reason: string;
  corrected_at: string;
};
type Insurer = { id: string; company_name: string; color?: string; email?: string; phone?: string; address?: string; contact_person?: string };
type TaxFilters = { company?: string; month?: string; year?: string };
type Setting = { key: string; value?: string | null };
type LegacyWhtRow = {
  id: string;
  insurance_company_id: string;
  month: number;
  year: number;
  claim_total: number | null;
  tax_rate: number | null;
  tax_amount: number | null;
  is_actual: boolean | null;
  created_at?: string;
};
type SettlementAdviceRow = {
  id: string;
  insurance_company_id: string;
  period_start: string;
  period_end: string;
  total_claims_submitted: number | null;
  approved_gross_amount: number | null;
  rejection_amount: number | null;
  payment_received: number | null;
  actual_withholding_tax: number | null;
  payment_advice_reference: string | null;
  settlement_status: string;
  period_type?: string;
};

export default function WithholdingTax() {
  const { can, loading: permissionsLoading } = usePermissions();
  const dataMode = useCareFlowDataMode();
  const queryClient = useQueryClient();
  const canReadWHT = can("payments.read") || can("claims.settlement.read") || can("ledger.read") || can("reports.read");
  const facilityId = getStoredFacilityId();
  const { data: configuredRate, error: configuredRateError } = useQuery({
    queryKey: ["configured-facility-wht-rate", facilityId],
    enabled: Boolean(facilityId) && canReadWHT && !permissionsLoading && dataMode === "supabase",
    queryFn: async () => {
      const rateRpc = supabase as unknown as { rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{ data: unknown; error: { code?: string; message: string } | null }> };
      const { data, error } = await rateRpc.rpc("get_configured_withholding_tax_rate", { p_facility_id: facilityId });
      if (error) {
        if (error.code === "PGRST202" || error.code === "42883") return null;
        throw error;
      }
      return parseConfiguredWhtRate(data);
    },
    staleTime: 60_000,
    retry: 1,
  });
  const { data: insurers } = useSupabaseQuery("insurance_companies", { enabled: canReadWHT && !permissionsLoading });
  const { data: settings } = useSupabaseQuery("system_settings", { enabled: can("settings.manage") && !permissionsLoading });
  const { data: settlementPeriods } = useSupabaseQuery("claims_settlement_periods", { enabled: canReadWHT && !permissionsLoading });
  // Read existing WHT entries independently of the newer settlement/certificate
  // register so historical provisional rows remain visible before that release.
  const { data: legacyWithholdingTax, error: legacyWithholdingTaxError, isLoading: legacyWhtLoading } = useSupabaseQuery("withholding_tax", { enabled: canReadWHT && !permissionsLoading });
  const canReadTaxReceipts = can("payments.read") || can("ledger.read");
  const receiptFeatureEnabled = databaseCapabilities.withholdingTaxCertificateReceipts;
  useEffect(() => {
    if (dataMode !== "supabase" || permissionsLoading || !canReadWHT) return;
    const channel = supabase.channel("withholding-tax-live-updates");
    channel.on("postgres_changes", { event: "*", schema: "public", table: "system_settings" }, () => {
      void queryClient.invalidateQueries({ queryKey: ["system_settings"] });
      void queryClient.invalidateQueries({ queryKey: ["configured-facility-wht-rate"] });
    });
    if (receiptFeatureEnabled && canReadTaxReceipts) {
      channel.on("postgres_changes", { event: "*", schema: "public", table: "withholding_tax_receipts" }, () => {
        void queryClient.invalidateQueries({ queryKey: ["withholding-tax-receipts"] });
        void queryClient.invalidateQueries({ queryKey: ["withholding-tax-receipt-corrections"] });
        void queryClient.invalidateQueries({ queryKey: ["claims_outstanding_periods"] });
        void queryClient.invalidateQueries({ queryKey: ["payments"] });
        void queryClient.invalidateQueries({ queryKey: ["ledger_entries"] });
      });
    }
    channel.subscribe();
    return () => { void supabase.removeChannel(channel); };
  }, [canReadTaxReceipts, canReadWHT, dataMode, permissionsLoading, queryClient, receiptFeatureEnabled]);
  const { data: taxReceipts, error: taxReceiptsError } = useQuery({
    queryKey: ["withholding-tax-receipts"],
    enabled: receiptFeatureEnabled && canReadTaxReceipts && !permissionsLoading && dataMode === "supabase",
    queryFn: async () => {
      const receiptReader = supabase as unknown as {
        from: (table: string) => {
          select: (columns: string) => {
            order: (column: string, options: { ascending: boolean }) => PromiseLike<{ data: WhtCertificateReceiptRow[] | null; error: { message: string; code?: string; details?: string; hint?: string } | null }>;
          };
        };
      };
      const { data, error } = await receiptReader.from("withholding_tax_receipts").select("*").order("received_date", { ascending: false });
      if (error) throw error;
      return data || [];
    },
    staleTime: 30_000,
    retry: 1,
  });
  const { data: taxReceiptCorrections, error: taxReceiptCorrectionsError } = useQuery({
    queryKey: ["withholding-tax-receipt-corrections"],
    enabled: receiptFeatureEnabled && canReadTaxReceipts && !permissionsLoading && dataMode === "supabase",
    queryFn: async () => {
      const correctionReader = supabase as unknown as {
        from: (table: string) => {
          select: (columns: string) => {
            order: (column: string, options: { ascending: boolean }) => PromiseLike<{ data: WhtCertificateCorrectionRow[] | null; error: { message: string; code?: string; details?: string; hint?: string } | null }>;
          };
        };
      };
      const { data, error } = await correctionReader.from("withholding_tax_receipt_corrections").select("*").order("corrected_at", { ascending: false });
      if (error) throw error;
      return data || [];
    },
    staleTime: 30_000,
    retry: 1,
  });
  const [filters, setFilters] = useState<TaxFilters>({});
  const [receiptDialogOpen, setReceiptDialogOpen] = useState(false);
  const [savingReceipt, setSavingReceipt] = useState(false);
  const [receiptForm, setReceiptForm] = useState({ settlementPeriodId: "", certificateReference: "", certificateDate: "", receivedDate: "", taxAmount: "", notes: "" });
  const [correctionReceipt, setCorrectionReceipt] = useState<WhtCertificateReceiptRow | null>(null);
  const [correctionReason, setCorrectionReason] = useState("");
  const [savingCorrection, setSavingCorrection] = useState(false);
  const canWriteReceipts = can("payments.write") || can("ledger.write");
  const configuredRateValue = ((settings || []) as unknown as Setting[]).find((s) => s.key === "withholding_tax_rate")?.value;
  const parsedCurrentRate = configuredRateValue == null || String(configuredRateValue).trim() === "" ? null : Number(configuredRateValue);
  const fallbackCurrentRate = parsedCurrentRate !== null && Number.isFinite(parsedCurrentRate) && parsedCurrentRate >= 0 && parsedCurrentRate <= 100 ? parsedCurrentRate : null;
  const currentRate = configuredRate ?? fallbackCurrentRate;
  const currentRateLabel = currentRate !== null
    ? `${currentRate}%`
    : configuredRateError
    ? "Unavailable — rate could not be verified"
    : can("settings.manage") ? "Not configured" : "Not available to your role";

  const insurerRows = (insurers || []) as unknown as Insurer[];
  const legacyWhtRows = ((legacyWithholdingTax || []) as unknown as LegacyWhtRow[]).filter((row) =>
    (!filters.company || row.insurance_company_id === filters.company)
      && (!filters.month || Number(row.month) === Number(filters.month))
      && (!filters.year || Number(row.year) === Number(filters.year))
  );
  const legacyWhtTotal = legacyWhtRows.reduce((sum, row) => sum + Number(row.tax_amount || 0), 0);
  const correctedReceiptIds = new Set((taxReceiptCorrections || []).map((correction) => correction.receipt_id));
  const activeTaxReceipts = (taxReceipts || []).filter((receipt) => !correctedReceiptIds.has(receipt.id));
  const monthlyWhtRegisterRows = buildMonthlyWhtRegister(
    (settlementPeriods || []) as unknown as WhtRegisterPeriod[],
    activeTaxReceipts as unknown as WhtCertificateReceipt[],
  ).filter((row) =>
    (!filters.company || row.insuranceCompanyId === filters.company)
      && (!filters.month || row.month === Number(filters.month))
      && (!filters.year || row.year === Number(filters.year))
  );
  const confirmedAdviceWht = monthlyWhtRegisterRows.reduce((sum, row) => sum + (row.actual ?? 0), 0);
  const registerClaimsBase = monthlyWhtRegisterRows.reduce((sum, row) => sum + row.submitted, 0);
  const registerWhtTotal = monthlyWhtRegisterRows.reduce((sum, row) => sum + (row.actual ?? row.provisional), 0);
  const registerActualCount = monthlyWhtRegisterRows.filter((row) => row.actual !== null).length;
  const certificateRegisterAvailable = receiptFeatureEnabled && canReadTaxReceipts && !taxReceiptsError && !taxReceiptCorrectionsError;
  const receiptEligiblePeriods = ((settlementPeriods || []) as unknown as SettlementAdviceRow[]).filter((row) =>
    row.period_type === "month"
      && ["payment_advice_received", "reconciled"].includes(row.settlement_status)
      && Number(row.actual_withholding_tax || 0) > 0
  );
  const selectedReceiptPeriod = receiptEligiblePeriods.find((row) => row.id === receiptForm.settlementPeriodId);
  const recordedForSelectedPeriod = activeTaxReceipts.filter((receipt) => receipt.settlement_period_id === receiptForm.settlementPeriodId)
    .reduce((sum: number, receipt) => sum + Number(receipt.tax_amount || 0), 0);
  const remainingCertificateAmount = selectedReceiptPeriod
    ? Math.max(0, Number(selectedReceiptPeriod.actual_withholding_tax || 0) - recordedForSelectedPeriod)
    : 0;

  const saveTaxReceipt = async () => {
    if (!canWriteReceipts) {
      toast({ title: "Permission required", description: "Payment write or ledger write permission is required to record a WHT certificate.", variant: "destructive" });
      return;
    }
    if (!receiptForm.settlementPeriodId || !receiptForm.certificateReference.trim() || !receiptForm.certificateDate || !receiptForm.receivedDate || !receiptForm.taxAmount.trim()) {
      toast({ title: "Complete certificate details", description: "Select a confirmed claims period and enter the certificate reference, certificate date, receipt date and amount.", variant: "destructive" });
      return;
    }
    const amount = Number(receiptForm.taxAmount);
    if (!Number.isFinite(amount) || amount <= 0 || Math.round(amount * 100) !== amount * 100 || amount > remainingCertificateAmount + 0.0001) {
      toast({ title: "Invalid certificate amount", description: `Enter a positive amount not exceeding the remaining confirmed WHT of GH¢ ${remainingCertificateAmount.toLocaleString()}.`, variant: "destructive" });
      return;
    }
    setSavingReceipt(true);
    try {
      const receiptWriter = supabase as unknown as { rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{ error: { message: string; code?: string; details?: string; hint?: string } | null }> };
      const { error } = await receiptWriter.rpc("record_withholding_tax_receipt", {
        p_settlement_period_id: receiptForm.settlementPeriodId,
        p_certificate_reference: receiptForm.certificateReference.trim(),
        p_certificate_date: receiptForm.certificateDate,
        p_received_date: receiptForm.receivedDate,
        p_tax_amount: amount,
        p_notes: receiptForm.notes.trim() || null,
      });
      if (error) throw error;
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ["withholding-tax-receipts"] }),
        queryClient.invalidateQueries({ queryKey: ["ledger_entries"] }),
        queryClient.invalidateQueries({ queryKey: ["company-statement-ledger"] }),
        queryClient.invalidateQueries({ queryKey: ["claims_settlement_periods"] }),
      ]);
      setReceiptForm({ settlementPeriodId: "", certificateReference: "", certificateDate: "", receivedDate: "", taxAmount: "", notes: "" });
      setReceiptDialogOpen(false);
      toast({ title: "WHT certificate recorded", description: "The tax-credit asset and insurer receivable credit have been posted. No cash receipt was recorded." });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message
        : error && typeof error === "object" && "message" in error ? String(error.message)
        : "Please try again.";
      toast({ title: "Unable to record WHT certificate", description: message, variant: "destructive" });
    } finally {
      setSavingReceipt(false);
    }
  };

  const correctTaxReceipt = async () => {
    if (!correctionReceipt || !canWriteReceipts || !correctionReason.trim()) {
      toast({ title: "Correction reason required", description: "Enter the reason for correcting this certificate.", variant: "destructive" });
      return;
    }
    setSavingCorrection(true);
    try {
      const correctionWriter = supabase as unknown as {
        rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{ error: { message: string; code?: string } | null }>;
      };
      const { error } = await correctionWriter.rpc("correct_withholding_tax_receipt", {
        p_receipt_id: correctionReceipt.id,
        p_correction_reason: correctionReason.trim(),
      });
      if (error) throw error;
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ["withholding-tax-receipts"] }),
        queryClient.invalidateQueries({ queryKey: ["withholding-tax-receipt-corrections"] }),
        queryClient.invalidateQueries({ queryKey: ["ledger_entries"] }),
        queryClient.invalidateQueries({ queryKey: ["company-statement-ledger"] }),
        queryClient.invalidateQueries({ queryKey: ["claims_settlement_periods"] }),
        queryClient.invalidateQueries({ queryKey: ["claims_outstanding_periods"] }),
      ]);
      setCorrectionReceipt(null);
      setCorrectionReason("");
      toast({ title: "WHT certificate corrected", description: "The original certificate remains in the audit trail and a compensating journal has restored the insurer receivable." });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message
        : error && typeof error === "object" && "message" in error ? String(error.message)
        : "Please try again.";
      toast({ title: "Unable to correct WHT certificate", description: message, variant: "destructive" });
    } finally {
      setSavingCorrection(false);
    }
  };

  if (permissionsLoading) return <div className="stat-card py-12 text-center text-muted-foreground">Checking withholding tax access…</div>;
  if (!canReadWHT) return <div className="stat-card py-12 text-center"><h1 className="font-semibold">Withholding tax access restricted</h1><p className="mt-1 text-sm text-muted-foreground">You do not have permission to view withholding tax records.</p></div>;



  return (
    <div className="space-y-6">
      <div className="page-header"><h1 className="page-title">Withholding Tax</h1><p className="page-description">Monthly WHT is reconciled by insurer and claim period. The saved rate determines provisional and expected values; actual WHT comes only from insurer advice, and tax credits are recognised only when certificates are recorded.</p></div>
      {configuredRateError && <p role="alert" className="rounded-md border border-destructive/30 bg-destructive/5 p-3 text-sm text-destructive">The configured facility WHT rate could not be verified. The global fallback is intentionally suppressed until the facility rate service is available.</p> }
      <FilterBar filters={filters} onChange={setFilters} showCompany />
      <div className="grid grid-cols-1 md:grid-cols-5 gap-4"><div className="stat-card text-center"><p className="text-sm text-muted-foreground">Current Tax Rate</p><p className="text-2xl font-bold font-heading text-primary mt-1">{currentRateLabel}</p></div><div className="stat-card text-center"><p className="text-sm text-muted-foreground">Actual / Provisional WHT</p><p className="text-2xl font-bold font-heading mt-1">GH¢ {registerWhtTotal.toLocaleString("en-GH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</p><p className="text-xs text-muted-foreground">Actual where advice exists; otherwise provisional</p></div><div className="stat-card text-center"><p className="text-sm text-muted-foreground">Monthly Claims Submitted</p><p className="text-2xl font-bold font-heading mt-1">GH¢ {registerClaimsBase.toLocaleString("en-GH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</p></div><div className="stat-card text-center"><p className="text-sm text-muted-foreground">Advice-confirmed Periods</p><p className="text-2xl font-bold font-heading text-success mt-1">{registerActualCount}/{monthlyWhtRegisterRows.length}</p></div><div className="stat-card text-center"><p className="text-sm text-muted-foreground">Recorded WHT entries</p><p className="text-2xl font-bold font-heading mt-1">{legacyWhtLoading ? "Loading…" : `GH¢ ${legacyWhtTotal.toLocaleString("en-GH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`}</p><p className="text-xs text-muted-foreground">{legacyWhtLoading ? "Reading database records" : `${legacyWhtRows.length} database records`}</p></div></div>
      <section className="stat-card space-y-3">
        <div>
          <h2 className="font-semibold">Recorded withholding-tax entries</h2>
          <p className="text-xs text-muted-foreground">Existing database entries are shown using their saved claim base, tax rate and tax amount. Historical entries are not recalculated or overwritten when the current system rate changes. Provisional and advice-only amounts are informational and do not reduce receivables.</p>
        </div>
        {legacyWhtLoading ? <p className="text-sm text-muted-foreground">Loading existing withholding-tax records…</p> : legacyWithholdingTaxError ? <p role="alert" className="text-sm text-destructive">Existing WHT records could not be loaded: {legacyWithholdingTaxError instanceof Error ? legacyWithholdingTaxError.message : "The WHT source is unavailable."}</p>
          : <div className="overflow-x-auto"><table className="data-table min-w-[900px]">
            <thead><tr><th>Claims period</th><th>Insurer</th><th>Claim base (GH¢)</th><th>Saved rate</th><th>Recorded WHT (GH¢)</th><th>Classification</th><th>Rate check</th></tr></thead>
            <tbody>{legacyWhtRows.map((row) => {
              const savedRate = row.tax_rate == null ? null : Number(row.tax_rate);
              const differs = savedRate !== null && currentRate !== null && Math.abs(savedRate - currentRate) > 0.0001;
              return <tr key={row.id}>
                <td>{monthNames[Number(row.month)] || "—"} {row.year}</td>
                <td>{insurerRows.find((ins) => ins.id === row.insurance_company_id)?.company_name || row.insurance_company_id}</td>
                <td>{Number(row.claim_total || 0).toLocaleString("en-GH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</td>
                <td>{savedRate === null || !Number.isFinite(savedRate) ? "Not recorded" : `${savedRate.toLocaleString("en-GH", { maximumFractionDigits: 4 })}%`}</td>
                <td className="font-semibold">{Number(row.tax_amount || 0).toLocaleString("en-GH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</td>
                <td><Badge variant="outline">{row.is_actual ? "Advice-confirmed actual" : "Provisional estimate"}</Badge></td>
                <td>{savedRate === null ? "Rate unavailable" : differs ? <Badge variant="outline">Differs from current rate</Badge> : <Badge variant="secondary">Matches current rate</Badge>}</td>
              </tr>;
            })}
            {!legacyWhtRows.length && <tr><td colSpan={7} className="py-6 text-center text-muted-foreground">No recorded withholding-tax entries match the selected filters. Total recorded WHT: GH¢ 0.00.</td></tr>}
            </tbody></table></div>}
      </section>

      <section className="stat-card space-y-4">
        <div className="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
          <div><h2 className="font-semibold">Insurer-paid WHT tax certificates</h2><p className="text-xs text-muted-foreground">Record the GRA certificate shared by the insurer. The posting recognises a recoverable tax-credit asset and reduces the insurer receivable; it does not record cash.</p></div>
          {receiptFeatureEnabled && canReadTaxReceipts && canWriteReceipts && <Button onClick={() => setReceiptDialogOpen(true)} disabled={!receiptEligiblePeriods.length}>Record WHT certificate</Button>}
        </div>
        {!receiptFeatureEnabled ? <p className="rounded-md border bg-muted/30 p-3 text-sm text-muted-foreground">Certificate capture is implemented but is not enabled in this environment until its database migration has passed release checks.</p>
          : !canReadTaxReceipts ? <p className="rounded-md border bg-muted/30 p-3 text-sm text-muted-foreground">Payment read or ledger read permission is required to view WHT certificate history.</p>
          : taxReceiptsError || taxReceiptCorrectionsError ? <p role="alert" className="text-sm text-destructive">WHT certificate history or correction status is unavailable: {String((taxReceiptsError || taxReceiptCorrectionsError) instanceof Error ? (taxReceiptsError || taxReceiptCorrectionsError)?.message : "The certificate records could not be read.")}</p>
          : <div className="table-scroll"><table className="data-table min-w-[850px]"><thead><tr><th>Claims period</th><th>Insurance company</th><th>Certificate reference</th><th>Certificate date</th><th>Date received</th><th className="text-right">Tax credit (GH¢)</th><th>Status</th><th>Action</th></tr></thead><tbody>
            {(taxReceipts || []).map((receipt) => {
              const period = receiptEligiblePeriods.find((row) => row.id === receipt.settlement_period_id);
              const correction = (taxReceiptCorrections || []).find((item) => item.receipt_id === receipt.id);
              return <tr key={receipt.id}><td>{period ? `${period.period_start} – ${period.period_end}` : receipt.settlement_period_id}</td><td>{insurerRows.find((ins) => ins.id === receipt.insurance_company_id)?.company_name || receipt.insurance_company_id}</td><td className="font-mono text-xs">{receipt.certificate_reference}</td><td>{receipt.certificate_date}</td><td>{receipt.received_date}</td><td className="text-right font-semibold">{Number(receipt.tax_amount).toLocaleString("en-GH", { minimumFractionDigits: 2 })}</td><td>{correction ? <Badge variant="outline">Corrected</Badge> : <Badge variant="secondary">Active</Badge>}</td><td>{canWriteReceipts && !correction && <Button type="button" size="sm" variant="outline" onClick={() => { setCorrectionReceipt(receipt); setCorrectionReason(""); }}>Correct</Button>}</td></tr>;
            })}
            {!(taxReceipts || []).length && <tr><td colSpan={8} className="py-6 text-center text-muted-foreground">No insurer-paid WHT certificates have been recorded.</td></tr>}
          </tbody></table></div>}
        <Dialog open={receiptDialogOpen} onOpenChange={setReceiptDialogOpen}>
          <DialogContent className="max-w-2xl">
            <DialogHeader><DialogTitle>Record insurer-paid WHT certificate</DialogTitle><DialogDescription>Only confirmed actual WHT from a monthly settlement period can be receipted. Multiple certificates may be recorded until the confirmed amount is fully supported.</DialogDescription></DialogHeader>
            <div className="grid gap-4 md:grid-cols-2">
              <div className="md:col-span-2"><Label>Confirmed claims period</Label><select className="mt-1 h-10 w-full rounded-md border border-input bg-background px-3 text-sm" value={receiptForm.settlementPeriodId} onChange={(e) => {
                const periodId = e.target.value;
                const period = receiptEligiblePeriods.find((row) => row.id === periodId);
                const alreadyRecorded = activeTaxReceipts.filter((receipt) => receipt.settlement_period_id === periodId)
                  .reduce((sum, receipt) => sum + Number(receipt.tax_amount || 0), 0);
                const remaining = period ? Math.max(0, Number(period.actual_withholding_tax || 0) - alreadyRecorded) : 0;
                setReceiptForm((current) => ({ ...current, settlementPeriodId: periodId, taxAmount: remaining > 0 ? remaining.toFixed(2) : "" }));
              }}><option value="">Select period…</option>{receiptEligiblePeriods.map((row) => <option key={row.id} value={row.id}>{row.period_start} – {row.period_end} · {insurerRows.find((ins) => ins.id === row.insurance_company_id)?.company_name || row.insurance_company_id} · WHT GH¢ {Number(row.actual_withholding_tax || 0).toLocaleString()}</option>)}</select></div>
              <div><Label>Certificate reference</Label><Input value={receiptForm.certificateReference} maxLength={160} onChange={(e) => setReceiptForm((current) => ({ ...current, certificateReference: e.target.value }))} /></div>
              <div><Label>Certificate date</Label><Input type="date" value={receiptForm.certificateDate} onChange={(e) => setReceiptForm((current) => ({ ...current, certificateDate: e.target.value }))} /></div>
              <div><Label>Date received from insurer</Label><Input type="date" value={receiptForm.receivedDate} onChange={(e) => setReceiptForm((current) => ({ ...current, receivedDate: e.target.value }))} /></div>
              <div><Label>WHT amount on certificate (GH¢)</Label><Input type="number" min="0.01" step="0.01" max={remainingCertificateAmount} value={receiptForm.taxAmount} onChange={(e) => setReceiptForm((current) => ({ ...current, taxAmount: e.target.value }))} /><p className="mt-1 text-xs text-muted-foreground">Prefilled from the calculated actual WHT remaining for this period. Change it only when the certificate received covers a partial amount.</p></div>
              <div className="md:col-span-2"><Label>Notes (optional)</Label><Input value={receiptForm.notes} maxLength={1000} onChange={(e) => setReceiptForm((current) => ({ ...current, notes: e.target.value }))} /></div>
            </div>
            <div className="rounded-md border bg-muted/30 p-3 text-sm"><div className="flex justify-between gap-2"><span className="text-muted-foreground">Confirmed WHT</span><strong>GH¢ {Number(selectedReceiptPeriod?.actual_withholding_tax || 0).toLocaleString()}</strong></div><div className="mt-1 flex justify-between gap-2"><span className="text-muted-foreground">Previously receipted</span><strong>GH¢ {recordedForSelectedPeriod.toLocaleString()}</strong></div><div className="mt-1 flex justify-between gap-2"><span className="font-medium">Remaining certificate amount</span><strong>GH¢ {remainingCertificateAmount.toLocaleString()}</strong></div></div>
            <DialogFooter><Button type="button" variant="outline" onClick={() => setReceiptDialogOpen(false)}>Cancel</Button><Button type="button" disabled={savingReceipt || !receiptForm.settlementPeriodId} onClick={() => void saveTaxReceipt()}>Record certificate and post</Button></DialogFooter>
          </DialogContent>
        </Dialog>
        <Dialog open={Boolean(correctionReceipt)} onOpenChange={(open) => { if (!open && !savingCorrection) { setCorrectionReceipt(null); setCorrectionReason(""); } }}>
          <DialogContent>
            <DialogHeader>
              <DialogTitle>Correct WHT certificate</DialogTitle>
              <DialogDescription>This performs a full correction only. The original certificate and journal remain unchanged; a compensating journal restores Accounts Receivable. Record any replacement certificate with a new reference.</DialogDescription>
            </DialogHeader>
            {correctionReceipt && <div className="rounded-md border bg-muted/30 p-3 text-sm space-y-1">
              <p><span className="text-muted-foreground">Certificate:</span> {correctionReceipt.certificate_reference}</p>
              <p><span className="text-muted-foreground">Amount:</span> GH¢ {Number(correctionReceipt.tax_amount).toLocaleString("en-GH", { minimumFractionDigits: 2 })}</p>
            </div>}
            <div className="space-y-2">
              <Label htmlFor="wht-correction-reason">Reason for correction *</Label>
              <Input id="wht-correction-reason" value={correctionReason} maxLength={1000} onChange={(event) => setCorrectionReason(event.target.value)} placeholder="Explain why this certificate must be reversed" />
            </div>
            <DialogFooter>
              <Button type="button" variant="outline" disabled={savingCorrection} onClick={() => { setCorrectionReceipt(null); setCorrectionReason(""); }}>Cancel</Button>
              <Button type="button" disabled={savingCorrection || !correctionReason.trim()} onClick={() => void correctTaxReceipt()}>{savingCorrection ? "Correcting…" : "Post correction"}</Button>
            </DialogFooter>
          </DialogContent>
        </Dialog>
      </section>

      <section className="stat-card space-y-3">
        <div><h2 className="font-semibold">Unified monthly WHT register</h2><p className="text-xs text-muted-foreground">Each monthly claim period keeps the submitted-claim estimate, approved-gross comparison, insurer-confirmed actual and certificate-backed tax credit separate. Only certificate receipts reduce the insurer receivable.</p></div>
        <div className="flex flex-wrap items-center justify-between gap-2 text-sm"><span className="text-muted-foreground">Advice-confirmed actual WHT for filtered periods</span><strong className="text-success">GH¢ {confirmedAdviceWht.toLocaleString("en-GH", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</strong></div>
        <div className="overflow-x-auto"><table className="data-table min-w-[1450px]">
          <thead><tr><th>Month</th><th>Insurer</th><th>Submitted</th><th>Saved Rate</th><th>Provisional WHT</th><th>Approved Gross</th><th>Expected WHT</th><th>Actual WHT</th><th>Actual − Expected</th><th>Certified WHT</th><th>Uncertified WHT</th><th>Status</th></tr></thead>
          <tbody>
            {monthlyWhtRegisterRows.map((row) => {
              const insurerName = insurerRows.find((ins) => ins.id === row.insuranceCompanyId)?.company_name || row.insuranceCompanyId;
              const moneyText = (value: number | null) => value == null ? "—" : value.toLocaleString("en-GH", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
              return <tr key={row.id}>
                <td>{monthNames[row.month]} {row.year}<div className="text-xs text-muted-foreground">{row.periodStart} – {row.periodEnd}</div></td>
                <td>{insurerName}</td><td>{moneyText(row.submitted)}</td><td>{row.rate.toLocaleString("en-GH", { maximumFractionDigits: 4 })}%</td>
                <td>{moneyText(row.provisional)}</td><td>{moneyText(row.approvedGross)}</td><td>{moneyText(row.expectedActual)}</td>
                <td className={row.actual == null ? "text-muted-foreground" : "font-semibold text-success"}>{moneyText(row.actual)}</td>
                <td className={row.variance == null ? "text-muted-foreground" : row.variance === 0 ? "" : "font-semibold text-warning"}>{moneyText(row.variance)}</td>
                <td>{certificateRegisterAvailable ? moneyText(row.certified) : "Unavailable"}</td>
                <td>{certificateRegisterAvailable ? moneyText(row.uncertified) : "Unavailable"}{row.certificateExcess > 0 && <div className="text-xs text-destructive">Certificate excess: GH¢ {moneyText(row.certificateExcess)}</div>}</td>
                <td><Badge variant="outline">{String(row.status).replace(/_/g, " ")}</Badge></td>
              </tr>;
            })}
            {!monthlyWhtRegisterRows.length && <tr><td colSpan={12} className="py-6 text-center text-muted-foreground">No monthly settlement periods match the selected filters.</td></tr>}
          </tbody></table></div>
        {taxReceiptsError && <p role="alert" className="text-xs text-destructive">Certificate totals could not be loaded: {taxReceiptsError instanceof Error ? taxReceiptsError.message : "Certificate history is unavailable."}</p>}
        {!receiptFeatureEnabled && <p className="text-xs text-muted-foreground">Certificate-backed totals remain unavailable until the certificate database release is verified and enabled. Provisional and advice-confirmed amounts remain visible independently.</p>}
        {receiptFeatureEnabled && !canReadTaxReceipts && <p className="text-xs text-muted-foreground">Your role can view the settlement register but does not have payment or ledger read access to certificate receipt amounts.</p>}
      </section>

    </div>
  );
}