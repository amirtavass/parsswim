# ParsSwim Migration — Objectives

## Context

| Item | Value |
| --- | --- |
| Project | ParsSwim (`parsswim.dev`) — swimming instructor platform + shop |
| Local path | `C:\Users\Pc Dayan\Desktop\PROJECTS\Projects\parsSwim` |
| Stack | Next.js 15 (React 18) + Express 4 (Node) + MongoDB-compatible DB (Mongoose 7) |
| Auth/session | Passport local + JWT, `express-session` backed by the database |
| Payments | Zarinpal (sandbox merchant id) |
| Files | 65 images, 7,893,221 bytes (now in AWS S3) |
| Database (target) | **Azure DocumentDB Free Tier** (MongoDB-compatible) in `switzerlandnorth`, DB `parsswim` |
| Storage (target) | **AWS S3 `eu-north-1`** bucket `parsswim-uploads-amir`, via the S3 API |
| Current infra | **Azure App Service F1 (Free, Linux, Node 22)** in `italynorth`; Cloudflare DNS; no VM, no droplet |
| Repo | `https://github.com/amirtavass/arman-portfolio` (`main`) |
| Backups | DB dump + uploads extracted 2026-11-03, SHA-256 verified (restored 2026-11-18) |

Related playbook: [violetwatch-lessons-learned.md](violetwatch-lessons-learned.md).

## Hard constraints (non-negotiable)

1. **DigitalOcean is retired.** The droplet `161.35.174.84` is gone; DNS must be
   repointed. Do not provision or keep DO resources.
2. **Azure region policy is fixed.** The system assignment `sys.regionrestriction`
   allows only `switzerlandnorth`, `germanywestcentral`, `polandcentral`,
   `italynorth`, and `austriaeast`; it cannot be edited or deleted
   (`UnauthorizedApplicationId`).
3. **No Azure VM.** `Standard_B1s` (and all B/A/D sizes) are
   `NotAvailableForSubscription` in every allowed region. The only small size,
   `Standard_F1als_v7`, costs ~$52/month on-demand or is evictable on Spot, so it
   is not viable. Compute is **App Service F1 (Free)**, not IaaS.
4. **Single $0 compute app.** Next.js and Express run in one Linux App Service app
   (`pm2-runtime`), with the database and object storage external.
5. **AWS is storage only, never compute.** EC2 is unavailable in the
   Academy/education sandbox; S3 works. No EC2/EIP/NAT/ALB.
6. **Live production must run at ~$0/month.** App Service F1 and DocumentDB Free
   Tier are free indefinitely; S3 stays at pennies per month.
7. **Storage uses the S3 API.** `@aws-sdk/client-s3` points at AWS S3, Cloudflare
   R2, or LocalStack through canonical `S3_*` env vars; no code changes between
   them.
8. **Production storage needs long-lived credentials.** An IAM access key (or an
   R2 API token fallback) is mandatory; never commit it.
9. **Domain is `parsswim.dev` only.** The legacy `.ir` domain is expired and
   retired.
10. **Do not break the live site.** Changes ship through
    `scripts/deploy-appservice.ps1`; the previous App Service deployment remains
    available in Kudu for rollback.

## Goals

- Keep `parsswim.dev` / `www.parsswim.dev` online over HTTPS on a ~$0/month
  architecture.
- Retire DigitalOcean without data loss (DB + 65 images) — done.
- Move the database to **Azure DocumentDB Free Tier** with verified counts — done.
- Serve images through the provider-agnostic S3 layer — done.
- Preserve behaviour: classes, products, cart, dashboard, admin CRUD, Zarinpal
  sandbox flow, Persian/English UI.
- Produce a repeatable deploy (`scripts/deploy-appservice.ps1`) and document the
  Cloudflare cutover.

## Non-goals (this phase)

- No feature redesign or framework migration.
- No AWS compute of any kind.
- No paid tiers of any provider.
- No payment-provider production onboarding (Zarinpal stays sandbox for now).

## Success criteria

1. `https://parsswim.dev` and `https://www.parsswim.dev` serve the app over HTTPS
   (pending Cloudflare Worker route).
2. `/` and `/api/health` return 200 with `database: connected` (verified on the
   App Service hostname).
3. All 12 products, 4 classes, 4 users and 65 images are migrated and visible
   (verified through `/api/*` and S3).
4. Login (student/admin), admin product CRUD and image upload work end-to-end
   (pending UI confirmation).
5. Uploads are written to and read from AWS S3 through the storage abstraction;
   LocalStack passes the same tests locally.
6. The DigitalOcean droplet is destroyed; the old Atlas cluster is irrelevant
   (credits exhausted).
7. Monthly run-rate is **~$0** for compute/database/DNS, with AWS S3 **< $1**.
8. No AWS compute resource exists; the AWS credit is not spent on EC2.

## Decision (2026-11-18 — Phase 3 actual: no VM, DocumentDB)

The VM plan was abandoned. `sys.regionrestriction` allows only the five regions
above; B1s/B-series are `NotAvailableForSubscription` in all of them, the system
policy cannot be edited, and the only available size (`Standard_F1als_v7`) costs
~$52/month on-demand or is evictable on Spot. MongoDB Atlas credits are exhausted.

| Workload | Actual choice | Region | Cost |
| --- | --- | --- | --- |
| Frontend + API | **Azure App Service F1 (Free, Linux, Node 22)**, one app (`parsswim-web`) running both processes via `pm2-runtime` | `italynorth` | **$0** |
| Inverse proxy / TLS | **Cloudflare Worker** host-rewrite to `parsswim-web.azurewebsites.net` (F1 cannot bind custom domains) | Cloudflare | $0 |
| Database | **Azure DocumentDB Free Tier** `parsswim-db` (MongoDB-compatible, 32 GB) | `switzerlandnorth` | **$0** |
| Object storage | AWS S3 `eu-north-1`, bucket `parsswim-uploads-amir` | AWS | < $1/mo |
| DNS | Cloudflare (`parsswim.dev`, `www`) | Cloudflare | $0 |

Live endpoints: `https://parsswim-web.azurewebsites.net/`, `/api` and
`/api/health` (`database: connected`), `/products` (12), `/classes` (4),
`/uploads/*` → 302 → S3. This follows the proven
[violetwatch pattern](violetwatch-lessons-learned.md).

### Superseded decisions (for history)

| Date | Decision | Replaced because |
| --- | --- | --- |
| 2026-11-05 | Azure VM `B2ats_v2` in Ireland, Nginx + PM2 | No such regional availability; B-series blocked everywhere |
| 2026-11-05 | MongoDB Atlas M0 in Ireland | Atlas credits exhausted; DocumentDB Free Tier instead |
| 2026-11-08 | AWS S3 storage + provider-agnostic `S3_*` layer | Still current |
| 2026-11-18 | Try B1s in `denmarkeast` / `southwestus` / `saudiarabiaeast` | Those regions are outside the policy allow-list |

## Open questions

1. **Cloudflare cutover:** add the Worker route for `parsswim.dev/*` and
   `www.parsswim.dev/*`, proxied records, and the 5-minute keep-warm Cron Trigger.
2. **Admin verification:** confirm login, product CRUD and image upload through
   the UI after DNS is live.
3. **DocumentDB firewall:** the App Service outbound `/16` (`4.232.0.0/16`) is
   allowed; tighten to the exact outbound IPs if they stay stable.
4. **Zarinpal:** keep sandbox during the migration or wire the production merchant
   id?
5. **Budget alert:** add an Azure cost alert on the student subscription.
