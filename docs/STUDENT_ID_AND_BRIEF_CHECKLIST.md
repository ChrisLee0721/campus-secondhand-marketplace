# EME4172 Mini Project — Brief Compliance Checklist

Project: Campus Secondhand Marketplace
Student IDs: **250718221 · 250220258**
API prefix: `/api/250718221-250220258/v1`
Live local demo: <http://192.168.125.128/>

## Brief requirement → where it is implemented

| Brief requirement | Implementation | Status |
|---|---|---|
| Responsive HTML/CSS/JS frontend with client-side validation | `public/index.html`, `public/market.html`, `public/assets/style.css`, `public/assets/app.js` (e.g. `viewRegister` client checks, filters, responsive grid) | Done |
| Every page clearly shows full student ID | Fixed bottom bar in `public/index.html` and `public/market.html`; every SPA view shares `market.html`, so all views show `250718221 · 250220258`. Style: `.student-id-bar` in `public/assets/style.css` | Done |
| Every API endpoint URL contains student ID | `const API = '/api/250718221-250220258/v1'` in `public/assets/app.js`; Flight routes registered from `api_base_path()` in `src/Api/helpers.php`; image URLs also use this prefix | Done |
| HTTP + JSON integration with clear success/failure feedback | `api()` in `public/assets/app.js`, JSON envelope from `src/Http/Response.php`; toasts/alert boxes and field errors in each view | Done |
| CRUD operations with MariaDB | Products, users, cart, orders, reviews, comments, admin actions; schema in `database/online_marketplace.sql` + `migrations/` | Done |
| REST API developed with Flight PHP framework | `public/api/index.php` uses `flightphp/core` (^3.0, installed v3.19.5 via `composer.json`); handlers remain in `src/Api/` | Done |
| Deployed on Ubuntu Server + Apache + PHP components | Ubuntu 24.04 VM, Apache 2.4.58 vhost `/etc/apache2/sites-available/campus-market.conf`, DocumentRoot `/var/www/campus-market/public`, PHP 8.3.6, MariaDB 10.11.14; `scripts/deploy_ubuntu_apache.sh` automates a fresh Ubuntu + Apache install | Done on local VM; course-provided server pending |
| Secure password hashing | `password_hash()` / `password_verify()` in `src/Models/User.php` | Done |
| Bearer tokens, reject missing/invalid/expired tokens, role-based authorization | `src/Auth/Auth.php` uses random 32-byte tokens, stores only SHA-256 hashes in `auth_tokens`, TTL `auth.token_ttl` (86400s). 401 `missing_token` / `invalid_token` / `token_expired`; 403 `forbidden` for non-admin; `requireAuth` / `requireAdmin` / `requireOwner`; logout revokes token. Table: `migrations/024_auth_tokens.sql` | Done |
| Server-side validation, HTTP status codes, JSON errors | `src/Support/Validate.php`, models, `src/Http/ApiException.php`, `src/Http/Response.php` | Done |
| Report with screenshots in demo order and descriptions, ≤3 min demo video, correct submission folder, Moodle single upload, live demo | Submission folder `EG114403-2_LEE Lap Yuen_Lau Chun Lam` built with report, screenshots, DB export, deck/runbook and code. Demo video, final zip, Moodle upload and live demo remain | **Mostly done** |

## Authentication flow (for the demo explanation)

1. Register/login verifies the password hash and issues a 64-character hex bearer token. Only `hash('sha256', token)` is stored in `auth_tokens`.
2. Frontend stores the token in `localStorage` under `campus_market_token`; `api()` attaches `Authorization: Bearer <token>`.
3. Protected endpoints call `Auth::requireAuth()` (or `requireAdmin()`), which rejects missing, invalid/revoked/disabled-user, and expired tokens with 401 JSON errors.
4. Logout calls `DELETE/POST /auth/logout` to set `revoked_at`; the token can no longer be used.

## Verified tests

`tests/api_test.sh` covers auth, bearer rejection cases, expiry, logout revocation, admin role enforcement, CRUD, uploads, pagination and JSON 404/405. Latest VM run: **201 passed, 0 failed** (executed as `www-data` against Apache on port 80).

## Remaining submission tasks

- [x] Confirmed class `EG114403/2` and names LEE Lap Yuen (250718221), Lau Chun Lam (250220258).
- [x] Built the submission folder with `PHP/`, `API/index.php`, `frontend/{index.html,styles.css,app.js}`, `images/`, database export and report.
- [x] Took screenshots in demo order and inserted them into the report with descriptions.
- [x] Added `scripts/deploy_ubuntu_apache.sh` and tested it on the local Ubuntu 24.04 VM.
- [ ] Record a demo video of ≤3 minutes showing the pages, student IDs, bearer-token flow and code explanations.
- [ ] Add the final video, create the single zip, upload it to Moodle once and prepare to demo to the lecturer.
