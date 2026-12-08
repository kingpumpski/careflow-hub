import { useEffect, useState } from "react";
import { Link, useLocation } from "react-router-dom";
import { LayoutDashboard, Shield, FileCheck, FileText, Database, TrendingUp, Settings2, ChevronDown, ChevronRight, Activity, type LucideIcon } from "lucide-react";
import { usePermissions } from "@/modules/security";
import { useAuth } from "@/contexts/AuthContext";
import type { Permission } from "@/modules/security";
import { APP_BRAND } from "@/config/branding";
import ConnectivityStatus from "./ConnectivityStatus";

interface NavChild { label: string; path: string; permission?: Permission; superuserOnly?: boolean; }
interface NavGroup { label: string; icon: LucideIcon; path?: string; children?: NavChild[]; }

export const NAV_GROUPS: NavGroup[] = [
  { label: "Dashboard", icon: LayoutDashboard, path: "/" },
  { label: "Claims Intelligence", icon: Shield, children: [
    { label: "Monthly Claims Entry", path: "/claims", permission: "claims.read" },
    { label: "Individual Claim Cases", path: "/claims/cases", permission: "claims.read" },
    { label: "Claim Diagnosis Assistant", path: "/claims/diagnosis-assistant", permission: "claims.read" },
    { label: "Settlement Capture", path: "/claims/settlements", permission: "payments.read" },
    { label: "Settlement Tracking", path: "/payments", permission: "payments.read" },
    { label: "Outstanding", path: "/outstanding", permission: "payments.read" },
    { label: "Rejections", path: "/rejections", permission: "claims.read" },
    { label: "Withholding Tax", path: "/withholding-tax", permission: "payments.read" },
  ] },
  { label: "Financial Reports", icon: FileText, children: [
    { label: "Claims Schedule", path: "/schedule", permission: "reports.read" },
    { label: "Reports", path: "/reports", permission: "reports.read" },
    { label: "General Ledger", path: "/ledger", permission: "ledger.read" },
    { label: "Statements of Account", path: "/statements-of-account", permission: "ledger.read" },
  ] },
  { label: "Data & Audit", icon: Database, children: [
    { label: "Insurance Companies", path: "/insurance", permission: "claims.read" },
    { label: "Bulk Import", path: "/insurance-import", permission: "masterdata.write" },
    { label: "Document Intake", path: "/document-intake", permission: "masterdata.write" },
    { label: "Duplicate Audit", path: "/duplicate-audit", permission: "audit.read" },
    { label: "Audit Logs", path: "/audit-trail", permission: "audit.read" },
  ] },
  { label: "Pre-Authorization", icon: FileCheck, children: [
    { label: "Authorization Studio", path: "/pre-auth/studio", permission: "preauth.read" },
    { label: "Authorization Requests", path: "/pre-auth", permission: "preauth.read" },
    { label: "Patients / Clients", path: "/clients", permission: "preauth.read" },
    { label: "Doctors", path: "/doctors", permission: "preauth.read" },
    { label: "Procedures", path: "/procedures", permission: "preauth.read" },
    { label: "Procedure Templates", path: "/templates", permission: "preauth.read" },
    { label: "Cost Builder Items", path: "/catalog", permission: "preauth.read" },
    { label: "Diagnosis Master", path: "/diagnosis-codes", permission: "preauth.read" },
  ] },
  { label: "Analytics", icon: TrendingUp, children: [
    { label: "Performance Analytics", path: "/analytics", permission: "analytics.read" },
    { label: "Advanced Analytics", path: "/advanced-analytics", permission: "analytics.read" },
    { label: "Revenue & Trends", path: "/preauth-analytics", permission: "analytics.read" },
    { label: "Provider Performance", path: "/provider-performance", permission: "analytics.read" },
    { label: "Insurer Scorecard", path: "/insurer-scorecard", permission: "analytics.read" },
    { label: "Service Lines", path: "/service-lines", permission: "analytics.read" },
    { label: "Fraud Alerts", path: "/fraud-alerts", permission: "analytics.read" },
  ] },
  { label: "Administration", icon: Settings2, children: [
    { label: "Users & Roles", path: "/users", permission: "users.manage" },
    { label: "Messages", path: "/chat" },
    { label: "Notifications", path: "/notifications" },
    { label: "Settings", path: "/settings", permission: "settings.manage" },
    { label: "Letterhead Designer", path: "/letterhead-designer", permission: "settings.manage" },
    { label: "Facilities & Access", path: "/facilities", superuserOnly: true },
    { label: "Department Access", path: "/department-access" },
  ] },
];

export default function Sidebar({ onNavigate }: { onNavigate?: () => void } = {}) {
  const location = useLocation();
  const { can } = usePermissions();
  const { userRole } = useAuth();
  const groupContaining = (g: NavGroup) => g.children?.some((c) => c.path === location.pathname);
  const [expanded, setExpanded] = useState<string | null>(() => NAV_GROUPS.find(groupContaining)?.label ?? null);

  useEffect(() => {
    // Keep only the section containing the active page open.
    setExpanded(NAV_GROUPS.find(groupContaining)?.label ?? null);
  }, [location.pathname]);

  const toggle = (label: string) => setExpanded((current) => current === label ? null : label);
  const isActive = (path: string) => location.pathname === path;
  const visible = (child: NavChild) => (child.superuserOnly ? userRole === "superuser" : true) && (!child.permission || can(child.permission));
  return <aside className="h-full w-64 max-w-[88vw] max-h-screen bg-sidebar !text-sidebar-foreground flex flex-col border-r border-sidebar-border no-print overflow-hidden">
    <div className="p-4 sm:p-5 border-b border-sidebar-border shrink-0">
      <div className="flex items-center gap-3 min-w-0">
        <div className="w-9 h-9 rounded-xl bg-sidebar-primary flex items-center justify-center shrink-0"><Activity className="w-5 h-5 text-sidebar-primary-foreground" /></div>
        <div className="min-w-0">
          <h1 className="font-heading text-base font-bold text-sidebar-primary-foreground truncate" title={APP_BRAND.displayName}>{APP_BRAND.shortName}</h1>
        </div>
      </div>
    </div>
    <nav aria-label="Primary navigation" className="sidebar-nav flex-1 min-h-0 min-w-0 p-2.5 sm:p-3 space-y-0.5 overflow-y-auto overflow-x-hidden overscroll-contain">
      {NAV_GROUPS.map((group) => {
        if (!group.children) return <Link key={group.path} to={group.path!} onClick={onNavigate} aria-current={isActive(group.path!) ? "page" : undefined} className={`sidebar-item min-h-10 !text-sidebar-foreground ${isActive(group.path!) ? "sidebar-item-active !text-sidebar-primary-foreground" : ""}`}><group.icon className="w-[18px] h-[18px] shrink-0" />{group.label}</Link>;
        const children = group.children.filter(visible);
        if (!children.length) return null;
        const open = expanded === group.label;
        return <div key={group.label} className="min-w-0">
          <button type="button" onClick={() => toggle(group.label)} aria-expanded={open} className="sidebar-item w-full min-h-10 !text-sidebar-foreground justify-between">
            <span className="flex items-center gap-3 min-w-0"><group.icon className="w-[18px] h-[18px] shrink-0" /><span className="truncate">{group.label}</span></span>
            {open ? <ChevronDown className="w-4 h-4 shrink-0" /> : <ChevronRight className="w-4 h-4 shrink-0" />}
          </button>
          {open && <div className="ml-3 sm:ml-4 mt-0.5 space-y-0.5 border-l border-sidebar-border pl-2 sm:pl-3 min-w-0">{children.map((child) => <Link key={child.path} to={child.path} onClick={onNavigate} aria-current={isActive(child.path) ? "page" : undefined} className={`sidebar-item min-h-10 !text-sidebar-foreground text-[13px] min-w-0 ${isActive(child.path) ? "sidebar-item-active !text-sidebar-primary-foreground" : ""}`}><span className="truncate">{child.label}</span></Link>)}</div>}
        </div>;
      })}
    </nav>
    <div className="p-2.5 sm:p-3 border-t border-sidebar-border shrink-0 bg-sidebar">
      <ConnectivityStatus />
    </div>
  </aside>;
}
