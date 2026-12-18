import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { useEffect } from "react";
import { supabase } from "@/integrations/supabase/client";
import { getStoredFacilityId } from "@/features/preauth/services/preauthFacility.service";
import { getCareFlowDataMode } from "@/modules/offline/data-mode";
import { listOffline, type OfflineEntity } from "@/modules/offline/offline-store";
import { enqueueSyncOperation } from "@/modules/offline/sync-queue";
import { isFacilityInfrastructureAvailable, isMissingSchemaError, MissingSchemaError } from "@/lib/schemaFallback";
import { usePermissions } from "@/modules/security/usePermissions";
import { assertDatabaseCapabilityAvailable, assertDirectTableMutationAllowed, DatabaseCapabilityUnavailableError, isDatabaseCapabilityAvailable } from "@/config/databaseTableCapabilities";
import type { Permission } from "@/modules/security";

type TableName = "insurance_companies" | "client_companies" | "doctors" | "procedures" | "patients" | "pre_authorizations" | "preauth_items" | "claims" | "payments" | "withholding_tax" | "notifications" | "profiles" | "user_roles" | "system_settings" | "diagnosis_codes" | "procedure_templates" | "ledger_entries" | "preauth_catalog_items" | "audit_logs" | "preauth_versions" | "preauth_email_log" | "chat_messages" | "claims_settlement_periods" | "claims_settlement_remittances" | "claims_settlement_receipt_months" | "settlement_exceptions" | "settlement_exception_audit_events" | "claims_outstanding_periods" | "withholding_tax_receipts" | "withholding_tax_receipt_corrections" | "claim_diagnosis_drafts" | "claim_cases" | "claim_case_events" | "facilities" | "facility_memberships";

const REALTIME_INVALIDATION_KEYS: Partial<Record<TableName, string[]>> = {
  claims: ["claims", "claims_outstanding_periods", "claims_settlement_periods"],
  payments: ["payments", "claims_outstanding_periods", "ledger_entries"],
  withholding_tax: ["withholding_tax", "claims_outstanding_periods"],
  ledger_entries: ["ledger_entries", "claims_outstanding_periods"],
  system_settings: ["system_settings", "configured-facility-wht-rate"],
  claims_settlement_periods: ["claims_settlement_periods", "claims_outstanding_periods", "withholding-tax-receipts"],
};
const REALTIME_TABLES = Object.keys(REALTIME_INVALIDATION_KEYS) as TableName[];
const OFFLINE_ENTITY_BY_TABLE: Partial<Record<TableName, OfflineEntity>> = {
  insurance_companies: "insurance_companies", doctors: "doctors", procedures: "procedures", patients: "patients",
  system_settings: "system_settings", diagnosis_codes: "diagnosis_codes", preauth_catalog_items: "preauth_catalog_items",
  pre_authorizations: "preauthorizations", preauth_items: "preauth_items", claims_settlement_periods: "claims_settlement_periods",
  settlement_exceptions: "settlement_exceptions", settlement_exception_audit_events: "settlement_exception_audit_events",
};
const STALE_TIME_MS = 60_000;
const GC_TIME_MS = 10 * 60_000;

const READ_PERMISSIONS_BY_TABLE: Partial<Record<TableName, Permission[]>> = {
  insurance_companies: ["masterdata.write", "claims.read", "payments.read", "preauth.read", "reports.read", "analytics.read"],
  client_companies: ["masterdata.write", "claims.read"], doctors: ["masterdata.write"], procedures: ["masterdata.write", "claims.read"],
  patients: ["claims.read", "preauth.read"], pre_authorizations: ["preauth.read"], preauth_items: ["preauth.read"],
  preauth_versions: ["preauth.read"], preauth_email_log: ["preauth.read"], claims: ["claims.read"], payments: ["payments.read"],
  withholding_tax: ["payments.read", "ledger.read", "reports.read"], withholding_tax_receipts: ["payments.read", "ledger.read"], withholding_tax_receipt_corrections: ["payments.read", "ledger.read"], system_settings: ["settings.manage"],
  diagnosis_codes: ["preauth.read", "claims.read"], procedure_templates: ["preauth.read"], preauth_catalog_items: ["preauth.read", "claims.read"],
  ledger_entries: ["ledger.read", "reports.read"], audit_logs: ["audit.read"], user_roles: ["users.manage"],
  claims_settlement_periods: ["payments.read", "claims.settlement.read", "reports.read"], claims_settlement_remittances: ["payments.read", "claims.settlement.read"], claims_settlement_receipt_months: ["payments.read", "claims.settlement.read"], settlement_exceptions: ["payments.read", "claims.settlement.read"], settlement_exception_audit_events: ["payments.read", "claims.settlement.read"],
  claims_outstanding_periods: ["claims.read"],
  claim_diagnosis_drafts: ["claims.read"],
};

const WRITE_PERMISSIONS_BY_TABLE: Partial<Record<TableName, Permission[]>> = {
  insurance_companies: ["masterdata.write"], client_companies: ["masterdata.write"], doctors: ["masterdata.write"], procedures: ["masterdata.write"],
  diagnosis_codes: ["masterdata.write"], procedure_templates: ["masterdata.write"], preauth_catalog_items: ["masterdata.write"],
  patients: ["claims.write", "preauth.write"], pre_authorizations: ["preauth.write"], preauth_items: ["preauth.write"],
  preauth_versions: ["preauth.write"], preauth_email_log: ["preauth.write"], claims: ["claims.write"], payments: ["payments.write"],
  withholding_tax: ["payments.write"], ledger_entries: ["ledger.write"], user_roles: ["users.manage"], system_settings: ["settings.manage"],
  claims_settlement_periods: ["payments.write", "claims.settlement.write"], settlement_exceptions: ["payments.write", "claims.settlement.write"], settlement_exception_audit_events: ["payments.write", "claims.settlement.write"],
};

function assertMutationPermission(table: TableName, permissionsLoading: boolean, can: (permission: Permission) => boolean, overridePermission?: Permission) {
  if (permissionsLoading) throw new Error("Permissions are still loading. Please try again in a moment.");
  const required = overridePermission ? [overridePermission] : WRITE_PERMISSIONS_BY_TABLE[table];
  if (required && !required.some((permission) => can(permission))) throw new Error("You do not have permission to modify this resource.");
}

function scopeInsertValues(table: TableName, values: Record<string, any>) {
  if (table !== "pre_authorizations" && table !== "claims_settlement_periods" && table !== "settlement_exceptions" && table !== "settlement_exception_audit_events") return values;
  const facilityId = getStoredFacilityId();
  if (!facilityId) { if (!isFacilityInfrastructureAvailable()) return values; throw new Error("Facility context is required before creating a record."); }
  if (values.facility_id && values.facility_id !== facilityId) throw new Error("The selected facility does not match the current context.");
  return { ...values, facility_id: facilityId };
}

async function listOfflineTable(table: TableName, options?: { orderBy?: string; filters?: Record<string, any>; limit?: number }) {
  const entity = OFFLINE_ENTITY_BY_TABLE[table]; if (!entity) return [];
  let rows = await listOffline<Record<string, any>>(entity);
  if (options?.filters) rows = rows.filter((row) => Object.entries(options.filters!).every(([key, value]) => row[key] === value));
  if (options?.orderBy) rows.sort((a, b) => String(b[options.orderBy!] ?? "").localeCompare(String(a[options.orderBy!] ?? "")));
  else rows.sort((a, b) => String(b.created_at ?? b.updated_at ?? "").localeCompare(String(a.created_at ?? a.updated_at ?? "")));
  return options?.limit ? rows.slice(0, options.limit) : rows;
}

export function useSupabaseQuery(table: TableName, options?: { select?: string; orderBy?: string; filters?: Record<string, any>; enabled?: boolean; limit?: number; missingSchemaBehavior?: "empty" | "error" }) {
  const queryClient = useQueryClient(); const offline = getCareFlowDataMode() === "offline";
  const { can, loading: permissionsLoading } = usePermissions(); const enabled = options?.enabled ?? true;
  const requiredPermissions = READ_PERMISSIONS_BY_TABLE[table];
  const permissionAllowed = !requiredPermissions || requiredPermissions.some((permission) => can(permission));
  const queryEnabled = enabled && !permissionsLoading && permissionAllowed && (offline || isDatabaseCapabilityAvailable(table));
  useEffect(() => {
    if (!queryEnabled || offline || !REALTIME_TABLES.includes(table)) return;
    const channel = supabase.channel(`realtime-${table}`).on("postgres_changes", { event: "*", schema: "public", table }, () => {
      for (const key of REALTIME_INVALIDATION_KEYS[table] ?? [table]) {
        void queryClient.invalidateQueries({ queryKey: [key] });
      }
    }).subscribe();
    return () => { supabase.removeChannel(channel); };
  }, [table, queryClient, offline, queryEnabled]);
  return useQuery({
    queryKey: [table, options?.select, options?.orderBy, options?.filters, options?.limit, options?.missingSchemaBehavior, offline, queryEnabled], enabled: queryEnabled,
    queryFn: async () => {
      if (offline) return listOfflineTable(table, options);
      assertDatabaseCapabilityAvailable(table);
      let query = ((supabase as any).from(table)).select(options?.select || "*");
      if (options?.filters) Object.entries(options.filters).forEach(([key, value]) => { query = query.eq(key, value); });
      query = options?.orderBy ? query.order(options.orderBy, { ascending: false }) : table === "claims_settlement_receipt_months" ? query.order("receipt_month", { ascending: false }) : table === "claims_outstanding_periods" ? query.order("period_year", { ascending: false }).order("period_month", { ascending: false }) : table === "audit_logs" ? query.order("changed_at", { ascending: false }) : table === "system_settings" ? query.order("updated_at", { ascending: false }) : table === "preauth_items" ? query.order("id", { ascending: false }) : query.order("created_at", { ascending: false });
      if (options?.limit) query = query.limit(options.limit);
      const { data, error } = await query;
      if (error) { if (isMissingSchemaError(error)) { if (options?.missingSchemaBehavior === "error") throw new MissingSchemaError(table); return []; } throw error; }
      return data;
    }, staleTime: STALE_TIME_MS, gcTime: GC_TIME_MS, retry: (failureCount, error) => !(error instanceof MissingSchemaError) && !(error instanceof DatabaseCapabilityUnavailableError) && !isMissingSchemaError(error) && failureCount < 1, refetchOnWindowFocus: false,
  });
}

function validateOfflineSettlementUpdate(existing: Record<string, any>, values: Record<string, any>) {
  const currentStatus = String(existing.settlement_status ?? "awaiting_payment"); const nextStatus = String(values.settlement_status ?? currentStatus);
  const allowed = (currentStatus === "awaiting_payment" && nextStatus === "payment_advice_received") || (currentStatus === "payment_advice_received" && nextStatus === "reconciled") || currentStatus === nextStatus;
  if (!allowed) throw new Error(`Invalid settlement transition: ${currentStatus} → ${nextStatus}.`);
  if (currentStatus === "reconciled") {
    const protectedFields = ["insurance_company_id", "period_start", "period_end", "period_type", "total_claims_submitted", "withholding_tax_rate", "provisional_withholding_tax", "payment_received", "rejection_amount", "actual_withholding_tax", "payment_advice_reference", "payment_advice_date", "withholding_tax_variance", "settlement_status"];
    if (protectedFields.some((field) => Object.prototype.hasOwnProperty.call(values, field))) throw new Error("A reconciled settlement is immutable and cannot be changed.");
  }
  if (nextStatus === "payment_advice_received") { const merged = { ...existing, ...values }; if (merged.payment_received == null || merged.rejection_amount == null || merged.actual_withholding_tax == null || !String(merged.payment_advice_reference ?? "").trim() || !merged.payment_advice_date) throw new Error("Payment advice requires payment, rejection, actual WHT, advice reference, and advice date."); }
  if (nextStatus === "reconciled") { const merged = { ...existing, ...values }; if (!merged.confirmed_by || !merged.confirmed_at || merged.payment_received == null || merged.rejection_amount == null || merged.actual_withholding_tax == null || !String(merged.payment_advice_reference ?? "").trim() || !merged.payment_advice_date) throw new Error("Settlement reconciliation requires complete payment advice and confirmation details."); }
}

export function useSupabaseInsert(table: TableName) {
  const queryClient = useQueryClient(); const { can, loading: permissionsLoading } = usePermissions();
  return useMutation({
    mutationFn: async (values: Record<string, any>) => {
      assertDirectTableMutationAllowed(table);
      assertMutationPermission(table, permissionsLoading, can);
      if (getCareFlowDataMode() === "offline") {
        const entity = OFFLINE_ENTITY_BY_TABLE[table]; if (!entity) throw new Error(`Offline storage is not configured for ${table}.`);
        const record = { id: values.id || crypto.randomUUID(), ...scopeInsertValues(table, values) };
        const { putOffline } = await import("@/modules/offline/offline-store"); await putOffline(entity, record);
        await enqueueSyncOperation({ table, type: "insert", recordId: record.id, payload: record }); return record;
      }
      assertDatabaseCapabilityAvailable(table);
      const { data, error } = await ((supabase as any).from(table)).insert(scopeInsertValues(table, values)).select().single(); if (error) throw error; return data;
    }, onSuccess: () => queryClient.invalidateQueries({ queryKey: [table] }),
  });
}

export function useSupabaseBulkInsert(table: TableName) {
  const queryClient = useQueryClient(); const { can, loading: permissionsLoading } = usePermissions();
  return useMutation({
    mutationFn: async (rows: Record<string, any>[]) => {
      assertDirectTableMutationAllowed(table);
      assertMutationPermission(table, permissionsLoading, can);
      if (getCareFlowDataMode() === "offline") {
        const entity = OFFLINE_ENTITY_BY_TABLE[table]; if (!entity) throw new Error(`Offline storage is not configured for ${table}.`);
        const { putManyOffline } = await import("@/modules/offline/offline-store");
        const scopedRows = rows.map((row) => ({ id: row.id || crypto.randomUUID(), ...scopeInsertValues(table, row) }));
        await putManyOffline(entity, scopedRows); await Promise.all(scopedRows.map((record) => enqueueSyncOperation({ table, type: "insert", recordId: record.id, payload: record }))); return scopedRows;
      }
      assertDatabaseCapabilityAvailable(table);
      const { data, error } = await ((supabase as any).from(table)).insert(rows.map((row) => scopeInsertValues(table, row))).select(); if (error) throw error; return data;
    }, onSuccess: () => queryClient.invalidateQueries({ queryKey: [table] }),
  });
}

function normalizePreauthTransitionState(values: Record<string, any>) {
  const raw = String(values.current_state ?? values.status ?? ""); const map: Record<string, string> = { draft: "Draft", pending: "PendingApproval", pendingapproval: "PendingApproval", approved: "Approved", rejected: "Rejected", completed: "Completed" };
  return map[raw.toLowerCase()] ?? raw;
}
const PREAUTH_STATES = ["Draft", "PendingApproval", "Approved", "Rejected", "Completed"] as const;

async function queueOfflinePreauthTransition(id: string, values: Record<string, any>) {
  const entity = OFFLINE_ENTITY_BY_TABLE.pre_authorizations; if (!entity) throw new Error("Offline pre-authorization storage is not configured.");
  const { getOffline, putOffline } = await import("@/modules/offline/offline-store"); const existing = await getOffline<Record<string, any>>(entity, id);
  if (!existing) throw new Error(`Offline pre-authorization ${id} was not found.`);
  const targetState = normalizePreauthTransitionState(values); if (!PREAUTH_STATES.includes(targetState as typeof PREAUTH_STATES[number])) throw new Error(`Invalid pre-authorization state: ${targetState}`);
  const currentRaw = String(existing.current_state ?? existing.status ?? "Draft").toLowerCase(); const current = currentRaw === "pending" ? "PendingApproval" : currentRaw ? currentRaw.charAt(0).toUpperCase() + currentRaw.slice(1) : "Draft";
  const allowed: Record<string, string[]> = { Draft: ["PendingApproval"], PendingApproval: ["Approved", "Rejected", "Draft"], Approved: ["Completed", "Rejected"], Rejected: ["Draft"], Completed: [] };
  if (!allowed[current]?.includes(targetState)) throw new Error(`Invalid pre-authorization transition: ${current} → ${targetState}.`);
  if (targetState === "Rejected" && !String(values.rejection_reason ?? values.note ?? "").trim()) throw new Error("A rejection reason is required.");
  const status = targetState === "PendingApproval" ? "pending" : targetState.toLowerCase(); const now = new Date().toISOString();
  const record = { ...existing, current_state: targetState, status, ...(targetState === "PendingApproval" ? { submitted_at: existing.submitted_at ?? now } : {}), ...(targetState === "Approved" ? { approved_at: now } : {}), ...(targetState === "Rejected" ? { rejection_reason: String(values.rejection_reason ?? values.note).trim() } : {}), updated_at: now };
  await putOffline(entity, record); await enqueueSyncOperation({ table: "pre_authorizations", type: "rpc", recordId: id, rpcName: "transition_preauthorization_atomic", rpcArgs: { p_preauth_id: id, p_target_state: targetState, p_note: values.rejection_reason ?? values.note ?? null }, facilityId: (record as any).facility_id });
  return record;
}

export function useSupabaseUpdate(table: TableName) {
  const queryClient = useQueryClient(); const { can, loading: permissionsLoading } = usePermissions();
  return useMutation({
    mutationFn: async ({ id, ...values }: Record<string, any>) => {
      assertDirectTableMutationAllowed(table);
      const targetState = table === "pre_authorizations" && (Object.prototype.hasOwnProperty.call(values, "current_state") || Object.prototype.hasOwnProperty.call(values, "status")) ? normalizePreauthTransitionState(values) : null;
      assertMutationPermission(table, permissionsLoading, can, targetState === "Approved" ? "preauth.approve" : undefined);
      const offline = getCareFlowDataMode() === "offline";
      if (targetState) {
        if (offline) return queueOfflinePreauthTransition(id, values);
        if (!PREAUTH_STATES.includes(targetState as typeof PREAUTH_STATES[number])) throw new Error(`Invalid pre-authorization state: ${targetState}`);
        const { data, error } = await (supabase.rpc as any)("transition_preauthorization_atomic", { p_preauth_id: id, p_target_state: targetState, p_note: values.rejection_reason ?? values.note ?? null });
        if (error) throw error; return data;
      }
      if (offline) {
        const entity = OFFLINE_ENTITY_BY_TABLE[table]; if (!entity) throw new Error(`Offline storage is not configured for ${table}.`);
        const { getOffline, putOffline } = await import("@/modules/offline/offline-store"); const existing = await getOffline<Record<string, any>>(entity, id);
        if (!existing) throw new Error(`Offline record ${id} was not found.`); if (table === "claims_settlement_periods") validateOfflineSettlementUpdate(existing, values);
        const baseVersion = existing.updated_at ?? existing.updatedAt; const record = { ...existing, ...values, id, updated_at: new Date().toISOString() };
        await putOffline(entity, record); await enqueueSyncOperation({ table, type: "update", recordId: id, payload: record, ...(baseVersion != null ? { baseVersion } : {}) }); return record;
      }
      assertDatabaseCapabilityAvailable(table);
      const { data, error } = await ((supabase as any).from(table)).update(values).eq("id", id).select().single(); if (error) throw error; return data;
    }, onSuccess: () => queryClient.invalidateQueries({ queryKey: [table] }),
  });
}

export function useSupabaseDelete(table: TableName) {
  const queryClient = useQueryClient(); const { can, loading: permissionsLoading } = usePermissions();
  return useMutation({
    mutationFn: async (id: string) => {
      assertDirectTableMutationAllowed(table);
      assertMutationPermission(table, permissionsLoading, can);
      if (getCareFlowDataMode() === "offline") {
        const entity = OFFLINE_ENTITY_BY_TABLE[table]; if (!entity) throw new Error(`Offline storage is not configured for ${table}.`);
        const { getOffline, deleteOffline } = await import("@/modules/offline/offline-store"); const existing = await getOffline<Record<string, any>>(entity, id);
        if (!existing) throw new Error(`Offline record ${id} was not found.`); const baseVersion = existing.updated_at ?? existing.updatedAt;
        await deleteOffline(entity, id); await enqueueSyncOperation({ table, type: "delete", recordId: id, payload: existing, ...(baseVersion != null ? { baseVersion } : {}) }); return;
      }
      assertDatabaseCapabilityAvailable(table);
      const { error } = await ((supabase as any).from(table)).delete().eq("id", id); if (error) throw error;
    }, onSuccess: () => queryClient.invalidateQueries({ queryKey: [table] }),
  });
}
