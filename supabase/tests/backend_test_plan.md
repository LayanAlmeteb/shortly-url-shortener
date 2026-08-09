# Backend verification plan

Run these checks against a local Supabase stack (`supabase start`, `supabase db reset`,
and `supabase functions serve`) or a disposable staging project. Never test destructive
cases against production data.

## Creation

1. POST a valid public HTTP/HTTPS URL and expect `201` plus a safe link payload.
2. Submit an empty URL, invalid scheme, credentials, localhost, private IPv4, control
   characters, non-standard port, past expiration, zero/decimal click limit, and malformed
   password verifier. Expect `400` and no inserted row.
3. Stub `generate_short_code()` to return an existing code once, then a new code. Confirm
   creation retries. Force eight collisions and confirm the insert fails safely.
4. Omit the Turnstile token, submit an invalid token, and simulate a verification-service
   failure. Expect a safe error and confirm neither a quota RPC nor insert occurs. A valid
   token with action `create_link` must allow normal and password-protected creation.
5. Make eleven verified creation calls in one hour from the same user while changing
   `X-Forwarded-For`; the eleventh must return `429`. Exercise the daily bucket with the
   hourly count below its ceiling and confirm the 26th daily creation returns `429`.
6. Submit `https://tryshortly.pro/<code>`, both Firebase default domains, and the direct
   Supabase resolver as destinations. Expect `400`; a normal external HTTPS URL must still
   succeed.

## Resolution and validation order

For every check, record `click_count` before and after:

| Case | Expected status | Count change |
|---|---:|---:|
| Missing code | 400 | none |
| Disabled link | 403 | none |
| Expired link | 410 | none |
| Limit already reached | 410 | none |
| Protected GET | 302 to `FRONTEND_URL/#/unlock?code=...` | none |
| Protected, wrong verifier | 401 | none |
| Protected, correct verifier POST | 200 JSON destination | +1 |
| Unprotected active link | 302 | +1 |

The protected redirect must contain only the short code, never the destination. Repeat an
incorrect POST ten times while changing `X-Forwarded-For` and confirm the next attempt
returns `429`, remains retryable after the minute bucket changes, and never increments
`click_count`.

Also create a link that is disabled, expired, at its limit, and password protected at the
same time. Confirm the visible result is **disabled**, proving the mandated order. Repeat
while enabling each earlier condition to verify expiration, then limit, then password.

## Concurrency

Create a link with `max_clicks = 20`, then issue 100 simultaneous GET requests. Exactly 20
requests must return `302`; the remaining 80 must return `410`. Query the row and confirm
`click_count = 20`. PostgreSQL `SELECT ... FOR UPDATE` in
`consume_short_link_validated` is the serialization boundary that this test exercises.

Example with a shell capable of parallel jobs:

```bash
seq 1 100 | xargs -P 100 -I{} curl -s -o /dev/null -w '%{http_code}\n' \
  "$PUBLIC_SHORT_BASE_URL/YOUR_TEST_CODE" | sort | uniq -c
```

## Ownership and data exposure

1. With user A's JWT, try to read/update/delete user B's link through `manage-link`; expect
   `404` and no change.
2. Call the database REST endpoint as `anon` and `authenticated`; RLS must return no rows
   and reject writes.
3. Inspect all create/manage responses and local history JSON. Neither may contain
   `password_hash`, the password verifier, service-role key, or original password.
