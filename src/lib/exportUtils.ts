import jsPDF from "jspdf";
import autoTable from "jspdf-autotable";
import * as XLSX from "xlsx";
import { getDocumentLetterheadGridPosition, resolveDocumentLetterheadLayout, type DocumentLetterheadLayout, type DocumentLetterheadProfile, type DocumentLetterheadType } from "@/modules/reports/documentLetterheadProfiles";

interface GrandTotals {
  grandTotalSubmitted: number;
  grandTotalPaid: number;
  grandTotalTax: number;
  grandOutstanding: number;
  grandRejected: number;
}

export function exportClaimsPDF(data: Array<Array<string | number>>, totals: GrandTotals) {
  const doc = new jsPDF();
  doc.setFontSize(18);
  doc.text("Claims Management Report", 14, 22);
  doc.setFontSize(10);
  doc.setTextColor(100);
  doc.text(`Generated: ${new Date().toLocaleDateString()}`, 14, 30);

  autoTable(doc, {
    startY: 38,
    head: [["Insurance Company", "Claims", "Submitted (GH¢)", "Paid (GH¢)", "WHT (GH¢)", "Outstanding (GH¢)", "Rejected (GH¢)", "Status"]],
    body: data.map((a: any) => [
      a.company_name,
      a.claimCount,
      a.totalSubmitted.toLocaleString(),
      a.totalPaid.toLocaleString(),
      a.totalTax.toLocaleString(),
      a.outstanding.toLocaleString(),
      a.totalRejected.toLocaleString(),
      a.paymentStatus,
    ]),
    foot: [["Grand Total", data.reduce((s, a) => s + a.claimCount, 0).toString(), totals.grandTotalSubmitted.toLocaleString(), totals.grandTotalPaid.toLocaleString(), totals.grandTotalTax.toLocaleString(), totals.grandOutstanding.toLocaleString(), totals.grandRejected.toLocaleString(), ""]],
    theme: "grid",
    headStyles: { fillColor: [30, 64, 120] },
    footStyles: { fillColor: [220, 240, 220], textColor: [0, 0, 0], fontStyle: "bold" },
  });

  doc.save("claims-report.pdf");
}

export function exportClaimsExcel(data: Array<Array<string | number>>, totals: GrandTotals) {
  const rows = data.map((a: any) => ({
    "Insurance Company": a.company_name,
    "Claims": a.claimCount,
    "Submitted (GH¢)": a.totalSubmitted,
    "Paid (GH¢)": a.totalPaid,
    "WHT (GH¢)": a.totalTax,
    "Outstanding (GH¢)": a.outstanding,
    "Rejected (GH¢)": a.totalRejected,
    "Status": a.paymentStatus,
  }));
  rows.push({
    "Insurance Company": "Grand Total",
    "Claims": data.reduce((s, a) => s + a.claimCount, 0),
    "Submitted (GH¢)": totals.grandTotalSubmitted,
    "Paid (GH¢)": totals.grandTotalPaid,
    "WHT (GH¢)": totals.grandTotalTax,
    "Outstanding (GH¢)": totals.grandOutstanding,
    "Rejected (GH¢)": totals.grandRejected,
    "Status": "",
  });
  const ws = XLSX.utils.json_to_sheet(rows);
  const wb = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(wb, ws, "Claims");
  XLSX.writeFile(wb, "claims-report.xlsx");
}

export interface BankingPartner {
  bank_name: string;
  account_name?: string;
  account_number?: string;
  branch?: string;
  swift?: string;
}

export interface LetterheadConfig {
  provider_name?: string;
  provider_address?: string;
  provider_phone?: string;
  provider_email?: string;
  logo_url?: string;
  accent_color?: string;      // hex, e.g. #1E4078
  header_style?: "bar" | "rule" | "minimal";
  show_banking?: boolean;
  banking_partners?: BankingPartner[];
  footer_note?: string;
  layout?: DocumentLetterheadLayout;
  document_type?: DocumentLetterheadType;
  document_profiles?: DocumentLetterheadProfile[];
}

function hexToRgb(hex?: string): [number, number, number] {
  const m = /^#?([0-9a-f]{6})$/i.exec((hex || "").trim());
  if (!m) return [30, 64, 120];
  const n = parseInt(m[1], 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}

/** Loads an image URL into a data URI usable by jsPDF. Returns null on failure. */
export async function loadImageDataUrl(url?: string): Promise<{ data: string; format: string } | null> {
  if (!url) return null;
  try {
    const res = await fetch(url, { mode: "cors" });
    if (!res.ok) return null;
    const blob = await res.blob();
    const format = blob.type.includes("png") ? "PNG" : blob.type.includes("webp") ? "WEBP" : "JPEG";
    const data = await new Promise<string>((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(String(reader.result));
      reader.onerror = reject;
      reader.readAsDataURL(blob);
    });
    return { data, format };
  } catch {
    return null;
  }
}

export async function buildPreAuthPDFBlob(preauth: any, items: any[], companyInfo: LetterheadConfig) {
  const doc = await buildPreAuthDoc(preauth, items, companyInfo);
  return {
    blob: doc.output("blob"),
    fileName: `preauth-${preauth.id?.slice(0, 8) || "request"}.pdf`,
  };
}

export async function exportPreAuthPDF(preauth: any, items: any[], companyInfo: LetterheadConfig) {
  const { blob, fileName } = await buildPreAuthPDFBlob(preauth, items, companyInfo);
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = fileName;
  anchor.click();
  URL.revokeObjectURL(url);
}

export async function preAuthPdfBase64(preauth: any, items: any[], companyInfo: LetterheadConfig): Promise<{ base64: string; filename: string }> {
  const doc = await buildPreAuthDoc(preauth, items, companyInfo);
  const dataUri = doc.output("datauristring");
  const base64 = dataUri.split(",")[1] || "";
  return { base64, filename: `preauth-${preauth.id?.slice(0, 8) || "request"}.pdf` };
}

/** Draws the branded letterhead (logo, provider identity, accent styling) and returns the next Y. */
export async function drawLetterhead(doc: jsPDF, cfg: LetterheadConfig, title: string): Promise<number> {
  const accent = hexToRgb(cfg.accent_color);
  const pageW = doc.internal.pageSize.getWidth();
  const style = cfg.header_style || "bar";
  const selectedProfile = cfg.document_profiles?.find((profile) => profile.document_type === cfg.document_type);
  const layout = resolveDocumentLetterheadLayout(cfg.layout, selectedProfile?.layout);
  const margin = 14;
  const contentW = pageW - margin * 2;
  const alignment = layout.header_alignment || "left";
  const titleAlignment = layout.title_alignment || "left";
  const logoPosition = layout.logo_position || "left";
  const logoWidth = Math.min(50, Math.max(12, layout.logo_width_mm ?? 22));
  const spacing = Math.min(30, Math.max(0, layout.header_spacing_mm ?? 5));

  if (style === "bar") {
    doc.setFillColor(accent[0], accent[1], accent[2]);
    doc.rect(0, 0, pageW, 4, "F");
  }

  const logo = await loadImageDataUrl(cfg.logo_url);
  const logoHeight = logo ? logoWidth : 0;
  let identityX = margin;
  let identityY = layout.title_position === "above-header" ? 31 : 19;
  let identityW = contentW;
  let identityAlign = alignment;
  let logoX = margin;
  let logoY = layout.title_position === "above-header" ? 22 : 10;

  if (logo && logoPosition === "right") {
    logoX = pageW - margin - logoWidth;
    identityW -= logoWidth + spacing;
  } else if (logo && logoPosition === "left") {
    identityX += logoWidth + spacing;
    identityW -= logoWidth + spacing;
  } else if (logo && logoPosition === "top-center") {
    logoX = (pageW - logoWidth) / 2;    logoY = layout.title_position === "above-header" ? 22 : 8;
    identityY = logoY + logoHeight + spacing + 5;
    identityAlign = "center";
  }

  if (logo) {
    try {
      doc.addImage(logo.data, logo.format as any, logoX, logoY, logoWidth, logoHeight);
    } catch { /* unsupported image, fall back to text-only */ }
  }

  const textX = identityAlign === "center"
    ? identityX + identityW / 2
    : identityAlign === "right"
      ? identityX + identityW
      : identityX;
  const textOptions = { align: identityAlign as "left" | "center" | "right" };
  doc.setFont("helvetica", "bold");
  doc.setFontSize(16);
  doc.setTextColor(accent[0], accent[1], accent[2]);
  doc.text(cfg.provider_name || "Medical Facility", textX, identityY, textOptions);

  doc.setFont("helvetica", "normal");
  doc.setFontSize(9);
  doc.setTextColor(110);
  let ly = identityY + 6;
  if (cfg.provider_address) {
    doc.text(doc.splitTextToSize(cfg.provider_address, identityW), textX, ly, textOptions);
    ly += 5;
  }
  const contact = [cfg.provider_phone ? `Tel: ${cfg.provider_phone}` : "", cfg.provider_email || ""].filter(Boolean);
  if (contact.length) {
    const columns = Math.min(3, Math.max(1, layout.header_columns ?? 1));
    const colW = identityW / columns;
    contact.forEach((item, index) => {
      const col = index % columns;
      const x = identityAlign === "right"
        ? identityX + identityW - colW * col
        : identityAlign === "center"
          ? identityX + colW * (col + 0.5)
          : identityX + colW * col;
      doc.text(item, x, ly, { align: identityAlign });
    });
    ly += 5;
  }

  const ruleY = Math.max(ly + 1, logo ? logoY + logoHeight + 1 : 34, 34);
  if (style !== "minimal" && layout.show_separator !== false) {
    doc.setDrawColor(accent[0], accent[1], accent[2]);
    doc.setLineWidth(0.8);
    doc.line(margin, ruleY, pageW - margin, ruleY);
    doc.setLineWidth(0.2);
    doc.line(margin, ruleY + 1.6, pageW - margin, ruleY + 1.6);
  }

  const titleY = layout.title_position === "above-header" ? 9 : ruleY + 12;
  const titleX = titleAlignment === "center" ? pageW / 2 : titleAlignment === "right" ? pageW - margin : margin;
  doc.setFont("helvetica", "bold");
  doc.setFontSize(13);
  doc.setTextColor(0);
  doc.text(title.toUpperCase(), titleX, titleY, { align: titleAlignment });
  doc.setFont("helvetica", "normal");

  return Math.max(ruleY + 20, titleY + 8);
}

/** Draws the banking-partner footer band: filled chips for primary banks, outlined for the rest. */
export function drawBankingFooter(doc: jsPDF, cfg: LetterheadConfig) {
  const partners = (cfg.banking_partners || []).filter((b) => b?.bank_name);
  if (cfg.show_banking === false || partners.length === 0) return;

  const accent = hexToRgb(cfg.accent_color);
  const pageW = doc.internal.pageSize.getWidth();
  const pageH = doc.internal.pageSize.getHeight();
  const selectedProfile = cfg.document_profiles?.find((profile) => profile.document_type === cfg.document_type);
  const layout = resolveDocumentLetterheadLayout(cfg.layout, selectedProfile?.layout);
  const columns = layout.footer_columns;
  const rows = Math.ceil(partners.length / columns);
  const bandH = 16 + rows * 12;
  const top = pageH - bandH - 8;

  doc.setDrawColor(accent[0], accent[1], accent[2]);
  doc.setLineWidth(0.5);
  doc.line(14, top, pageW - 14, top);

  doc.setFontSize(8);
  doc.setTextColor(accent[0], accent[1], accent[2]);
  doc.setFont("helvetica", "bold");
  doc.text("BANKING PARTNERS", 14, top + 6);
  doc.setFont("helvetica", "normal");

  const colW = (pageW - 28) / columns;
  partners.forEach((b, i) => {
    const { column: col, row } = getDocumentLetterheadGridPosition(i, columns);
    const x = 14 + col * colW;
    const y = top + 11 + row * 12;

    // Icon: filled marker for the first two (primary), outlined for the rest.
    if (i < 2) {
      doc.setFillColor(accent[0], accent[1], accent[2]);
      doc.circle(x + 2, y + 1.2, 2, "F");
    } else {
      doc.setDrawColor(accent[0], accent[1], accent[2]);
      doc.setLineWidth(0.5);
      doc.circle(x + 2, y + 1.2, 2, "S");
    }

    doc.setFontSize(8.5);
    doc.setTextColor(40);
    doc.setFont("helvetica", "bold");
    doc.text(b.bank_name, x + 6, y + 1);
    doc.setFont("helvetica", "normal");
    doc.setTextColor(110);
    const line2 = [b.account_name, b.account_number ? `A/C ${b.account_number}` : "", b.branch, b.swift ? `SWIFT ${b.swift}` : ""]
      .filter(Boolean).join(" • ");
    if (line2) doc.text(doc.splitTextToSize(line2, colW - 8)[0], x + 6, y + 5.5);
  });

  if (cfg.footer_note) {
    doc.setFontSize(7.5);
    doc.setTextColor(140);
    doc.text(doc.splitTextToSize(cfg.footer_note, pageW - 28)[0], 14, pageH - 6);
  }
}

async function buildPreAuthDoc(preauth: any, items: any[], companyInfo: LetterheadConfig): Promise<jsPDF> {
  const doc = new jsPDF();
  const documentConfig: LetterheadConfig = { ...companyInfo, document_type: "preauthorization" };
  let y = await drawLetterhead(doc, documentConfig, "Pre-Authorization Request");

  doc.setFontSize(10);
  const addLine = (label: string, value: string) => {
    doc.setTextColor(100);
    doc.text(label, 14, y);
    doc.setTextColor(0);
    doc.text(value, 70, y);
    y += 7;
  };
  addLine("Patient:", preauth.patient_name || "—");
  addLine("Insurance:", preauth.insurance_name || "—");
  if (preauth.insurance_address) addLine("Insurer address:", preauth.insurance_address);
  if (preauth.insurance_contact_person) addLine("Insurer contact:", preauth.insurance_contact_person);
  if (preauth.insurance_phone) addLine("Insurer telephone:", preauth.insurance_phone);
  if (preauth.insurance_email) addLine("Insurer email:", preauth.insurance_email);
  addLine("Doctor:", preauth.doctor_name || "—");
  addLine("Diagnosis:", preauth.diagnosis || "—");
  addLine("Date:", preauth.procedure_date || "—");
  addLine("Status:", preauth.status || "pending");

  autoTable(doc, {
    startY: y + 5,
    head: [["#", "Description", "Qty", "Unit Price (GH¢)", "Amount (GH¢)"]],
    body: items.map((item: any, i: number) => [
      i + 1,
      item.description,
      item.quantity,
      Number(item.unit_price).toLocaleString(),
      Number(item.amount).toLocaleString(),
    ]),
    foot: [["", "Total", "", "", `GH¢ ${Number(preauth.total_cost || 0).toLocaleString()}`]],
    theme: "grid",
    headStyles: { fillColor: hexToRgb(documentConfig?.accent_color) },
    footStyles: { fillColor: [220, 240, 220], textColor: [0, 0, 0], fontStyle: "bold" },
  });

  drawBankingFooter(doc, documentConfig);
  return doc;
}

export type ReportCounterparty = {
  name: string;
  address?: string | null;
  phone?: string | null;
  email?: string | null;
  contactPerson?: string | null;
};

export async function buildReportPDFBlob(
  title: string,
  data: Array<Array<string | number>>,
  columns: string[],
  companyInfo: LetterheadConfig,  counterparty?: ReportCounterparty,
  documentType: DocumentLetterheadType = "other_reports",
): Promise<Blob> {
  const doc = new jsPDF("landscape");
  const documentConfig: LetterheadConfig = { ...companyInfo, document_type: documentType };
  let y = await drawLetterhead(doc, documentConfig, title);

  if (counterparty?.name) {
    const pageWidth = doc.internal.pageSize.getWidth();
    const details = [
      counterparty.address,
      counterparty.contactPerson ? `Attn: ${counterparty.contactPerson}` : null,
      counterparty.phone ? `Tel: ${counterparty.phone}` : null,
      counterparty.email,
    ].filter(Boolean).join("   •   ");
    const nameLines = doc.splitTextToSize(counterparty.name, pageWidth - 42);
    const detailLines = details ? doc.splitTextToSize(details, pageWidth - 42) : [];
    const blockHeight = 12 + nameLines.length * 5 + detailLines.length * 4;
    doc.setFillColor(246, 248, 252);
    doc.roundedRect(14, y, pageWidth - 28, blockHeight, 2, 2, "F");
    doc.setFont("helvetica", "bold");
    doc.setFontSize(7);
    doc.setTextColor(120);
    doc.text("DOCUMENT FOR", 20, y + 5);
    doc.setFontSize(10);
    doc.setTextColor(35);
    doc.text(nameLines, 20, y + 10);
    if (detailLines.length) {
      doc.setFont("helvetica", "normal");
      doc.setFontSize(7.5);
      doc.setTextColor(90);
      doc.text(detailLines, 20, y + 10 + nameLines.length * 5);
    }
    y += blockHeight + 4;
  }

  doc.setFontSize(9);
  doc.setTextColor(120);
  doc.text(`Generated: ${new Date().toLocaleDateString()}`, 14, y);

  autoTable(doc, {
    startY: y + 6,
    head: [columns],
    body: data,
    theme: "grid",
    headStyles: { fillColor: hexToRgb(documentConfig?.accent_color) },
  });

  drawBankingFooter(doc, documentConfig);

  return doc.output("blob");
}

export async function exportReportPDF(
  title: string,
  data: Array<Array<string | number>>,
  columns: string[],
  companyInfo: LetterheadConfig,
  counterparty?: ReportCounterparty,
) {
  const blob = await buildReportPDFBlob(title, data, columns, companyInfo, counterparty);
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = `${title.toLowerCase().replace(/\s+/g, "-")}.pdf`;
  document.body.appendChild(anchor);
  anchor.click();
  anchor.remove();
  URL.revokeObjectURL(url);
}


export function exportReportExcel(title: string, rows: any[], sheetName: string) {
  const ws = XLSX.utils.json_to_sheet(rows);
  const wb = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(wb, ws, sheetName);
  XLSX.writeFile(wb, `${title.toLowerCase().replace(/\s+/g, "-")}.xlsx`);
}