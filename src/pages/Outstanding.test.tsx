import { beforeEach, describe, expect, it, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import Outstanding from "./Outstanding";

const { mockUseSupabaseQuery } = vi.hoisted(() => ({
  mockUseSupabaseQuery: vi.fn(),
}));

vi.mock("@/hooks/useSupabaseQuery", () => ({
  useSupabaseQuery: mockUseSupabaseQuery,
}));

vi.mock("@/modules/security/usePermissions", () => ({
  usePermissions: () => ({ can: () => true }),
}));

vi.mock("@/config/databaseCapabilities", () => ({
  databaseCapabilities: { withholdingTaxCertificateReceipts: true },
}));

describe("Outstanding page loading state", () => {
  beforeEach(() => {
    mockUseSupabaseQuery.mockReset();
    mockUseSupabaseQuery
      .mockReturnValueOnce({ data: undefined, isLoading: true, error: null, refetch: vi.fn() })
      .mockReturnValueOnce({ data: undefined, isLoading: true, error: null, refetch: vi.fn() })
      .mockReturnValueOnce({ data: undefined, isLoading: true, error: null, refetch: vi.fn() });
  });

  it("does not present zero balances or an empty state before the receivables source loads", () => {
    render(<Outstanding />);

    expect(screen.getByRole("status")).toHaveTextContent(/Loading certificate-backed insurer receivables/i);
    expect(screen.queryByText(/All-Time Outstanding/i)).not.toBeInTheDocument();
    expect(screen.queryByText(/GH¢ 0\.00/)).not.toBeInTheDocument();
    expect(screen.queryByText(/No outstanding claim-period records/i)).not.toBeInTheDocument();
  });
});
