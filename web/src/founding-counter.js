// Founding spots counter for the website (issue #87). Reads the same public endpoint as the
// app, GET /founding-remaining, which the server caches for 5 minutes.
//
// Usage on a page (the landing page, issue #11):
//   <p data-founding-counter data-endpoint="https://<project>.supabase.co/functions/v1/founding-remaining" hidden></p>
//   <script type="module" src="/founding-counter.js"></script>
//
// The element stays hidden until a live count arrives, and is hidden again when the offer
// has ended or the call fails, so the page never shows a wrong or negative number.

/** The counter line, or null when nothing should show. */
export function foundingText(body) {
  if (!body || typeof body !== "object") return null;
  const total = Number(body.total);
  const remaining = Math.min(Math.max(Math.trunc(Number(body.remaining)), 0), total);
  if (!body.live || !Number.isFinite(remaining) || !Number.isFinite(total) || remaining <= 0) return null;
  return `${remaining} of ${total} founding spots left`;
}

/** Fills every [data-founding-counter] element. `fetchImpl` is injectable for tests. */
export async function mountFoundingCounters(root = globalThis.document, fetchImpl = globalThis.fetch) {
  if (!root || !fetchImpl) return;
  for (const el of root.querySelectorAll("[data-founding-counter]")) {
    const endpoint = el.getAttribute("data-endpoint");
    let text = null;
    if (endpoint) {
      try {
        const res = await fetchImpl(endpoint, { headers: { Accept: "application/json" } });
        if (res.ok) text = foundingText(await res.json());
      } catch {
        text = null;
      }
    }
    if (text) {
      el.textContent = text;
      el.hidden = false;
    } else {
      el.hidden = true;
    }
  }
}

if (globalThis.document) {
  mountFoundingCounters();
}
