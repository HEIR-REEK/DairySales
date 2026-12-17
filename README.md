# DairyTrack

Offline-first Flutter dairy farm management app for one farm owner. All records live in a
local SQLite database on the phone; no account or internet is needed.

## Features
- **Secure access** – 6-digit PIN (salted, iterated hash in Android Keystore-backed storage),
  optional fingerprint/face unlock, lockout after repeated wrong PINs, auto-lock after the app
  has been in the background.
- **Dashboard** – today's milk by session, 7-day chart, sales, outstanding balances, stock,
  withdrawal and calving alerts, monthly result.
- **Cows** – profiles with photo, status, health, breeding; archive instead of delete.
- **Milk** – three optional sessions per day (morning/afternoon/evening), one screen for all cows.
  Blank = not milked, `0` = a real zero.
- **Customers & sales** – each customer has a price that stays until changed (full price history).
  Daily screen: type litres per customer, totals are calculated. Sales keep a price snapshot.
- **Payments** – cash / M-Pesa / bank with reference, partial payments, balances.
- **Milk stock** – production minus sales, home use, calves, cooperative, spoilage. Milk from cows
  inside a recorded medicine-withdrawal window is excluded from saleable stock.
- **Finance** – sales value vs cash received vs expenses, by month, with category breakdown.
- **Reports** – monthly PDF (print/share). **Backup/restore** of the database file.

## Setup
```bash
flutter create --platforms=android --org com.dairytrack .   # generates android/
./tool/patch_android.sh      # minSdk 23, FlutterFragmentActivity, biometric permission, app name
flutter pub get
flutter test                 # business-rule tests
flutter run
```

## Layout
```
lib/core        database, repository (all business rules), security, backup, shared widgets
lib/features    auth, home, cows, milk, sales, finance, more (alerts, stock, reports, settings)
test            repository tests (in-memory SQLite)
docs            data model
```

## Privacy
Farm data stays in the app-private database. Biometrics are verified by Android; DairyTrack never
sees biometric data. Backups are saved in the app's external folder – copy them off the phone.
