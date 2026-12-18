// RevenueCat customer deletion (REST API v2), used by DELETE /me (issue #66).
// The app identifies RevenueCat customers by the Supabase user id, so deleting the account
// also deletes that customer: https://www.revenuecat.com/docs/api-v2/customer
// Purchases stay with the Apple ID; RevenueCat queues the deletion.

const REVENUECAT_BASE = "https://api.revenuecat.com/v2";

export interface RevenueCatConfig {
  /** A v2 secret key with `customer_information:customers:read_write`. */
  secretKey: string;
  /** The RevenueCat project id. */
  projectId: string;
}

/** Reads the REVENUECAT_* secrets. Returns null when either is missing (deletion is skipped). */
export function revenueCatConfigFromEnv(
  env: (name: string) => string | undefined = (name) => Deno.env.get(name),
): RevenueCatConfig | null {
  const secretKey = env("REVENUECAT_SECRET_API_KEY");
  const projectId = env("REVENUECAT_PROJECT_ID");
  if (!secretKey || !projectId) return null;
  return { secretKey, projectId };
}

/**
 * Asks RevenueCat to delete the customer. Resolves true when the deletion was accepted or the
 * customer never existed (404), false on any other failure. Never throws.
 */
export async function deleteRevenueCatCustomer(
  customerId: string,
  config: RevenueCatConfig,
  fetcher: typeof fetch = fetch,
): Promise<boolean> {
  const url = `${REVENUECAT_BASE}/projects/${encodeURIComponent(config.projectId)}/customers/${
    encodeURIComponent(customerId)
  }`;
  try {
    const res = await fetcher(url, {
      method: "DELETE",
      headers: { Authorization: `Bearer ${config.secretKey}` },
    });
    await res.body?.cancel();
    return res.ok || res.status === 404;
  } catch {
    return false;
  }
}
