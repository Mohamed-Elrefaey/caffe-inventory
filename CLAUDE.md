# Coffee Warehouse Inventory & POS System — Project Rules

## Tech Stack
- **Flutter Desktop** (Windows target only)
- **Database**: Drift (SQLite) — fully offline, local database
- **State Management**: Riverpod (with code generation)
- **Architecture**: Clean Architecture — feature-based folder structure

## Product Hierarchy
- Category (الصنف) → Type (النوع, optional) → Blend Ratio (النسبة, optional) → Packaging (التعبئة)
- The **Packaging level** is the actual sellable/purchasable SKU
- Uniqueness: (category + type + blend_ratio + packaging_size) = unique product
- Type and Blend Ratio are optional levels
- Two products differing at ANY level are completely distinct — never merge or aggregate

## Batch / Purchasing Rules
- Every entry order creates a **new independent batch** — batches are NEVER averaged
- Each batch stores its own: purchase price, sale prices, quantity received, remaining quantity, date
- `bag_purchase_price = carton_purchase_price / bags_per_carton`
- If product exists → new batch under it; if not → create product first, then batch

## FIFO & Sale Price
- Stock depletion: **FIFO** — oldest batch first
- Sale price: comes from the **batch being depleted** (each batch carries its own sale price)

## Selling Rules
- Exit orders linked to a customer
- Can include multiple products per order
- Sale units: bag, kilo, or carton (per line item)
- **No fractional selling** — quantities must be whole-number multiples of the product's packaged unit
- Different package sizes = different products = separate line items

## Customer Ledger
- Running balance per customer: balance = previous + sale amount − payment
- Partial payments supported
- Payments are against overall balance, not tied to specific invoices
- Per-customer statement: chronological sales + payments + running balance

## Folder Structure
```
lib/
  core/           — theme, constants, utils, routing
  data/
    database/     — Drift database, tables, DAOs
  domain/
    entities/     — domain models
    repositories/ — repository interfaces
  presentation/
    products/     — product management screens
    purchases/    — entry order screens
    sales/        — exit order screens
    customers/    — customer & ledger screens
    stock/        — stock view screens
    shared/       — shared widgets
```

## Database Tables
- `products` — id, category, type (nullable), blend_ratio (nullable), packaging_size, unit_of_measure, created_at
- `batches` — id, product_id, carton_purchase_price, bags_per_carton, weight_per_bag, carton_sale_price, bag_sale_price, quantity_received, quantity_remaining, entry_date
- `customers` — id, name, phone, address, notes, created_at
- `exit_orders` — id, customer_id, order_date, total_amount, paid_amount, status
- `exit_order_items` — id, exit_order_id, product_id, batch_id, unit_type, quantity, unit_price, line_total
- `customer_payments` — id, customer_id, amount, payment_date, notes

## Conventions
- Arabic labels in the UI where appropriate
- All monetary values stored as `real` (double) in SQLite
- Timestamps as integer (milliseconds since epoch)
- UUIDs as text primary keys
