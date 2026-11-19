# SellNow Project Structure Map

This file outlines the complete project structure of the SellNow C2C Marketplace (both frontend and backend).

---

## 🎨 Workspace Root

- [Client package.json](file:///e:/SELLNOW-giftcard/sellnow-client/package.json) — Node configuration and scripts for the frontend.
- [Server package.json](file:///e:/SELLNOW-giftcard/sellnow-server/package.json) — Node configuration and scripts for the NestJS API.
- [Database Docker Compose](file:///e:/SELLNOW-giftcard/sellnow-server/docker-compose.yaml) — Docker configuration for local Postgres and Redis database instances.

---

## 💻 Frontend Client Workspace (`sellnow-client`)

Path: [sellnow-client](file:///e:/SELLNOW-giftcard/sellnow-client)

### 📂 Client App Routes (`src/app/`)
Next.js App Router endpoints and pages:
- [Globals.css](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/globals.css) — Tailwind CSS v4 directives.
- [Root Layout](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/layout.tsx) — Top-level layout with query clients and theme providers.
- [Landing Page](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/page.tsx) — Main marketplace entry point.

#### Route Groups:
* **`(auth)`** (Session management):
  - [Login](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(auth)/login/page.tsx) — Email/password & Google login forms.
  - [Register](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(auth)/register/page.tsx) — User sign-up flow.
  - [Verify Phone](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(auth)/verify-phone/page.tsx) — OTP submission.
* **`(account)`** (User dashboard space):
  - [Account Home](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(account)/account/page.tsx) — Profile/address management.
  - [My Listings](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(account)/account/listings/page.tsx) — Seller listings editor & pricing models.
  - [Seller Verification](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(account)/account/seller/verification/page.tsx) — KYC verification files manager.
* **`(admin)`** (Moderation portals):
  - [Dashboard](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(admin)/admin/page.tsx) — Platform metrics and active audit listings.
  - [Verifications Queue](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(admin)/admin/verifications/page.tsx) — Pending seller KYC verifications.
* **`(marketplace)`** (Public shopping pages):
  - [Browse Page](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(marketplace)/(with-footer)/browse/page.tsx) — Filters and product grid maps.
  - [Product Detail](file:///e:/SELLNOW-giftcard/sellnow-client/src/app/(marketplace)/(with-footer)/products/[id]/page.tsx) — Detailed product metadata, bids, and purchase hooks.

### 📂 Client Components (`src/components/`)
Reusable user interface modules:
- [UI Elements](file:///e:/SELLNOW-giftcard/sellnow-client/src/components/ui) — Dialog, Button, Input, Dropdown, Textarea.
- [Chat Components](file:///e:/SELLNOW-giftcard/sellnow-client/src/components/chat) — Live inbox panel, Thread details, Websocket context providers.
- [Home Page components](file:///e:/SELLNOW-giftcard/sellnow-client/src/components/home) — Slider Carousels, Flash Sale grid cards, and Live Auctions.
- [Layout Sections](file:///e:/SELLNOW-giftcard/sellnow-client/src/components/layout) — Sticky Headers, marketplace navbars, Notification list drawers.
- [Loading skeletons](file:///e:/SELLNOW-giftcard/sellnow-client/src/components/skeletons) — Content placeholder indicators.

### 📂 API Connectors (`src/api/`)
API service wrappers built on Axios:
- [Axios Config](file:///e:/SELLNOW-giftcard/sellnow-client/src/api/axios-instance.ts) — Base Axios client with request/response interceptors.
- [Auth API](file:///e:/SELLNOW-giftcard/sellnow-client/src/api/auth.api.ts) — Server communication endpoints for credentials and tokens.
- [Products API](file:///e:/SELLNOW-giftcard/sellnow-client/src/api/products.api.ts) — Listings, ratings, and recommendation endpoints.

---

## ⚙️ Backend Server Workspace (`sellnow-server`)

Path: [sellnow-server](file:///e:/SELLNOW-giftcard/sellnow-server)

### 📂 Main Bootstrap File Structure
- [main.ts](file:///e:/SELLNOW-giftcard/sellnow-server/src/main.ts) — App instantiator. Sets global pipes, logs interceptors, and swagger directories.
- [app.module.ts](file:///e:/SELLNOW-giftcard/sellnow-server/src/app.module.ts) — System modules combiner.

### 📂 Database migrations & configurations (`prisma/`)
- [schema.prisma](file:///e:/SELLNOW-giftcard/sellnow-server/prisma/schema.prisma) — Database models defining Users, Listings, Auctions, Chat rooms, Reviews, and Payments.
- [Database Seeders](file:///e:/SELLNOW-giftcard/sellnow-server/prisma/seed.ts) — Seeds the database with categories, listings, settings, and mock users.

### 📂 Modular APIs (`src/modules/`)
Features containing endpoints, services, repositories, and entities:
- [auth/](file:///e:/SELLNOW-giftcard/sellnow-server/src/modules/auth) — Email authentication, phone verification, and Google login handlers.
- [users/](file:///e:/SELLNOW-giftcard/sellnow-server/src/modules/users) — Profile properties and user address lists.
- [products/](file:///e:/SELLNOW-giftcard/sellnow-server/src/modules/products) — Listing creation, status updates, images configuration.
- [auctions/](file:///e:/SELLNOW-giftcard/sellnow-server/src/modules/auctions) — Core bidding logic, schedulers for starting and closing auctions, live Socket.IO update streams.
- [chat/](file:///e:/SELLNOW-giftcard/sellnow-server/src/modules/chat) — Direct Messaging services, conversations gateway, active statuses.
- [mobile-verification/](file:///e:/SELLNOW-giftcard/sellnow-server/src/modules/mobile-verification) — Sparrow SMS integration for phone verification.
- [payments/](file:///e:/SELLNOW-giftcard/sellnow-server/src/modules/payments) — Fonepay checkout, reference signature generators, and IPN callback listeners.
- [notifications/](file:///e:/SELLNOW-giftcard/sellnow-server/src/modules/notifications) — Firebase Cloud Messages (FCM) push notification engine.
- [support/](file:///e:/SELLNOW-giftcard/sellnow-server/src/modules/support) — Ticketing infrastructure and chat transcripts for resolving buyer-seller disputes.
