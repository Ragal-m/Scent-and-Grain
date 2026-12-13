# Scent & Grain — E-Commerce Order Processing System

A Flask and MySQL store for perfumes and leather goods. Prices are in Egyptian pounds (EGP). Card checkout uses Paymob Egypt when configured. The default local installation cannot charge cards.

## Project team

Alexandria National University · Introduction to Database Systems · Fall 2026

| Name | Student ID |
|---|---|
| Mahmoud Hassan Elragal | 2304247 |
| Marwan Tamer Hassan | 2304015 |
| Amr Khaled Anwar | 2304037 |
| Omar Tamer Helmy | 2304084 |

We worked together on the ERD, MySQL database, Flask website and store testing.

## Requirements

- MySQL 8.0.16 or later (CHECK constraints are enforced from this version)
- Python 3.11 or later
- MySQL Workbench (recommended) or the MySQL command-line client

## Existing stores

Back up MySQL, stop Flask and run the usual start command. When asked to apply the shipping and cancellation upgrade, enter **y**. Alternatively run `.\.venv\Scripts\python.exe website\app.py --upgrade` once from the project folder, then start Flask normally. The upgrade requires MySQL permissions for altering tables, triggers and procedures. It preserves orders and accounts. Existing orders retain zero shipping. Historical values that fail a new rule remain unchanged, with triggers checking future entries and edits. Do not rerun the fresh installation scripts on an existing store.

New orders add EGP 100 shipping after discounts. Staff can cancel a Processing order once, restoring the ordered quantities and excluding the order from sales and promo usage. History and the original payment remain available. Live card refunds must be handled separately in Paymob.

Remove deletes unused records. Products, promo codes and manager accounts with references are archived instead. Archived identifiers remain reserved. Receive pending deliveries before removing products. Categories and suppliers cannot be removed while referenced.

## 1. Create a fresh database

**First installation only.** If the database is already set up, check the staff upgrade below before continuing to section 2. Running the DDL again deletes existing accounts, orders and inventory changes.

Start MySQL Server. In MySQL Workbench, open your connection and use **File → Open SQL Script**. Run each entire file with **Ctrl+Shift+Enter** on Windows. Check the Action Output for errors before running the next file.

1. `database_DDL.sql` — creates `scent_and_grain`, all tables, constraints, triggers and stored procedures.
2. `database_DML.sql` — inserts the initial accounts, catalog, orders, supplier deliveries and cart data, then runs the five report queries.

The DDL starts with `DROP DATABASE IF EXISTS scent_and_grain`, so running it **deletes any existing `scent_and_grain` database** and rebuilds it empty. Back up anything you want to keep first. Run `database_DML.sql` after it to load the initial data. The setup assumes the MySQL 8 defaults for InnoDB and utf8mb4.

A fresh installation contains 13 tables, 8 triggers, 4 stored procedures, 18 products, 12 paid orders and EGP 80,857.02 in payments. To verify:

```sql
USE scent_and_grain;
SHOW TABLES;
SELECT COUNT(*) AS paid_orders, SUM(amount_paid) AS net_sales_egp FROM payment;
```

### Existing databases created before Store Manager was added

Back up the database and stop Flask. Run this check in Workbench.

~~~sql
SHOW COLUMNS FROM scent_and_grain.admin;
~~~

If both staff_role and is_active are present, skip the upgrade. If neither exists, run this once. The existing staff accounts keep admin access. No products, passwords or orders are reset.

~~~sql
ALTER TABLE scent_and_grain.admin
    ADD COLUMN staff_role ENUM('admin','manager') NOT NULL DEFAULT 'admin' CHECK (staff_role IN ('admin','manager')),
    ADD COLUMN is_active BOOLEAN NOT NULL DEFAULT TRUE CHECK (is_active IN (0,1));
ALTER TABLE scent_and_grain.admin ALTER COLUMN staff_role DROP DEFAULT;
~~~

Restart Flask and sign in with your existing Admin credentials. Open **Staff**, enter a name, email and password, then choose **Create manager**. This upgrade keeps existing emails. The initial logins below apply to fresh installations only.

## 2. Configure and run the website

Open the **Scent-and-Grain** folder in VS Code. The terminal should be in the same directory as this README and the two SQL files. If you downloaded a ZIP, extract it first.

### Windows and VS Code

Run these commands once in PowerShell to install the Python packages.

~~~
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r website\requirements.txt
~~~

For each session, start MySQL and press **Ctrl+Shift+B** in VS Code. Choose **Run Scent & Grain** if prompted. Enter the host, port, username and password for the same MySQL connection you used in Workbench. These credentials are separate from the store accounts in section 3.

For a local MySQL connection with the defaults below, you can also start Flask directly from PowerShell.

~~~
.\.venv\Scripts\python.exe website\app.py
~~~

If MySQL requires a password, enter it at the terminal prompt. Open [Scent & Grain](http://127.0.0.1:8080/) when Flask starts. Press **Ctrl+C** to stop it.

### macOS and Linux

~~~
python3 -m venv .venv
.venv/bin/python -m pip install -r website/requirements.txt
.venv/bin/python website/app.py
~~~

### Optional connection settings

Set any nondefault values in the terminal environment before starting Flask. Keep local credentials out of Git.

| Variable | Default | Purpose |
|---|---|---|
| `UC_DB_HOST` | `127.0.0.1` | MySQL host |
| `UC_DB_PORT` | `3306` | MySQL port |
| `UC_DB_USER` | `root` | MySQL username |
| `UC_DB_PASSWORD` | empty | MySQL password |
| `UC_DB_NAME` | `scent_and_grain` | Database name |
| `UC_WEB_PORT` | `8080` | Local web port |
| `UC_SECRET_KEY` | generated at startup | Set a stable random secret for deployment |

If the site cannot connect, check that the MySQL service is running and the connection matches Workbench. If port 8080 is busy, set UC_WEB_PORT to a free port and open that port in the browser.

## 3. Initial accounts

These addresses are local store logins. The store does not send email. Use fresh credentials before exposing any installation to others.

On a fresh installation, Store Manager uses `GrainManager27!`. The admin and customer accounts use `ScentGrain27!`.

| Role | Email | Starting state |
|---|---|---|
| Customer | `mahmoud@example.com` | Perfume and card holder in cart |
| Customer | `mona@example.com` | Mona Adel |
| Customer | `karim@example.com` | Karim Ali |
| Customer | `salma@example.com` | Cart contains one Stronger With You Powerfully 100 mL; zero units are in stock |
| Admin | `admin@example.com` | All store features, including Staff, Categories and Suppliers |
| Store Manager | `manager@example.com` | Products, stock, deliveries, orders, promotions and reports |

## 4. Store features

### Staff access

Both **Admin** and **Store Manager** can open **Orders**. Select All, Processing, Shipped, Delivered or Cancelled to filter the list. Use **Mark as shipped** for a processing order, then **Mark as delivered** when it arrives. Each action affects only the selected order. Delivered orders have no further action. Customers can view the status in their own order history.

Select **Store Manager** at sign-in for a manager account. Managers can add and edit products, assign existing categories and suppliers, reorder and receive stock, update shipments, manage promo codes and view the dashboard and five reports. Both roles can remove unused categories and suppliers. Only admins can create and edit them or open **Staff** to create, disable, re-enable or remove managers.

Both roles use the admin table. The staff_role column determines access. Disabling a manager sets is_active to zero and blocks their next request. Their supplier orders retain the original admin_id. Customers have a separate account table.

### Operations

- **Admin:** create/edit products, search inventory, filter inventory by In stock (above the reorder level), Low stock (1 through the reorder level) or Out of stock (zero), place and receive supplier orders, review paid orders and shipping addresses under Orders, advance shipments from Processing to Shipped to Delivered, manage promo codes/categories/suppliers, and view the five reports.
- **Customer:** register/sign in, edit profile, change password, search/browse products, manage cart quantities, check out with a shipping address and card or cash, apply a promo, and view order history.
- **Promotions:** Each customer can use a code on two paid orders. Other customers have independent allowances. The quote checks prior payments and MySQL checks again during checkout.
- **Checkout:** the website checks current price and stock before showing the quote. The database checkout procedure rechecks stock under locks, records order lines and the payment, decrements inventory, clears the cart and commits as one transaction. A failed checkout rolls back.
- **Supplier receipt:** receiving a pending supplier order fires a trigger that adds received quantities to product stock. Repeated receipt is blocked by the procedure/trigger rules.

### Checkout

Use the quantity controls to adjust the cart. Unavailable items block checkout until removed or reduced. The shipping form keeps the details entered during the session when you change quantities, edit the order or correct a promo code. Apply or remove a promo to preview the total. Review the delivery address and payment method before placing the order.

Flask checks the cart contents, prices, availability and discount again before submitting the order to MySQL. A change requires a fresh review. The local course setup still records cash orders immediately in the payment table for reporting. It does not collect cash. The live configuration only permits hosted card payments.

#### Card checkout

On localhost without Paymob credentials or UC_PUBLIC_URL, select **Card**, enter shipping details and choose **Review order**. Select **Approval · 4444** or **Decline · 9995** to fill the test fields. Press **Place test order**. Only the sample identifier is submitted. No real money is charged.

- **4444** runs the MySQL checkout transaction, records a card payment with a TEST- reference, reduces inventory and clears the cart. The order counts toward local sales reports and promo usage.
- **9995** leaves the cart, inventory, orders and payments unchanged. Retry with 4444 on the same review screen.
- Sample numbers are 5555 5555 5555 4444 and 4000 0000 0000 9995. Use 12/39 and CVV 123. Never enter real card data in test mode.


For deployment, use a separate production database without the course accounts or sample orders. Set a strong persistent UC_SECRET_KEY, enable HTTPS, protect session cookies and use a production WSGI server. Configure the following server environment variables in a secret manager, outside Git and the ZIP.

- UC_PUBLIC_URL is the public HTTPS origin without a trailing slash.
- PAYMOB_SECRET_KEY and PAYMOB_PUBLIC_KEY are the live keys for the Egyptian merchant account.
- PAYMOB_CARD_ID identifies a live standalone Visa and Mastercard integration for EGP.
- PAYMOB_HMAC is the callback verification secret from the same account.

Paymob receives the billing contact and amount in piastres. After order review, Paymob Pixel displays the card fields inside the checkout. A link opens the same payment on Paymob if the embedded form fails to load. Allow Paymob to POST to /payments/notify. The browser returns to /payments/return/<reference>. Only a signed successful payment for the matching gateway order, integration, currency and amount can complete the card order. A pending result can be checked again. A confirmed decline preserves the cart.

Use one persistent host. Protect and back up the private ~/.scent-and-grain/paymob.sqlite3 attempt log, which holds shipping information until completion. Investigate unresolved pending attempts in the merchant dashboard before retrying. If inventory or prices changed after a charge, reconcile the review entry against Paymob and arrange fulfillment or a manual refund. Refunds are not automatic. Verify the live callback and refund process with the merchant before opening the shop to customers.

[Paymob integration guide](https://developers.paymob.com/paymob-docs/integration-paths/apis)

### Search and filters

Customers search by product name. Admins and managers can search by name or SKU within the selected inventory group. Product photos use neutral filenames. The SKU stays in MySQL and the internal photo mapping.

| Shop action | Expected result on a fresh installation |
|---|---|
| Submit an empty search or choose **All** | Reset filters and display all 18 products |
| Search for **wallet** | Six wallets |
| Search for **all** | Exact name match only, so no results. This avoids matching the letters inside “wallet”. |
| Search for **zzzz** | No matching products and a **View all products** button |
| Choose **Sold out** | Only items with zero stock |

Use Show to select all matches, in-stock products or sold-out products (zero stock). Sort by name, date added or price to see all matches. Best selling shows only products in paid orders, ranked by total units sold and then by number of paid orders. Shop all clears the view filter for that department.

Each of the four customers has one Processing, one Shipped and one Delivered order. All 12 orders are historical sales. Opening inventory already reflects those sales. New orders start in Processing.

Open Reports > Overview for net sales, average order value, paid units, product rankings, daily net sales, order status and inventory. Product totals use historical line prices before order discounts. Net sales include shipping and exclude cancelled orders. Select a status or stock label to see its records.

### Check the main workflows

1. Open **Reports → Overview** as the admin before changing data. Compare the figures with page 10 of the report.
2. Sign in as Salma and try to check out before receiving delivery 302. The unavailable perfume blocks payment.
3. Sign in as Mahmoud. Leave the two starting cart items unchanged, enter shipping details, select cash and apply **TEN**. The EGP 7,000 subtotal less EGP 700 plus EGP 100 shipping comes to EGP 6,400. Choose **Review order**, check the items and address, then use **Place order**. After payment, check **Orders** and the empty cart.
4. As the admin, advance the new order from Processing to Shipped and then Delivered. Confirm supplier order 302 once and check that Powerfully gains ten units.

Completing checkout or receiving a delivery changes the starting figures. Use a separate local MySQL instance if you need to repeat the initial setup without losing your work.

## 5. Database design and normalization note

The order stores `shipping_recipient`, `shipping_phone`, `shipping_address_line`, `shipping_city` and `shipping_postal_code` as an **order-time shipping snapshot**. There is no `address_id` foreign key and no duplicate `customer_address` insert. Each snapshot attribute describes the destination for that specific `order_id`; it does not depend on a separate address row. This preserves the destination used for historical orders even if the customer later moves, while avoiding the transitive dependency `order_id → address_id → address details`.

`order_detail` has the composite key `(order_id, product_id)`; its quantity and paid unit price depend on the whole key. Product category and supplier descriptions remain in their own lookup tables. `unit_price_paid` is historical transaction data, not a copy of the current catalog price.

Customer delivery phones and optional supplier phones must contain exactly 11 digits starting with 01. Postal codes are optional and accept digits only. Personal names and cities cannot contain numbers. Product, category and supplier names must contain at least one letter. Promo codes accept letters and optional digits, including TEN and WELCOME5. Product prices must be greater than zero; free products are not part of this store's business rules.

## 6. Project files

- `database_DDL.sql` — schema, constraints, triggers and procedures.
- `database_DML.sql` — initial records and report queries.
- `website/app.py` — Flask routes, validation, sessions and database operations.
- `website/templates/` — customer and admin HTML templates.
- `website/static/style.css` — site styling.
- `website/reports.py` — report query definitions.
- `website/requirements.txt` — Python dependencies.
- `report.pdf` — features, ERD, schema, normalization, screenshots, team details and shared contributions.
- [Relationship diagram](Scent-and-Grain-Relationships.png) and [detailed ERD](Scent-and-Grain-ERD.png) — full-resolution diagrams from pages 3 and 4.
- [Normalization diagram](Scent-and-Grain-Normalization.png) shows the functional dependencies on page 8.
- website/catalog_photos.json and website/static/products/ — photo mapping and the 18 product images.
- .vscode/tasks.json and .vscode/launch.json — Windows run and debug settings.
- .gitignore — excludes the local virtual environment, caches and local settings.

## 7. Catalog and stock

The catalog has 18 products. MySQL stores each product's SKU, audience, price, stock and supplier. Flask uses the SKU to look up its photo filename in `website/catalog_photos.json`. The browser loads the image file from `website/static/products/`. Keeping the photos as static files lets the browser cache them and keeps image downloads separate from checkout queries. Products without a matching photo use a category illustration. When a SKU changes, its photo mapping needs to be updated too.

All fragrances share one Perfumes category. Select Men, Women or Unisex when creating or editing a product. The shop uses the stored audience to group products. Shop and inventory searches treat %, _ and ! as literal characters.

Orchid Quay Fragrances and Cedar Loom Leather are fictional suppliers. Their contact fields are empty and their orders are classroom examples.

The brand names identify the products featured in the course project. The repository includes third-party photographs and makes no claim to ownership of them.
