# Hooda's Homes Manager (v1.0)

Rent and electricity billing app for Hooda's Homes — built with Flutter, Material 3, and a premium Black & Gold theme. Works 100% offline using SQLite.

## What's included (Sprint 1-3)

- **Dashboard** — room stats, expected/collected/pending amounts, and a monthly workspace showing each room's status (Reading pending → Bill generated → Payment pending / Partially paid / Paid).
- **Rooms** — add/edit rooms, each with its own basic rent and electricity rate, security deposit, notes, opening meter reading and opening balance.
- **Tenant history** — changing a tenant automatically archives the old one.
- **Meter readings** — enter only the current reading; units, electricity charges, and total due (including carried-forward balance) are calculated automatically. If the reading is lower than the previous one, the app asks whether the meter was **replaced**, **reset**, or the entry was **wrong**, and calculates units correctly.
- **Bills** — locked at generation (future rate changes never alter old bills). Bill numbers follow `HH-YYYY-000001`. The tenant-facing bill never shows the rate per unit, amount paid, or balance after payment.
- **WhatsApp sharing** — one tap opens WhatsApp with the full bill text prefilled, addressed to the tenant's number.
- **Payments** — partial or full, with Cash / UPI / Bank modes, date, and remarks. Room balances update automatically.
- **Reports** — month-by-month billed/collected/electricity totals and a pending-rent list.

## How to get the APK (no computer setup needed)

1. Create a free account on [github.com](https://github.com) if you don't have one.
2. Create a **new repository** (e.g. `hoodas-homes-manager`). It can be private.
3. Upload all the files in this folder to the repository (keep the folder structure, including the hidden `.github` folder).
4. Go to the **Actions** tab of the repository. The **Build APK** workflow will start automatically (or press **Run workflow**).
5. When it finishes (about 5–8 minutes), open the run and download the **HoodasHomesManager-v1.0** artifact — the APK is inside.
6. Copy the APK to your phone and install it (allow "install from unknown sources" when asked).

> The workflow runs `flutter create` on the server to generate the Android platform files, so this repo only needs to contain `lib/`, `pubspec.yaml`, and the workflow.

## Building locally (optional)

```bash
flutter create --org com.hooda --project-name hoodas_homes_manager --platforms android .
flutter pub get
flutter build apk --release
```

## Roadmap (next sprints)

- PDF & image bill generation
- Backup / restore (export & import the database)
- Fingerprint lock
- UPI QR code on bills, Bluetooth printing, multiple properties
