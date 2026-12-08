import { describe, expect, it } from "vitest";
import { resolveDepartmentAccessSnapshot } from "./departmentAccess";

const memberships = [
  {
    facility_id: "facility-a",
    department_id: "department-a",
    department_code: "CLAIMS",
    department_name: "Claims",
    is_supervisor: false,
  },
];
const permissions = [
  {
    facility_id: "facility-a",
    department_id: "department-a",
    permission_key: "claims.write",
    expires_at: "2026-12-31T23:59:59Z",
  },
];

describe("resolveDepartmentAccessSnapshot", () => {
  it("returns both scoped datasets when both RPCs succeed", () => {
    expect(resolveDepartmentAccessSnapshot(
      { data: memberships, error: null },
      { data: permissions, error: null },
    )).toEqual({ memberships, permissions });
  });

  it("clears both datasets when the membership RPC fails", () => {
    expect(resolveDepartmentAccessSnapshot(
      { data: memberships, error: { message: "membership lookup failed" } },
      { data: permissions, error: null },
    )).toEqual({ memberships: [], permissions: [] });
  });

  it("clears both datasets when the permission RPC fails", () => {
    expect(resolveDepartmentAccessSnapshot(
      { data: memberships, error: null },
      { data: permissions, error: { message: "permission lookup failed" } },
    )).toEqual({ memberships: [], permissions: [] });
  });

  it("clears both datasets when either RPC returns a malformed payload", () => {
    expect(resolveDepartmentAccessSnapshot(
      { data: memberships, error: null },
      { data: null, error: null },
    )).toEqual({ memberships: [], permissions: [] });
  });
});
