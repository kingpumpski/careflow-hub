import { fireEvent, render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";
import { DocumentLetterheadProfileEditor } from "./DocumentLetterheadProfileEditor";

describe("DocumentLetterheadProfileEditor", () => {
  it("previews inherited facility identity and edits the selected document layout", () => {
    const onChange = vi.fn();
    render(
      <DocumentLetterheadProfileEditor
        profiles={[]}
        onChange={onChange}
        providerName="Example Medical Centre"
        providerAddress="Accra, Ghana"
        providerPhone="+233 20 000 0000"
        accent="#123456"
      />,
    );

    expect(screen.getByText("Example Medical Centre")).toBeTruthy();
    expect(screen.getByText("Accra, Ghana")).toBeTruthy();

    fireEvent.change(screen.getByLabelText("Logo width (mm)"), { target: { value: "30" } });
    expect(onChange).toHaveBeenCalledWith([
      expect.objectContaining({
        document_type: "preauthorization",
        layout: expect.objectContaining({ logo_width_mm: 30 }),
      }),
    ]);
  });

  it("switches document types without changing the organisation identity", () => {
    const onChange = vi.fn();
    render(
      <DocumentLetterheadProfileEditor
        profiles={[]}
        onChange={onChange}
        providerName="Example Medical Centre"
      />,
    );

    fireEvent.change(screen.getByLabelText("Document type"), {
      target: { value: "statement_of_account" },
    });

    expect(screen.getByText("Example Medical Centre")).toBeTruthy();
    expect(screen.getByText("STATEMENT OF ACCOUNT")).toBeTruthy();
  });

  it("disables editing while facility persistence is unavailable", () => {
    render(<DocumentLetterheadProfileEditor profiles={[]} onChange={vi.fn()} disabled />);
    expect(screen.getByLabelText("Document type")).toBeDisabled();
    expect(screen.getByLabelText("Logo width (mm)")).toBeDisabled();
    expect(screen.getByLabelText("Show header separator")).toBeDisabled();
  });
});
