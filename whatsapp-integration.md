# WhatsApp Integration — Order Notifications, OTP & 2FA

BSmart sends three kinds of WhatsApp messages today, all through **MSG91's WhatsApp Business API**, which itself sits on top of Meta's WhatsApp Cloud API:

1. **Order confirmation** (with invoice PDF attached)
2. **Order status updates**
3. **OTP** — login 2FA, mobile number verification (Settings → Verify Phone)

Every WhatsApp message — without exception — goes through a **Meta-approved template**. There is no free-text fallback; WhatsApp Business accounts simply cannot send arbitrary text to a customer outside a live support conversation. This single fact shapes everything below.

---

## 1. The three templates

| Template name | Category | Variables | Used for |
|---|---|---|---|
| `order_confirmation` | Utility | `{{1}}` order number, `{{2}}` item list, `{{3}}` total | Sent once, when an order is placed/payment confirmed |
| `order_status_update` | Utility | `{{1}}` order number, `{{2}}` new status label | Sent on confirmed → processing → shipped → delivered |
| `account_verification_otp` | Authentication | `{{1}}` the OTP code | Login 2FA, mobile number verification |

### `order_confirmation` (Utility, with document header)

- **Header**: Document — the invoice PDF, generated fresh per order and attached
- **Body**:
  ```
  Hi! Your BSmart order #{{1}} has been confirmed.

  {{2}}

  Total: ₹{{3}}

  Full invoice attached. Thank you for shopping with BSmart!
  ```
- `{{2}}` (the item list) is built server-side as **one inline line**, e.g. `2x Red T-Shirt (M) - ₹998 | 1x Cap - ₹499` — capped at 5 items, with `+N more items` appended beyond that. See the newline gotcha in §4 for why it's `|`-separated instead of one item per line.

### `order_status_update` (Utility, no header)

- **Body**:
  ```
  Update on your BSmart order #{{1}}: it is now {{2}}. Track your order anytime in the BSmart app.
  ```
- `{{2}}` is one of: Confirmed, Processing, Shipped, Delivered.

### `account_verification_otp` (Authentication)

Authentication-category templates are **Meta-locked** — there is no editable body text field at all. What you actually configure in MSG91's template creator:

- **Add Security Recommendation**: ON — appends Meta's fixed line *"For your security, do not share this code."*
- **Code Expiration Minutes**: `10` — matches the expiry used everywhere else in the app (email OTP, SMS OTP)
- **Code delivery setup**: **Copy code** — the customer manually copies the code from WhatsApp and pastes it into the app. The other two options (Zero-tap / One-tap auto-fill) require registering the Android app with Meta via an SHA hash for native autofill, which doesn't apply here since BSmart is a web app.

When sending this template, **only the body parameter is needed** — MSG91 auto-generates the Copy Code button from it. No separate button component in the request (confirmed by testing; see §4).

---

## 2. Backend architecture

### Sending a plain template message (order confirmation/status)

`src/services/msg91Whatsapp.service.js` exports `sendWhatsAppTemplate({ to, templateName, bodyParams, document, languageCode })`. It's the single place that talks to MSG91's WhatsApp API — everything else calls this function, never the API directly.

```js
sendWhatsAppTemplate({
  to: order.shipping_address.phone,
  templateName: process.env.MSG91_WA_TEMPLATE_ORDER_CONFIRMATION,
  bodyParams: [order.order_number, itemsSummaryText(order), String(order.total_amount)],
  document: { url: '<public PDF url>', filename: 'ORD-1234.pdf' }, // optional
});
```

Internally it builds MSG91's `whatsapp-outbound-message/bulk` payload: `content_type: 'template'`, `payload.template.{name, language, namespace, to_and_components}`, with `components.header_1` (document) / `components.body_N` (text) keys.

### Order notification hooks

`src/services/orderNotification.service.js` is where this plugs into the order lifecycle — the **same** fire-and-forget `sendSafely()` wrapper already used for email/in-app notifications, so a WhatsApp failure never blocks the rest of an order event:

- `notifyOrderPlaced` → generates the invoice PDF (`src/services/invoice.service.js`, via `pdfkit`, uploaded to R2) and sends `order_confirmation`
- `notifyOrderStatus` → sends `order_status_update` on each status transition

A valid-looking phone (`whatsAppPhone()` helper — requires **10+ digits** after stripping non-digit characters) gates whether WhatsApp is attempted at all. Garbage input in the shipping address phone field (e.g. test text) is silently skipped rather than wasting an API call — email and in-app notifications go out regardless.

### OTP — login 2FA & mobile verification

Unlike SMS OTP (which MSG91 generates, stores, and verifies statelessly via its own OTP Verify API), **WhatsApp Authentication templates only deliver the code** — there's no equivalent managed verify step. So this app generates, stores, and verifies WhatsApp OTP codes itself, via `src/models/PhoneOtp.js`:

```js
{ user_id, phone, otp, purpose, expires_at, used }
// purpose: 'two_factor' | 'verify_phone' | 'login' | 'register'
```

TTL-indexed on `expires_at` — expired codes clean themselves up, no cron job needed.

**Login 2FA** (`src/controllers/auth.controller.js`, inside the login handler): `user.twoFA.method` now accepts `'email' | 'sms' | 'whatsapp'` (enum on `src/models/User.js`). The WhatsApp branch mirrors the existing email/SMS branches exactly — generate a 6-digit code, store it in `PhoneOtp` with `purpose: 'two_factor'`, send via `account_verification_otp`, then on resubmission look up the unused record and compare.

**Mobile verification** (`src/controllers/settings.controller.js`, `sendPhoneOtp`/`confirmPhoneOtp`): accepts an optional `channel: 'whatsapp'` in the request body (default stays `'sms'`, fully backward compatible). `confirmPhoneOtp` checks for a `PhoneOtp` record first (WhatsApp) and falls back to MSG91's stateless SMS verify if none exists — the client never needs to say which channel it used to send.

---

## 3. Environment variables

All pushed as Worker secrets (`wrangler secret put <NAME> --config wrangler.jsonc`), and listed in `worker/src/index.js`'s `ENV_KEYS` so the Cloudflare Worker actually forwards them into the container (see the deployment gotcha in §4 — adding a new one here is necessary but not sufficient).

| Variable | What it is |
|---|---|
| `MSG91_AUTH_KEY` | Same auth key already used for SMS OTP |
| `MSG91_WHATSAPP_INTEGRATED_NUMBER` | The WhatsApp Business number, country code + number, no `+` (e.g. `917981182186`) |
| `MSG91_WHATSAPP_NAMESPACE` | The WABA namespace — one value shared by every template on this number, found via a template's `<>` Code JSON view in MSG91's dashboard |
| `MSG91_WA_TEMPLATE_ORDER_CONFIRMATION` | Template name: `order_confirmation` |
| `MSG91_WA_TEMPLATE_ORDER_STATUS` | Template name: `order_status_update` |
| `MSG91_WA_TEMPLATE_OTP` | Template name: `account_verification_otp` |

---

## 4. Gotchas discovered the hard way

Worth reading before changing anything here — each of these cost real debugging time.

- **Newlines are rejected in template body values.** MSG91's own error: *"next line(\n) is not supported for body value."* This is a Meta/WhatsApp constraint on template parameters, not an MSG91 quirk. The item list in `order_confirmation` is pipe-separated (`|`) for exactly this reason — don't reintroduce `\n` there.
- **The send endpoint is `api.msg91.com`, not `control.msg91.com`.** Easy mistake by analogy with the SMS OTP API (which does use `control.msg91.com`) — WhatsApp uses a different host entirely: `https://api.msg91.com/api/v5/whatsapp/whatsapp-outbound-message/bulk/`.
- **Document header shape is flat, not nested.** It's `{ type: 'document', filename, value: '<url>' }` — not `{ type: 'document', document: { link, filename } }` as Meta's own Cloud API docs might suggest. Confirmed from MSG91's own example payload.
- **Authentication templates need only `body_1`** — no separate button component, even though the rendered message shows a Copy Code button. MSG91 generates it from the body parameter automatically.
- **Deploying any change here requires a Durable Object class rename**, not just `wrangler deploy`. This project's Cloudflare Containers setup has a confirmed, repeated issue where neither a new env var nor new code reaches the already-running container without bumping the bound DO class (`BsmartDevVN` → `BsmartDevVN+1` in `worker/src/index.js` and `wrangler.jsonc`, each with its own `new_sqlite_classes` migration). See the comment block directly above the exported Container classes in `worker/src/index.js` for the full explanation.
- **The WhatsApp Business Account can get disabled** for alleged Commerce Policy/Terms of Acceptable Use violations, sometimes without a specific stated reason — this happened once during development and was reversed via Business Manager's Security Center → "Request review" (resolved within ~24 hours). While disabled, every send silently fails. If messages stop working with no code changes, check the account status in Meta Business Manager before assuming a code regression.
- **Authentication templates and some other features (claiming a `@username`, the blue "Verified" badge) require Meta Business Portfolio Verification** to be completed first — this was done for the Ruvees business portfolio; if this ever needs redoing for a different WABA, budget a few days to ~2 weeks for Meta's review.

---

## Where this lives

| | File |
|---|---|
| WhatsApp send | `src/services/msg91Whatsapp.service.js` |
| Invoice PDF generation | `src/services/invoice.service.js` |
| Order notification hooks | `src/services/orderNotification.service.js` |
| WhatsApp OTP storage | `src/models/PhoneOtp.js` |
| 2FA method enum | `src/models/User.js` (`twoFA.method`) |
| Login 2FA logic | `src/controllers/auth.controller.js` |
| Mobile verification | `src/controllers/settings.controller.js` (`sendPhoneOtp`, `confirmPhoneOtp`) |
| 2FA method selection | `src/controllers/user.controller.js` (`updateUser`) → `PUT /users/:id` |
| Cloudflare env forwarding | `worker/src/index.js` (`ENV_KEYS`) |
| Flutter-facing API docs | `docs/flutter-developer-guide.md` (§4) |
