# SabkeSath

Hyperlocal pooled quick-commerce ordering app for a single college hostel — **exact MRP, zero delivery/surge/handling fees**, across fixed **3:00 PM**, **8:00 PM**, and **12:00 AM** IST drop slots.

- **UPI ID:** Stored strictly server-side in Supabase `public.app_secrets` (admin-only RLS) — never in source code, GitHub, or the APK. Shown only to signed-in users at active payment time via `create_checkout_intent`.
- **Design System:** Clean porcelain `#F4F5F7` canvas, elevated pure-white cards, emerald `#0C831F`, charcoal `#111827`, tangerine `#EA580C` (zero purple/violet, zero AI gradients) with Framer-style spring physics (`lib/core/motion/app_motion.dart`).
- **Platforms:** Android APK · iOS (Xcode) · Flutter Web (PWA)

## Quick Run (Interactive Demo Mode)
Runs out-of-the-box with all 62 SKUs, live IST countdowns, Student flow, and Admin Operations Cockpit:
```bash
flutter run -d chrome      # Web / PWA preview
flutter run -d android     # Connected Android phone / emulator
flutter run -d ios         # Connected iPhone (Xcode)
```

## Connect to Your Supabase Project
1. Create a free project at https://supabase.com in **Mumbai (`ap-south-1`)**.
2. Run in **SQL Editor** in order:
   1. `supabase/migrations/20261222000001_enums_and_schema.sql`
   2. `supabase/migrations/20261222000002_rls_and_storage.sql`
   3. `supabase/migrations/20261222000003_rpcs_and_cron.sql`
   4. `supabase/seed.sql`
3. Verify RLS, pricing, anti-replay UTR, and cutoff locks by running `supabase/tests/verify_security_and_concurrency.sql`.
4. Launch or build with your public Supabase keys (never commit secret/service_role keys!):
```bash
flutter run -d chrome \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_OR_ANON_KEY
```

## Release Builds & Versioning Policy
SabkeSath publishes a new GitHub Release APK (`SabkeSath.v1.x.apk`) **after every 5–6 changes** on `main` (starting from `v1.4`). Every release is built as a slim, obfuscated `arm64-v8a` APK (~19 MB) with no merchant UPI or secret keys embedded.

```bash
# Check how many changes landed since the last v* tag
python3 scripts/release.py --check

# Automatically cut a new v1.x release + upload APK if >= 5 changes landed
python3 scripts/release.py --if-due

# Preview without changing anything
python3 scripts/release.py --dry-run

# Platform builds
flutter build apk --release --target-platform=android-arm64 --obfuscate --split-debug-info=build/debug-info --dart-define-from-file=config/supabase.public.json
flutter build web --release --dart-define-from-file=config/supabase.public.json
flutter build ios --release --dart-define-from-file=config/supabase.public.json
```
