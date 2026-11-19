# GiftNow — Occasion Card Image Upload: Recommendation Report

**Date:** 2026-07-24
**Author:** Engineering review
**Status:** Recommendation (pending approval)
**Scope:** How occasion / festival card images should be uploaded, stored, and served — and how to fix the blank images in production.

---

## 1. TL;DR

- **Do NOT store the image in the database.** Store the image **file** in **DigitalOcean Spaces** (object storage) and keep only a short **storage key** string in the DB column `OccasionCard.imagePath`.
- This is **already the standard pattern** in this codebase (products, banners, advertisements, avatars, verification docs all do it via `UploadsService`). The occasion-card uploader is the **only** feature that bypasses it by writing to the API server's local disk and returning a relative `/uploads/...` path — which is exactly why the card art is blank in production.
- **Fix = make occasion uploads use `UploadsService` like everything else**, plus a one-time migration of the existing card rows to Spaces.
- No new infrastructure, no new env vars, no schema change required. Spaces is already configured (that's why product/banner images work in production).

---

## 2. Directly answering "DB or elsewhere?"

| Option | Verdict | Why |
|---|---|---|
| **Image bytes in the DB** (e.g. `bytea` / base64 column) | ❌ Reject | Bloats the DB and every backup, kills query/row performance, no CDN caching, can't be served efficiently, no browser caching. Anti-pattern for web assets. |
| **Image file on the API server's local disk** (current behaviour) | ❌ Reject | DigitalOcean App Platform / container filesystems are **ephemeral** — files are wiped on every redeploy, restart, or scale event. Also unreachable from the frontend origin (see §3). This is the present bug. |
| **Image file in object storage (DO Spaces) + storage key in DB** | ✅ **Recommended** | Durable, CDN-served, origin-independent absolute URLs, and identical to how the rest of SellNow already handles images. |

**Rule of thumb this project already follows:** *the database stores a **reference** to the file, never the file itself.*

---

## 3. Why the current occasion upload breaks in production

Two stacked problems:

### Problem A — relative path resolves to the wrong host
`OccasionController.uploadCard` returns `imagePath: "/uploads/cards/{slug}/{file}"` — a **relative, same-origin path** (`occasion.controller.ts:238`). The buy page renders it directly into an `<img>` (`GiftCard.tsx:60`).

A relative `src` resolves against the **current origin**, so in production the browser requests:

```
https://sellnownp.com/uploads/cards/...   ← frontend host (no such file)
```

but the file only exists on `https://api.sellnownp.com`. The only bridge is the Next.js rewrite `/uploads/* → API_PROXY_TARGET` (`next.config.ts:56`), which defaults to `http://127.0.0.1:3000` — not the API on a split-host deployment. Result: image 404s → blank card. (The theme name and amount still show because that JSON comes from the **absolute** `NEXT_PUBLIC_API_URL`, which works.)

### Problem B — local disk is ephemeral
Even if the path resolved, the file is written to the API's local `uploads/cards/` folder (`occasion.controller.ts:197-220`), which does not survive redeploys on managed hosting. Admin-uploaded cards would vanish over time.

---

## 4. The project already has the correct pattern

Every other image type flows through `UploadsService`:

```
Client uploads file
   → UploadsService.saveXxx(file)
       → if Spaces enabled: PUT object to DO Spaces, returns storage KEY
       → else (local dev): write to ./uploads, returns storage KEY
   → DB stores the KEY  (e.g. products.storageKey, banners.imageStorageKey)
   → On read: getPublicUrl(key) → absolute CDN URL, or client getMediaUrl(key)
```

Evidence:
- `UploadsService.getPublicUrl()` maps key → absolute Spaces URL in prod, `/uploads/{key}` in dev (`uploads.service.ts:47-62`).
- Used by products, banners, advertisements, chat, users, sellers, verification (`getPublicUrl` call sites across `src/modules/**`).
- Client mirror `getMediaUrl()` prepends `NEXT_PUBLIC_SPACES_CDN_BASE_URL` for Spaces keys (`sellnow-client/src/lib/media.ts:87`).
- Spaces is wired via `SpacesStorageService` and enabled whenever the `DO_SPACES_*` env vars are present (`spaces-storage.service.ts:29`) — which they are in production, since product images load.

**Occasion cards are the lone outlier** — they use a bespoke `multer diskStorage` and return a relative path instead of going through `UploadsService`.

---

## 5. Recommended architecture

### 5.1 Storage layout
Put card art in the same public bucket the CDN already fronts, under a dedicated prefix:

```
{PRODUCT_KEY_PREFIX}/cards/{occasionSlug}/{uuid}.{ext}
e.g.  dev-product-img/cards/dashain/9f3c....png
```

This matches how banners live at `{PRODUCT_KEY_PREFIX}/banners/...` (`uploads.service.ts:90`).

### 5.2 What the DB stores
- Column: keep the existing `OccasionCard.imagePath` (no migration of the schema needed).
- Value: the **storage key** (e.g. `dev-product-img/cards/dashain/9f3c.png`) in production, or a local key in dev — exactly like `products.storageKey`.

### 5.3 Backend changes
1. **Add a method to `UploadsService`** (mirrors `saveBannerImage`):
   ```ts
   async saveOccasionCardImage(slug: string, file: Express.Multer.File): Promise<string> {
     this.assertAllowed(file, [...LISTING_IMAGE_MIMES], BANNER_MAX_BYTES);
     if (this.spaces.isEnabled()) {
       const ext = this.extensionFor(file);
       const key = `${this.productKeyPrefix}/cards/${slug}/${randomUUID()}${ext}`;
       return this.spaces.upload(key, file.buffer, file.mimetype);
     }
     return this.persistOccasionCard(slug, file); // local-dev fallback → returns key
   }
   ```
2. **Rewrite `OccasionController.uploadCard`** to use `memoryStorage` (buffer, not disk) and call `uploadsService.saveOccasionCardImage(slug, file)`. Return the resolved public URL for immediate admin preview:
   ```ts
   const key = await this.uploads.saveOccasionCardImage(slug, file);
   return { imagePath: this.uploads.getPublicUrl(key) };
   ```
   Keep the existing MIME allow-list (PNG/JPEG/WEBP/GIF; **no SVG**) and 5 MB cap.
3. **Resolve keys → URLs on read** so the frontend keeps rendering `imagePath` directly with no client change. In `OccasionService.listActive()` and `adminList()`, map each card's stored key through `uploadsService.getPublicUrl(card.imagePath)` before returning (same idea as banners returning `imageUrl`).
4. **Wire the module**: `OccasionModule` must `imports: [UploadsModule]` (which already `exports: [UploadsService]`), and inject `UploadsService` into the controller/service.

> Net effect: the DB holds a durable key, and the API always returns an **absolute CDN URL** to the client → renders regardless of origin, survives redeploys. `next/image` already uses `unoptimized` on these cards, so no `remotePatterns` change is needed.

### 5.4 Frontend changes
None required if the API returns resolved URLs (§5.3 step 3). `GiftCard.tsx` / `CardPicker.tsx` render `imagePath` as-is. (Optional cleanup: route through `getMediaUrl()` for consistency, but not necessary.)

---

## 6. Migration of existing occasion cards

Existing rows point at `/uploads/cards/...`, `/cards/...`, and the seed defaults; the same PNGs are also committed at `sellnow-client/public/cards-giftnow/**`. One-time backfill script (`scripts/`):

1. Query all `OccasionCard` rows.
2. For each `imagePath` that is **not** already a Spaces key/URL:
   - Locate the source file: prefer server `uploads/cards/{slug}/{file}`; fall back to client `public/cards-giftnow/{slug}/{file}`.
   - Upload to Spaces at `{PRODUCT_KEY_PREFIX}/cards/{slug}/{uuid}{ext}`.
   - Update the row's `imagePath` to the returned key.
3. Log any row whose source file is missing (re-upload via admin UI).
4. Update the hard-coded seed paths in `OccasionService.seedDefaultOccasions()` (dev-only) to the new keys, or leave dev on local `/uploads`.

Idempotent: rows already holding a Spaces key/URL are skipped.

---

## 7. Config / environment checklist

Already present in production (products work), so **no new setup expected**:
- Backend: `DO_SPACES_ENDPOINT`, `DO_SPACES_OBJECT_ACCESS_KEY`, `DO_SPACES_OBJECT_SECRET_KEY`, `PRODUCT_IMG_BUCKET`, `PRODUCT_KEY_PREFIX`, optional `DO_SPACES_CDN_BASE_URL` (`configuration.ts:120`).
- Frontend: `NEXT_PUBLIC_SPACES_CDN_BASE_URL` (already set in `.env`).
- Bucket objects are uploaded `public-read` (`spaces-storage.service.ts:67`) and CORS on the bucket already allows the site (product images load).

Nothing to change here — this is the point of reusing the existing pipeline.

---

## 8. Effort, risk, rollback

- **Effort:** ~½ day. One `UploadsService` method, one controller rewrite, a small read-mapping, module wiring, one migration script.
- **Risk:** Low. Reuses a battle-tested pipeline; no schema change; MIME/size limits preserved.
- **Rollback:** Revert the controller change; old `/uploads` rows still resolve in dev. Migration is additive (Spaces objects + key strings), so it's safe to re-run or leave in place.

### Optional immediate hotfix (before the full change ships)
Set `API_PROXY_TARGET=https://api.sellnownp.com` in the **frontend's** production env and redeploy. That makes the `/uploads/*` rewrite reach the API so *existing* cards render — but it does **not** fix the ephemeral-disk problem, so treat it as a stopgap only.

---

## 9. Recommendation

Adopt §5: **file → DigitalOcean Spaces, key → `OccasionCard.imagePath` in the DB**, by routing occasion uploads through the existing `UploadsService`, plus the §6 migration. It fixes both production problems, removes the lone inconsistency in the media pipeline, and adds no new infrastructure.
