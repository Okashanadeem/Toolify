# Monthly Rate List — Feature Specification

Ported and extended from `Monthly Rate List.html` into a native, offline-first Flutter tool inside **My Tools**.

---

## 1. Core Goals

1. **Section-Based Catalog Management**:
   - Create, rename, reorder, and delete **Sections** (e.g., *نصاب برائے شعبہ روضہ*, *یونیفارم (لڑکا)*, *جوتے (لڑکا)*, or custom user sections).
   - Add, edit, and delete **Items** inside any section.
   - Each item stores:
     - `id`: unique identifier
     - `sectionId`: parent section reference
     - `code`: optional computer/item code (e.g., `002`, `058-A`, or blank)
     - `name`: item name (supports Urdu/RTL and English/LTR text)
     - `price`: numeric unit price (`0` = "Not printed")
     - `sortOrder`: display order within the section
2. **Bulk CSV Upload & Demo CSV**:
   - Provide a **Download / Share Demo CSV** button that exports a valid template file (`demo_rate_list.csv`) so users always have the exact expected format.
   - Support **Upload CSV** from phone storage:
     - Parse UTF-8 CSV (supporting Urdu/Arabic script).
     - Validate headers and row values (create missing sections automatically or map to existing ones, validate numeric `price`).
     - Show an import preview (new sections count, items count, validation errors if any) before saving.
3. **Instant Search**:
   - Search items across all sections by `name`, `code`, or `section` name.
4. **Counter (Wizard) Mode & List Mode** (matching `Monthly Rate List.html`):
   - **Start New Counter**:
     - Step-by-step full-screen card for each item showing: section name, item code, item name (RTL-friendly), unit price, `−` / `+` stepper, numeric quantity input, quick-tap chips (`1`, `2`, `3`, `4`, `5`), and live line amount (`quantity * price`).
     - Top bar: `Done ✓` (switch to List view), section jump dropdown, item counter (`1 / N`), and progress bar.
     - Bottom bar: `← Back` / `Next →` (`Finish ✓` on last item), plus live **Units** and **Total**.
     - **Resume where I stopped**: Remembers the current item index and entered quantities locally.
   - **List Mode**:
     - Displays all items grouped under dark section headers.
     - Each item row shows code, name, unit price, editable quantity input, and calculated line amount.
     - Displays **Section Total** after each section (or merged section group).
     - Top summary cards: **Units sold** and **Grand total**.
   - **Budget & Balance Reconciliation**:
     - Editable numeric fields:
       - `Total balance (budget)`
       - `Cash available`
       - `Borrowed (qarz)`
     - Live calculations:
       - `Items / Books total`
       - `Remaining = budget - (items_total + borrowed + cash)` with Above (`▲`), Below (`▼`), or Equal (`=`) status.
5. **Local Phone Storage & Monthly Records**:
   - Auto-save active counter state (quantities, date, current index, budget/cash/qarz, and catalog) to local phone storage (`sqflite` / local JSON).
   - **Save Monthly Record**:
     - Save a finalized or in-progress month snapshot (e.g., `2026-12` or custom sheet date `YYYY-MM-DD`) to **Monthly Records** history.
     - Preserves the exact item prices, quantities, section totals, grand total, and budget reconciliation at the time of saving.
     - Users can view past monthly records, reopen/inspect them, or start a **New Month** (clears active quantities while keeping the item catalog intact).
6. **PDF Export (Future / Phase 2B — Matching `Monthly Rate List.html`)**:
   - Generate an A4 PDF matching the exact `Monthly Rate List.html` print layout:
     - **Rate List Pages**: Two-column side-by-side layout (Right & Left tables) with RTL columns: `کمپیوٹر کوڈ`, `فہرست کتب`, `قیمت`, `تعداد`, `رقم`, dark section headers, and `کل رقم` section totals.
     - **Summary Page (`خلاصہ حساب`)**:
       - Section-wise table (`نمبر شمار`, `سیکشن`, `کل تعداد`, `کل رقم`) + grand total row.
       - Account summary (`حساب کا خلاصہ`): `کل بیلنس`, `منہا: تمام سیکشنز کی کل رقم`, `منہا: قرض`, `منہا: دستیاب نقد`, `کل منہا رقم`, `باقی رقم`, and verdict (`اضافہ ▲` / `کمی ▼` / `برابر`).
   - Save/share PDF directly on the phone (`Rate-List-DD-Month-YYYY.pdf`).

---

## 2. Bulk CSV Schema

```csv
section,code,name,price
نصاب برائے شعبہ روضہ,002,مائی فرسٹ لرننگ بک,130
نصاب برائے شعبہ روضہ,004,زبانی نصاب,220
نصاب برائے شعبہ روضہ,008,پنسل (Pencil),250
```

- **`section`** *(required)*: Section title. Created automatically if it does not exist.
- **`code`** *(optional)*: Item/computer code (leave empty if none).
- **`name`** *(required)*: Item display name.
- **`price`** *(required)*: Non-negative integer (`0` means price not printed).

A ready-to-use sample file is provided at [demo_rate_list.csv](demo_rate_list.csv).

---

## 3. Proposed Flutter Module Layout

```text
lib/
└── features/
    └── monthly_rate_list/
        ├── data/
        │   ├── rate_list_storage.dart     # Local persistence (catalog, active session, monthly records)
        │   ├── csv_service.dart           # Demo CSV generator + CSV parser/validator
        │   └── pdf_service.dart           # A4 rate list & summary PDF generator
        ├── models/
        │   ├── rate_section.dart
        │   ├── rate_item.dart
        │   └── monthly_record.dart
        └── presentation/
            ├── rate_list_home_page.dart   # Start / Resume / Catalog / Monthly Records
            ├── catalog_manager_page.dart  # Create/edit/delete sections & items + CSV import/demo
            ├── counter_wizard_page.dart   # Step-by-step counter mode
            ├── rate_list_view_page.dart   # Searchable list + section totals + budget summary
            └── monthly_records_page.dart  # Saved monthly snapshots list & detail view
```

---

## 4. Implementation Milestones

- **Milestone 2.1**: Data models + local phone storage + seeded default catalog (optional preload from `Monthly Rate List.html`) + Section & Item CRUD.
- **Milestone 2.2**: Demo CSV export + Bulk CSV upload with validation preview + Search.
- **Milestone 2.3**: Counter (Wizard) mode + List mode + Budget/Cash/Qarz reconciliation + Monthly Records save/history.
- **Milestone 2.4**: Native A4 PDF generation matching `Monthly Rate List.html` layout (with Urdu/RTL font support).
