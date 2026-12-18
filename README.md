# Esat Supermarket Database

A relational database for a small family-owned supermarket, designed and implemented in **Microsoft SQL Server (T-SQL)** as a database course term project.

The system covers purchasing from suppliers, warehouse and shelf stock, sales receipts, payment types, member cards with store credit (veresiye), credit payments and home delivery.

## Design

- 14 tables, normalized to **3NF**
- Two many-to-many relationships resolved with junction tables (`PurchaseItem`, `SaleItem`)
- 18 `CHECK` constraints, `UNIQUE` / filtered unique indexes, foreign keys with `CASCADE` where it makes sense
- 3 triggers for rules that need another table (for example, only a courier can be assigned to a delivery)
- 3 views: `vw_SaleTotal`, `vw_MemberDebt`, `vw_LowStock`. Totals and debts are calculated, not stored.

| Diagram | File |
|---|---|
| ER diagram (crow's foot) | [`diagrams/ER_diagram.png`](diagrams/ER_diagram.png), Mermaid source: [`diagrams/ER_diagram.mmd`](diagrams/ER_diagram.mmd) |
| UML class diagram (physical model) | [`diagrams/UML_class_diagram.png`](diagrams/UML_class_diagram.png) |

## Tables

`Category`, `Product`, `Supplier`, `Employee`, `Purchase`, `PurchaseItem`, `WarehouseStock`, `ShelfStock`, `Member`, `PaymentType`, `Sale`, `SaleItem`, `Delivery`, `CreditPayment`

## How to run

Run the scripts in this order, for example in SQL Server Management Studio (open each file, press F5), or with `sqlcmd`:

| Order | Script | Purpose |
|---|---|---|
| 1 | [`sql/01_create_database.sql`](sql/01_create_database.sql) | Creates the database `EsatMarketDB` (drops an old copy first) |
| 2 | [`sql/02_create_tables.sql`](sql/02_create_tables.sql) | Tables, indexes, triggers, views |
| 3 | [`sql/03_insert_data.sql`](sql/03_insert_data.sql) | Sample data (233 rows) |
| 4 | [`sql/04_verify.sql`](sql/04_verify.sql) | Structure checks, 13 business rule tests, report queries |

```powershell
foreach ($f in '01_create_database','02_create_tables','03_insert_data','04_verify') {
  sqlcmd -S ".\SQLEXPRESS" -E -C -f 65001 -i "sql\$f.sql"
}
```

Script 01 **drops and recreates** `EsatMarketDB`. Do not run it on a database you want to keep.

Tested on SQL Server 2025 Express. All 13 rule tests in `04_verify.sql` pass.
