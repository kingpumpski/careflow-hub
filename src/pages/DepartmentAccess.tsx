import { useEffect, useMemo, useRef, useState, type FormEvent } from "react";
import { ShieldCheck, Users, Building2, RefreshCw, UserPlus, KeyRound, Ban } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { toast } from "@/hooks/use-toast";
import { useSupabaseQuery } from "@/hooks/useSupabaseQuery";
import { useAuth } from "@/contexts/AuthContext";
import { databaseCapabilities } from "@/config/databaseCapabilities";
import { getCareFlowDataMode } from "@/modules/offline/data-mode";
import { supabase } from "@/integrations/supabase/client";

type RpcResult = { data: unknown; error: { message: string } | null };
type Facility = { id: string; name: string; code: string; active: boolean };
type FacilityMembership = { id: string; facility_id: string; user_id: string; status: string; role: string; full_name: string; email: string | null };
type Department = { id: string; facility_id: string; code: string; name: string; active: boolean };
type MyDepartment = { facility_id: string; facility_name: string; department_id: string; department_code: string; department_name: string; is_supervisor: boolean };
type DepartmentMember = { user_id: string; full_name: string; email: string | null; active: boolean; is_supervisor: boolean; created_at: string };
type PermissionGrant = { id: string; authority_id: string; user_id: string; permission_key: string; granted_by: string; reason: string; created_at: string; expires_at: string; revoked_at: string | null; revoked_by: string | null; revoke_reason: string | null; status: "active" | "expired" | "revoked" };
type DelegationAuthority = { id: string; supervisor_user_id: string; supervisor_membership_id: string; permission_key: string; granted_by: string; reason: string; created_at: string; expires_at: string; revoked_at: string | null; revoked_by: string | null; revoke_reason: string | null; status: "active" | "expired" | "revoked" };
type AllowlistedPermission = { permission_key: string; enabled: boolean; configured_by: string | null; configured_at: string | null; reason: string | null };

const rpc = (name: string, args?: Record<string, unknown>): Promise<RpcResult> =>
  (supabase.rpc as unknown as (functionName: string, parameters?: Record<string, unknown>) => Promise<RpcResult>)(name, args ?? {});
const dateTimeLocal = (days = 30) => {
  const value = new Date(Date.now() + days * 86400000);
  value.setMinutes(value.getMinutes() - value.getTimezoneOffset());
  return value.toISOString().slice(0, 16);
};

export default function DepartmentAccess() {
  const offline = getCareFlowDataMode() === "offline";
  const { userRole, user } = useAuth();
  const isSuperuser = userRole === "superuser";
  const enabled = databaseCapabilities.departmentDelegation && !offline;
  const { data: facilityData } = useSupabaseQuery("facilities", { orderBy: "name", enabled: enabled && isSuperuser });
  const facilities = useMemo(() => (facilityData ?? []) as Facility[], [facilityData]);
  const [myDepartments, setMyDepartments] = useState<MyDepartment[]>([]);
  const [departments, setDepartments] = useState<Department[]>([]);
  const [members, setMembers] = useState<DepartmentMember[]>([]);
  const [grants, setGrants] = useState<PermissionGrant[]>([]);
  const [authorities, setAuthorities] = useState<DelegationAuthority[]>([]);
  const [allowlist, setAllowlist] = useState<AllowlistedPermission[]>([]);
  const [facilityMembers, setFacilityMembers] = useState<FacilityMembership[]>([]);
  const [facilityId, setFacilityId] = useState("");
  const [departmentId, setDepartmentId] = useState("");
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const departmentRequestRef = useRef(0);
  const [departmentForm, setDepartmentForm] = useState({ code: "", name: "", reason: "Create department for operational access management" });
  const [memberForm, setMemberForm] = useState({ user_id: "", is_supervisor: false });
  const [authorityForm, setAuthorityForm] = useState({ supervisor_user_id: "", permission_key: "claims.read", expires_at: dateTimeLocal(90), reason: "Authorize scoped Claims permission delegation" });
  const [grantForm, setGrantForm] = useState({ user_id: "", permission_key: "claims.read", expires_at: dateTimeLocal(30), reason: "Department-scoped operational access" });
  const [allowReason, setAllowReason] = useState("Approved Claims department permission");
  const profileById = useMemo(() => new Map([...facilityMembers, ...members].map((profile) => [profile.user_id, profile])), [facilityMembers, members]);

  const selectedDepartment = departments.find((item) => item.id === departmentId) ?? null;
  const myDepartment = myDepartments.find((item) => item.department_id === departmentId) ?? null;
  const canAdminister = isSuperuser;
  const canSupervise = Boolean(myDepartment?.is_supervisor);
  const activeMembers = members.filter((member) => member.active);
  const permissionKeys = ["claims.read", "claims.write"] as const;
  const labelUser = (id: string) => {
    const profile = profileById.get(id);
    return profile?.full_name || profile?.email || id;
  };

  const load = async (nextFacilityId = facilityId, nextDepartmentId = departmentId) => {
    if (!enabled) { setLoading(false); return; }
    const requestId = ++departmentRequestRef.current;
    setLoading(true);
    setDepartments([]);
    setMembers([]);
    setGrants([]);
    setAuthorities([]);
    try {
      const [mine, permissions] = await Promise.all([
        rpc("get_my_department_memberships"),
        isSuperuser ? rpc("get_department_delegable_permissions") : Promise.resolve({ data: [], error: null }),
      ]);
      if (requestId !== departmentRequestRef.current) return;
      if (mine.error) throw new Error(mine.error.message);
      const mineRows = Array.isArray(mine.data) ? mine.data as MyDepartment[] : [];
      setMyDepartments(mineRows);
      if (isSuperuser && !nextFacilityId && facilities.length) nextFacilityId = facilities[0].id;
      if (!isSuperuser && !nextFacilityId && mineRows.length) nextFacilityId = mineRows[0].facility_id;
      if (permissions.error) throw new Error(permissions.error.message);
      setAllowlist(Array.isArray(permissions.data) ? permissions.data as AllowlistedPermission[] : []);
      if (nextFacilityId) {
        setFacilityId(nextFacilityId);
        const depResult = isSuperuser
          ? await rpc("get_facility_departments", { p_facility_id: nextFacilityId })
          : { data: mineRows.filter((item) => item.facility_id === nextFacilityId).map((item) => ({ id: item.department_id, facility_id: item.facility_id, code: item.department_code, name: item.department_name, active: true })), error: null };
        if (requestId !== departmentRequestRef.current) return;
        if (depResult.error) throw new Error(depResult.error.message);
        const depRows = Array.isArray(depResult.data) ? depResult.data as Department[] : [];
        setDepartments(depRows);
        if (!depRows.some((item) => item.id === nextDepartmentId)) nextDepartmentId = depRows[0]?.id ?? "";
      } else {
        setDepartments([]);
        nextDepartmentId = "";
      }
      setDepartmentId(nextDepartmentId);
      if (nextDepartmentId) {
        const [memberResult, grantResult, authorityResult] = await Promise.all([
          rpc("get_department_member_directory", { p_department_id: nextDepartmentId }),
          rpc("get_department_permission_grant_history", { p_department_id: nextDepartmentId }),
          rpc("get_department_permission_delegation_authority_history", { p_department_id: nextDepartmentId }),
        ]);
        if (requestId !== departmentRequestRef.current) return;
        if (memberResult.error) throw new Error(memberResult.error.message);
        if (grantResult.error) throw new Error(grantResult.error.message);
        if (authorityResult.error) throw new Error(authorityResult.error.message);
        setMembers(Array.isArray(memberResult.data) ? memberResult.data as DepartmentMember[] : []);
        setGrants(Array.isArray(grantResult.data) ? grantResult.data as PermissionGrant[] : []);
        setAuthorities(Array.isArray(authorityResult.data) ? authorityResult.data as DelegationAuthority[] : []);
      } else {
        setMembers([]); setGrants([]); setAuthorities([]);
      }
    } catch (cause) {
      if (requestId !== departmentRequestRef.current) return;
      toast({ title: "Unable to load department access", description: cause instanceof Error ? cause.message : "The department access data could not be loaded.", variant: "destructive" });
      setMyDepartments([]);
      setAllowlist([]);
      setDepartments([]);
      setMembers([]);
      setGrants([]);
      setAuthorities([]);
    } finally {
      if (requestId === departmentRequestRef.current) setLoading(false);
    }
  };

  useEffect(() => {
    if (!enabled) { setLoading(false); return; }
    void load("", "");
    // Initial hydration only; selection changes are handled by explicit handlers.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [enabled, isSuperuser, facilities.length]);

  useEffect(() => {
    if (!enabled || !isSuperuser || !facilityId) { setFacilityMembers([]); return; }
    let active = true;
    const fetchMembers = async () => {
      const result = await rpc("get_facility_member_directory", { p_facility_id: facilityId });
      if (!active) return;
      if (result.error) {
        toast({ title: "Unable to load facility member directory", description: result.error.message, variant: "destructive" });
        setFacilityMembers([]);
      } else {
        const rows = Array.isArray(result.data) ? result.data as Array<{ membership_id: string; user_id: string; full_name: string; email: string | null; membership_role: string }> : [];
        setFacilityMembers(rows.map((row) => ({ id: row.membership_id, facility_id: facilityId, user_id: row.user_id, status: "active", role: row.membership_role, full_name: row.full_name, email: row.email })));
      }
    };
    void fetchMembers();
    return () => { active = false; };
  }, [enabled, isSuperuser, facilityId]);

  const selectDepartment = async (id: string) => {
    const requestId = ++departmentRequestRef.current;
    setDepartmentId(id);
    setMembers([]);
    setGrants([]);
    setAuthorities([]);
    if (!id) { setLoading(false); return; }
    setLoading(true);
    try {
      const [m, g, a] = await Promise.all([
        rpc("get_department_member_directory", { p_department_id: id }),
        rpc("get_department_permission_grant_history", { p_department_id: id }),
        rpc("get_department_permission_delegation_authority_history", { p_department_id: id }),
      ]);
      if (requestId !== departmentRequestRef.current) return;
      if (m.error) throw new Error(m.error.message);
      if (g.error) throw new Error(g.error.message);
      if (a.error) throw new Error(a.error.message);
      setMembers(Array.isArray(m.data) ? m.data as DepartmentMember[] : []);
      setGrants(Array.isArray(g.data) ? g.data as PermissionGrant[] : []);
      setAuthorities(Array.isArray(a.data) ? a.data as DelegationAuthority[] : []);
    } catch (cause) {
      if (requestId !== departmentRequestRef.current) return;
      toast({ title: "Unable to load department", description: cause instanceof Error ? cause.message : "The department could not be loaded.", variant: "destructive" });
      setMembers([]);
      setGrants([]);
      setAuthorities([]);
    } finally {
      if (requestId === departmentRequestRef.current) setLoading(false);
    }
  };

  const runAction = async (name: string, args: Record<string, unknown>, success: string, refresh = true) => {
    if (busy) return;
    setBusy(true);
    try {
      const result = await rpc(name, args);
      if (result.error) throw new Error(result.error.message);
      toast({ title: success });
      if (refresh) await load(facilityId, departmentId);
    } catch (cause) {
      toast({ title: "Department access change failed", description: cause instanceof Error ? cause.message : "The request was rejected.", variant: "destructive" });
    } finally { setBusy(false); }
  };

  const createDepartment = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!facilityId || !departmentForm.code.trim() || !departmentForm.name.trim() || !departmentForm.reason.trim()) return;
    await runAction("create_facility_department", { p_facility_id: facilityId, p_code: departmentForm.code.trim().toUpperCase(), p_name: departmentForm.name.trim(), p_reason: departmentForm.reason.trim() }, "Department created");
    setDepartmentForm({ code: "", name: "", reason: "Create department for operational access management" });
  };
  const saveMember = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!departmentId || !memberForm.user_id) return;
    await runAction("set_department_member", { p_department_id: departmentId, p_user_id: memberForm.user_id, p_active: true, p_is_supervisor: memberForm.is_supervisor, p_reason: "Assign explicit department membership and scope" }, "Department membership saved");
    setMemberForm({ user_id: "", is_supervisor: false });
  };
  const configurePermission = async (permissionKey: string, active: boolean) => {
    await runAction("set_department_delegable_permission", { p_permission_key: permissionKey, p_enabled: active, p_reason: allowReason.trim() || "Approved permission allowlist change" }, active ? "Permission enabled for delegation" : "Permission removed from delegation allowlist");
  };
  const issueAuthority = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!departmentId || !authorityForm.supervisor_user_id || !authorityForm.reason.trim()) return;
    await runAction("set_department_permission_delegation_authority", { p_department_id: departmentId, p_supervisor_user_id: authorityForm.supervisor_user_id, p_permission_key: authorityForm.permission_key, p_expires_at: new Date(authorityForm.expires_at).toISOString(), p_reason: authorityForm.reason.trim() }, "Delegation authority issued");
  };
  const revokeAuthority = async (id: string) => {
    const reason = window.prompt("Reason for revoking this delegation authority:");
    if (reason?.trim()) await runAction("revoke_department_permission_delegation_authority", { p_authority_id: id, p_reason: reason.trim() }, "Delegation authority revoked");
  };
  const grantPermission = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!departmentId || !grantForm.user_id || !grantForm.reason.trim()) return;
    await runAction("grant_department_permission", { p_department_id: departmentId, p_recipient_user_id: grantForm.user_id, p_permission_key: grantForm.permission_key, p_expires_at: new Date(grantForm.expires_at).toISOString(), p_reason: grantForm.reason.trim() }, "Department permission granted");
  };
  const revokeGrant = async (id: string) => {
    const reason = window.prompt("Reason for revoking this department permission:");
    if (reason?.trim()) await runAction("revoke_department_permission_grant", { p_grant_id: id, p_reason: reason.trim() }, "Department permission revoked");
  };

  if (!enabled) return <div className="stat-card space-y-2 py-10 text-center"><ShieldCheck className="mx-auto h-8 w-8 text-muted-foreground" /><h1 className="text-lg font-semibold">Department access administration is not enabled</h1><p className="text-sm text-muted-foreground">This feature remains disabled until the department delegation migration and its production permission checks have been reviewed and released. No database changes are made from this screen.</p></div>;
  if (loading && !departments.length && !myDepartments.length) return <div className="stat-card py-10 text-center text-sm text-muted-foreground">Loading department access…</div>;

  return <div className="min-w-0 space-y-6">
    <header className="page-header flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between"><div><h1 className="page-title">Department Access</h1><p className="page-description">Manage explicit department membership, supervisor authority and time-limited permission grants.</p></div><Button variant="outline" onClick={() => void load()} disabled={loading || busy}><RefreshCw className={`mr-2 h-4 w-4 ${loading ? "animate-spin" : ""}`} />Refresh</Button></header>
    {offline && <div role="alert" className="rounded-md border p-3 text-sm">Department access requires an online connection.</div>}
    {isSuperuser && <section className="stat-card space-y-3"><div className="flex items-center gap-2"><Building2 className="h-5 w-5" /><h2 className="font-semibold">Facility and department</h2></div><Label htmlFor="department-facility">Facility</Label><select id="department-facility" value={facilityId} onChange={(event) => { setFacilityId(event.target.value); void load(event.target.value, ""); }} className="w-full rounded-md border bg-background px-3 py-2 text-sm"><option value="">Select facility</option>{facilities.filter((f) => f.active).map((f) => <option key={f.id} value={f.id}>{f.name} ({f.code})</option>)}</select><form className="grid gap-3 sm:grid-cols-3" onSubmit={(event) => void createDepartment(event)}><div className="space-y-1"><Label htmlFor="department-code">Department code</Label><Input id="department-code" maxLength={24} required value={departmentForm.code} onChange={(event) => setDepartmentForm((old) => ({ ...old, code: event.target.value.toUpperCase() }))} placeholder="CLAIMS" /></div><div className="space-y-1"><Label htmlFor="department-name">Department name</Label><Input id="department-name" maxLength={100} required value={departmentForm.name} onChange={(event) => setDepartmentForm((old) => ({ ...old, name: event.target.value }))} placeholder="Claims Department" /></div><div className="space-y-1"><Label htmlFor="department-reason">Reason</Label><Input id="department-reason" required value={departmentForm.reason} onChange={(event) => setDepartmentForm((old) => ({ ...old, reason: event.target.value }))} /></div><div className="sm:col-span-3"><Button type="submit" disabled={busy || !facilityId}><Building2 className="mr-2 h-4 w-4" />Create department</Button></div></form></section>}
    <section className="stat-card space-y-3"><div className="flex items-center gap-2"><Users className="h-5 w-5" /><h2 className="font-semibold">Department workspace</h2></div>{!isSuperuser && <p className="text-xs text-muted-foreground">Only departments where you have an active membership are available here.</p>}<div className="grid gap-3 sm:grid-cols-2"><div className="space-y-1"><Label htmlFor="department-select-facility">Facility</Label><select id="department-select-facility" value={facilityId} onChange={(event) => { setFacilityId(event.target.value); void load(event.target.value, ""); }} className="w-full rounded-md border bg-background px-3 py-2 text-sm"><option value="">Select facility</option>{(isSuperuser ? facilities.filter((f) => f.active) : [...new Map(myDepartments.map((d) => [d.facility_id, d])).values()]).map((f) => <option key={f.id ?? f.facility_id} value={f.id ?? f.facility_id}>{f.name ?? f.facility_name}</option>)}</select></div><div className="space-y-1"><Label htmlFor="department-select">Department</Label><select id="department-select" value={departmentId} onChange={(event) => void selectDepartment(event.target.value)} className="w-full rounded-md border bg-background px-3 py-2 text-sm"><option value="">Select department</option>{departments.filter((d) => d.active).map((d) => <option key={d.id} value={d.id}>{d.name} ({d.code})</option>)}</select></div></div>{selectedDepartment && <div className="flex items-center gap-2"><Badge variant="outline">{selectedDepartment.code}</Badge><span className="text-sm font-medium">{selectedDepartment.name}</span>{canSupervise && <Badge>Department supervisor</Badge>}</div>}</section>
    {selectedDepartment && <section className="stat-card space-y-4"><div className="flex items-center gap-2"><Users className="h-5 w-5" /><h2 className="font-semibold">Membership and supervisor designation</h2><Badge variant="outline">{members.length} records</Badge></div>{canAdminister && <form className="grid gap-3 sm:grid-cols-[1fr_auto_auto]" onSubmit={(event) => void saveMember(event)}><div className="space-y-1"><Label htmlFor="department-member">Active facility member</Label><select id="department-member" required value={memberForm.user_id} onChange={(event) => setMemberForm((old) => ({ ...old, user_id: event.target.value }))} className="w-full rounded-md border bg-background px-3 py-2 text-sm"><option value="">Select user</option>{facilityMembers.filter((m) => !members.some((existing) => existing.user_id === m.user_id && existing.active)).map((m) => <option key={m.user_id} value={m.user_id}>{labelUser(m.user_id)} — {m.user_id.slice(0, 8)}</option>)}</select></div><label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={memberForm.is_supervisor} onChange={(event) => setMemberForm((old) => ({ ...old, is_supervisor: event.target.checked }))} /> Designate supervisor</label><div className="flex items-end"><Button type="submit" disabled={busy || !memberForm.user_id}><UserPlus className="mr-2 h-4 w-4" />Add member</Button></div></form>}{members.length ? <div className="overflow-x-auto"><table className="data-table min-w-[620px]"><thead><tr><th>User</th><th>Status</th><th>Department authority</th><th>Action</th></tr></thead><tbody>{members.map((m) => <tr key={m.user_id}><td><div className="font-medium">{labelUser(m.user_id)}</div><div className="text-xs text-muted-foreground">{m.user_id}</div></td><td><Badge variant={m.active ? "secondary" : "outline"}>{m.active ? "Active" : "Inactive"}</Badge></td><td>{m.is_supervisor ? "Supervisor" : "Member"}</td><td>{canAdminister && m.active ? <div className="flex flex-wrap gap-1"><Button size="sm" variant="outline" onClick={() => void runAction("set_department_member", { p_department_id: departmentId, p_user_id: m.user_id, p_active: true, p_is_supervisor: !m.is_supervisor, p_reason: m.is_supervisor ? "Remove supervisor designation" : "Designate department supervisor" }, m.is_supervisor ? "Supervisor designation removed" : "Department supervisor designated")} disabled={busy}>{m.is_supervisor ? "Remove supervisor" : "Make supervisor"}</Button><Button size="sm" variant="ghost" onClick={() => void runAction("set_department_member", { p_department_id: departmentId, p_user_id: m.user_id, p_active: false, p_is_supervisor: false, p_reason: "Remove department membership" }, "Department membership deactivated")} disabled={busy}><Ban className="mr-1 h-4 w-4" />Remove</Button></div> : "—"}</td></tr>)}</tbody></table></div> : <p className="text-sm text-muted-foreground">No department members have been assigned.</p>}</section>}
    {selectedDepartment && isSuperuser && <section className="stat-card space-y-3"><h2 className="font-semibold">Delegable permission allowlist</h2><p className="text-xs text-muted-foreground">Only these narrowly scoped Claims permissions may be delegated. The database independently rejects privileged and cross-department permissions.</p><Input aria-label="Allowlist change reason" value={allowReason} onChange={(event) => setAllowReason(event.target.value)} />{permissionKeys.map((key) => { const item = allowlist.find((entry) => entry.permission_key === key); return <div key={key} className="flex flex-wrap items-center justify-between gap-3 border-b py-2"><span className="font-mono text-sm">{key}</span><div className="flex items-center gap-2"><Badge variant={item?.enabled ? "secondary" : "outline"}>{item?.enabled ? "Enabled" : "Disabled"}</Badge><Button size="sm" variant="outline" disabled={busy} onClick={() => void configurePermission(key, !item?.enabled)}>{item?.enabled ? "Disable" : "Enable"}</Button></div></div>; })}</section>}
    {selectedDepartment && isSuperuser && <section className="stat-card space-y-4"><div className="flex items-center gap-2"><KeyRound className="h-5 w-5" /><h2 className="font-semibold">Issue supervisor delegation authority</h2></div><form className="grid gap-3 sm:grid-cols-2" onSubmit={(event) => void issueAuthority(event)}><div className="space-y-1"><Label htmlFor="authority-supervisor">Active supervisor</Label><select id="authority-supervisor" required value={authorityForm.supervisor_user_id} onChange={(event) => setAuthorityForm((old) => ({ ...old, supervisor_user_id: event.target.value }))} className="w-full rounded-md border bg-background px-3 py-2 text-sm"><option value="">Select supervisor</option>{activeMembers.filter((m) => m.is_supervisor).map((m) => <option key={m.user_id} value={m.user_id}>{labelUser(m.user_id)}</option>)}</select></div><div className="space-y-1"><Label htmlFor="authority-permission">Permission</Label><select id="authority-permission" value={authorityForm.permission_key} onChange={(event) => setAuthorityForm((old) => ({ ...old, permission_key: event.target.value }))} className="w-full rounded-md border bg-background px-3 py-2 text-sm">{permissionKeys.filter((key) => allowlist.some((item) => item.permission_key === key && item.enabled)).map((key) => <option key={key}>{key}</option>)}</select></div><div className="space-y-1"><Label htmlFor="authority-expiry">Authority expires</Label><Input id="authority-expiry" type="datetime-local" required value={authorityForm.expires_at} onChange={(event) => setAuthorityForm((old) => ({ ...old, expires_at: event.target.value }))} /></div><div className="space-y-1"><Label htmlFor="authority-reason">Reason</Label><Input id="authority-reason" required value={authorityForm.reason} onChange={(event) => setAuthorityForm((old) => ({ ...old, reason: event.target.value }))} /></div><div className="sm:col-span-2"><Button type="submit" disabled={busy || !activeMembers.some((m) => m.user_id === authorityForm.supervisor_user_id && m.is_supervisor) || !allowlist.some((item) => item.permission_key === authorityForm.permission_key && item.enabled)}>Issue authority</Button></div></form></section>}
    {selectedDepartment && (isSuperuser || canSupervise) && <section className="stat-card space-y-3"><div className="space-y-2"><h2 className="font-semibold">Delegation authority history</h2><p className="text-xs text-muted-foreground">{isSuperuser ? "All delegation authorities in this department." : "Only authorities issued to your supervisor account are visible here."}</p>{authorities.length > 0 ? <div className="overflow-x-auto"><table className="data-table min-w-[1180px]"><thead><tr><th>Supervisor</th><th>Permission</th><th>Issued by</th><th>Reason</th><th>Issued</th><th>Expires</th><th>Status</th><th>Revoked by</th><th>Revocation reason</th><th>Action</th></tr></thead><tbody>{authorities.map((a) => <tr key={a.id}><td>{labelUser(a.supervisor_user_id)}</td><td className="font-mono">{a.permission_key}</td><td title={a.granted_by}>{labelUser(a.granted_by)}</td><td className="max-w-[220px] whitespace-normal">{a.reason}</td><td>{new Date(a.created_at).toLocaleString()}</td><td>{new Date(a.expires_at).toLocaleString()}</td><td><Badge variant={a.status === "active" ? "secondary" : "outline"}>{a.status}</Badge></td><td>{a.revoked_by ? <span title={a.revoked_by}>{labelUser(a.revoked_by)}</span> : "—"}</td><td className="max-w-[220px] whitespace-normal">{a.revoke_reason || "—"}</td><td>{isSuperuser && a.status === "active" ? <Button size="sm" variant="ghost" onClick={() => void revokeAuthority(a.id)} disabled={busy}>Revoke</Button> : "—"}</td></tr>)}</tbody></table></div> : <p className="text-sm text-muted-foreground">No delegation authorities have been issued for this department.</p>}</div></section>}
    {selectedDepartment && canSupervise && <section className="stat-card space-y-4"><div className="flex items-center gap-2"><ShieldCheck className="h-5 w-5" /><h2 className="font-semibold">Grant department permissions</h2></div><p className="text-xs text-muted-foreground">You may grant only permissions for which a current delegation authority was issued to you. The server rechecks your membership, permission possession, authority and recipient scope on every request.</p><form className="grid gap-3 sm:grid-cols-2" onSubmit={(event) => void grantPermission(event)}><div className="space-y-1"><Label htmlFor="grant-recipient">Department member</Label><select id="grant-recipient" required value={grantForm.user_id} onChange={(event) => setGrantForm((old) => ({ ...old, user_id: event.target.value }))} className="w-full rounded-md border bg-background px-3 py-2 text-sm"><option value="">Select member</option>{activeMembers.filter((m) => m.user_id !== user?.id).map((m) => <option key={m.user_id} value={m.user_id}>{labelUser(m.user_id)}</option>)}</select></div><div className="space-y-1"><Label htmlFor="grant-permission">Authorized permission</Label><select id="grant-permission" value={grantForm.permission_key} onChange={(event) => setGrantForm((old) => ({ ...old, permission_key: event.target.value }))} className="w-full rounded-md border bg-background px-3 py-2 text-sm">{authorities.filter((a) => a.supervisor_user_id === user?.id && !a.revoked_at && new Date(a.expires_at) > new Date()).map((a) => <option key={a.id} value={a.permission_key}>{a.permission_key}</option>)}</select></div><div className="space-y-1"><Label htmlFor="grant-expiry">Grant expires</Label><Input id="grant-expiry" type="datetime-local" required value={grantForm.expires_at} onChange={(event) => setGrantForm((old) => ({ ...old, expires_at: event.target.value }))} /></div><div className="space-y-1"><Label htmlFor="grant-reason">Reason</Label><Input id="grant-reason" required value={grantForm.reason} onChange={(event) => setGrantForm((old) => ({ ...old, reason: event.target.value }))} /></div><div className="sm:col-span-2"><Button type="submit" disabled={busy || !grantForm.user_id || !authorities.some((a) => a.supervisor_user_id === user?.id && a.permission_key === grantForm.permission_key && !a.revoked_at && new Date(a.expires_at) > new Date())}>Grant scoped permission</Button></div></form></section>}
    {selectedDepartment && (canSupervise || isSuperuser) && <section className="stat-card space-y-3"><div><h2 className="font-semibold">Department permission grant history</h2><p className="text-xs text-muted-foreground">Grant and revocation records are retained for audit. Reasons and actor IDs are shown for each change.</p></div>{grants.length ? <div className="overflow-x-auto"><table className="data-table min-w-[1120px]"><thead><tr><th>Member</th><th>Permission</th><th>Granted by</th><th>Grant reason</th><th>Granted</th><th>Expires</th><th>Status</th><th>Revoked by</th><th>Revocation reason</th><th>Action</th></tr></thead><tbody>{grants.map((g) => <tr key={g.id}><td>{labelUser(g.user_id)}</td><td className="font-mono">{g.permission_key}</td><td title={g.granted_by}>{labelUser(g.granted_by)}</td><td className="max-w-[220px] whitespace-normal">{g.reason}</td><td>{new Date(g.created_at).toLocaleString()}</td><td>{new Date(g.expires_at).toLocaleString()}</td><td><Badge variant={g.status === "active" ? "secondary" : "outline"}>{g.status}</Badge></td><td>{g.revoked_by ? <span title={g.revoked_by}>{labelUser(g.revoked_by)}</span> : "—"}</td><td className="max-w-[220px] whitespace-normal">{g.revoke_reason || "—"}</td><td>{g.status === "active" && (isSuperuser || canSupervise) ? <Button size="sm" variant="ghost" onClick={() => void revokeGrant(g.id)} disabled={busy}><Ban className="mr-1 h-4 w-4" />Revoke</Button> : "—"}</td></tr>)}</tbody></table></div> : <p className="text-sm text-muted-foreground">No department grants recorded.</p>}</section>}
    <section className="rounded-lg border bg-muted/20 p-4 text-xs text-muted-foreground"><ShieldCheck className="mr-2 inline h-4 w-4" />All writes use authenticated database RPCs. Department, facility, supervisor, delegation and expiry checks are enforced by the database; successful changes are audited and notify affected users.</section>
  </div>;
}
