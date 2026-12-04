import { describe, expect, it } from "vitest";
import { buildLetterheadConfig, parseBankingPartners } from "./letterhead";

describe("letterhead configuration", () => {
  it("keeps existing branding defaults when no document profiles are stored", () => {
    const config = buildLetterheadConfig(() => "");
    expect(config).toMatchObject({
      accent_color: "#1E4078",
      header_style: "bar",
      show_banking: true,
      document_profiles: [],
    });
  });

  it("loads validated document profiles alongside shared facility identity", () => {
    const values: Record<string, string> = {
      provider_name: "Example Facility",
      letterhead_accent: "#234567",
      document_letterhead_profiles: JSON.stringify([
        { document_type: "statement_of_account", label: "Statement", layout: { logo_position: "right", logo_width_mm: 30 } },
      ]),
    };
    const config = buildLetterheadConfig((key) => values[key] ?? "");
    expect(config.provider_name).toBe("Example Facility");
    expect(config.accent_color).toBe("#234567");
    expect(config.document_profiles).toEqual([
      {
        document_type: "statement_of_account",
        label: "Statement",
        layout: expect.objectContaining({ logo_position: "right", logo_width_mm: 30 }),
      },
    ]);
  });

  it("ignores malformed profile JSON without affecting other letterhead settings", () => {
    const config = buildLetterheadConfig((key) => key === "document_letterhead_profiles" ? "{invalid" : "");
    expect(config.document_profiles).toEqual([]);
    expect(config.provider_name).toBe("");
  });

  it("filters invalid banking partner entries", () => {
    expect(parseBankingPartners(JSON.stringify([
      { bank_name: "Example Bank" },
      { account_name: "Missing bank name" },
      null,
    ]))).toEqual([{ bank_name: "Example Bank" }]);
  });
});
