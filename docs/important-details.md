# ParsSwim — Important Details

Originally a read-only discovery snapshot (2026-11-01) with data extraction on
2026-11-03. **Updated 2026-11-18** after the Phase 3 deployment. Sections marked
*historical* describe the retired DigitalOcean setup and are kept for context.

## Repository and local tooling

| Item | Value |
| --- | --- |
| Local path | `C:\Users\Pc Dayan\Desktop\PROJECTS\Projects\parsSwim` |
| Git remote | `https://github.com/amirtavass/arman-portfolio` (branch `main`) |
| Node / npm | v24 local; **Node 22 on App Service** (`NODE:22-lts`) |
| Azure CLI | installed and authenticated (`Azure for Students`) |
| Docker | not installed locally (not needed) |
| LocalStack | not installed (optional; needs Docker/WSL 2) |
| AWS CLI | not installed locally; Node scripts use `@aws-sdk/client-s3` |
| MongoDB Database Tools | installed at `%USERPROFILE%\.mongodb-tools\100.13.0` (used for the restore) |
| Docs folder | `docs/` |

Scripts:

| Script | Purpose |
| --- | --- |
| `scripts/deploy-appservice.ps1` | Package the repo (normalized zip) and deploy to App Service; Oryx builds on the host |
| `scripts/init-s3-env.ps1` | Provider-agnostic S3 key injection into `backend/.env` |
| `scripts/migrate-uploads-to-s3.js` | 65 images → S3 with size/MD5 verification |
| `scripts/backup-db-to-s3.js` | `mongodump`/`--dir` → private backups bucket |
| `scripts/setup-azure-vm.sh` | **Obsolete** (no VM is used) |

Repo notes:

- `backend/` is the tracked source of truth. `parsswim-backend/` is an untracked
  duplicate; keep it out of deploys (the deploy script excludes it).
- `backend/.env.example` is a safe template. Real `.env` files are git-ignored and
  must never be included in the deploy zip.
- Deployment files: `ecosystem.config.js` (pm2 apps) and `next.config.mjs`
  (rewrites).

## Application facts

| Item | Value |
| --- | --- |
| Next.js | 15.1.x (React 18.3), App Router, Tailwind 3.4 |
| Backend | Express 4, Mongoose 7, Passport local, JWT, `express-session` (`connect-mongo`) |
| Ports | Next on `8080` (public), Express on `127.0.0.1:4000` (internal) |
| Routing | Next rewrites `/api/*` and `/uploads/*` to Express (same-origin) |
| Upload | Multer `memoryStorage` (5 MB, image MIME) → `backend/lib/storage.js` → S3; `/uploads/*` 302 → S3 |
| Upload key | `uploads/images/<timestamp>-<name>`; DB stores `/uploads/images/<file>` |
| Image URLs | Relative (`getApiOrigin()`), served through the `/uploads` rewrite |
| Fonts | Self-hosted `@fontsource/poppins` + `@fontsource/vazirmatn` (no Google Fonts at build/runtime) |
| Payments | Zarinpal **sandbox**; callbacks use `PAYMENT_CALLBACK_BASE` (default `https://parsswim.dev/api`) |
| CORS | `ALLOWED_ORIGINS` env (comma-separated) with sensible defaults |
| Auth package | `bcrypt` 6 (prebuilt binaries; no native compile) |
| Database | **Azure DocumentDB Free Tier**, DB `parsswim` (MongoDB-compatible) |

Environment:

| Where | Keys |
| --- | --- |
| Azure App Settings (production) | `MONGODB_URL`, `SESSION_SECRET`, `COOKIE_SECRET`, `FRONTEND_URL`, `ALLOWED_ORIGINS`, `PAYMENT_CALLBACK_BASE`, `S3_*`, `API_INTERNAL_URL`, `WEBSITES_PORT`, `NODE_OPTIONS`, `SCM_DO_BUILD_DURING_DEPLOYMENT` |
| `.env` (root, local) | `PORT`, `NODE_ENV`, `MONGODB_URL`, `SESSION_SECRET`, `COOKIE_SECRET`, `FRONTEND_URL`, `ALLOWED_ORIGINS`, `ZARINPAL_*` |
| `.env.local` (root, local) | `NEXT_PUBLIC_API_URL=http://localhost:4000` |
| `backend/.env` (local) | `S3_*` (+ legacy AWS key names) |

Production values live **only** in Azure App Settings. A local copy of the DB URI
and app name is kept at `%USERPROFILE%\.azure\parsswim-prod.env` (never commit).

> **Gotcha:** `server.js` loads the root `.env` and then `backend/.env` (backend
> wins). On App Service there are no `.env` files; everything comes from App
> Settings.

## Phase 3 deployed state (2026-11-18)

| Item | Value |
| --- | --- |
| Compute | Azure App Service **F1 Free, Linux, Node 22**, app `parsswim-web`, plan `parsswim-plan-free-it` |
| Region | `italynorth` |
| App URL | `https://parsswim-web.azurewebsites.net` |
| Processes | `pm2-runtime` → `parsswim-api` (Express `127.0.0.1:4000`) + `parsswim-web` (`next start -p 8080`) |
| Database | `parsswim-db` in `switzerlandnorth` (DocumentDB free tier, 32 GB, server 7.0) |
| DB name | `parsswim` (must be present in `MONGODB_URL` or Mongoose uses `test`) |
| Storage | AWS S3 `parsswim-uploads-amir` (`eu-north-1`); 65 images uploaded and verified |
| Deploy | `powershell -ExecutionPolicy Bypass -File scripts/deploy-appservice.ps1` (Oryx build, ~8–12 min) |
| Custom domain | Cloudflare Worker host-rewrite to `parsswim-web.azurewebsites.net` (F1 cannot bind custom domains) |

Verified:

| Check | Result |
| --- | --- |
| `/` | 200 |
| `/api`, `/api/health` | 200, `database: connected` |
| `/api/products` / `/api/classes` | 12 / 4 |
| `/api/admin/me` (unauthenticated) | 401 |
| `/admin/login` | 200 |
| `/uploads/images/*` | 302 → S3 200 |
| CORS preflight (Azure origin) | 204 |

Operational notes:

- **F1 limits:** 60 CPU-minutes/day, 1 GB RAM, 1 GB disk, 10 plans/region, no
  Always On, no custom domains/TLS. Expect a 10–30 s cold start after idle.
- **Keep-warm:** add a Cloudflare Cron Trigger (`*/5 * * * *`) that fetches
  `https://parsswim-web.azurewebsites.net/api/health`.
- **Region availability:** F1 quota was 1/region (Germany used by VioletWatch);
  `italynorth` and `austriaeast` accepted a plan, `switzerlandnorth` and
  `polandcentral` returned 0. An unused plan `parsswim-plan-free-au` exists in
  `austriaeast`.
- **DocumentDB firewall:** local admin IP plus the App Service outbound range
  `4.232.0.0/16` (rule `rule-999`). The DB rejects connections from unknown IPs.
- **No backup/restore on the free tier:** `mongodump` to the S3 backups bucket.
- **504 during deploy:** the CLI may time out while Oryx keeps building; poll
  `/api/health` or `az webapp log deployment list` before retrying.

## Historical: live droplet (`parsswim.dev`) — destroyed

| Item | Value |
| --- | --- |
| IP / host | `161.35.174.84` (DigitalOcean) |
| OS | Ubuntu 24.04.3 LTS |
| Resources | 1 vCPU / 961 MB RAM / 24 GB disk |
| Node | v20.20.2 (PM2) |
| Web server | Nginx → `/` :3000, `/api/` :4000, `/uploads/` :4000 |
| TLS | Let's Encrypt until 2026-12-29 (no longer used) |
| SSH | `root@161.35.174.84` (no longer reachable) |

DNS still resolved to this IP at the time of writing; the Cloudflare Worker route
replaces it.

### Historical database (read-only counts, 2026-11-03)

| Collection | Documents |
| --- | --- |
| `products` | 12 |
| `classes` | 4 |
| `users` | 4 |
| `payment` | 0 |
| `sessions` | 0 |

The source was the old Atlas cluster `parsswim-cluster` (now retired; credits
exhausted). These counts were restored into DocumentDB on 2026-11-18.

### Historical uploads

- Path: `/root/parsswim-backend/public/uploads/images`
- 65 files, 7,893,221 bytes (64 `.jpg`, 1 `.png`)
- Extracted to `backups/uploads/images/` and uploaded to S3.

## Completed extraction — 2026-11-03

| Artifact | Local path | Verification |
| --- | --- | --- |
| Database dump (`mongodump --gzip`) | `backups/db_dump/parsswim-dump/parsswim/` | SHA-256 matched the droplet copy; restored 2026-11-18 |
| Upload images | `backups/uploads/images/` | 65/65 SHA-256 matched; uploaded to S3 |

`backups/` is git-ignored.

## Domain

| Item | Value |
| --- | --- |
| Production domain | `parsswim.dev` / `www.parsswim.dev` |
| DNS | Cloudflare (proxied records + Worker route required) |
| TLS | Cloudflare edge certificate; origin is `*.azurewebsites.net` over HTTPS |
| Legacy `.ir` domain | Expired and retired — out of scope |

## Offers / cost facts used for the plan

| Item | Fact |
| --- | --- |
| Azure for Students | $100 credit; App Service **F1 is free indefinitely**; DocumentDB Free Tier is free for the account lifetime |
| Azure region policy | 5 allowed regions; B1s/B-series unavailable in all of them |
| Microsoft Azure (student offer) | "Free access to 25+ services plus $100 credit" (per GitHub Student Pack) |
| AWS account type | Academy/education sandbox; temporary STS credentials |
| AWS EC2 | Unavailable in the sandbox |
| AWS S3 | Available (`eu-north-1`); used as the storage layer |
| AWS IAM | `parsswim-deploy` user + access key created; scope down after launch |
| MongoDB Atlas | Credits exhausted; not used |
| Cloudflare R2 | 10 GB, zero egress — storage fallback |
| Heroku Student | $13/month credit for 24 months — compute fallback |
| DigitalOcean | Retired; do not use |
| Vercel | Hobby is free but not allowed for commercial sites — fallback with caveat |

## Known risks / actions

1. **Cloudflare cutover** — Worker route for `parsswim.dev/*` and
   `www.parsswim.dev/*`, proxied records, keep-warm cron; then flush DNS caches.
2. **Credentials** — rotate any exposed DB credential; the old Atlas cluster is
   gone. Use the long-lived `parsswim-deploy` S3 key.
3. **S3 access** — `parsswim-uploads-amir` public-read for `uploads/*` only;
   backups bucket private; replace `AmazonS3FullAccess` with a bucket-scoped
   policy.
4. **DocumentDB firewall** — keep only the admin IP and App Service range; tighten
   `4.232.0.0/16` if outbound IPs are stable.
5. **Backups** — `mongodump` to S3 periodically; the free tier has no restore.
6. **Zarinpal** — callbacks must resolve through `parsswim.dev`; verify from Iran.
7. **F1 cold starts** — keep the cron ping in place.
8. **Unused resources** — plan `parsswim-plan-free-au` and empty resource groups
   `parsswim-rg`, `parsswim-rg-nl`, `parsswim-rg-us` can be deleted.
9. **Budget alert** — add an Azure cost alert on the student subscription.

## Reference commands

```powershell
# Deploy the current working tree to App Service
powershell -ExecutionPolicy Bypass -File scripts\deploy-appservice.ps1

# Health and data checks
curl.exe -s https://parsswim-web.azurewebsites.net/api/health
curl.exe -s https://parsswim-web.azurewebsites.net/api/products

# Deployment status / logs
az webapp log deployment list -g parsswim-prod -n parsswim-web -o table
az webapp log download -g parsswim-prod -n parsswim-web --log-file $env:TEMP\logs.zip

# App Service overview
az webapp show -g parsswim-prod -n parsswim-web --query "{state:state,host:defaultHostName,plan:serverFarmId}" -o json
az appservice plan list -g parsswim-prod -o table

# DocumentDB
az cosmosdb mongocluster show -g parsswim-prod -c parsswim-db -o json
az cosmosdb mongocluster firewall rule list -g parsswim-prod -c parsswim-db -o table

# Database backup/restore (MongoDB Database Tools 100.13.0)
# mongorestore.exe --uri "<DOCUMENTDB_URL_WITH_DB>" --gzip --dir "backups\db_dump\parsswim-dump" --drop

# S3 image migration (reads backend/.env)
node scripts/migrate-uploads-to-s3.js --dry-run
node scripts/migrate-uploads-to-s3.js
```
