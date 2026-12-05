import { useMemo, useState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  DOCUMENT_LETTERHEAD_TYPES,
  normaliseDocumentLetterheadLayout,
  type DocumentLetterheadProfile,
  type DocumentLetterheadType,
  type DocumentLetterheadLayout,
} from "@/modules/reports/documentLetterheadProfiles";

const PROFILE_TYPES = DOCUMENT_LETTERHEAD_TYPES.filter((type) => type !== "default") as Exclude<DocumentLetterheadType, "default">[];
const LABELS: Record<Exclude<DocumentLetterheadType, "default">, string> = {
  preauthorization: "Pre-authorization",
  claims_schedule: "Claims schedule",
  statement_of_account: "Statement of account",
  wht_tax_schedule: "WHT tax schedule",
  other_reports: "Other reports",
};

type Props = {
  profiles: DocumentLetterheadProfile[];
  onChange: (profiles: DocumentLetterheadProfile[]) => void;
  disabled?: boolean;
  providerName?: string;
  providerAddress?: string;
  providerPhone?: string;
  providerEmail?: string;
  logoUrl?: string;
  accent?: string;
};

export function DocumentLetterheadProfileEditor({
  profiles,
  onChange,
  disabled = false,
  providerName,
  providerAddress,
  providerPhone,
  providerEmail,
  logoUrl,
  accent = "#1E4078",
}: Props) {
  const [selectedType, setSelectedType] = useState<Exclude<DocumentLetterheadType, "default">>("preauthorization");
  const profile = useMemo(() => profiles.find((item) => item.document_type === selectedType), [profiles, selectedType]);
  const layout = normaliseDocumentLetterheadLayout(profile?.layout);
  const label = profile?.label ?? LABELS[selectedType];

  const update = (patch: Partial<DocumentLetterheadLayout>, nextLabel?: string) => {
    const next: DocumentLetterheadProfile = {
      document_type: selectedType,
      label: (nextLabel ?? label).slice(0, 60),
      layout: normaliseDocumentLetterheadLayout({ ...layout, ...patch }),
    };
    onChange([...profiles.filter((item) => item.document_type !== selectedType), next]
      .sort((a, b) => PROFILE_TYPES.indexOf(a.document_type) - PROFILE_TYPES.indexOf(b.document_type)));
  };

  const field = (name: string, content: React.ReactNode) => (
    <div className="space-y-1"><Label>{name}</Label>{content}</div>
  );

  return (
    <section className="rounded-lg border border-border p-4 space-y-4" aria-label="Document-specific letterhead profiles">
      <div>
        <h4 className="font-semibold">Document-specific layouts</h4>
        <p className="text-xs text-muted-foreground mt-1">Each document inherits the facility name, contact details and logo above. These profiles change layout only.</p>
      </div>
      <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
        {field("Document type", <select aria-label="Document type" className="w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={selectedType} onChange={(event) => setSelectedType(event.target.value as typeof selectedType)} disabled={disabled}>
          {PROFILE_TYPES.map((type) => <option key={type} value={type}>{LABELS[type]}</option>)}
        </select>)}
        {field("Profile label", <Input aria-label="Profile label" maxLength={60} value={label} disabled={disabled} onChange={(event) => update({}, event.target.value)} />)}
        {field("Logo position", <select aria-label="Logo position" className="w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={layout.logo_position} disabled={disabled} onChange={(event) => update({ logo_position: event.target.value as DocumentLetterheadLayout["logo_position"] })}>
          <option value="left">Left</option><option value="right">Right</option><option value="top-center">Top centre</option>
        </select>)}
        {field("Logo width (mm)", <Input aria-label="Logo width (mm)" type="number" min={12} max={50} value={layout.logo_width_mm} disabled={disabled} onChange={(event) => update({ logo_width_mm: Number(event.target.value) })} />)}
        {field("Header alignment", <select aria-label="Header alignment" className="w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={layout.header_alignment} disabled={disabled} onChange={(event) => update({ header_alignment: event.target.value as DocumentLetterheadLayout["header_alignment"] })}>
          <option value="left">Left</option><option value="center">Centre</option><option value="right">Right</option>
        </select>)}
        {field("Title alignment", <select aria-label="Title alignment" className="w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={layout.title_alignment} disabled={disabled} onChange={(event) => update({ title_alignment: event.target.value as DocumentLetterheadLayout["title_alignment"] })}>
          <option value="left">Left</option><option value="center">Centre</option><option value="right">Right</option>
        </select>)}
        {field("Title position", <select aria-label="Title position" className="w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={layout.title_position} disabled={disabled} onChange={(event) => update({ title_position: event.target.value as DocumentLetterheadLayout["title_position"] })}>
          <option value="below-header">Below header</option><option value="above-header">Above header</option>
        </select>)}
        {field("Header spacing (mm)", <Input aria-label="Header spacing (mm)" type="number" min={0} max={30} value={layout.header_spacing_mm} disabled={disabled} onChange={(event) => update({ header_spacing_mm: Number(event.target.value) })} />)}
        {field("Header contact columns", <select aria-label="Header contact columns" className="w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={layout.header_columns} disabled={disabled} onChange={(event) => update({ header_columns: Number(event.target.value) as 1 | 2 | 3 })}>
          <option value={1}>1 column</option><option value={2}>2 columns</option><option value={3}>3 columns</option>
        </select>)}
        {field("Footer columns", <select aria-label="Footer columns" className="w-full h-9 rounded-md border border-input bg-background px-3 text-sm" value={layout.footer_columns} disabled={disabled} onChange={(event) => update({ footer_columns: Number(event.target.value) as 1 | 2 | 3 })}>
          <option value={1}>1 column</option><option value={2}>2 columns</option><option value={3}>3 columns</option>
        </select>)}
      </div>
      <label className="flex items-center gap-2 text-sm">
        <input aria-label="Show header separator" type="checkbox" checked={layout.show_separator} disabled={disabled} onChange={(event) => update({ show_separator: event.target.checked })} />
        Show header separator
      </label>
      <div className="rounded-md border bg-white text-slate-900 p-4 space-y-3" aria-label="Document profile live preview">
        {layout.title_position === "above-header" && <p className="font-bold text-sm" style={{ textAlign: layout.title_alignment }}> {LABELS[selectedType].toUpperCase()} </p>}
        <div className={`flex items-start gap-3 ${layout.logo_position === "right" ? "flex-row-reverse" : layout.logo_position === "top-center" ? "flex-col items-center" : ""}`} style={{ justifyContent: layout.header_alignment === "center" ? "center" : layout.header_alignment === "right" ? "flex-end" : "flex-start", marginBottom: layout.header_spacing_mm }}>
          {logoUrl && <img src={logoUrl} alt="Facility logo" style={{ width: Math.max(12, Math.min(50, layout.logo_width_mm)) * 1.5, height: 54, objectFit: "contain" }} />}
          <div className="min-w-0" style={{ textAlign: layout.header_alignment }}>
            <p className="font-bold" style={{ color: accent }}>{providerName || "Facility name"}</p>
            {providerAddress && <p className="text-xs">{providerAddress}</p>}
            <p className="text-xs">{[providerPhone, providerEmail].filter(Boolean).join(" • ")}</p>
          </div>
        </div>
        {layout.show_separator && <div className="h-px w-full" style={{ backgroundColor: accent }} />}
        {layout.title_position === "below-header" && <p className="font-bold text-sm mt-3" style={{ textAlign: layout.title_alignment }}>{LABELS[selectedType].toUpperCase()}</p>}
        <p className="text-[10px] text-slate-500">Preview only — saved profiles are applied by the PDF export renderer.</p>
      </div>
      <div className="flex flex-wrap gap-2">
        <Button type="button" variant="outline" size="sm" disabled={disabled || !profile} onClick={() => onChange(profiles.filter((item) => item.document_type !== selectedType))}>Reset selected profile</Button>
      </div>
    </section>
  );
}
