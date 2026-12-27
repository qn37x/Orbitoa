# App Store Connect Pricing & Launch Ladder (Livii v1.0)

Livii uses one-time **Non-Consumable** In-App Purchases powered by StoreKit 2 (`LiviiApp/Resources/Livii.storekit`). The app UI never hardcodes prices and always renders `Product.displayPrice` from StoreKit 2.

## Launch Ladder & Product Identifiers

| Window | Product Name | Product ID | Active in Paywall |
| --- | --- | --- | --- |
| **Launch Week** (Jan 12–18) | Launch Week Lifetime | `com.orbitoa.lifetime.launch` | Active initially alongside Founder / Supporter |
| **Founding Window** (Jan 19–31, before `$79.99` regular) | Founding Lifetime | `com.orbitoa.lifetime.founding` | Replaces Launch Week on Jan 19 alongside Founder / Supporter |
| **Always Visible** | Founder / Supporter | `com.orbitoa.lifetime.founder` | Always visible |

## Regional Pricing Table (App Store Connect)

Configure regional price points in App Store Connect as follows:

| Region / Storefront | Launch Week (`com.orbitoa.lifetime.launch`) | Founding Lifetime (`com.orbitoa.lifetime.founding`) | Founder / Supporter (`com.orbitoa.lifetime.founder`) |
| --- | --- | --- | --- |
| **United States / Tier 1 (USD)** | `$29.99 USD` | `$49.99 USD` | `$99.99 USD` |
| **Spain (EUR)** | `29,99 €` | `49,99 €` | `99,99 €` |
| **Mexico / LATAM (~35% PPP adjustment)** | `$449 MXN` (or equivalent LATAM local tier) | `$699 MXN` (or equivalent LATAM local tier) | `$1,499 MXN` (or equivalent LATAM local tier) |

## Localizations Included in `Livii.storekit`

- `en_US`
- `es_MX`
- `es_ES`
