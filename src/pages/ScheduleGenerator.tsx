import { useMemo, useState } from "react";
import { ClipboardList, FileDown, FileSpreadsheet } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import { useSupabaseQuery } from "@/hooks/useSupabaseQuery";
import { buildLetterheadConfig } from "@/lib/letterhead";
import { buildReportPDFBlob, exportReportExcel } from "@/lib/exportUtils";
import { PdfPreviewDialog } from "@/components/shared/DocumentPreviewDialogs";
import { useDocumentLetterheadSettings } from "@/modules/reports/useDocumentLetterheadSettings";
import { usePermissions } from "@/modules/security/usePermissions";
import { databaseCapabilities } from "@/config/databaseCapabilities";
import { hasCompleteCertificateBackedScheduleSource } from "@/modules/reports/claimsReportCalculations";


const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];

interface Row {
  period: string;
  withholdingTax: number;
  submitted: number;
  rejected: number;
  approvedGross: number;
  paid: number;
  outstanding: number;
  rejectionRate: number;
}
interface ScheduleOutstandingRow {
  insurance_company_id: string;
  period_year: number | string;
  period_month: number | string;
  submitted_amount: number | string | null;
  rejected_amount: number | string | null;
  net_claim_amount: number | string | null;
  approved_gross_amount: number | string | null;
  paid_amount: number | string | null;
  outstanding_amount: number | string | null;
  certified_withholding_tax_amount: number | string | null;
  certificate_entry_count: number | string | null;
}

export default function ScheduleGenerator() {
  const { can } = usePermissions();
  const canReadSchedule = can("claims.read") && can("payments.read");
  const { data: insurers } = useSupabaseQuery("insurance_companies", { enabled: canReadSchedule });
  const { data: outstandingPeriods, error: outstandingPeriodsError } = useSupabaseQuery("claims_outstanding_periods", {
    select: "insurance_company_id,period_year,period_month,submitted_amount,rejected_amount,net_claim_amount,paid_amount,approved_gross_amount,outstanding_amount,certified_withholding_tax_amount,certificate_entry_count",
    enabled: canReadSchedule && databaseCapabilities.withholdingTaxCertificateReceipts,
    missingSchemaBehavior: "error",
  });
  const periodRows = useMemo(() => (outstandingPeriods || []) as unknown as ScheduleOutstandingRow[], [outstandingPeriods]);
  const { data: settings } = useDocumentLetterheadSettings({ canReadDocument: can("reports.read"), canManageSettings: can("settings.manage") });

  const currentYear = new Date().getFullYear();
  const [insurerId, setInsurerId] = useState("all");
  const [year, setYear] = useState(String(currentYear));
  const [fromMonth, setFromMonth] = useState("1");
  const [toMonth, setToMonth] = useState("12");
  const [generated, setGenerated] = useState(false);
  const [pdfBlob, setPdfBlob] = useState<Blob | null>(null);
  const [previewOpen, setPreviewOpen] = useState(false);

  const selectedPeriodRows = useMemo(() => periodRows.filter((row) =>
    Number(row.period_year) === Number(year)
    && Number(row.period_month) >= Number(fromMonth)
    && Number(row.period_month) <= Number(toMonth)
    && (insurerId === "all" || row.insurance_company_id === insurerId)
  ), [periodRows, year, fromMonth, toMonth, insurerId]);
  const scheduleSourceComplete = hasCompleteCertificateBackedScheduleSource(selectedPeriodRows);
  const canGenerateSchedule = canReadSchedule
    && databaseCapabilities.withholdingTaxCertificateReceipts
    && !outstandingPeriodsError
    && scheduleSourceComplete;

  const years = useMemo(() => {
    const set = new Set<number>([currentYear]);
    periodRows.forEach((row) => row.period_year && set.add(Number(row.period_year)));
    return Array.from(set).sort((a, b) => b - a);
  }, [periodRows, currentYear]);

  const companyInfo = useMemo(
    () => buildLetterheadConfig((k: string) => (settings || []).find((s: any) => s.key === k)?.value || ""),
    [settings]
  );

  const selectedInsurer = insurerId === "all" ? undefined : (insurers || []).find((i: any) => i.id === insurerId);
  const insurerName = insurerId === "all" ? "All Insurance Companies" : selectedInsurer?.company_name || "";
  const insurerDocumentDetails = selectedInsurer ? {
    name: selectedInsurer.company_name,
    address: selectedInsurer.address,
    phone: selectedInsurer.phone,
    email: selectedInsurer.email,
    contactPerson: selectedInsurer.contact_person,
  } : undefined;

  const rows: Row[] = useMemo(() => {
    const from = Number(fromMonth), to = Number(toMonth);
    const out: Row[] = [];
    for (let month = from; month <= to; month++) {
      const monthlyRows = selectedPeriodRows.filter((row) => Number(row.period_month) === month);
      if (monthlyRows.length === 0) continue;
      const submitted = monthlyRows.reduce((sum, row) => sum + Number(row.submitted_amount || 0), 0);
      const rejected = monthlyRows.reduce((sum, row) => sum + Number(row.rejected_amount || 0), 0);
      // Official schedules use only the insurer-stated approved gross.
      // Never infer it from submitted less rejected or a legacy net-claim field.
      const approvedGross = monthlyRows.reduce((sum, row) => sum + Number(row.approved_gross_amount), 0);
      const paid = monthlyRows.reduce((sum, row) => sum + Number(row.paid_amount || 0), 0);
      const withholdingTax = monthlyRows.reduce((sum, row) => sum + Number(row.certified_withholding_tax_amount || 0), 0);
      const outstanding = monthlyRows.reduce((sum, row) => sum + Number(row.outstanding_amount), 0);
      out.push({
        period: `${MONTHS[month - 1]} ${year}`,
        submitted,
        rejected,
        approvedGross,
        paid,
        withholdingTax,
        outstanding,
        rejectionRate: submitted > 0 ? (rejected / submitted) * 100 : 0,
      });
    }
    return out;
  }, [selectedPeriodRows, fromMonth, toMonth, year]);

  const totals = rows.reduce((acc, r) => ({
    withholdingTax: acc.withholdingTax + r.withholdingTax,
    submitted: acc.submitted + r.submitted,
    rejected: acc.rejected + r.rejected,
    approvedGross: acc.approvedGross + r.approvedGross,
    paid: acc.paid + r.paid,
    outstanding: acc.outstanding + r.outstanding,
  }), { submitted: 0, rejected: 0, approvedGross: 0, paid: 0, withholdingTax: 0, outstanding: 0 });
  const totalRate = totals.submitted > 0 ? (totals.rejected / totals.submitted) * 100 : 0;

  const title = `Claims Schedule - ${insurerName} (${MONTHS[Number(fromMonth) - 1]}-${MONTHS[Number(toMonth) - 1]} ${year})`;
  const columns = ["Claims Period", "Submitted (GH¢)", "Rejected (GH¢)", "Approved Gross (GH¢)", "Cash Received (GH¢)", "WHT Credit Received (GH¢)", "Outstanding (GH¢)", "Rejection Rate"];

  const pdfBody = () => [
    ...rows.map((r) => [r.period, r.submitted.toLocaleString(), r.rejected.toLocaleString(), r.approvedGross.toLocaleString(), r.paid.toLocaleString(), r.withholdingTax.toLocaleString(), r.outstanding.toLocaleString(), `${r.rejectionRate.toFixed(1)}%`]),
    ["TOTAL", totals.submitted.toLocaleString(), totals.rejected.toLocaleString(), totals.approvedGross.toLocaleString(), totals.paid.toLocaleString(), totals.withholdingTax.toLocaleString(), totals.outstanding.toLocaleString(), `${totalRate.toFixed(1)}%`],
  ];

  const excelRows = () => rows.map((r) => ({
    "Claims Period": r.period, Submitted: r.submitted, Rejected: r.rejected, "Approved Gross": r.approvedGross,
    "Cash Received": r.paid, "WHT Credit Received": r.withholdingTax, Outstanding: r.outstanding, "Rejection Rate (%)": Number(r.rejectionRate.toFixed(2)),
  }));

  const fmt = (n: number) => `GH¢ ${n.toLocaleString(undefined, { maximumFractionDigits: 2 })}`;
  const previewPdf = async () => {
    const blob = await buildReportPDFBlob(title, pdfBody(), columns, companyInfo, insurerDocumentDetails, "claims_schedule");
    setPdfBlob(blob);
    setPreviewOpen(true);
  };

  return (
    <div className="space-y-6">
      <div className="page-header">
        <h1 className="page-title flex items-center gap-2"><ClipboardList className="w-6 h-6 text-primary" />Schedule Generator</h1>
        <p className="page-description">Build insurer claim schedules with submitted, rejected, cash-paid and WHT certificate credits. Advice-only and provisional WHT are shown in tax reconciliation but do not reduce receivables until the insurer's tax certificate is received. Outstanding = Approved Gross − Cash Received − WHT Certificate Credits.</p>
      </div>

      {!canReadSchedule && <div role="alert" className="rounded-md border border-warning/30 bg-warning/5 p-3 text-sm text-warning">This schedule requires both claims.read and payments.read. Ask an administrator for the appropriate facility-scoped report access.</div>}
      {outstandingPeriodsError && <div role="alert" className="rounded-md border border-destructive/30 bg-destructive/5 p-3 text-sm text-destructive">The claims-period data source is unavailable. Schedule generation is disabled rather than showing misleading zero balances.</div>}
      {!databaseCapabilities.withholdingTaxCertificateReceipts && <div role="alert" className="rounded-md border border-warning/30 bg-warning/5 p-3 text-sm text-warning">Official schedule generation is unavailable until the certificate-backed outstanding view is released and verified.</div>}
      {databaseCapabilities.withholdingTaxCertificateReceipts && !outstandingPeriodsError && selectedPeriodRows.length === 0 && <div role="alert" className="rounded-md border border-warning/30 bg-warning/5 p-3 text-sm text-warning">No claims settlement periods were found for the selected insurer and date range. Missing periods are not treated as zero balances.</div>}
      {databaseCapabilities.withholdingTaxCertificateReceipts && selectedPeriodRows.some((row) => row.approved_gross_amount == null) && <div role="alert" className="rounded-md border border-warning/30 bg-warning/5 p-3 text-sm text-warning">The selected period contains no verified insurer-approved gross amount. Capture and verify the amount from the insurer's advice before generating an official schedule.</div>}

      <div className="stat-card grid grid-cols-1 md:grid-cols-4 gap-4">
        <div>
          <Label>Insurance Company</Label>
          <select value={insurerId} onChange={(e) => setInsurerId(e.target.value)} className="mt-1 w-full h-10 rounded-md border border-input bg-background px-3 text-sm">
            <option value="all">All Insurance Companies</option>
            {(insurers || []).map((i: any) => <option key={i.id} value={i.id}>{i.company_name}</option>)}
          </select>
        </div>
        <div>
          <Label>Year</Label>
          <select value={year} onChange={(e) => setYear(e.target.value)} className="mt-1 w-full h-10 rounded-md border border-input bg-background px-3 text-sm">
            {years.map((y) => <option key={y} value={y}>{y}</option>)}
          </select>
        </div>
        <div>
          <Label>From Month</Label>
          <select value={fromMonth} onChange={(e) => setFromMonth(e.target.value)} className="mt-1 w-full h-10 rounded-md border border-input bg-background px-3 text-sm">
            {MONTHS.map((m, i) => <option key={m} value={i + 1}>{m}</option>)}
          </select>
        </div>
        <div>
          <Label>To Month</Label>
          <select value={toMonth} onChange={(e) => setToMonth(e.target.value)} className="mt-1 w-full h-10 rounded-md border border-input bg-background px-3 text-sm">
            {MONTHS.map((m, i) => <option key={m} value={i + 1}>{m}</option>)}
          </select>
        </div>
        <div className="md:col-span-4 flex flex-wrap gap-2">
          <Button onClick={() => setGenerated(true)} className="gap-2" disabled={!canGenerateSchedule}><ClipboardList className="w-4 h-4" />Generate Schedule</Button>
          <Button variant="outline" disabled={!generated || !canGenerateSchedule} onClick={() => void previewPdf()} className="gap-2"><FileDown className="w-4 h-4" />Preview PDF</Button>
          <Button variant="outline" disabled={!generated || !canGenerateSchedule} onClick={() => exportReportExcel(title, excelRows(), "Schedule")} className="gap-2"><FileSpreadsheet className="w-4 h-4" />Export Excel</Button>
           
        </div>
      </div>

      {generated && canGenerateSchedule && (
        <div className="stat-card overflow-x-auto">
          <h3 className="font-heading font-semibold mb-1">{insurerName}</h3>
          <p className="text-xs text-muted-foreground mb-4">{MONTHS[Number(fromMonth) - 1]} – {MONTHS[Number(toMonth) - 1]} {year} · Outstanding = Approved Gross − Cash Received − WHT Certificate Credits · Rejection Rate = Rejected / Submitted × 100</p>
          <table className="data-table min-w-[900px]">
            <thead>
              <tr>{columns.map((c) => <th key={c}>{c}</th>)}</tr>
            </thead>
            <tbody>
              {rows.map((r) => (
                <tr key={r.period}>
                  <td className="font-medium">{r.period}</td>
                  <td>{fmt(r.submitted)}</td>
                  <td className="text-destructive">{fmt(r.rejected)}</td>
                  <td>{fmt(r.approvedGross)}</td>
                  <td className="text-success">{fmt(r.paid)}</td>
                  <td>{fmt(r.withholdingTax)}</td>
                  <td className="font-semibold">{fmt(r.outstanding)}</td>
                  <td>{r.rejectionRate.toFixed(1)}%</td>
                </tr>
              ))}
              <tr className="bg-muted/50 font-bold">
                <td>TOTAL</td>
                <td>{fmt(totals.submitted)}</td>
                <td>{fmt(totals.rejected)}</td>
                <td>{fmt(totals.approvedGross)}</td>
                <td>{fmt(totals.paid)}</td>
                <td>{fmt(totals.withholdingTax)}</td>
                <td>{fmt(totals.outstanding)}</td>
                <td>{totalRate.toFixed(1)}%</td>
              </tr>
            </tbody>
          </table>
        </div>
      )}
      <PdfPreviewDialog open={previewOpen} onOpenChange={setPreviewOpen} blob={pdfBlob} fileName={`${title.toLowerCase().replace(/\s+/g, "-")}.pdf`} title={title} />
    </div>
  );
}