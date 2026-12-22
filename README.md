# SabkeSath

Hyperlocal pooled quick-commerce ordering app for a single college hostel — **exact MRP, zero delivery/surge/handling fees**, across fixed **3:00 PM**, **8:00 PM**, and **12:00 AM** IST drop slots.

- **UPI ID:** `8920221807@superyes`
- **Design System:** Warm paper & charcoal Swiss-utilitarian UI (deep pine `#0E5A3E` verified accent, saffron `#B45309` urgency, terracotta `#B43422` destructive — **zero purple/violet, zero gradients**) with Framer-style spring physics (`lib/core/motion/app_motion.dart`).
- **Platforms:** Android APK · iOS (Xcode) · Flutter Web (PWA)

## Quick Run (Interactive Demo Mode)
Runs out-of-the-box with all 68 SKUs, live IST countdowns, real UPI QR (`8920221807@superyes`), Student flow, and Admin 10-Min Console:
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

## Release Builds
```bash
flutter build apk --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
flutter build web --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
flutter build ios --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```
