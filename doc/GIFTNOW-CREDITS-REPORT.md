# SellNow × GiftNow — Credits & Welcome-Bonus Feature Report

**Prepared:** 2026-07-23
**Source:** Team leader's two handwritten note pages
**Scope:** What the notes ask for, how it maps to the existing code, and how to build it.

---

## 1. What the notes actually say (transcription)

**Page 1 (New vs Existing user):**

> **SellNow**
> **New User** — should get **50 credits** as welcome from GiftNow side.
> **Existing User** — should be able to **buy** credits:
> - Rs 10 → 15 credits
> - Rs 30 → 35 credits
> - …likewise (a tiered table)

**Page 2 (Bulk card + redemption rules):**

> - Generate a **bulk gift card worth [N] credits** from **our admin side** for the welcome bonus (GiftNow side), and it **can be redeemed as usual**.
> - And **send the card number for mobile authentication** (OTP) the **first time**.
> - **No user can use the same card again in the same ID** (one card = one use, one bonus per account).

> ⚠️ "worth **no** credits" on the page is ambiguous handwriting — it most likely reads "worth **50** credits" (the welcome value) or "worth *a set number of* credits." **Confirm the exact value** (see Decisions, §7).

---

## 2. What the team leader wants (plain English)

There are **two "sides"** of the same platform:

- **SellNow** = the C2C marketplace (buy/sell listings, auctions).
- **GiftNow** = the gift-card / **credits wallet** sub-system that already lives inside SellNow.

The request is to build a **credits/loyalty layer** on top of GiftNow:

| # | Requirement | Meaning |
|---|-------------|---------|
| **R1** | New user → 50 welcome credits | Every brand-new SellNow account receives 50 credits, once, via a GiftNow welcome card. |
| **R2** | Existing user → buy credits (bonus rate) | A top-up/recharge where you get **more credits than rupees paid** (Rs 10 → 15, Rs 30 → 35, tiered). |
| **R3** | Admin bulk-generates welcome cards | Admin pre-creates a pool of welcome gift cards (each worth the bonus value) that new users redeem "as usual." |
| **R4** | Card number + mobile OTP on first use | Redeeming a card sends an OTP to the user's **mobile** to authenticate the first-time redemption. |
| **R5** | One card per user / no reuse | A card can be redeemed only once, and a user can claim the welcome bonus only once per account/ID. |

**Intended welcome flow (reading all notes together):**

1. Admin pre-generates a **bulk batch of "welcome" cards**, each worth 50 credits (R3).
2. A new user signs up and verifies their mobile.
3. The system hands that user **one unused welcome card number**, delivered to their **mobile via SMS** (R4 – "send the card number").
4. User enters the card number on the redeem screen → system sends an **OTP to their mobile** → user enters OTP → **50 credits** land in their GiftNow wallet (R1, R4).
5. That card is now spent and locked to that account; the user cannot redeem another welcome card (R5).

---

## 3. Good news — most of the plumbing already exists

The `giftnow` subsystem (server modules `giftcard-giftnow`, `wallet-giftnow`, `admin-giftnow`, `checkout-giftnow`, `delivery-giftnow`; client `components-giftnow` + `admin/giftnow`) already implements:

| Capability | Where |
|-----------|-------|
| Gift-card data model (code, PIN, QR, status, batch, redeemer) | `prisma/schema.prisma` → `GiftCard`, `GiftCardBatch` |
| **Credits wallet** (balance, credited/debited totals, audit log) | `GiftCardWallet`, `GiftCardAuditLog`, `wallet-giftnow/wallet.service.ts` |
| **Admin bulk card creation** (batches, CSV export) | `giftcard.service.ts → adminCreate()`, `admin-giftnow/admin.controller.ts` |
| **Redemption → wallet credit** (single-use: `ACTIVE → FULLY_REDEEMED`) | `giftcard-giftnow/redemption.service.ts → redeemCode()` |
| **OTP over Email/SMS** for redemption (currently customer cards only) | `redemption.service.ts → sendRedeemOtp()`, `Otp` model, `delivery.service.ts` |
| **Mobile OTP infra** (Sparrow SMS) | `modules/mobile-verification`, `MobileVerification` model |
| **Fonepay payment** for card purchase | `giftcard-giftnow/giftcard-fonepay.service.ts` |
| Wallet used at checkout to offset item totals | `checkout-giftnow/checkout.service.ts` |
| Admin analytics / card list / cancel / reset-PIN | `giftcard.service.ts`, `admin.controller.ts` |

**Key architectural fact:** the wallet balance is stored as a `Decimal` and is spent **1:1 against rupee totals** at checkout (`checkout.service.ts`). So the cleanest definition of a "credit" is:

> **1 credit = NPR 1 of checkout/purchasing power.**

Under that model: "Rs 10 → 15 credits" = pay NPR 10, receive NPR 15 of wallet value = a **50% promotional bonus** the company absorbs. This reuses everything already built. (See Decisions §7 if credits should instead be a separate unit.)

---

## 4. Gaps — what does NOT exist yet

1. **No welcome bonus** — nothing grants credits on signup. (Auth user-creation paths in `auth.repository.ts` don't touch the wallet.)
2. **No "buy credits" tiered top-up** — the existing purchase flow mints a **gift card at face value** for a *recipient*; it is not a self top-up that credits *more* than you pay. R2 needs a new **credit-pack recharge** flow.
3. **OTP is limited to customer-purchased cards** — `redemption.service.ts` only requires OTP when `card.isCustomerPurchase === true`; **admin/welcome cards fall back to a static PIN**. R4 needs OTP (to the redeemer's mobile) for welcome cards too.
4. **No "one welcome per account" rule** — a card is single-use, but nothing stops one user from redeeming **many different** welcome cards. R5 needs a per-account welcome guard.
5. **Amount minimum blocks small values** — `settings.minAmount` defaults to **100**, and `AdminCreateDto.amounts` enforces `@Min(100)`. A **50-credit** welcome card or **15-credit** pack would be **rejected** today. Validation must allow small welcome/promo values.
6. **No card category for "welcome"** — `GiftCardType` is only `DIGITAL | PHYSICAL | CORPORATE_BULK`. Need a way to tag welcome/promo cards.
7. **No auto-allocation** of a pooled welcome card to a new user, and no SMS-of-card-number on signup.

---

## 5. How to build it (design)

### 5.1 Data model changes (`prisma/schema.prisma` + new migration)

```prisma
enum GiftCardType {
  DIGITAL
  PHYSICAL
  CORPORATE_BULK
  WELCOME_BONUS      // NEW — promotional welcome card
}

model User {
  // NEW — idempotency for R1/R5: set when the user claims their welcome bonus
  welcomeCreditGrantedAt DateTime? @map("welcome_credit_granted_at")
  // ...existing fields
}
```

Store tunables in the existing `GiftNowSetting` key/value table (same pattern as `bulkDiscounts`):

- `welcome_bonus`: `{ enabled: true, credits: 50 }`
- `credit_packs`: `[{ priceNpr: 10, credits: 15 }, { priceNpr: 30, credits: 35 }, …]`

> Making these **admin-editable settings** (not hard-coded) means the boss can change 50 → 100, or add pack tiers, without a deploy.

### 5.2 R1 + R3 + R4 + R5 — Welcome bonus via redeemable card

**Admin side (R3):** extend `giftcard.service.ts → adminCreate()` to accept `type: WELCOME_BONUS` and bulk-generate a batch at the welcome value. Bypass the `minAmount` floor for this type. Add a "Welcome batch" option to the admin issue UI (`components/admin/giftnow/admin-giftnow-issue.tsx`).

**Allocation + delivery (R4 "send the card number"):** on signup/onboarding completion (single hook — `onboardingCompletedAt` in `auth.service.ts`), pop one **unredeemed `WELCOME_BONUS`** card from the pool, set its `purchasedByAccountId`/`recipientPhone` to the new user, and **SMS the card number** to their verified mobile via `delivery.service.ts`.

**Redemption with mobile OTP (R4):** in `redemption.service.ts`:
- Treat `WELCOME_BONUS` like a card that **requires OTP**, but target the **logged-in user's verified mobile** (not a stored recipient).
- Reuse the existing `sendRedeemOtp()` → `Otp` → `redeemCode(otp)` path; just broaden the `isCustomerPurchase` branch to also cover `type === 'WELCOME_BONUS'`.

**One-per-account guard (R5):** inside the redemption transaction:
- Reject if `card.type === 'WELCOME_BONUS'` **and** `user.welcomeCreditGrantedAt != null`.
- On success, set `user.welcomeCreditGrantedAt = now()` in the same transaction.
- The card's `ACTIVE → FULLY_REDEEMED` flip (already present) prevents reusing the *same* card.

> Simpler alternative for R1 (worth discussing): skip the card entirely and **auto-credit 50 to the wallet** on signup (`wallet.creditWallet(userId, 50)`), guarded by `welcomeCreditGrantedAt`. Less admin control and no OTP step — but the notes explicitly describe the **card-based** flow, so the card approach is the primary recommendation.

### 5.3 R2 — Buy credits (tiered bonus top-up)

New **credit-recharge** flow (distinct from gift-card purchase):

1. New endpoints, e.g. `POST /gift-cards/credits/packs` (list) and a Fonepay create/verify pair modeled on `giftcard-fonepay.service.ts`.
2. User picks a pack (Rs 10 → 15 credits) → Fonepay QR → on **verified payment**, call `wallet.creditWallet(userId, pack.credits, …)` — credit the **credits** value, not the rupees paid.
3. New client page/component "**Buy Credits**" (e.g. under `app/(marketplace)/buy` or account wallet), reusing the existing Fonepay QR UI.
4. Record the recharge in `GiftCardAuditLog` (already the audit sink) for reconciliation.

**Guardrails:** validate the chosen pack against the server-side `credit_packs` setting (never trust a client-sent credit amount), and make each Fonepay reference single-credit (idempotent), the same way `debitWallet` already de-dupes by `orderId`.

---

## 6. Files to touch (checklist)

**Server (`sellnow-server`)**
- `prisma/schema.prisma` — `WELCOME_BONUS` enum value, `User.welcomeCreditGrantedAt`; new migration under `prisma/migrations/`.
- `modules/giftcard-giftnow/settings.service.ts` — `welcome_bonus` + `credit_packs` settings.
- `modules/giftcard-giftnow/giftcard.service.ts` — welcome-card creation + `minAmount` bypass for promo types.
- `modules/giftcard-giftnow/redemption.service.ts` — OTP for `WELCOME_BONUS` to user's mobile; one-welcome-per-account guard.
- `modules/admin-giftnow/dto/admin-create.dto.ts` — allow `WELCOME_BONUS` and small amounts.
- `modules/auth/auth.service.ts` — allocate + SMS welcome card at signup/onboarding.
- **New:** credits/top-up service + controller + Fonepay verify (pattern: `giftcard-fonepay.service.ts`).

**Client (`sellnow-client`)**
- **New "Buy Credits" page/component** (pack picker + Fonepay QR).
- `components/components-giftnow/giftnow/GiftNowRedeem.tsx` — mobile-OTP path for welcome cards.
- New-user prompt/banner to redeem the welcome card.
- `components/admin/giftnow/admin-giftnow-issue.tsx` — "Welcome batch" issue option.
- `app/(account)/account/wallet/page.tsx` — show credits balance + history.

> Note: `sellnow-client/AGENTS.md` warns this is a **customized Next.js** — read `node_modules/next/dist/docs/` before writing client code.

---

## 7. Decisions to confirm with the team leader

1. **Welcome value:** is it **50 credits**? (Notes say "worth [no?] credits" — ambiguous.)
2. **Credit = ?** Recommended: **1 credit = NPR 1** of checkout value (reuses everything). Confirm, or specify a different conversion / a separate credits unit spendable only on certain things.
3. **Welcome delivery:** card-based redeem with mobile OTP (matches the notes) **vs** silent auto-credit on signup (simpler). Recommend card-based.
4. **Credit-pack table:** exact tiers beyond Rs 10→15 and Rs 30→35 ("likewise").
5. **Expiry:** do welcome credits / bought credits expire? (Not mentioned; recommend a config field.)
6. **Where credits are spendable:** all SellNow purchases (listing fees, auctions, orders) or a subset?
7. **Abuse controls:** OTP is tied to a **verified mobile** and one bonus per account — is mobile verification mandatory before the bonus is granted? (Recommended, to make R5 enforceable.)

---

## 8. Risks & edge cases

- **Small-amount validation** (min 100) will silently block 50-credit welcome and 15-credit packs — must be fixed first.
- **Multi-account abuse:** one person making many accounts to farm 50 credits. Mitigate with **mandatory mobile verification** + one bonus per **verified mobile**, not just per account id.
- **Fonepay trust boundary:** credits must be granted **only after server-verified payment**, and each payment reference must credit **once** (idempotency), or users could double-credit.
- **Client-supplied amounts:** never credit a client-sent credit value; always resolve the pack/bonus from server settings.
- **Race conditions:** welcome allocation and redemption must be transactional (the wallet service already locks rows `FOR UPDATE` — follow that pattern).

---

## 9. Suggested build order

1. **Foundation:** schema migration (`WELCOME_BONUS`, `welcomeCreditGrantedAt`) + settings (`welcome_bonus`, `credit_packs`) + relax min-amount for promo types.
2. **R1/R3/R4/R5 – Welcome:** admin welcome-batch creation → signup allocation + SMS → OTP redeem to mobile → one-per-account guard.
3. **R2 – Buy credits:** credit-pack Fonepay flow + wallet credit + client "Buy Credits" page.
4. **UX polish:** wallet/credits display, new-user redeem prompt, admin analytics for welcome/redemption rates.
5. **Hardening:** abuse limits, idempotency tests, expiry (if adopted).

**Rough effort:** ~1–1.5 weeks for one full-stack developer, because ~70% of the infrastructure (cards, wallet, OTP, batches, Fonepay, admin UI) already exists — this is mostly **wiring + small model changes**, not greenfield.
