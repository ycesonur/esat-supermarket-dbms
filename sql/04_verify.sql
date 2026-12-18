/* ============================================================
   Esat Supermarket Database - Script 4: Verification
   Part A: structure   Part B: rule tests   Part C: business queries
   ============================================================ */
SET QUOTED_IDENTIFIER ON;
GO
USE EsatMarketDB;
GO
SET NOCOUNT ON;
GO

PRINT '=== A1. Tables and row counts ===';
SELECT t.name AS TableName, SUM(p.rows) AS [RowCount]
FROM sys.tables t
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
GROUP BY t.name
ORDER BY t.name;
GO

PRINT '=== A2. Foreign keys (child table -> parent table) ===';
SELECT fk.name AS ForeignKey,
       OBJECT_NAME(fk.parent_object_id)     AS ChildTable,
       COL_NAME(fkc.parent_object_id, fkc.parent_column_id)         AS ChildColumn,
       OBJECT_NAME(fk.referenced_object_id) AS ParentTable,
       COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS ParentColumn
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
ORDER BY ChildTable, ForeignKey;
GO

PRINT '=== A3. CHECK constraints ===';
SELECT OBJECT_NAME(parent_object_id) AS TableName, name AS ConstraintName, definition
FROM sys.check_constraints
ORDER BY TableName, ConstraintName;
GO

PRINT '=== A4. Indexes (non-primary-key) ===';
SELECT OBJECT_NAME(i.object_id) AS TableName, i.name AS IndexName,
       i.is_unique AS IsUnique, i.has_filter AS IsFiltered
FROM sys.indexes i
WHERE i.is_primary_key = 0 AND i.type > 0
  AND OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1
ORDER BY TableName, IndexName;
GO

PRINT '=== A5. Referential integrity check (no rows returned = OK) ===';
DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS;
GO

/* ------------------------------------------------------------
   PART B - Rule tests. Every test tries to insert BAD data.
   Expected result: every line says "PASS" (the database refused).
   Each test runs inside a transaction that is rolled back.
   ------------------------------------------------------------ */
PRINT '=== B. Business rule tests ===';
GO

-- B1: credit sale without a member
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO Sale (EmployeeID, MemberID, PaymentTypeID, DueDate) VALUES (2, NULL, 3, '2026-12-31');
    ROLLBACK;
    PRINT 'FAIL B1: credit sale without member was accepted';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B1: credit sale without a member refused';
END CATCH
GO

-- B2: cash sale with a due date
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO Sale (EmployeeID, MemberID, PaymentTypeID, DueDate) VALUES (2, 1, 1, '2026-12-31');
    ROLLBACK;
    PRINT 'FAIL B2';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B2: due date on a non-credit sale refused';
END CATCH
GO

-- B3: a courier tries to make a sale (trigger)
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO Sale (EmployeeID, MemberID, PaymentTypeID) VALUES (5, NULL, 1);
    ROLLBACK;
    PRINT 'FAIL B3';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B3: courier cannot make a sale -> ' + ERROR_MESSAGE();
END CATCH
GO

-- B4: a cashier is assigned to a delivery (trigger)
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO Delivery (SaleID, EmployeeID, Address, Status) VALUES (1, 2, N'Test address', 'Pending');
    ROLLBACK;
    PRINT 'FAIL B4';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B4: only a courier can deliver -> ' + ERROR_MESSAGE();
END CATCH
GO

-- B5: negative warehouse stock
BEGIN TRY
    BEGIN TRAN;
    UPDATE WarehouseStock SET Quantity = -5 WHERE ProductID = 1;
    ROLLBACK;
    PRINT 'FAIL B5';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B5: negative stock refused';
END CATCH
GO

-- B6: duplicate barcode
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO Product (Barcode, ProductName, Unit, SalePrice, VatRate, MinStock, CategoryID)
    VALUES ('8690001000011', N'Fake Milk', 'piece', 10, 10, 1, 1);
    ROLLBACK;
    PRINT 'FAIL B6';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B6: duplicate barcode refused';
END CATCH
GO

-- B7: two products without a barcode are allowed (filtered unique index)
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO Product (Barcode, ProductName, Unit, SalePrice, VatRate, MinStock, CategoryID)
    VALUES (NULL, N'Test A', 'kg', 10, 1, 1, 3), (NULL, N'Test B', 'kg', 10, 1, 1, 3);
    ROLLBACK;
    PRINT 'PASS B7: several products without barcode are allowed';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'FAIL B7';
END CATCH
GO

-- B8: foreign key - sale item for a product that does not exist
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO SaleItem (SaleID, ProductID, Quantity, UnitPrice) VALUES (1, 999, 1, 10);
    ROLLBACK;
    PRINT 'FAIL B8';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B8: non-existing product refused (foreign key)';
END CATCH
GO

-- B9: the same product twice on one receipt (composite primary key)
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO SaleItem (SaleID, ProductID, Quantity, UnitPrice) VALUES (1, 1, 1, 32.50);
    ROLLBACK;
    PRINT 'FAIL B9';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B9: duplicate product on one receipt refused (composite PK)';
END CATCH
GO

-- B10: deleting a product that has been sold
BEGIN TRY
    BEGIN TRAN;
    DELETE FROM Product WHERE ProductID = 1;
    ROLLBACK;
    PRINT 'FAIL B10';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B10: deleting a sold product refused (foreign key)';
END CATCH
GO

-- B11: delivered order without delivery time
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO Delivery (SaleID, EmployeeID, Address, Status, DeliveredAt)
    VALUES (1, 5, N'Test address', 'Delivered', NULL);
    ROLLBACK;
    PRINT 'FAIL B11';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B11: delivered status without time refused';
END CATCH
GO

-- B12: two deliveries for the same sale
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO Delivery (SaleID, EmployeeID, Address, Status) VALUES (10, 5, N'Test address', 'Pending');
    ROLLBACK;
    PRINT 'FAIL B12';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B12: second delivery for the same sale refused (UNIQUE)';
END CATCH
GO

-- B13: membership ends before it starts
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO Member (FirstName, LastName, Phone, MonthlyFee, MembershipStart, MembershipEnd)
    VALUES (N'Test', N'User', '05999999999', 100, '2026-12-01', '2026-01-01');
    ROLLBACK;
    PRINT 'FAIL B13';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'PASS B13: membership end before start refused';
END CATCH
GO

/* ------------------------------------------------------------
   PART C - Queries that answer the questions in the requirements
   ------------------------------------------------------------ */
PRINT '=== C1. What was sold on receipt 3? ===';
SELECT p.ProductName, si.Quantity, si.UnitPrice, si.Quantity * si.UnitPrice AS LineTotal
FROM SaleItem si JOIN Product p ON p.ProductID = si.ProductID
WHERE si.SaleID = 3;
GO

PRINT '=== C2. Best-selling products (by quantity) ===';
SELECT TOP 5 p.ProductName, SUM(si.Quantity) AS TotalSold
FROM SaleItem si JOIN Product p ON p.ProductID = si.ProductID
GROUP BY p.ProductName
ORDER BY TotalSold DESC;
GO

PRINT '=== C3. Products below minimum stock (re-order list) ===';
SELECT * FROM vw_LowStock;
GO

PRINT '=== C4. Purchases: who supplied what and when ===';
SELECT pu.PurchaseID, pu.PurchaseDate, s.CompanyName, COUNT(*) AS ProductCount,
       SUM(pi.Quantity * pi.UnitCost) AS PurchaseTotal
FROM Purchase pu
JOIN Supplier s      ON s.SupplierID  = pu.SupplierID
JOIN PurchaseItem pi ON pi.PurchaseID = pu.PurchaseID
GROUP BY pu.PurchaseID, pu.PurchaseDate, s.CompanyName
ORDER BY pu.PurchaseID;
GO

PRINT '=== C5. Daily revenue by payment type ===';
SELECT CAST(v.SaleDate AS DATE) AS SaleDay, pt.TypeName, SUM(v.TotalAmount) AS Revenue
FROM vw_SaleTotal v JOIN PaymentType pt ON pt.PaymentTypeID = v.PaymentTypeID
GROUP BY CAST(v.SaleDate AS DATE), pt.TypeName
ORDER BY SaleDay, pt.TypeName;
GO

PRINT '=== C6. Sales per employee ===';
SELECT e.FirstName + N' ' + e.LastName AS Employee, e.Role,
       COUNT(*) AS Receipts, SUM(v.TotalAmount) AS Revenue
FROM vw_SaleTotal v JOIN Employee e ON e.EmployeeID = v.EmployeeID
GROUP BY e.FirstName, e.LastName, e.Role
ORDER BY Revenue DESC;
GO

PRINT '=== C7. Member credit debt ===';
SELECT * FROM vw_MemberDebt WHERE TotalCredit > 0 ORDER BY Balance DESC;
GO

PRINT '=== C8. Deliveries per courier ===';
SELECT e.FirstName + N' ' + e.LastName AS Courier, d.Status, COUNT(*) AS DeliveryCount
FROM Delivery d JOIN Employee e ON e.EmployeeID = d.EmployeeID
GROUP BY e.FirstName, e.LastName, d.Status;
GO

PRINT '=== C9. Market basket: products bought together (the "diaper and beer" question) ===';
SELECT TOP 5 p1.ProductName AS ProductA, p2.ProductName AS ProductB, COUNT(*) AS TimesTogether
FROM SaleItem a
JOIN SaleItem b  ON a.SaleID = b.SaleID AND a.ProductID < b.ProductID
JOIN Product p1  ON p1.ProductID = a.ProductID
JOIN Product p2  ON p2.ProductID = b.ProductID
GROUP BY p1.ProductName, p2.ProductName
ORDER BY TimesTogether DESC, p1.ProductName;
GO
