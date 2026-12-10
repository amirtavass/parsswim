# ParsSwim — Architecture & Migration Plan

**Status: deployed 2026-11-18 (Phase 3).** Compute is **Azure App Service F1
(Free)** in `italynorth`, the database is **Azure DocumentDB Free Tier**
(MongoDB-compatible) in `switzerlandnorth`, storage is **AWS S3**, and the custom
domain is served through a **Cloudflare Worker**. No VM, no droplet, no Docker,
no local MongoDB. The previous VM/Atlas plan is recorded in
[Appendix A](#appendix-a-superseded-phase-2-plan-2026-11-05).

## 1. Decision summary

| Workload | Provider | Spec | Cost | Notes |
| --- | --- | --- | --- | --- |
| Frontend + backend | **Azure App Service F1 (Free, Linux)** | Node 22, plan `parsswim-plan-free-it`, app `parsswim-web`, `italynorth` | **$0** | `pm2-runtime` runs Next.js (`:8080`) and Express (`127.0.0.1:4000`) in one app |
| Database | **Azure DocumentDB Free Tier** | `parsswim-db`, `switzerlandnorth`, MongoDB-compatible, 32 GB, server 7.0 | **$0** | One free cluster per subscription; no HA/backup (we keep `mongodump`) |
| Object storage — production | **AWS S3, `eu-north-1`** | `parsswim-uploads-amir` public for `uploads/*`; backups bucket private | **pennies/month** | IAM key `parsswim-deploy`; via `@aws-sdk/client-s3` |
| Object storage — fallback | **Cloudflare R2** | S3-compatible; 10 GB, zero egress | **$0** | Same code, env-only switch |
| Object storage — local/CI | **LocalStack + Docker** | `http://localhost:4566`, path-style | $0 | Optional |
| DNS / TLS / proxy | **Cloudflare** | Free plan; Worker host-rewrite; proxied records | $0 | `parsswim.dev` only |
| Legacy host | DigitalOcean droplet `161.35.174.84` | destroyed | — | DNS still needs to move |

## 2. Why this split

- **Azure App Service is compute only.** One Linux app runs both Next.js and
  Express; no VM to patch, no Nginx, no Certbot, no static IP.
- **DocumentDB is the database.** Managed, MongoDB-wire-compatible, free for the
  life of the account, external to the app.
- **AWS S3 is object storage.** Images are served browser → S3 directly; the app
  only redirects `/uploads/*`.
- **Storage is provider-agnostic.** AWS S3, R2 and LocalStack use identical
  `@aws-sdk/client-s3` code and canonical `S3_*` env vars.
- **Same-origin by design.** Next rewrites `/api/*` and `/uploads/*` to Express,
  so sessions, admin JWT and Zarinpal callbacks work without CORS or cookie
  gymnastics.

## 3. Current state (verified 2026-11-18)

### Application

| Component | Detail |
| --- | --- |
| Frontend | Next.js 15.1 (React 18), App Router, Tailwind; `next start` on `:8080` |
| Backend | Express 4 on `127.0.0.1:4000`, Passport + JWT, `express-session` in DocumentDB |
| Database | DocumentDB `parsswim-db`, DB `parsswim`; collections 12 products, 4 classes, 4 users, 0 payments, 0 sessions |
| Uploads | Multer `memoryStorage` (5 MB, image MIME) → `backend/lib/storage.js` → S3; `/uploads/*` 302 → S3 |
| Fonts | Self-hosted via `@fontsource/poppins` + `@fontsource/vazirmatn` (no build-time Google Fonts) |
| Payments | Zarinpal sandbox; callbacks `${PAYMENT_CALLBACK_BASE}/...` default `https://parsswim.dev/api` |
| Processes | `pm2-runtime start ecosystem.config.js` (`parsswim-api`, `parsswim-web`) |

### Live infrastructure

| Item | Detail |
| --- | --- |
| App | `https://parsswim-web.azurewebsites.net` (F1 Free, Linux, Node 22, `italynorth`) |
| App Service plan | `parsswim-plan-free-it` (F1; 60 CPU-min/day, 1 GB RAM, 1 GB disk) |
| Database | `parsswim-db.mongocluster.cosmos.azure.com` (`switzerlandnorth`) |
| Network access | DocumentDB firewall: local admin IP + App Service outbound range `4.232.0.0/16` |
| Storage | S3 `parsswim-uploads-amir` (`eu-north-1`); 65 images uploaded, size/MD5 verified |
| Domain | `parsswim.dev` / `www.parsswim.dev` still on the dead droplet IP — Cloudflare Worker pending |
| Secrets | Azure App Settings; local copy in `%USERPROFILE%\.azure\parsswim-prod.env` |
| Deploy | `powershell -ExecutionPolicy Bypass -File scripts/deploy-appservice.ps1` (Oryx build, ~8–12 min) |

### Verified health

| Check | Result |
| --- | --- |
| `/` | 200 |
| `/api`, `/api/health` | 200, `"database": "connected"` |
| `/api/products` / `/api/classes` | 12 / 4 |
| `/api/admin/me` (unauthenticated) | 401 |
| `/admin/login` | 200 |
| `/uploads/images/*` | 302 → S3 200 |
| CORS preflight (Azure host origin) | 204 |

### Backups

| Artifact | Local path (git-ignored) | Status |
| --- | --- | --- |
| Database | `backups/db_dump/parsswim-dump/parsswim/` (`mongodump --gzip`) | Restored into DocumentDB |
| Uploads | `backups/uploads/images/` (65 files) | Uploaded to S3, verified |

## 4. Target architecture

```
Browser
  |
Cloudflare (DNS, TLS, proxy) — parsswim.dev / www.parsswim.dev
  |  Worker: rewrite Host -> parsswim-web.azurewebsites.net
  v
Azure App Service F1 — Italy North (Linux, Node 22, pm2-runtime)
  /         -> Next.js :8080
  /api/*    -> Next rewrite -> Express :4000
  /uploads/*-> Next rewrite -> Express 302 -> S3
  |
  +--> Azure DocumentDB Free Tier (Switzerland North), DB parsswim
  +--> AWS S3 eu-north-1
         parsswim-uploads-amir (public images)
         backups bucket        (private mongodump)

Browser --(images, direct)--> AWS S3
```

## 5. Compute — Azure App Service F1

| Aspect | Detail |
| --- | --- |
| Tier | F1 Free, Linux, Node 22 (`NODE:22-lts`) |
| Region | `italynorth` (F1 quota is 1 per region; Germany is used by VioletWatch, Switzerland/Poland had 0) |
| Startup | `npm run start:prod` → `pm2-runtime start ecosystem.config.js` |
| Ports | Public routing to `8080` (`WEBSITES_PORT`); Express stays on `127.0.0.1:4000` |
| Limits | 60 CPU-minutes/day, 1 GB RAM, 1 GB disk, 10 F1 plans/region |
| Always On | **Not available** on F1 → cold start (10–30 s); use a Cloudflare Cron Trigger ping |
| Custom domain | **Not supported** on F1 → Cloudflare Worker host-rewrite |
| Build | Oryx on the host: `npm install` (+ `postinstall` → `npm --prefix backend ci --omit=dev`) then `next build` |
| Deploy | `scripts/deploy-appservice.ps1` (normalized zip, no `node_modules`/`.next`/`.env`) |
| Exit ramp | $100 student credit can buy a B1 plan (~$13/mo) if traffic outgrows F1; DocumentDB and S3 unchanged |

## 6. Object storage — S3-compatible (AWS S3 primary / R2 fallback)

### Design (implemented in `backend/lib/storage.js`)

1. `putObject(key, buffer, contentType)` and `deleteObject(key)` wrap
   `@aws-sdk/client-s3`. The client is built from `S3_ENDPOINT`, `S3_REGION`,
   `S3_ACCESS_KEY_ID`, and `S3_SECRET_ACCESS_KEY`; legacy `AWS_*`/`R2_*` names are
   accepted as fallbacks. Missing credentials fall back to local disk for dev.
2. Multer uses `memoryStorage`; the DB stores `/uploads/images/<name>`.
3. `GET /uploads/*` redirects (302) to the public S3/R2 URL; otherwise serves
   `backend/public/uploads`.
4. `scripts/migrate-uploads-to-s3.js` uploads the 65 images and verifies size/MD5.
5. `scripts/backup-db-to-s3.js` uploads `mongodump` archives to the private bucket.

### Migration tooling

| Script | Purpose |
| --- | --- |
| `scripts/deploy-appservice.ps1` | Package + deploy to App Service (Oryx build) |
| `scripts/init-s3-env.ps1` | Inject canonical `S3_*` values into `backend/.env` |
| `scripts/migrate-uploads-to-s3.js` | Upload `backups/uploads/images/` with verification |
| `scripts/backup-db-to-s3.js` | `mongodump --gzip` → private bucket |
| `scripts/setup-azure-vm.sh` | **Obsolete** (kept for history; no VM is used) |

### Canonical configuration

| Variable | AWS S3 | Cloudflare R2 | LocalStack |
| --- | --- | --- | --- |
| `S3_ENDPOINT` | *(empty)* | `https://<account_id>.r2.cloudflarestorage.com` | `http://localhost:4566` |
| `S3_REGION` | `eu-north-1` | `auto` | `us-east-1` |
| `S3_FORCE_PATH_STYLE` | `false` | `true` | `true` |
| `S3_UPLOADS_BUCKET` | `parsswim-uploads-amir` | same | same |
| `S3_BACKUPS_BUCKET` | `parsswim-backups-amir` | same | same |
| `S3_PUBLIC_BASE_URL` | `https://parsswim-uploads-amir.s3.eu-north-1.amazonaws.com` | `https://uploads.parsswim.dev` | `http://localhost:4566/parsswim-uploads-amir` |

## 7. Database — Azure DocumentDB Free Tier

| Aspect | Detail |
| --- | --- |
| Resource | `Microsoft.DocumentDB/mongoClusters` → `parsswim-db` |
| Region | `switzerlandnorth` (free tier availability) |
| Tier | Free (`sku: Free`), 32 GB, 1 node, no HA, server 7.0 |
| Database | `parsswim` — **the name must be in the URI** (`/parsswim?tls=true…`) |
| Connection | `mongodb+srv://<user>:<pass>@parsswim-db.mongocluster.cosmos.azure.com/parsswim?tls=true&authMechanism=SCRAM-SHA-256&retrywrites=false&maxIdleTimeMS=120000` |
| Restore | `mongorestore --gzip --dir backups/db_dump/parsswim-dump` (MongoDB Database Tools 100.13.0) |
| Backup | Periodic `mongodump` → `parsswim-backups-amir` (free tier has no backup/restore) |
| Limits | No HA/Entra/backup, 30 s transactions, 10 min cursors; pauses after 60 days of no connections |
| Compatibility | Mongoose 7 + `connect-mongo` work; indexes restored (`users.email` unique, `sessions.expires` TTL) |

## 8. Domain, DNS and TLS

- Cloudflare zone `parsswim.dev`, records for `@` and `www` **proxied**.
- A **Worker** on `parsswim.dev/*` and `www.parsswim.dev/*` rewrites `Host` to
  `parsswim-web.azurewebsites.net`, strips `x-forwarded-host`/`x-original-host`,
  and forwards the path/body. Cloudflare terminates client TLS (`Full` to the
  Azure origin, which has a valid `*.azurewebsites.net` certificate).
- F1 cannot bind custom domains or managed certificates, so no Azure-side domain
  binding is needed.
- Images resolve directly to
  `https://parsswim-uploads-amir.s3.eu-north-1.amazonaws.com/...`.

## 9. Cost model

| Resource | Spec | Est. / month |
| --- | --- | --- |
| Azure App Service | F1 Free, `italynorth` | **$0** |
| Azure DocumentDB | Free tier, 32 GB | **$0** |
| AWS S3 | ~8 MB images + small backups | **< $1** |
| Cloudflare | DNS + Worker + cron (free plan) | $0 |
| **Total** | | **~$0/month** |

## 10. Guardrails

1. **No AWS compute.** Do not attempt EC2/EIP/NAT/ALB.
2. Replace `AmazonS3FullAccess` with a bucket-scoped IAM policy after launch;
   rotate the access key if leaked.
3. `parsswim-uploads-amir` is public-read only for `uploads/*`; the backups bucket
   stays private.
4. DocumentDB firewall: admin IP + App Service outbound range; do not open
   `0.0.0.0/0`.
5. Azure budget alert on the student subscription.
6. Never ship `.env` files in the deploy zip (the script excludes them); secrets
   live in App Settings.
7. Deploy only through `scripts/deploy-appservice.ps1`.
8. Keep periodic `mongodump` backups; DocumentDB free tier has no restore.

## 11. Migration order

1. **Storage abstraction** — `lib/storage.js`, Multer memory storage, `/uploads`
   redirect, `S3_*` env, `scripts/init-s3-env.ps1`. *(done)*
2. **AWS S3** — IAM key, buckets, upload 65 images, verify. *(done)*
3. **Compute** — App Service F1 in `italynorth`, Node 22, `pm2-runtime`,
   `/api` + `/uploads` rewrites. *(done)*
4. **Database** — DocumentDB Free Tier in `switzerlandnorth`; restore dump;
   verify 12/4/4. *(done)*
5. **App deploy** — App Settings, Oryx build, both processes, health checks.
   *(done)*
6. **Cloudflare** — Worker route, proxied records, keep-warm cron, TLS.
   *(pending)*
7. **Verification** — `/`, `/api/health`, admin login, product CRUD, upload,
   Zarinpal sandbox callback. *(pending)*
8. **Post** — periodic `mongodump` → S3, uptime monitor, budget alert, optional
   cleanup of unused F1 plan (`parsswim-plan-free-au`) and empty resource groups.

## 12. Risks

- **F1 cold starts** → Cloudflare Cron Trigger every 5 minutes pinging
  `/api/health`.
- **F1 CPU quota (60 min/day)** → fine for this traffic; upgrade to B1 with credit
  if needed.
- **Free tier has no SLA** → acceptable for this site; monitor uptime.
- **DocumentDB free tier pauses after 60 days without connections** → the live app
  keeps it active; health check covers it.
- **DocumentDB limits** → no backup/HA; keep `mongodump` exports in S3.
- **Oryx build time (~8–12 min)** → the CLI may report a 504 while the build
  continues; check deployment status before retrying.
- **Zarinpal callbacks** → must resolve through `parsswim.dev`; verify from Iran.
- **DNS/TLS cutover** → Cloudflare Worker only runs on proxied hostnames; ensure
  orange-cloud records and flush local DNS caches.

## 13. Open decisions

1. **Cloudflare Worker code and cron ownership** — dashboard vs. Terraform/Wrangler.
2. **IAM hardening** — bucket-scoped policy for `parsswim-deploy`.
3. **Zarinpal** — keep sandbox or wire the production merchant id.
4. **DocumentDB firewall** — keep the `4.232.0.0/16` range or pin exact outbound
   IPs.

---

## Appendix A: Superseded Phase 2 plan (2026-11-05)

The original plan was an Azure for Students Linux VM (`B2ats_v2`, 1 GiB) in
Ireland (`northeurope`) running Nginx + PM2, with MongoDB Atlas M0 and AWS S3.
`scripts/setup-azure-vm.sh` was written for it.

It was abandoned on 2026-11-18 because:

- The subscription policy allows only `switzerlandnorth`, `germanywestcentral`,
  `polandcentral`, `italynorth`, `austriaeast`.
- `Standard_B1s` and every B/A/D size are `NotAvailableForSubscription` in all
  five regions.
- `sys.regionrestriction` cannot be edited or deleted
  (`UnauthorizedApplicationId`).
- `Standard_F1als_v7` (the only available small size) costs ~$52/month on-demand,
  or ~$9.6/month Spot with eviction risk.
- Atlas credits were exhausted.

The VM provisioner, Ireland/Atlas references and the `northeurope` assumptions in
older revisions of this repository are historical only.
