# DairyTrack local data model

SQLite is the local source of truth. Core operations work without an internet connection.

## Important rules
- One milk record per cow, date and milking session. A missing session is not silently treated as zero.
- Milk production and milk distribution are separate ledgers.
- Inventory movements include production, customer sale, cooperative delivery, home use, calf feeding, spoilage and adjustment.
- A sale stores a snapshot of its unit price and total. Customer price changes never rewrite old sales.
- Payments are separate from sales. Revenue recorded and cash received are reported separately.
- Health records can carry a milk-withdrawal end date. Milk inside the withdrawal window is excluded from saleable stock.
- Store dates as ISO-8601 local dates (YYYY-MM-DD) and timestamps as ISO-8601 values.
- Generate UUIDs for primary keys to support future export/import and optional sync.

## Privacy and backup
Keep the database in the app-private sandbox. Never store a PIN/password in plaintext. Use Android Keystore-backed secure storage for secrets. Add encrypted export/restore before relying on one phone as the only copy of farm records.
