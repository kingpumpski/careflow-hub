export interface WhtReportPeriodRow {
  id: string;
  provisionalTax?: number | string | null;
  actualTax?: number | string | null;
}

export interface WhtReportLedgerEntry {
  insurance_company_id?: string | null;
  account_debit?: string | null;
  account_credit?: string | null;
  amount?: number | string | null;
}

export interface WhtReportSummary {
  provisionalEstimate: number;
  adviceConfirmedPendingCertificate: number;
  taxCreditReceivable: number;
}

/**
 * Keep estimates and advice-only withholding in reconciliation disclosures.
 * Only posted certificate receipt journals create a recognized tax-credit asset.
 */
export function calculateWhtReportSummary(
  periodRows: readonly WhtReportPeriodRow[],
  ledgerEntries: readonly WhtReportLedgerEntry[],
  selectedCompanyId: string,
): WhtReportSummary {
  const rows = periodRows.filter((row) => selectedCompanyId === "all" || row.id === selectedCompanyId);
  const ledger = ledgerEntries.filter((entry) =>
    selectedCompanyId === "all" || entry.insurance_company_id === selectedCompanyId
  );
  const taxCreditDebits = ledger
    .filter((entry) => entry.account_debit === "Withholding Tax Receivable")
    .reduce((sum, entry) => sum + Number(entry.amount || 0), 0);
  const taxCreditCredits = ledger
    .filter((entry) => entry.account_credit === "Withholding Tax Receivable")
    .reduce((sum, entry) => sum + Number(entry.amount || 0), 0);

  return {
    provisionalEstimate: rows.reduce((sum, row) => sum + Number(row.provisionalTax || 0), 0),
    adviceConfirmedPendingCertificate: rows.reduce((sum, row) => sum + Number(row.actualTax || 0), 0),
    taxCreditReceivable: taxCreditDebits - taxCreditCredits,
  };
}


/** Sum provisional estimates for a memo disclosure without relying on GL journals. */
export function sumProvisionalWhtMemo(periodRows: readonly WhtReportPeriodRow[]): number {
  return periodRows.reduce((sum, row) => sum + Number(row.provisionalTax || 0), 0);
}
