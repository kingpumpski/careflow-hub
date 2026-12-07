import { useEffect, useMemo, useState } from "react";
import { useAuth } from "@/contexts/AuthContext";
import { supabase } from "@/integrations/supabase/client";
import { getCareFlowDataMode } from "@/modules/offline/data-mode";
import { hasPermission, PERMISSION_CATALOG, ROLE_LABELS, resolveEffectivePermissions, type AppRole, type Permission } from "./permissions";

const SYSTEM_ADMIN_ROLES = new Set<AppRole>(["superuser", "admin"]);
const ALL_PERMISSIONS = new Set<Permission>(PERMISSION_CATALOG.map((permission) => permission.key));
type PermissionRpcRow = { permission_key?: string };
type PermissionRpcResult = { data: PermissionRpcRow[] | null; error: unknown };

async function fetchMyPermissions(): Promise<PermissionRpcResult> {
  const rpc = supabase.rpc.bind(supabase) as unknown as (functionName: "get_my_permissions") => Promise<PermissionRpcResult>;
  return rpc("get_my_permissions");
}

export function usePermissions() {
  const { userRole, roleLoading } = useAuth();
  const roles = useMemo<AppRole[]>(() => (userRole ? [userRole as AppRole] : []), [userRole]);
  const isSystemAdministrator = roles.some((role) => SYSTEM_ADMIN_ROLES.has(role));
  const isOffline = getCareFlowDataMode() === "offline";
  const [serverPermissions, setServerPermissions] = useState<Set<Permission> | null>(null);
  const [permissionLoading, setPermissionLoading] = useState(false);
  const [permissionError, setPermissionError] = useState(false);

  useEffect(() => {
    let active = true;
    if (!userRole || isOffline) {
      setServerPermissions(null);
      setPermissionError(false);
      setPermissionLoading(false);
      return () => { active = false; };
    }

    setPermissionLoading(true);
    setPermissionError(false);
    void (async () => {
      try {
        const { data, error } = await fetchMyPermissions();
        if (!active) return;
        const effective = Array.isArray(data)
          ? data.map((row) => row.permission_key).filter((key): key is Permission => Boolean(key && ALL_PERMISSIONS.has(key as Permission)))
          : [];
        // The online RPC is authoritative. A failed request produces no ordinary
        // user permissions; it must never restore broad client-side role defaults.
        setServerPermissions(error ? new Set() : new Set(effective));
        setPermissionError(Boolean(error));
      } catch {
        if (!active) return;
        setServerPermissions(new Set());
        setPermissionError(true);
      } finally {
        if (active) setPermissionLoading(false);
      }
    })();

    return () => { active = false; };
  }, [userRole, isOffline]);

  const permissions = useMemo(
    () => resolveEffectivePermissions(roles, isSystemAdministrator, isOffline, serverPermissions),
    [roles, isSystemAdministrator, isOffline, serverPermissions],
  );
  const loading = roleLoading || permissionLoading;

  return useMemo(() => ({
    roles,
    roleLabel: roles[0] ? ROLE_LABELS[roles[0]] ?? roles[0] : null,
    loading,
    isSystemAdministrator,
    permissionError,
    permissions,
    can: (permission: Permission) => isSystemAdministrator || permissions.has(permission),
    hasRolePermission: (permission: Permission) => isSystemAdministrator || hasPermission(roles, permission),
  }), [roles, loading, isSystemAdministrator, permissionError, permissions]);
}
