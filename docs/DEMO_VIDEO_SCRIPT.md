# EME4172 — 3-Minute Demo Video Script

Target length: **2:50–3:00**. Record the deployed site at http://192.168.125.128/ (or the course server if the lecturer provides one). Keep the fixed bottom bar with **250718221 · 250220258** visible throughout. Do not read this word-for-word; use it as cue cards.

| Time | Screen | Spoken cues | Code / API to mention if showing code |
|---|---|---|---|
| 0:00–0:15 | 01 Home (portal) | "We built Campus Market, a second-hand marketplace for students. I'm [name], student ID 250718221, and this is [name], 250220258. Our student IDs are fixed on every page and in every API URL." | — |
| 0:15–0:40 | 02 Market home | Show the 141 listings, search, category, price and condition filters. Point to the URL: every call starts with `/api/250718221-250220258/v1`. | Frontend: `public/assets/app.js` `api()` adds the bearer header; backend: `public/api/index.php` creates Flight routes with `Flight::route()`. |
| 0:40–1:05 | 04 Login | Log in as alice. Explain client validation, then `POST /auth/login`. Show that the JSON response contains `user`, `token`, `token_type` and `expires_in`; the token is kept in localStorage. | `src/Auth/Auth.php`: 32 random bytes, SHA-256 hash stored in `auth_tokens`, expiry and revocation; `password_verify()` checks the password. |
| 1:05–1:30 | 03 Product → 05 Cart | Open a listing, show comments/reviews, add it to the cart. Open the cart and point at the item, total and Checkout button. | `GET /products/{id}`; `POST /cart` requires a valid bearer token. |
| 1:30–1:55 | 06 Orders | Check out. Explain that `Order::checkout()` runs in a database transaction, marks the product sold, stores the 10% platform fee and 90% seller income, and creates a pending order. | `src/Models/Order.php` `checkout()`; validation and ownership checks in `src/Api/`. |
| 1:55–2:20 | 07 Publish | Show the publish form. Explain client validation and that the server repeats it. Upload an image; point at the 5 MB/type limits and the image endpoint. | `POST /products` (multipart); `src/Support/Upload.php` uses finfo + getimagesize; `src/Support/Validate.php` returns 422 with field details. |
| 2:20–2:40 | 08 Account | Update profile or open Security. Mention that protected endpoints reject missing, invalid or expired tokens with JSON 401 errors (`missing_token`, `invalid_token`, `token_expired`). | `Auth::requireAuth()`; `config/config.php` token TTL 86400 seconds; logout revokes the current token. |
| 2:40–3:00 | 09 Admin | Open the admin dashboard. Mention the role check: a normal user gets HTTP 403, and admin endpoints work only with an admin token. Close with "Flight PHP, MariaDB, bearer-token authentication, deployed on Ubuntu + Apache". | `Auth::requireAdmin()`; admin UI in `app.js` `viewAdmin()`; tests: `tests/api_test.sh` (201 checks). |

## Recording checklist
- Browser zoom around 100%; the student-ID bar and top navigation must be readable.
- Show the browser address bar so the `/api/250718221-250220258/v1` prefix is visible at least once.
- Do not show personal browser tabs, notifications or unrelated files.
- Use alice for the buyer flow and admin for the role demonstration.
- Export as MP4 (H.264) or MOV, keep it under 3:00, and place it in the submission folder as `Demo Video.mp4`.
- Watch the recording once with sound before submitting; Moodle allows only one upload.
