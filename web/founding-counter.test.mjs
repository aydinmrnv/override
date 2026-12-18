import { test } from "node:test";
import assert from "node:assert/strict";
import { foundingText, mountFoundingCounters } from "./src/founding-counter.js";

test("shows the count while the offer is live", () => {
  assert.equal(foundingText({ total: 500, remaining: 312, live: true }), "312 of 500 founding spots left");
});

test("hides at 0, below 0, when ended, and on bad input", () => {
  assert.equal(foundingText({ total: 500, remaining: 0, live: false }), null);
  assert.equal(foundingText({ total: 500, remaining: -2, live: true }), null);
  assert.equal(foundingText({ total: 500, remaining: 40, live: false }), null);
  assert.equal(foundingText(null), null);
  assert.equal(foundingText({ error: { code: "INTERNAL" } }), null);
});

function fakeRoot(endpoint) {
  const el = {
    hidden: true,
    textContent: "",
    getAttribute: (name) => (name === "data-endpoint" ? endpoint : null),
  };
  return { el, root: { querySelectorAll: () => [el] } };
}

test("fills the element from the endpoint", async () => {
  const { el, root } = fakeRoot("https://api.example.invalid/founding-remaining");
  const fetchImpl = async () => ({ ok: true, json: async () => ({ total: 500, remaining: 7, live: true }) });
  await mountFoundingCounters(root, fetchImpl);
  assert.equal(el.hidden, false);
  assert.equal(el.textContent, "7 of 500 founding spots left");
});

test("stays hidden when the call fails", async () => {
  const { el, root } = fakeRoot("https://api.example.invalid/founding-remaining");
  await mountFoundingCounters(root, async () => {
    throw new Error("offline");
  });
  assert.equal(el.hidden, true);
  const second = fakeRoot("https://api.example.invalid/founding-remaining");
  await mountFoundingCounters(second.root, async () => ({ ok: false, json: async () => ({}) }));
  assert.equal(second.el.hidden, true);
});
