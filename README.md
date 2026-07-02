# Hooda's Homes Manager (v1.2)

Rent and electricity billing app for Hooda's Homes — Flutter, Material 3, premium Black & Gold. Works 100% offline using SQLite.

## New in v1.2

- **Tabbed Room Details** — Overview / History / Payments / Profile, matching the design mockup.
- **Bills tab** — monthly bill list with per-bill WhatsApp send, plus a **"Send all bills"** stepper that walks through each tenant one tap at a time.
- **Enter all readings in one screen** — type this month's readings for every occupied room, generate every bill in one tap.
- **PDF & Image bill sharing** — each bill can be shared as a branded PDF or a rendered PNG image, via WhatsApp, email, Drive, or any share target.
- **Statements** — from a room's Profile tab, share a 3/6/12-month statement PDF listing bills and payments.
- **Mark room vacant** — moves the current tenant to history and marks the room vacant, from the Overview tab.
- **Backup & Restore** — the More tab exports the whole database as a file (Google Drive, WhatsApp, etc. via the share sheet) and restores from a chosen file.

## Everything from earlier versions is still here

- Black & gold Material 3 UI with the real Hooda's Homes logo on splash, dashboard, and launcher icon.
- Dashboard with This Month Collection hero, Pending/Expected cards, and a Rooms Overview donut chart.
- Rooms tab with search + status-strip cards.
- Meter readings with the meter-replaced / meter-reset / wrong-entry flow when the new reading is lower than the previous one.
- Locked bills numbered HH-YYYY-000001; rate per unit, amount paid, and balance after payment are never shown to the tenant.
- Payments in Cash / UPI / Bank, partial or full; room balance updates automatically.

## Roadmap

- Google login + automatic Drive backup (needs a Firebase project and signing keys - a later sprint).
- OCR: read multiple room readings from a photo of the register.
- Fingerprint lock, UPI QR code on bills, Bluetooth printing.
