import { useEffect, useState } from "react";

export type CareFlowDataMode = "supabase" | "offline";
export type CareFlowConfiguredMode = "hybrid" | CareFlowDataMode;

const CONNECTIVITY_EVENT = "careflow:supabase-connectivity";
let supabaseReachable: boolean | null = null;
let probeInFlight: Promise<boolean> | null = null;

function getSupabaseUrl(): string {
  return String(import.meta.env.VITE_SUPABASE_URL || "").trim();
}

function getSupabasePublishableKey(): string {
  return String(import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY || "").trim();
}

export function hasSupabaseConfiguration(url: string, publishableKey: string): boolean {
  try {
    const parsedUrl = new URL(url);
    const secureUrl = parsedUrl.protocol === "https:";
    const localDevelopmentUrl = parsedUrl.protocol === "http:"
      && (parsedUrl.hostname === "localhost" || parsedUrl.hostname === "127.0.0.1");
    return (secureUrl || localDevelopmentUrl) && Boolean(publishableKey.trim());
  } catch {
    return false;
  }
}

export function getConfiguredDataMode(): CareFlowConfiguredMode {
  const configured = String(import.meta.env.VITE_CAREFLOW_DATA_MODE || "hybrid").toLowerCase();
  return configured === "supabase" || configured === "offline" ? configured : "hybrid";
}

export function isSupabaseConfigured(): boolean {
  return hasSupabaseConfiguration(getSupabaseUrl(), getSupabasePublishableKey());
}

export function getSupabaseReachability(): boolean | null {
  return supabaseReachable;
}

export function isSupabaseHealthResponseReachable(status: number): boolean {
  return status >= 200 && status < 300;
}

function notifyReachability(value: boolean): void {
  const changed = supabaseReachable !== value;
  supabaseReachable = value;
  if (changed && typeof window !== "undefined") {
    window.dispatchEvent(new CustomEvent<boolean>(CONNECTIVITY_EVENT, { detail: value }));
  }
}

export async function probeSupabaseReachability(timeoutMs = 5_000): Promise<boolean> {
  if (!isSupabaseConfigured()) {
    notifyReachability(false);
    return false;
  }
  if (typeof navigator !== "undefined" && !navigator.onLine) {
    notifyReachability(false);
    return false;
  }
  if (probeInFlight) return probeInFlight;

  probeInFlight = (async () => {
    const controller = new AbortController();
    const timeout = window.setTimeout(() => controller.abort(), timeoutMs);
    try {
      const response = await fetch(
        `${getSupabaseUrl().replace(/\/$/, "")}/auth/v1/health`,
        {
          method: "GET",
          headers: { apikey: getSupabasePublishableKey() },
          cache: "no-store",
          signal: controller.signal,
        },
      );
      const reachable = isSupabaseHealthResponseReachable(response.status);
      notifyReachability(reachable);
      return reachable;
    } catch {
      notifyReachability(false);
      return false;
    } finally {
      window.clearTimeout(timeout);
      probeInFlight = null;
    }
  })();
  return probeInFlight;
}

export function resolveCareFlowDataMode(
  configured: CareFlowConfiguredMode,
  browserOnline: boolean,
  supabaseConfigured: boolean,
  reachable: boolean | null,
): CareFlowDataMode {
  if (configured === "offline") return "offline";
  // Even an explicit online-only deployment must not attempt network requests
  // against the inert localhost fallback when its environment is incomplete.
  if (!browserOnline || !supabaseConfigured || reachable === false) return "offline";
  // Unknown reachability is a startup/checking state, not permission to create
  // a synthetic offline administrator while a real Supabase session is pending.
  return "supabase";
}

export function getCareFlowDataMode(): CareFlowDataMode {
  const configured = getConfiguredDataMode();
  const browserOnline = typeof navigator !== "undefined" && navigator.onLine;
  return resolveCareFlowDataMode(configured, browserOnline, isSupabaseConfigured(), supabaseReachable);
}

export function isOfflineMode(): boolean {
  return getCareFlowDataMode() === "offline";
}

export function useCareFlowDataMode(): CareFlowDataMode {
  const [mode, setMode] = useState<CareFlowDataMode>(getCareFlowDataMode());

  useEffect(() => {
    const refresh = () => setMode(getCareFlowDataMode());
    const handleOnline = () => {
      // A previous failed probe may have selected offline mode. Re-check when
      // the browser comes back online so hybrid mode can recover automatically.
      void probeSupabaseReachability();
      refresh();
    };
    const handleOffline = () => {
      notifyReachability(false);
      refresh();
    };
    const handleReachability = () => refresh();

    window.addEventListener("online", handleOnline);
    window.addEventListener("offline", handleOffline);
    window.addEventListener(CONNECTIVITY_EVENT, handleReachability);
    void probeSupabaseReachability();

    return () => {
      window.removeEventListener("online", handleOnline);
      window.removeEventListener("offline", handleOffline);
      window.removeEventListener(CONNECTIVITY_EVENT, handleReachability);
    };
  }, []);

  return mode;
}
