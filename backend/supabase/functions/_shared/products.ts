// Store product ids (docs/08-monetization.md, Store setup). Must match App Store Connect,
// RevenueCat, and the app's StoreCatalog (ios/LearnApp/Services/StoreCatalog.swift).

export type ProductKind = "subscription" | "lifetime" | "consumable";

export interface Product {
  kind: ProductKind;
  /** Sparks a consumable pack credits. */
  sparks?: number;
}

export const FOUNDING_LIFETIME_PRODUCT_ID = "one.nullstack.learn.pro.lifetime.founding";

export const PRODUCTS: Readonly<Record<string, Product>> = {
  "one.nullstack.learn.pro.monthly": { kind: "subscription" },
  "one.nullstack.learn.pro.annual": { kind: "subscription" },
  [FOUNDING_LIFETIME_PRODUCT_ID]: { kind: "lifetime" },
  "one.nullstack.learn.pro.lifetime": { kind: "lifetime" },
  "one.nullstack.learn.sparks.150": { kind: "consumable", sparks: 150 },
  "one.nullstack.learn.sparks.500": { kind: "consumable", sparks: 500 },
  "one.nullstack.learn.sparks.1500": { kind: "consumable", sparks: 1_500 },
};

/** Unknown ids return null: the event is recorded, and never entitles or credits. */
export function productFor(productId: string | null | undefined): Product | null {
  if (!productId) return null;
  return PRODUCTS[productId] ?? null;
}
