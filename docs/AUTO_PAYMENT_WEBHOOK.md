# Auto-Verify UPI Payments (MacroDroid → Supabase Edge Function)

Verify incoming UPI payments in ~2 seconds with **₹0 fee, zero Gmail passwords, zero `db.json`, and zero extra servers.**

---

## Step 1 — Run the SQL migration (once)
1. Open **Supabase Dashboard → SQL Editor**.
2. Paste and run `supabase/migrations/20261225000003_auto_payment_webhook.sql`.

---

## Step 2 — Generate a webhook secret & deploy `payment-webhook`
1. Generate a long random secret (on Mac/Linux):
   ```bash
   openssl rand -hex 24
   ```
2. Go to **Supabase Dashboard → Edge Functions → Secrets** and add:
   - Name: `PAYMENT_WEBHOOK_SECRET`
   - Value: *(paste your 48-char random hex secret — keep it private!)*
3. Go to **Supabase Dashboard → Edge Functions → Deploy a new function → Via Editor**:
   - Function name: `payment-webhook`
   - Paste the contents of `supabase/functions/payment-webhook/index.ts`
   - Click **Deploy**
   - In `payment-webhook` → **Settings / Configuration**, turn **OFF** *"Verify JWT with legacy secret"* (since MacroDroid authenticates using `X-Webhook-Secret`).

Your webhook URL is:
```text
https://souptqudyxgjfaapjjvu.supabase.co/functions/v1/payment-webhook
```

---

## Step 3 — Set up 1 Macro in MacroDroid (on your Android phone)
1. Install **MacroDroid** (free version is enough).
2. Grant **Notification Access** and set Battery optimization to **Unrestricted**.
3. Create a new macro named `SabkeSath Auto-Verify`:
   - **Trigger:** `Device Events` → `Notification` → `Notification Received`
     - Select **only** your real UPI app(s): **FamApp / PhonePe / GPay / Paytm** *(do NOT select Gmail, WhatsApp, or Messages!)*
     - Text Content: *Any* (the Edge Function strictly filters credits vs debits)
   - **Action:** `Applications` → `HTTP Request`
     - **Method:** `POST`
     - **URL:** `https://souptqudyxgjfaapjjvu.supabase.co/functions/v1/payment-webhook`
     - **Content-Type:** `application/json`
     - **Header:**
       - Name: `X-Webhook-Secret`
       - Value: *(your exact `PAYMENT_WEBHOOK_SECRET`)*
     - **Body (Raw JSON):**
       ```json
       {
         "app": "[not_app_name]",
         "title": "[not_title]",
         "text": "[notification]"
       }
       ```
4. Save and enable the macro!

---

## Step 4 — Quick test with `curl` (optional)
```bash
curl -X POST "https://souptqudyxgjfaapjjvu.supabase.co/functions/v1/payment-webhook" \
  -H "Content-Type: application/json" \
  -H "X-Webhook-Secret: <YOUR_SECRET>" \
  -d '{"app":"FamApp","title":"Payment received","text":"You received ₹120.03 from Test"}'
```
Expected reply when no pending order matches yet:
```json
{"ok":true,"matched":false,"reason":"unmatched"}
```
When a real pending order for **`₹120.03`** exists, it flips to **`verified_queued`** (or **`slot_locked`**) automatically and updates the student's tracker + Admin Console live via Supabase Realtime!

## Safety Notes
- If your phone is offline or a notification is missed, nothing breaks — the order simply stays in **Pending** for 1-tap manual approval in the Admin Console.
- If **2+ pending orders** have the exact same amount with no `SS-...` order code, the webhook refuses to guess (`"reason": "ambiguous"`) and leaves them for manual review.
- Outgoing payments (`paid to`, `sent`, `debited`, `failed`, `cashback`) are always ignored.
