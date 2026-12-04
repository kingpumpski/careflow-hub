import { describe, expect, it } from "vitest";
import {
  getDocumentLetterheadGridPosition,
  normaliseDocumentLetterheadLayout,
  parseDocumentLetterheadProfiles,
  resolveDocumentLetterheadLayout,
} from "./documentLetterheadProfiles";

describe("document letterhead layout profiles", () => {
  it("provides backward-compatible defaults", () => {
    expect(normaliseDocumentLetterheadLayout(null)).toEqual({
      logo_position: "left",
      logo_width_mm: 22,
      header_alignment: "left",
      title_alignment: "left",
      title_position: "below-header",
      header_spacing_mm: 5,
      header_columns: 1,
      footer_columns: 2,
      show_separator: true,
    });
  });

  it("clamps dimensions and rejects unsupported layout values", () => {
    expect(normaliseDocumentLetterheadLayout({
      logo_width_mm: 500,
      header_spacing_mm: -20,
      logo_position: "floating",
      header_columns: 9,
      show_separator: false,
    })).toMatchObject({
      logo_width_mm: 50,
      header_spacing_mm: 0,
      logo_position: "left",
      header_columns: 1,
      show_separator: false,
    });
  });

  it("allows a document profile to override layout without replacing facility defaults", () => {
    const resolved = resolveDocumentLetterheadLayout(
      { logo_position: "left", header_alignment: "left", logo_width_mm: 25 },
      { logo_position: "right", header_alignment: "center" },
    );
    expect(resolved).toMatchObject({
      logo_position: "right",
      header_alignment: "center",
      logo_width_mm: 25,
    });
  });

  it("normalises the banking footer column count", () => {
    expect(normaliseDocumentLetterheadLayout({ footer_columns: 3 }).footer_columns).toBe(3);
    expect(normaliseDocumentLetterheadLayout({ footer_columns: 0 }).footer_columns).toBe(2);
  });

  it("places footer items according to the configured column count", () => {
    expect(getDocumentLetterheadGridPosition(2, 3)).toEqual({ column: 2, row: 0 });
    expect(getDocumentLetterheadGridPosition(2, 2)).toEqual({ column: 0, row: 1 });
    expect(getDocumentLetterheadGridPosition(4, 1)).toEqual({ column: 0, row: 4 });
  });

  it("parses valid persisted profiles and normalises their layout", () => {
    const profiles = parseDocumentLetterheadProfiles(JSON.stringify([
      { document_type: "statement_of_account", label: "Statement", layout: { logo_width_mm: 90, title_alignment: "center" } },
      { document_type: "default", label: "Not a profile", layout: {} },
      { document_type: "statement_of_account", label: "Duplicate", layout: { logo_width_mm: 12 } },
      { document_type: "unknown", label: "Unknown", layout: {} },
      null,
    ]));
    expect(profiles).toHaveLength(1);
    expect(profiles[0]).toMatchObject({
      document_type: "statement_of_account",
      label: "Statement",
      layout: { logo_width_mm: 50, title_alignment: "center" },
    });
  });

  it("returns no profiles for malformed or non-array persisted data", () => {
    expect(parseDocumentLetterheadProfiles("{broken")).toEqual([]);
    expect(parseDocumentLetterheadProfiles(JSON.stringify({ profiles: [] }))).toEqual([]);
    expect(parseDocumentLetterheadProfiles(null)).toEqual([]);
  });

  it("ignores non-object profile values", () => {
    expect(resolveDocumentLetterheadLayout({ header_columns: 3 }, "invalid"))
      .toMatchObject({ header_columns: 3 });
  });
});
