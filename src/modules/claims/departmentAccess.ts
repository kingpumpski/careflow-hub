export type DepartmentAccessRpcResult = {
  data: unknown;
  error: { message: string } | null;
};

export type DepartmentMembershipAccess = {
  facility_id: string;
  department_id: string;
  department_code: string;
  department_name: string;
  is_supervisor: boolean;
};

export type DepartmentPermissionAccess = {
  facility_id: string;
  department_id: string;
  permission_key: string;
  expires_at: string;
};

/**
 * Department membership and permission lookups form one authorization
 * snapshot. If either RPC fails or returns an unexpected payload, discard
 * both results so stale/partial scoped access is never presented to the UI.
 * Database RLS and the claim-case RPCs remain the authoritative enforcement.
 */
export function resolveDepartmentAccessSnapshot(
  memberships: DepartmentAccessRpcResult,
  permissions: DepartmentAccessRpcResult,
): {
  memberships: DepartmentMembershipAccess[];
  permissions: DepartmentPermissionAccess[];
} {
  if (
    memberships.error ||
    permissions.error ||
    !Array.isArray(memberships.data) ||
    !Array.isArray(permissions.data)
  ) {
    return { memberships: [], permissions: [] };
  }

  return {
    memberships: memberships.data as DepartmentMembershipAccess[],
    permissions: permissions.data as DepartmentPermissionAccess[],
  };
}
