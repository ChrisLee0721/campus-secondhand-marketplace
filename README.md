# Campus Market

**Campus Market** is a campus second-hand marketplace, implemented as a **Flight PHP REST API + vanilla JS single page app**.

> What you no longer need, someone else does.

---

## Architecture

![Campus Market system architecture](docs/screenshots/10-architecture.png)

The diagram shows the deployed Flight REST API, bearer-token gate, controller/model layers and MariaDB tables.

---

## Tech Stack

| Layer | What | Notes |
|---|---|---|
| Backend | PHP 8.3 + **Flight PHP 3** (micro-framework) | Routes declared with `Flight::route()`; Composer autoload + PHP namespaces |
| Database | MariaDB 10.11+ (MySQL-protocol compatible) | InnoDB, with foreign keys and CHECK constraints |
| Frontend | Vanilla JS + CSS (no framework, no build) | Hash routing, `fetch` against the API |
| Server | PHP built-in server (dev) / Apache + `mod_rewrite` (deployment) | `public/api/index.php` is the single API front controller |

**Why Flight**: the course brief requires a PHP framework for the REST API. Flight is a small,
route-focused micro-framework, so the existing layering (Api functions → Models → PDO) and the unified
JSON envelope stay intact while routing, 404/405 handling and Composer autoloading come from the framework.

---

## Directory Structure

```
Server/
├── config/
│   ├── config.php              config: DB password 123456 + empty eBay keyset slots, both overridable
│   └── config.local.php        local override config (gitignored, optional)
├── database/
│   └── online_marketplace.sql  full demo data (111 listings / 3 accounts / sample comments)
├── migrations/
│   ├── 001_schema.sql          creates the tables
│   ├── 002_seed.sql            categories + demo accounts
│   ├── 003_campus_seed.sql     the 12 campus second-hand listings
│   ├── 004_account_admin.sql   avatar + account enabled state
│   ├── 005_reviews_comments.sql review replies / comments / bio
│   ├── 006…023_*.sql           incremental feature migrations
│   └── 024_auth_tokens.sql     bearer-token table
├── src/
│   ├── bootstrap.php           autoloading / error handling
│   ├── Database.php            PDO singleton + transaction wrapper
│   ├── Auth/Auth.php           bearer-token issue/verify/revoke + three guards
│   ├── Http/
│   │   ├── ApiException.php    exception carrying an HTTP status
│   │   ├── Request.php         request wrapper with type coercion
│   │   └── Response.php        unified JSON envelope
│   ├── Models/
│   │   ├── Model.php           base class: whitelist filtering + CRUD
│   │   ├── User.php
│   │   ├── Product.php         ★ paginated queries (with the sort-key fix)
│   │   ├── Category.php
│   │   ├── CartItem.php        add / de-duplicate / totals
│   │   ├── Order.php           ★ checkout transaction
│   │   ├── Review.php          ★ transaction reviews + seller replies
│   │   ├── ProductComment.php  ★ listing comments
│   │   ├── ProfileComment.php  ★ profile comments
│   │   └── Stats.php           home page stats
│   ├── Api/                    one named function per endpoint: Create 8 / Read 25 / Update 19 / Delete 7
│   │   ├── Create.php          8 create functions (register, listing, report, cart, order, comment, review)
│   │   ├── Read.php            25 read functions (listings, users, cart, orders, comments, stats, admin lists)
│   │   ├── Update.php          19 update functions (account, listings, orders, reviews, payments, admin)
│   │   ├── Delete.php          7 delete functions (logout, listings, cart, comments, admin)
│   │   └── helpers.php         request singleton, pagination meta, hidden flag, eBay price lookup
│   └── Support/
│       ├── Validate.php        chained validation, returns all field errors at once
│       └── Upload.php          image upload (real MIME check + random filenames)
├── public/                     ← DocumentRoot should point here
│   ├── index.html              archive portal landing page
│   ├── market.html             market single page app shell
│   ├── api/index.php           61 routes mapped directly onto 59 named functions
│   ├── router.php              front controller for the PHP built-in server (development)
│   ├── .htaccess               Apache rewrite rules (production)
│   ├── assets/
│   │   ├── app.js              front-end app (routing + views + API wrapper)
│   │   └── style.css
│   └── uploads/                user-uploaded images
├── docs/
│   ├── screenshots/            9 demo screenshots + 10-architecture.png
│   ├── presentation.html       9-slide EME4172 deck
│   ├── Presentation_Slides.pdf exported deck
│   ├── DEMO_RUNBOOK.html       presenter cue card
│   ├── DEMO_RUNBOOK.pdf        exported cue card
│   ├── DEMO_VIDEO_SCRIPT.md    3-minute recording plan
│   └── STUDENT_ID_AND_BRIEF_CHECKLIST.md
├── scripts/
│   ├── prepare_demo.sh         reset DB to the screenshot/demo state
│   └── deploy_ubuntu_apache.sh one-command Ubuntu Server + Apache deployment
├── tests/
│   └── api_test.sh             end-to-end tests (auth / account / listings / cart / checkout / cancel / reviews / comments / admin)
└── setup.sh                    one-shot WSL deploy / reset
```

---

## Fresh Ubuntu Server + Apache (one command)

Tested on Ubuntu 24.04 LTS with Apache 2.4, PHP 8.3 and MariaDB 10.11. Run from the project root:

```bash
sudo bash scripts/deploy_ubuntu_apache.sh
# optional: drop and re-import the demo database
sudo bash scripts/deploy_ubuntu_apache.sh --reset-db
```

The script installs Apache, PHP, MariaDB and Composer, creates an Apache vhost, copies the checkout to `/var/www/campus-market`, writes `config/config.local.php`, imports `database/online_marketplace_export.sql`, fixes upload permissions and checks `/health`.

- Existing non-empty databases are kept unless `--reset-db` is supplied.
- The demo password is `123456`; override it with `MYSQL_ROOT_PW=...` (or `DB_PASSWORD=...`) for a real server.
- Other overrides: `APP_DIR`, `DB_NAME`, `VHOST_NAME`, `SERVER_NAME`.
- For a custom or non-Ubuntu server, use the manual Production Deployment section below.

## Quick Start (WSL)

```bash
bash setup.sh            # install the stack + create the database + import demo data + start the server
bash setup.sh --keep-db  # refresh code and server only, leave the database alone
```

> The database is **MariaDB 10.11+**; `setup.sh` installs and initialises it automatically.
> A fresh install imports `database/online_marketplace.sql` straight from the repo:
> 111 listings, 3 demo accounts, 3 listing comments, 1 profile comment.
> If the machine already has MySQL 8 installed, back up and move `/var/lib/mysql` away before
> installing MariaDB: MariaDB cannot reuse a MySQL 8 data directory.
> If you are only refreshing code on an existing database (`--keep-db`), run the new migrations by
> hand: `migrations/004_account_admin.sql` and `migrations/005_reviews_comments.sql`; a fresh
> install runs them automatically.

### Database Connection (Demo Environment)

| Item | Value |
|---|---|
| Host | `127.0.0.1:3306` |
| Database | `online_marketplace` |
| User | `root` |
| Password | `123456` |

> This is a demo password, deliberately written out here; **change it before going live**, and do not
> put real data behind it.
> If the local MariaDB root already uses another password, run `MYSQL_ROOT_PW=<current password> bash setup.sh`.

Then open **http://localhost:8000/** — that is the archive portal; click "ENTER THE MARKET" to reach
the app itself (`public/market.html`).

Demo accounts (see `database/online_marketplace.sql`):

| Email | Password | Notes |
|---|---|---|
| admin@example.com | admin1234 | Admin, can open the "Admin" backend |
| alice@example.com | alice1234 | Regular user |
| bob@example.com | bob1234 | Regular user |

**Suggested demo walkthrough**: log in as alice → pick one of bob's listings → add it to the cart →
check out (creates a `pending` order) → switch to bob and click "Mark complete" under "Sold by me"
→ switch back to alice and review the order under "Orders". This path touches all five tables.
alice can also cancel the order while it is `pending`, and the listing goes back on sale by itself.
The sidebar leads to "Account settings / My listings / Admin backend"; the listing detail page has
two independent sections below it, "Listing comments" and "Reviews"; a seller profile has three tabs,
"For sale / Reviews received / Comment board". Logged in as admin, the sidebar gains an extra "Admin backend" entry.

### Manual Start

```bash
cd ~/Server/public
php -S 0.0.0.0:8000 router.php     # foreground, logs straight to the terminal
```

The default database password is `123456`; if you changed it, override it with the `DB_PASSWORD`
environment variable or `config/config.local.php`.

### Running the Tests

```bash
bash tests/api_test.sh             # port 8000 by default
```

The tests create temporary listings and orders and clean them up at the end, without deleting the
141 seed listings; the cleanup step uses the database password `123456` by default and also accepts
a `DB_PASSWORD` override.

### eBay Price Lookup

Every listing page shows what comparable items fetch on eBay. The figure comes from
`GET /api/250718221-250220258/v1/products/{id}/ebay-price`, which searches the eBay Browse API by the listing title,
takes the min/max of the returned prices and converts them to HKD.

The keyset is not committed. Put the App ID and Cert ID in `config/config.local.php` — which
`config.php` loads when present and Git ignores — or set the `EBAY_CLIENT_ID` and
`EBAY_CLIENT_SECRET` environment variables:

```php
// config/config.local.php
return [
    'ebay_client_id'     => '<App ID from the eBay developer portal>',
    'ebay_client_secret' => '<Cert ID from the eBay developer portal>',
];
```

| Detail | Value |
|---|---|
| Token grant | OAuth client credentials, scope `https://api.ebay.com/oauth/api_scope` |
| Token cache | `/tmp/ebay_token.json`, valid two hours, so one page view is not two API calls |
| Missing keyset | The endpoint answers `{"data": null}` and the page hides the reference line |
| No eBay match | The same `{"data": null}` — e.g. a course licence or a gift card |

> A production App ID starts with a hyphen (`-`). Drop that character and eBay answers
> `401 invalid_client`, which reads like a wrong secret but is actually a wrong id.

---

## API Documentation

`public/api/index.php` declares 61 routes that map directly onto 59 named functions in `src/Api/`;
`PATCH`, `PUT` and `POST` on `/products/{id}` all share `updateProduct`.

Unified envelope:

```jsonc
// success
{ "data": {...}, "meta": { "pagination": {...} } }

// failure
{ "error": { "code": "validation_failed", "message": "input failed validation",
             "details": { "email": "not a valid email address" } } }
```

### Machine-readable specification

[`docs/openapi.yaml`](docs/openapi.yaml) is the complete OpenAPI 3.0.3 description of the REST API: **61 operations across 49 path items**, reused schemas, the bearer security scheme, request bodies, response envelopes and error shapes. Every path includes `/api/250718221-250220258/v1`, so the student-ID prefix is visible in the specification itself. Open it in Swagger Editor, Swagger UI, Postman or Insomnia.

### Authentication (bearer tokens)

All endpoints are under `/api/250718221-250220258/v1` — the two student IDs are part of every API URL,
as required by the brief.

| Method | Path | Notes |
|---|---|---|
| `POST` | `/api/250718221-250220258/v1/auth/register` | Register; hashes the password with `password_hash()`, issues a token, returns 201 |
| `POST` | `/api/250718221-250220258/v1/auth/login` | Verify with `password_verify()`; returns `{user, token, token_type, expires_in}` |
| `POST` | `/api/250718221-250220258/v1/auth/logout` | Requires a bearer token; revokes that token, returns 204 |
| `GET` | `/api/250718221-250220258/v1/auth/me` | Current user; returns `{"data":null}` when no token is supplied (not 401) |

Tokens are random 64-hex strings from `random_bytes(32)`. Only `hash('sha256', token)` is stored in
`auth_tokens`, together with `expires_at` and `revoked_at`; the plaintext token is returned to the client
once and kept by the SPA in `localStorage` (key `campus_market_token`). Send it on protected calls:

```bash
TOKEN=$(curl -sS -H 'Content-Type: application/json' \
  -d '{"email":"alice@example.com","password":"alice1234"}' \
  http://localhost:8000/api/250718221-250220258/v1/auth/login | sed -E 's/.*"token":"([^"]+)".*/\1/')
curl -H "Authorization: Bearer $TOKEN" http://localhost:8000/api/250718221-250220258/v1/auth/me
```

Missing, unknown/revoked and expired tokens are rejected with `401 missing_token`, `401 invalid_token`
and `401 token_expired`; a valid non-admin token on an admin route gets `403 forbidden`. Sessions and
cookies are no longer used. Tokens live for `auth.token_ttl` seconds in `config/config.php` (default 86400).

### Account Settings

| Method | Path | Notes |
|---|---|---|
| `PATCH` | `/api/250718221-250220258/v1/account` | Change `username` / `email` / `bio`; changing the email also needs `current_password` |
| `POST` | `/api/250718221-250220258/v1/account/password` | `current_password` + `password` + `password_confirmation`; the current bearer token stays valid until it expires |
| `POST` | `/api/250718221-250220258/v1/account/avatar` | `multipart/form-data`, field name `avatar`; reuses the image upload validation |

`GET /auth/me` returns the current user's `email`, `avatar_path`, `is_admin` and `is_active`.

`GET /auth/me` also returns `level` (level 1–6); `total_spent` (cumulative spend on completed orders) is visible only to the user and admins.

`GET /auth/me` and public profiles also return `seller_level` (seller level 1–6).

### Listings

| Method | Path | Permission | Notes |
|---|---|---|---|
| `GET` | `/api/250718221-250220258/v1/products` | Public | List; see the query parameters below |
| `GET` | `/api/250718221-250220258/v1/products/mine` | Signed in | My listings (including sold ones) |
| `POST` | `/api/250718221-250220258/v1/products` | Signed in | Publish (accepts `multipart/form-data` for images) |
| `GET` | `/api/250718221-250220258/v1/products/{id}` | Public | Detail (including the seller's rating) |
| `GET` | `/api/250718221-250220258/v1/products/{id}/image` | Public | Listing image (BLOB; old data falls back to `image_path`; cached hard for 1 day) |
| `GET` | `/api/250718221-250220258/v1/products/{id}/ebay-price` | Public | Market reference: min/max of comparable eBay listings, in USD and HKD; `{"data":null}` when eBay has no match (see below) |
| `PATCH` / `PUT` / `POST` | `/api/250718221-250220258/v1/products/{id}` | Seller only | Edit (JSON via `PATCH` or `PUT`; multipart forms via `POST`, because PHP only parses files for POST) |
| `DELETE` | `/api/250718221-250220258/v1/products/{id}` | Seller only | Delete (refused when orders exist) |
| `GET` | `/api/250718221-250220258/v1/products/{id}/reviews` | Public | Reviews for this listing (paginated, including seller replies) |
| `GET` | `/api/250718221-250220258/v1/products/{id}/comments` | Public | Listing comments (paginated, including seller replies) |
| `POST` | `/api/250718221-250220258/v1/products/{id}/comments` | Signed in | Post a comment; body `{body, parent_id?}` |
| `DELETE` | `/api/250718221-250220258/v1/products/{id}/comments/{commentId}` | Signed in | Delete/hide a comment (author/seller/admin) |
| `GET` | `/api/250718221-250220258/v1/categories` | Public | Two-level categories (`parent_id`) + the number of listings for sale in each |

Query parameters: `page`, `per_page` (≤100), `category_id`, `search`,
`min_price`, `max_price`, `status` (`new`/`used`/`damaged`),
`seller_id`, `include_sold` (`1` includes sold listings).

When `category_id` is a parent category, the response includes listings from that category and all of its children.

```bash
curl 'http://localhost:8000/api/250718221-250220258/v1/products?category_id=1&min_price=20&max_price=100&status=used'
```

### Cart

| Method | Path | Notes |
|---|---|---|
| `GET` | `/api/250718221-250220258/v1/cart` | Line items + total (unavailable listings are listed separately and left out of the total) |
| `POST` | `/api/250718221-250220258/v1/cart` | Add; if it already exists the API just returns `created:false` (one entry per listing) |
| `DELETE` | `/api/250718221-250220258/v1/cart/{id}` | Remove a single item |
| `DELETE` | `/api/250718221-250220258/v1/cart` | Clear |

### Orders

| Method | Path | Notes |
|---|---|---|
| `GET` | `/api/250718221-250220258/v1/orders?role=buyer\|seller` | What I bought / what I sold |
| `POST` | `/api/250718221-250220258/v1/orders` | Check out the cart, creating `pending` orders; the body may carry `{"cart_ids":[...]}` |
| `GET` | `/api/250718221-250220258/v1/orders/{id}` | Detail (buyer and seller only) |
| `PATCH` | `/api/250718221-250220258/v1/orders/{id}` | Change status (state machine below) |

State machine: `pending → completed` (the **seller** confirms the sale) / `pending → cancelled` (the **buyer** cancels).
Cancelling puts the listing back on sale (`is_sold` set back to 0). Only `completed` orders can be reviewed.
At checkout, cart entries that are already sold are skipped automatically; if none can be checked out, the API returns 409.

### Reviews / Users

| Method | Path | Notes |
|---|---|---|
| `POST` | `/api/250718221-250220258/v1/orders/{id}/review` | Review an order (buyer only, the order must be `completed`, one review per order) |
| `POST` | `/api/250718221-250220258/v1/reviews/{id}/reply` | Seller replies to a review (body `{reply}`, can be overwritten) |
| `GET` | `/api/250718221-250220258/v1/users/{id}` | Public profile + for-sale/sold counts + rating |
| `GET` | `/api/250718221-250220258/v1/users/{id}/reviews` | Reviews this user received + average score (paginated) |
| `GET` | `/api/250718221-250220258/v1/users/{id}/comments` | Profile comment board (paginated) |
| `POST` | `/api/250718221-250220258/v1/users/{id}/comments` | Comment once signed in; body `{body}` |
| `DELETE` | `/api/250718221-250220258/v1/users/{id}/comments/{commentId}` | Delete/hide a comment (author/profile owner/admin) |

### Admin

| Method | Path | Notes |
|---|---|---|
| `GET` | `/api/250718221-250220258/v1/admin/users` | User list, supports `search`, `page`, `per_page` |
| `PATCH` | `/api/250718221-250220258/v1/admin/users/{id}` | Change `is_admin` / `is_active` |
| `GET` | `/api/250718221-250220258/v1/admin/reviews` | Review list (including hidden ones) |
| `PATCH` | `/api/250718221-250220258/v1/admin/reviews/{id}` | `{is_hidden}` hides/restores a review |
| `GET` | `/api/250718221-250220258/v1/admin/product-comments` | Listing comment list (including hidden ones) |
| `PATCH` | `/api/250718221-250220258/v1/admin/product-comments/{id}` | Hide/restore a listing comment |
| `GET` | `/api/250718221-250220258/v1/admin/profile-comments` | Profile comment list (including hidden ones) |
| `PATCH` | `/api/250718221-250220258/v1/admin/profile-comments/{id}` | Hide/restore a profile comment |

Constraints: you cannot disable or demote yourself; the system always keeps at least one account that
is both enabled and an admin. A disabled user's existing token is rejected on the next request, and
login returns 403 `account_disabled`.

### Other

| Method | Path | Notes |
|---|---|---|
| `GET` | `/api/250718221-250220258/v1/health` | Health check (PHP version + database version + time) |
| `GET` | `/api/250718221-250220258/v1/stats` | Home page stats (for sale / sold / users / order count) |

### Status Code Conventions

`200` success · `201` created · `204` deleted, no response body ·
`400` malformed parameter · `401` not signed in · `403` signed in but not allowed ·
`404` resource not found · `405` wrong method · `409` state conflict (already sold / duplicate review / order status not allowed / nothing to check out / last admin) ·
`422` validation failed (with field-level `details`) · `500` server error

---

## Data Model

It keeps the original `online_marketplace` design; a few points are worth explaining:

```
users ──┬── products (seller_id)         seller
        ├── cart (user_id)
        ├── orders (buyer_id)            buyer
        └── reviews (buyer_id / seller_id)
                 │
products ────────┴── orders (product_id)
                 └── cart (product_id)
                          │
reviews ──────────────────┴── orders (order_id)   ← a review belongs to an order
```

`users` gained `avatar_path` (avatar), `is_active` (enabled state) and
`bio` (short bio) in migrations 004 / 005; `is_admin` is now really used by the admin backend guard.

006 added `total_spent` (cumulative spend on completed orders) and `level` (1–6, only ever goes up).
Existing databases need `mysql ... online_marketplace < migrations/006_user_levels.sql` run by hand
(`setup.sh --keep-db` does not run migrations automatically).

007 added `seller_level` (seller level 1–6, raised by the number of completed sales:
≥1 → 2, ≥10 → 3, ≥100 → 4, ≥1000 → 5, ≥2000 → 6, only ever goes up).
Existing databases upgrade by hand too: `mysql ... online_marketplace < migrations/007_seller_levels.sql`.

After 008, `categories` became two-level: `parent_id IS NULL` is a parent category, otherwise a child.
The old 6 categories keep their ids as child categories, and the 111 listings keep their `category_id`
unchanged; 8 parent categories were added, of which Furniture / Beauty & Skincare / Jewellery &
Accessories have no children yet.

009 added `image_blob` (LONGBLOB) and `image_mime` to `products`: newly uploaded images keep both the
file and the BLOB, and the 111 old listings are not backfilled; `GET /api/250718221-250220258/v1/products/{id}/image`
falls back to the `image_path` file when the BLOB is empty, and the response carries
`Cache-Control: public, max-age=86400`.

`product_comments` (listing comments) and `profile_comments` (profile comments) are separate tables:
comments do not feed into ratings, and a review still belongs to a single transaction.

**Hanging reviews off `orders` rather than `products`** is the best design decision in this schema:
a review belongs to "one transaction", not "one listing". If the same listing is resold twice, the two
transactions should be reviewed separately. `UNIQUE KEY uniq_order` enforces one review per order.

`orders` is "one row per listing", not "one order with several rows" — on a second-hand marketplace
every item exists once, so checking out N cart items produces N records, each with `quantity` fixed
at 1. That is a trade-off of the original design, kept as is.

---

## What This Refactor Changed

### Real Defects Fixed

| Issue | Before | After |
|---|---|---|
| **Pagination lost listings** | `ORDER BY created_at DESC`, and all 100 rows shared the same `created_at` → 9 pages could only return 71 distinct listings, 29 were unreachable forever, and pages 1 and 2 overlapped by 11 | `ORDER BY created_at DESC, id DESC`; a dedicated test asserts that two pages do not overlap |
| **Registration validation was a no-op** | Validation only assigned `$message` without aborting, so invalid usernames / short passwords were INSERTed anyway | `Validate` chains its checks, throws 422 with field-level errors, and performs no write |
| **Status filter returned 500** | The code queried `products.status`, a column the table did not have, so `ERRMODE_EXCEPTION` produced a blank page | Schema and code now agree |
| **Hard-coded credentials** | `db_connect.php` hard-coded the root password | The demo project standardises on the simple password `123456` (written out in the README); `DB_PASSWORD` / `config.local.php` can override it, and it must be changed before going live |
| **Plaintext seed accounts** | The dump contained `('admin','admin','admin@admin.com1')` | Everything is bcrypt-hashed; plaintext only appears in the README's demo account table |
| **Reflected XSS** | `value="<?php echo $_POST['UserName'];?>"` | Everything in the front end goes through `esc()`; the old pages were removed |
| **Session-based auth** | PHP session cookie, no token expiry/revocation | Stateless **bearer tokens**: 256-bit random token, SHA-256 hash at rest, expiry + revocation checks, role guards |
| **Error details leaked** | `$e->getMessage()` was echoed straight back | 500 returns only a generic message; details go to `error_log` |
| **Dangling include** | `include login_register.php` (a file that did not exist) | Removed |
| **Duplicate implementation** | Two registration paths (`Check/` + `LeeLapYuen.php`) coexisted | Unified in the API layer (`registerUser` in `src/Api/Create.php`); the old code was removed |

### Newly Added Features

- **Publishing listings** — the core verb was not implemented at all; there is now a form + image upload
- **Listing detail page** — used to be a skeleton of a few empty divs
- **Cart** — add / de-duplicate / clear, with a total
- **Checkout** — transactional checkout, with concurrency protection
- **Reviews** — one per order, score 1–5
- **Seller profile** — public profile + listings for sale + rating
- **Account settings** — change username / email / password / avatar / bio; changing the email needs the current password
- **My listings** — edit and delete your own listings (sold ones cannot be edited)
- **Listing comments** — pre-sale Q&A, sellers can reply; independent of ratings
- **Review replies** — sellers can reply to transaction reviews
- **Profile page** — avatar / bio / for sale / sold / rating + review list + comment board
- **Sidebar** — fixed navigation on desktop, a drawer on mobile
- **eBay price reference** — each listing shows the current eBay range for the same item, converted to HKD
- **Admin backend** — seven tabs: users (enable/disable, promote), listings (hide/delete), escrow
  (release/refund), reports, reviews, listing comments, profile comments

### Engineering Changes

- PDO prepared statements throughout + `EMULATE_PREPARES=false`; the `Model::$fillable` whitelist stops a
  request body from smuggling in fields such as `is_admin` to escalate privileges
- Every warning/notice is promoted to an exception — no more "fails silently and returns half a JSON"
- Checkout goes through `Database::transaction()`; `rowCount()` from
  `UPDATE ... WHERE is_sold = 0` serves as an optimistic lock, so when two people buy the same listing
  at once the second gets a 409 instead of a double sale
- Changing the password requires the current password (and re-hashes it); changing the email requires
  the current password too
- A disabled account is rejected by the bearer-token resolver inside `Auth::user()`; admins cannot
  disable or demote themselves, and at least one enabled admin is always kept
- The REST API is served by **Flight PHP** (`composer.json` → `flightphp/core` ^3.0); the SPA prefix
  ``/api/250718221-250220258/v1`` carries both student IDs
- Uploads use `finfo` for the real MIME type + a second `getimagesize()` check + random filenames,
  which blocks "renamed .php images"

---

## Known Limitations

- **Tokens live in `localStorage`**, so the SPA relies on output escaping (`esc()`) to prevent XSS;
  there is no refresh token and no admin "revoke all sessions" screen (logout only revokes the current token).
- **No CSRF token is needed** for the bearer-token API because the browser does not attach the token
  automatically; the old session cookie is gone.
- **No cursor version of pagination**. `LIMIT/OFFSET` degrades on large data sets; at this scale it
  does not matter.
- **Each second-hand listing exists once**, so `quantity` in the cart and in orders is fixed at 1;
  supporting bulk/stock would need a `stock` column.
- **No password reset, no email verification**; changing the email only verifies the current password,
  not ownership of the address.
- **The admin backend only covers users and content hiding**, with no audit log and no report handling.
- **Only buyers review sellers**, there is no seller-to-buyer review; reviews and comments do not support images.
- **Avatars and listing images live on the filesystem only**; a multi-machine deployment needs object storage.
- **No rate limiting at all**, so the login endpoint can be brute-forced. Acceptable for a local demo.
- **The eBay keyset is unset by default**, so the price reference only appears where
  `config.local.php` (or `EBAY_CLIENT_ID` / `EBAY_CLIENT_SECRET`) supplies one.

---

## Production Deployment (Apache)

For a fresh Ubuntu 24.04 server, the one-command script above performs all of these steps. The manual steps below are for custom setups.

1. Point `public/` at the DocumentRoot, enable `mod_rewrite`, `mod_headers` and `CGIPassAuth` (so Apache
   passes the `Authorization` header to PHP — `public/.htaccess` already sets `CGIPassAuth On`)
2. Set the environment variables: `DB_USER`, `DB_PASSWORD`, `DB_NAME`, `APP_DEBUG=0`
3. Run `composer install --no-dev` at the project root (Flight PHP) and apply
   `migrations/024_auth_tokens.sql` to an existing database
4. Make `public/uploads/` writable by Apache, for example
   `chown -R www-data:www-data public/uploads && chmod -R 775 public/uploads`
5. Make sure `public/.htaccess` takes effect (`AllowOverride All`)
6. Put the eBay App ID and Cert ID in `config/config.local.php`, or export `EBAY_CLIENT_ID` and
   `EBAY_CLIENT_SECRET`; the endpoint stays `{"data": null}` until one of them is set

If you can only deploy in a subdirectory, change `RewriteBase` in `public/.htaccess`.
