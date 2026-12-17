// Owner alerts (docs/17-operations.md, Monitoring and alerts).
// Email goes through Resend's HTTP API when these Supabase secrets are set:
//   RESEND_API_KEY, ALERT_EMAIL_TO (owner address), ALERT_EMAIL_FROM (a verified sender).
// Without them the alert is only a structured log line (still visible in Supabase logs).
import type { AlertSink, SpendAlert } from "./gate.ts";

type Fetch = typeof fetch;

export function spendAlertText(a: SpendAlert): { subject: string; text: string } {
  const pct = Math.round((a.spendUSD / a.capUSD) * 100);
  return {
    subject: `AI spend alert: ${a.tier} tier at ${pct}% of today's cap`,
    text: [
      `The ${a.tier} tier has spent $${a.spendUSD.toFixed(4)} today (UTC), ${pct}% of its $${
        a.capUSD.toFixed(2)
      } daily cap.`,
      `Alerts fire once per tier per day at ${Math.round(a.ratio * 100)}%.`,
      `At 100% the AI endpoints return DAILY_CAP_REACHED and learners get the practice fallbacks.`,
    ].join("\n"),
  };
}

export function createAlertSink(
  env: (name: string) => string | undefined = (name) => Deno.env.get(name),
  fetchFn: Fetch = fetch,
): AlertSink {
  const key = env("RESEND_API_KEY");
  const to = env("ALERT_EMAIL_TO");
  const from = env("ALERT_EMAIL_FROM");
  return {
    async spendAlert(a: SpendAlert): Promise<void> {
      const { subject, text } = spendAlertText(a);
      console.warn(
        JSON.stringify({ level: "warn", alert: "ai_spend", tier: a.tier, spendUSD: a.spendUSD, capUSD: a.capUSD }),
      );
      if (!key || !to || !from) return;
      const res = await fetchFn("https://api.resend.com/emails", {
        method: "POST",
        headers: { "Authorization": `Bearer ${key}`, "Content-Type": "application/json" },
        body: JSON.stringify({ from, to: [to], subject, text }),
      });
      if (!res.ok) throw new Error(`alert email failed with HTTP ${res.status}`);
    },
  };
}
