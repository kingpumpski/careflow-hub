export const DOCUMENT_LETTERHEAD_TYPES = [
  "default",
  "preauthorization",
  "claims_schedule",
  "statement_of_account",
  "wht_tax_schedule",
  "other_reports",
] as const;

export type DocumentLetterheadType = (typeof DOCUMENT_LETTERHEAD_TYPES)[number];
export type LetterheadAlignment = "left" | "center" | "right";
export type LetterheadLogoPosition = "left" | "right" | "top-center";
export type LetterheadTitlePosition = "below-header" | "above-header";

export type DocumentLetterheadLayout = {
  logo_position?: LetterheadLogoPosition;
  logo_width_mm?: number;
  header_alignment?: LetterheadAlignment;
  title_alignment?: LetterheadAlignment;
  title_position?: LetterheadTitlePosition;
  header_spacing_mm?: number;
  header_columns?: 1 | 2 | 3;
  footer_columns?: 1 | 2 | 3;
  show_separator?: boolean;
};

export type DocumentLetterheadProfile = {
  document_type: Exclude<DocumentLetterheadType, "default">;
  label: string;
  layout: DocumentLetterheadLayout;
};

const DEFAULT_LAYOUT: Required<DocumentLetterheadLayout> = {
  logo_position: "left",
  logo_width_mm: 22,
  header_alignment: "left",
  title_alignment: "left",
  title_position: "below-header",
  header_spacing_mm: 5,
  header_columns: 1,
  footer_columns: 2,
  show_separator: true,
};

const clamp = (value: number, min: number, max: number) =>
  Math.min(max, Math.max(min, value));

/** Normalise untrusted persisted layout values before passing them to a PDF renderer. */
export function normaliseDocumentLetterheadLayout(
  input: unknown,
): Required<DocumentLetterheadLayout> {
  const value = input && typeof input === "object"
    ? input as Record<string, unknown>
    : {};

  const alignment = (candidate: unknown, fallback: LetterheadAlignment): LetterheadAlignment =>
    candidate === "left" || candidate === "center" || candidate === "right"
      ? candidate
      : fallback;
  const columns = (candidate: unknown, fallback: 1 | 2 | 3): 1 | 2 | 3 =>
    candidate === 1 || candidate === 2 || candidate === 3 ? candidate : fallback;

  return {
    logo_position: value.logo_position === "right" || value.logo_position === "top-center"
      ? value.logo_position
      : "left",
    logo_width_mm: typeof value.logo_width_mm === "number" && Number.isFinite(value.logo_width_mm)
      ? clamp(value.logo_width_mm, 12, 50)
      : DEFAULT_LAYOUT.logo_width_mm,
    header_alignment: alignment(value.header_alignment, DEFAULT_LAYOUT.header_alignment),
    title_alignment: alignment(value.title_alignment, DEFAULT_LAYOUT.title_alignment),
    title_position: value.title_position === "above-header" ? "above-header" : "below-header",
    header_spacing_mm: typeof value.header_spacing_mm === "number" && Number.isFinite(value.header_spacing_mm)
      ? clamp(value.header_spacing_mm, 0, 30)
      : DEFAULT_LAYOUT.header_spacing_mm,
    header_columns: columns(value.header_columns, DEFAULT_LAYOUT.header_columns),
    footer_columns: columns(value.footer_columns, DEFAULT_LAYOUT.footer_columns),
    show_separator: typeof value.show_separator === "boolean"
      ? value.show_separator
      : DEFAULT_LAYOUT.show_separator,
  };
}

/** Parse persisted profile JSON defensively; invalid entries never reach the PDF renderer. */
export function parseDocumentLetterheadProfiles(raw: unknown): DocumentLetterheadProfile[] {
  if (typeof raw !== "string" || !raw.trim()) return [];
  let parsed: unknown;
  try { parsed = JSON.parse(raw); } catch { return []; }
  if (!Array.isArray(parsed)) return [];

  const allowedTypes = DOCUMENT_LETTERHEAD_TYPES.filter((type) => type !== "default");
  const seen = new Set<string>();
  const profiles: DocumentLetterheadProfile[] = [];
  for (const candidate of parsed) {
    if (!candidate || typeof candidate !== "object" || Array.isArray(candidate)) continue;
    const value = candidate as Record<string, unknown>;
    if (typeof value.document_type !== "string" || !allowedTypes.includes(value.document_type as Exclude<DocumentLetterheadType, "default">)) continue;
    if (seen.has(value.document_type)) continue;
    seen.add(value.document_type);
    const fallbackLabel = value.document_type.replace(/_/g, " ");
    profiles.push({
      document_type: value.document_type as Exclude<DocumentLetterheadType, "default">,
      label: typeof value.label === "string" && value.label.trim()
        ? value.label.trim().slice(0, 60)
        : fallbackLabel,
      layout: normaliseDocumentLetterheadLayout(value.layout),
    });
  }
  return profiles;
}

/** Return a stable zero-based grid position for a footer item. */
export function getDocumentLetterheadGridPosition(index: number, columns: number): { column: number; row: number } {
  const safeIndex = Number.isInteger(index) && index >= 0 ? index : 0;
  const safeColumns = columns === 1 || columns === 2 || columns === 3 ? columns : 2;
  return { column: safeIndex % safeColumns, row: Math.floor(safeIndex / safeColumns) };
}

/** Document profiles override only layout; organisation identity remains inherited. */
export function resolveDocumentLetterheadLayout(
  defaultLayout: unknown,
  profileLayout?: unknown,
): Required<DocumentLetterheadLayout> {
  return normaliseDocumentLetterheadLayout({
    ...normaliseDocumentLetterheadLayout(defaultLayout),
    ...(profileLayout && typeof profileLayout === "object" ? profileLayout : {}),
  });
}
