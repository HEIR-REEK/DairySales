# DairyTrack

Offline-first Flutter dairy farm management app.

The application is designed for one farm owner and stores farm records locally on the device. No cloud account or internet connection is required for normal operation.

## Project setup

This repository is being initialized as a Flutter Android project. After the Flutter SDK is installed, generate the Android platform scaffold with `flutter create --platforms=android .`, then run `flutter pub get` and `flutter run`.

## Core modules

- Local app setup, PIN lock and optional device biometrics
- Farm dashboard and daily milk production
- Cow profiles and health records
- Customers, price history, milk sales and payments
- Milk inventory movements and expenses
- Local reports and backup/export foundation

## Privacy

Farm data remains in the local SQLite database. Device biometrics are used only to unlock the app; biometric templates are never accessed by the application.
