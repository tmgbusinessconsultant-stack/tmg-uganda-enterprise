# TMG Enterprise Developer Partner Onboarding Guide & SDK Reference
**Platform Portal:** https://tmg-uganda-enterprise.web.app  
**Partner Role:** `TMG_DEVELOPER` | **Revenue Share:** 80% Net Partner Payout | **Certification Authority:** TMG Enterprise Security & Ecosystem Authority  

---

## 1. How the TMG Partner Ecosystem Works

TMG operates a **Declarative Cloud Connector & Webhook Architecture**. External developers build cloud integrations (tax compliance bridges, ERP sync engines, payment gateways, WhatsApp bots, or industry analytics) and register them in the **TMG Developer Portal**. Business owners activate certified apps inside their workspace with one click—without injecting executable binaries onto client devices.

### Mutual Value Proposition
- **For Developers:** Instant B2B distribution across active retail, pharmacy, hardware, wholesale, SACCO, and utility tenants, **80% recurring revenue share**, automated tax/payout statements, and self-serve sandbox testing.
- **For TMG & Business Clients:** Rapid ecosystem expansion, verified **TMG-CERT-2026** security badges, least-privilege scoped permissions (`read:invoices`, `webhooks:manage`), and zero-trust tenant isolation.

---

## 2. Step-by-Step Developer Onboarding & Certification Workflow

### Step 1: Complete 4-Pillar Developer Trust KYC
1. Open the **TMG Developer Portal** (`Platform Admin -> Open Developer Portal`).
2. Verify all 4 pillars: **Identity**, **Business Registration**, **Tax ID (TIN)**, and **Payout Settlement Account**.

### Step 2: Generate & Rotate Sandbox Credentials
1. Open **Payouts, Tax & Sandbox** in the Developer Portal.
2. Copy your **Sandbox API Key** (`tmg_test_<16-hex>_v1`) and **Webhook Signing Secret** (`whsec_<24-hex>`).
3. Click **Rotate Keys** anytime to increment credential versions (`v1` -> `v2`) and invalidate old keys immediately.

### Step 3: Verify HMAC-SHA256 Webhook Signatures
TMG signs every webhook JSON payload with **HMAC-SHA256** using your `whsec_...` secret and sends `X-TMG-Signature: sha256=<hex_digest>`.

#### Node.js Verification Reference
```javascript
const crypto = require('crypto');

function verifyTmgWebhook(rawBodyBuffer, signatureHeader, webhookSecret) {
  if (!signatureHeader || !signatureHeader.startsWith('sha256=')) return false;
  const expectedHex = crypto
    .createHmac('sha256', webhookSecret)
    .update(rawBodyBuffer)
    .digest('hex');
  const receivedHex = signatureHeader.slice('sha256='.length);
  const bufA = Buffer.from(expectedHex, 'utf8');
  const bufB = Buffer.from(receivedHex, 'utf8');
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}
```

#### Python Verification Reference
```python
import hashlib
import hmac

def verify_tmg_webhook(raw_body: bytes, signature_header: str, webhook_secret: str) -> bool:
    if not signature_header or not signature_header.startswith("sha256="):
        return False
    expected = "sha256=" + hmac.new(
        webhook_secret.encode("utf-8"),
        raw_body,
        hashlib.sha256,
    ).hexdigest()
    return hmac.compare_digest(expected, signature_header)
```

### Step 4: Fire Test Webhook & Pass the 5-Point Certification Pre-Flight Gate
1. Click **Fire Test Webhook** in the Developer Portal to dispatch a signed `pos.receipt.created` test event and confirm `HTTP 200 OK`.
2. Confirm all 5 automated checks pass (**100% READY**):
   - `4/4 Developer KYC Verified`
   - `Valid App Identity & Metadata`
   - `HTTPS Webhook Endpoint Validated`
   - `Least-Privilege Scopes Declared`
   - `Sandbox Webhook Event Tested`

### Step 5: Submit for Review & Receive Verifiable Partner Certificate
Submit your app in **My Apps -> Submit New App** to receive your verifiable **Certificate ID** (`TMG-CERT-2026-XXXXXXXX`) and 64-character **SHA-256 Manifest Fingerprint**.
