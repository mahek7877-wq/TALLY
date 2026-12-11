# Personal Tally Ledger

A Tally-style personal accounting and ledger app built with Next.js (App Router), TypeScript and Tailwind CSS. All data is stored **encrypted (AES-256-GCM)** on your own computer at `C:\PersonalTallyLedger\data\vault.enc`.

---

## 1. Setup

**Requirements:** Node.js 20 or newer (LTS recommended) — https://nodejs.org

```bash
# inside the project folder
npm install
npm run dev
```

Open **http://localhost:3000**.

### Default login
On first launch the encrypted vault is created automatically with this login:

| User ID | Password |
|---|---|
| `Bluenile` | `Qwerty@9876##` |

The login page does not display them. You can change the password any time in **Settings → Change Password**.
A vault created earlier with the old `admin / admin123` login is moved to this login automatically on first start (data is kept). If you had already changed that password, your changed password stays as it was.

To use your own ID/password from the very first start, create a file `.env.local` in the project folder **before** the first `npm run dev`:
```
LEDGER_USER=myname
LEDGER_PASSWORD=mypassword
```

⚠ If you forget a changed password, the data cannot be opened. Keep an exported `.enc` backup (Cloud Sync / Backup) and note your password somewhere safe.

### For daily use (faster)
```bash
npm run build
npm start
```

### Use from your phone (same Wi-Fi)
```bash
npm run dev:lan        # or: npx next start -p 3000 -H 0.0.0.0
```
Then open `http://<your-PC-IP>:3000` on the phone (find the IP with `ipconfig`). Windows may ask you to allow Node.js through the firewall.
⚠ This makes the login page reachable by anyone on that network, so use it only on a trusted home network.

### Changing the data folder (optional)
Set `LEDGER_DATA_DIR` before starting:
```bat
set LEDGER_DATA_DIR=D:\MyLedger\data
npm start
```
On macOS/Linux the default is `~/PersonalTallyLedger/data`.

---

## 1b. Deploy on an Ubuntu/Debian server (VPS)

From your Windows PC (PowerShell), in the folder that contains the zip:
```powershell
scp PersonalTallyLedger.zip root@<SERVER-IP>:/root/
ssh root@<SERVER-IP>
```
Then on the server:
```bash
apt-get update && apt-get install -y unzip
unzip -o PersonalTallyLedger.zip && cd PersonalTallyLedger
bash deploy.sh
```
The script asks for an optional domain, your app User ID and Password. It installs Node.js and Nginx, builds the app and runs it as a service (auto-restarts and survives reboot). With a domain it also gets free HTTPS. At the end it prints your link.

- Data: `/var/lib/personal-tally-ledger/data/vault.enc` (encrypted)
- Logs: `journalctl -u personal-tally-ledger -f`
- Update later: upload the new zip, unzip, and run `bash deploy.sh` again. Data is kept.

## 2. Features

| Area | What it does |
|---|---|
| **Login** | Nothing (pages or API) is accessible until you log in. Sessions are kept in server memory only and expire after 8 h of inactivity. Repeated wrong logins are rate-limited. |
| **Accounts** | Unlimited accounts with auto codes A, B, C … Z, AA …; optional opening balance (Cr or Dr) and default commission (% or flat ₹). |
| **Commission (auto)** | Set the default rate once under **Commission Earned / Setup** (e.g. 2%), and choose which account receives commission: the built-in **COMM** account or one you create. Every receipt then cuts commission automatically and credits it to that account. A party account's own default rate overrides the global one. Each receipt remembers which account got its commission, so changing the setup later doesn't move old commission. |
| **Quick Entry** | Every account's ledger has a Quick Entry line: type an amount and press **Enter** (Jama) or click **Nave**. Commission is cut automatically and credited to the commission account. When creating an account, the amount you enter is also booked with commission cut (tick box, on by default). |
| **Receipt (F6)** | Gross amount − commission = **net credited**. Preview shows Opening → Gross → Commission Cut → Net Added → New Closing. Commission goes to the *Commission Earned* report. |
| **Payment (F5)** | Deducts from the account. If it exceeds the balance, the preview shows how much came from the available balance and the **minus (Dr)** remainder in red. A warning is written to the log. |
| **Transfer (F4)** | A → B. B's ledger shows **"Received from Account A" / "A कडून जमा"**; A's ledger shows "Transferred to Account B". |
| **Ledger view** | Opening, credits, debits, live closing balance, running balance per row, date-range filter, edit/delete. |
| **PDF statement** | Tally-style A4 landscape PDF (jsPDF + autoTable) for any date range. |
| **Live Log** | Right-side audit trail (a drawer on mobile) covering account creation, receipts with commission, payments with minus warnings, transfers, saves, backups and logins. Stored inside the encrypted vault. |
| **Save** | Always-on auto-save every 10 seconds (and immediately when the tab is hidden/closed). No manual save button; `Ctrl+S` still saves instantly. Previous version kept as `vault.enc.bak`. |
| **Cloud** | Push/pull the *already encrypted* `vault.enc` to Supabase Storage, Firebase Storage, a Google Apps Script webhook or any HTTPS endpoint. Export/Import a manual `.enc` backup. |
| **Display** | English only, no currency symbol. Credit amounts in green, debit in red. Voucher keys (F6 Receipt, F5 Payment, F4 Transfer, Alt+C Account) are in the top bar. Quick Entry is minimized by default; click it to open. |

### Keyboard shortcuts
| Key | Action |
|---|---|
| `Alt+C` | Create Account / Ledger |
| `F6` | Receipt (जमा) |
| `F5` | Payment (नावे) |
| `F4` | Account Transfer |
| `Ctrl+S` | Save immediately (auto-save also runs every 10 s) |
| `Esc` | Close window / back to dashboard |
| `Alt+L` | Show/hide Live Log |
| `↑ ↓ Enter` | Move through ledgers and open one |

> In a browser tab, F5 normally means "reload". The app intercepts it while the ledger page is focused. Click inside the page first if a key doesn't respond.

---

## 3. Security design

```
vault.enc = "PTLV" | ver | header (salts, wrapped keys, SHA-256 of User ID) | IV | GCM tag | ciphertext
```
- Ledger JSON → gzip → **AES-256-GCM** with a random 256-bit data key (DEK).
- The DEK is stored only *wrapped* (AES-256-GCM) by two scrypt-derived keys: one from your **password**, one from your **Master Key**.
- A wrong password fails GCM authentication, so the data cannot be decrypted. Any tampering with the file is detected.
- Opening `vault.enc` in Notepad shows only random bytes. No account names, amounts or the User ID appear in it.
- Changing your password re-wraps the key without re-encrypting the data. "Forgot password" uses the Master Key.
- Cloud backups are the same encrypted file. Your password, Master Key and data key never leave your PC.

**If you lose both the password and the Master Key, the data cannot be recovered.** Keep an exported `.enc` backup and your Master Key somewhere safe.

Backups created automatically in the data folder:
- `vault.enc.bak`: the version before the last save
- `vault.enc.before-import-<time>` / `vault.enc.before-cloud-pull-<time>`: the version before a restore

---

## 4. Cloud backup setup examples

Open **Cloud Sync / Backup** from the sidebar.

**Supabase Storage**
- Upload URL: `https://<project>.supabase.co/storage/v1/object/<bucket>/vault.enc` (method POST; `x-upsert: true` is sent automatically)
- Download URL: `https://<project>.supabase.co/storage/v1/object/authenticated/<bucket>/vault.enc`
- API key: a Supabase service-role key or user JWT. The bucket must be **private**.

**Firebase Storage (REST)**
- Upload URL: `https://firebasestorage.googleapis.com/v0/b/<bucket>/o?name=backups%2Fvault.enc` (POST)
- Download URL: `https://firebasestorage.googleapis.com/v0/b/<bucket>/o/backups%2Fvault.enc?alt=media`
- API key: an OAuth access token / Firebase ID token permitted by your storage rules.

**Google Drive via Apps Script webhook**: deploy a web app whose `doPost(e)` saves `e.postData.contents` to Drive and whose `doGet()` returns the file, checking the `x-api-key` header against a secret.

**Custom server**: any endpoint that stores the request body on PUT/POST and returns it on GET. Auth is sent as `Authorization: Bearer <key>` and `x-api-key: <key>`.

**Pull from cloud** accepts only a backup encrypted with *this* vault's key. To move to a new PC, use **Export .enc backup**, then on the new PC choose **Restore from a .enc backup** on the setup screen. You will need that backup's User ID and Password.

---

## 5. Project structure

```
app/
  page.tsx                  Login / first-time setup / reset / restore
  ledger/page.tsx           Server-gated main app
  api/auth/…                status, setup, login, logout, reset, change-password
  api/storage/…             load, save, export, import
  api/cloud/…               push, pull
components/                 LedgerApp (shell, shortcuts, auto-save), Dashboard, LedgerView,
                            VoucherModal, AccountModal, Reports, LogPanel, CloudModal, SettingsModal
lib/
  ledger.ts                 Balance, commission and running-ledger logic
  pdf.ts                    PDF statement generator
  i18n.ts                   English / Marathi labels
  server/vault.ts           File format + AES-256-GCM + scrypt key wrapping
  server/session.ts         In-memory sessions (key held only in RAM)
```

---

## 6. Known limitations

- **Marathi in PDFs:** standard PDF fonts can't shape Devanagari, so Marathi text in a PDF statement shows as `[Marathi text]`. The app screens show Marathi fully. A proper fix would embed a Devanagari font with a shaping engine.
- The PDF uses `Rs.` instead of `₹`, for the same font reason.
- This is a single-user app meant to run on your own PC. Sessions live in server memory, so restarting the server logs you out (your data is safe on disk).
- Don't run two copies of the server against the same data folder at the same time.
