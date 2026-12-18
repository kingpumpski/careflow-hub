// Backend values are provided by the deployment environment. The local URL is
// inert when offline mode is selected and avoids silently targeting a stale project.
import { createClient } from '@supabase/supabase-js';
import type { Database } from './types';
import { brokeredPreviewStorage } from './previewAuthStorage';

const SUPABASE_URL = import.meta.env.VITE_SUPABASE_URL || 'http://127.0.0.1:54321';
// Publishable/anon keys are intended for browser clients. Never put a service-role
// or secret key here; privileged operations stay inside Edge Functions.
const SUPABASE_PUBLISHABLE_KEY = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY || 'not-configured';

export const supabase = createClient<Database>(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: {
    storage: brokeredPreviewStorage(),
    persistSession: true,
    autoRefreshToken: false,
    // PKCE returns its authorization code in the query string, leaving the
    // URL fragment exclusively available to React Router.
    flowType: 'pkce',
  },
});
