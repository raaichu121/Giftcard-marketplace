# GiftNow Credit System — Implementation Plan

**Date:** 2026-07-23
**Companion doc:** `GIFTNOW-CREDITS-REPORT.md`
**Status:** Plan for review — no code written yet.

---

## Locked decisions (from team leader)

| Decision | Value |
|---|---|
| Welcome bonus value | **30 credits** |
| Credit unit | **1 credit = NPR 1** of checkout value (reuses existing wallet) |
| Welcome delivery | **Card + mobile OTP, SMS-only** (no email path) |
| Mobile verification | **Mandatory** before the welcome bonus is granted |
| Credit expiry | **None** — credits never expire |
| Credit packs | Tiered; **higher price → higher bonus %** (see §Credit Packs) |
| **Admin control** | Welcome bonus **on/off toggle** (festive on / normal off) + **all** credit settings editable and controlled from the **Admin GiftNow section** |

---

## Guiding principle: everything credit-related is admin-controlled

All tunable values live in the DB (`GiftNowSetting`), never hard-coded, and are edited from a new **"Credit System"** panel in the admin GiftNow section:

- Welcome bonus: **enable/disable**, credit value, require-mobile flag, one-per-mobile flag.
- Credit packs: **add / edit / remove / enable / disable** tiers (price → credits).
- Master switch for the "Buy Credits" feature.
- Read-only analytics: welcome cards issued/redeemed, credits sold, outstanding balance.

---

## Central config shape (`GiftNowSetting`, key = `credit_system`)

```jsonc
{
  "welcomeBonus": {
    "enabled": false,               // admin toggle — off by default (festive on)
    "credits": 30,
    "requireMobileVerification": true,
    "oneClaimPerMobile": true
  },
  "creditsPurchaseEnabled": true,   // master switch for "Buy Credits"
  "creditPacks": [
    { "id": "p10",  "priceNpr": 10,   "credits": 12,   "active": true },
    { "id": "p30",  "priceNpr": 30,   "credits": 38,   "active": true },
    { "id": "p50",  "priceNpr": 50,   "credits": 65,   "active": true },
    { "id": "p100", "priceNpr": 100,  "credits": 135,  "active": true },
    { "id": "p300", "priceNpr": 300,  "credits": 420,  "active": true },
    { "id": "p500", "priceNpr": 500,  "credits": 725,  "active": true },
    { "id": "p1000","priceNpr": 1000, "credits": 1500, "active": true }
  ]
}
```

> **Credit-pack defaults are a proposal.** They follow "bigger price → bigger bonus"
> (+20% at Rs 10 rising to +50% at Rs 1000). The boss's examples (Rs 10→15, Rs 30→35)
> were non-monotonic, so I picked a clean rising curve. **All values are admin-editable**,
> so these are just seeds — confirm or tweak in the panel. (Confirm before Phase 3.)

---

## Data model changes (`prisma/schema.prisma` + one migration)

```prisma
enum GiftCardType {
  DIGITAL
  PHYSICAL
  CORPORATE_BULK
  WELCOME_BONUS        // NEW
}

model User {
  // NEW — idempotency + "one welcome per account" (R5)
  welcomeCreditGrantedAt DateTime? @map("welcome_credit_granted_at")
  // ...existing
}
```

- New migration under `prisma/migrations/` (follow existing timestamped naming).
- No wallet schema change — `GiftCardWallet.balance` already holds credits (= NPR value).

---

## Phase 0 — Foundation

**Goal:** schema, config, and validation ready; nothing user-facing yet.

- [ ] Prisma migration: `WELCOME_BONUS` enum value + `User.welcomeCreditGrantedAt`.
- [ ] `settings.service.ts`: add `getCreditSystem()` / `updateCreditSystem()` for the `credit_system` key, with safe defaults (welcome **disabled**, packs seeded).
- [ ] Relax the min-amount floor: `WELCOME_BONUS` cards and credit-pack values must allow small amounts (30, 12, …). Fix `validateDynamicAmountAndType()` in `giftcard.service.ts` and `@Min(100)` in `admin-create.dto.ts` (exempt promo types).

**Acceptance:** migration applies; settings read/write round-trips; a 30-value welcome card can be created without tripping validation.

---

## Phase 1 — Admin control panel (the "controlled by admin" requirement)

**Goal:** admin can turn welcome on/off and edit every credit value before any customer feature ships.

**Server** (`giftcard-giftnow` / `admin-giftnow`):
- [ ] `GET /gift-cards/admin/credit-settings` → full `credit_system` config.
- [ ] `PUT /gift-cards/admin/credit-settings` → validate + save (welcome block + packs array + master switch). Validation: credits > 0, priceNpr > 0, no duplicate pack prices, `enabled` boolean.
- [ ] New DTOs (`update-credit-settings.dto.ts`) with `class-validator` rules.

**Client** (`components/admin/giftnow/`):
- [ ] New **"Credit System"** section/tab:
  - Welcome Bonus card: **on/off switch**, credit value input, "require mobile verification" toggle.
  - Credit Packs table: editable rows (price, credits, active), **add row / remove row**, live bonus-% preview.
  - Save → `PUT`; success/error toasts.
- [ ] Wire via existing admin data hooks (`hooks/queries/use-giftnow-admin.ts`, `api/api-giftnow.ts`, `config/admin-giftnow.ts`).

**Acceptance:** admin flips welcome ON/OFF and edits packs; changes persist and are read by the server settings service.

---

## Phase 2 — Welcome bonus (R1 · R3 · R4 · R5)

**Trigger point:** on **successful mobile verification** (that's when we have a verified mobile and SMS-only delivery is possible) in the `mobile-verification` module.

**Flow when welcome is ON and user is newly mobile-verified & unclaimed:**
1. System mints a single-use `WELCOME_BONUS` card (value from settings), assigned to that user.
2. **SMS the card number** to the user's verified mobile (`delivery.service.ts`).
3. Client shows a "You've got a welcome gift — redeem it" prompt.
4. User enters the card number → server sends **OTP via SMS** to their mobile → user enters OTP → **30 credits** credited to wallet.
5. Card flips `FULLY_REDEEMED`; `user.welcomeCreditGrantedAt = now()`.

**Server tasks:**
- [ ] Welcome issuance service: on-demand mint + assign + SMS. Guard: skip if welcome disabled, mobile unverified, or `welcomeCreditGrantedAt` set / mobile already claimed (`oneClaimPerMobile`).
- [ ] `redemption.service.ts`: treat `WELCOME_BONUS` as OTP-required, **SMS-only**, OTP target = **logged-in user's verified mobile** (not a stored recipient). Reuse existing `sendRedeemOtp()` / `Otp` / `redeemCode(otp)` path.
- [ ] One-per-account/mobile guard inside the redemption transaction; stamp `welcomeCreditGrantedAt`.
- [ ] (Optional) Admin **bulk pre-generate** welcome cards for offline distribution — reuse `adminCreate()` with `type: WELCOME_BONUS`.

**Client tasks:**
- [ ] New-user welcome prompt/banner (only when a welcome card is pending).
- [ ] `GiftNowRedeem.tsx`: SMS-OTP redemption path for welcome cards (enter code → request SMS OTP → verify).

**Acceptance:** with welcome ON, a new mobile-verified user receives an SMS code, redeems via SMS OTP, gets 30 credits, and **cannot** claim a second welcome; with welcome OFF, no card is issued.

---

## Phase 3 — Buy credits (R2, tiered top-up)

**Goal:** existing users buy credits at the admin-configured bonus rate via Fonepay.

**Server** (`giftcard-giftnow`, modeled on `giftcard-fonepay.service.ts`):
- [ ] `GET /gift-cards/credits/packs` → active packs from settings (public).
- [ ] `POST /gift-cards/credits/fonepay/qr` → Fonepay QR for the pack's **priceNpr**.
- [ ] `POST /gift-cards/credits/fonepay/verify` → on **server-verified** payment, `wallet.creditWallet(userId, pack.credits)`; **idempotent** per payment reference (de-dupe like `debitWallet` does by `orderId`); write `GiftCardAuditLog`.
- [ ] Resolve pack from **server settings** only — never trust client-sent credit amounts. Blocked when `creditsPurchaseEnabled` is false.

**Client:**
- [ ] New **"Buy Credits"** page/component (pack picker + Fonepay QR), reusing existing Fonepay QR UI.
- [ ] `account/wallet/page.tsx`: show credits balance + transaction history.

**Acceptance:** user pays Rs 30 → wallet gains 38 credits (per settings) exactly once per payment; disabled cleanly when the master switch is off.

---

## Phase 4 — Hardening, analytics, polish

- [ ] Abuse control: **one bonus per verified mobile** (not just per account id) to blunt multi-account farming.
- [ ] Idempotency tests for welcome redeem + credit purchase (extend existing `*.spec.ts`).
- [ ] Admin analytics: welcome issued vs redeemed, redemption rate, credits sold, outstanding wallet liability (extend `getAnalytics()`).
- [ ] Edge cases: welcome toggled off mid-flow (already-issued cards still redeemable?), duplicate SMS suppression (OTP cooldown already exists), pool/generation failure fallback.

---

## Files to touch (index)

**Server**
- `prisma/schema.prisma` + new migration
- `modules/giftcard-giftnow/settings.service.ts`
- `modules/giftcard-giftnow/giftcard.service.ts`
- `modules/giftcard-giftnow/redemption.service.ts`
- `modules/giftcard-giftnow/giftcard.controller.ts` (+ new credit-pack endpoints or a new `credits.controller.ts`)
- `modules/admin-giftnow/admin.controller.ts` + `dto/` (credit-settings DTO)
- `modules/mobile-verification/*` (welcome trigger hook)
- `modules/auth/*` (only if trigger moves to onboarding instead of mobile-verify)
- New credit-purchase Fonepay service (pattern: `giftcard-fonepay.service.ts`)

**Client**
- `components/admin/giftnow/` — new "Credit System" panel
- `components/components-giftnow/giftnow/GiftNowRedeem.tsx` — SMS-OTP welcome path
- New "Buy Credits" page/component
- `app/(account)/account/wallet/page.tsx` — credits + history
- `hooks/queries/use-giftnow-admin.ts`, `api/api-giftnow.ts`, `config/admin-giftnow.ts`
- New-user welcome prompt/banner
- ⚠️ Read `sellnow-client/node_modules/next/dist/docs/` first (customized Next.js — see `AGENTS.md`).

---

## Open items to confirm before/within each phase

1. **Credit-pack seed values** (Phase 3) — confirm the proposed rising-bonus table or supply exact tiers.
2. **Retroactive welcome** — when admin flips welcome ON, do already-registered unclaimed users also become eligible, or only new signups from that point? (Default: eligible on their next qualifying event / a one-time backfill can be added.)
3. **Welcome trigger point** — on mobile verification (recommended, SMS-ready) vs onboarding completion.
4. **Bulk pre-generation** — needed for offline/physical distribution, or is on-demand auto-issue enough?

---

## Build order & estimate

Phase 0 → 1 → 2 → 3 → 4. Roughly **1–1.5 weeks** for one full-stack dev; ~70% of infra (cards, wallet, OTP, SMS, batches, Fonepay, admin scaffolding) already exists — this is mostly wiring + small model changes.

**Recommended first PR:** Phase 0 + Phase 1 (foundation + admin panel), so the team leader can control every value before customer-facing flows go live.
