/* ============================================================
   Esat Supermarket Database - Script 2: Tables, indexes,
   triggers and views
   ============================================================ */
SET QUOTED_IDENTIFIER ON;
GO
USE EsatMarketDB;
GO

/* ---------- 1. Category ---------- */
CREATE TABLE Category (
    CategoryID   INT IDENTITY(1,1) NOT NULL,
    CategoryName NVARCHAR(50)      NOT NULL,
    CONSTRAINT PK_Category      PRIMARY KEY (CategoryID),
    CONSTRAINT UQ_Category_Name UNIQUE (CategoryName)
);
GO

/* ---------- 2. Supplier ---------- */
CREATE TABLE Supplier (
    SupplierID  INT IDENTITY(1,1) NOT NULL,
    CompanyName NVARCHAR(100)     NOT NULL,
    Phone       VARCHAR(15)       NOT NULL,
    Address     NVARCHAR(200)     NULL,
    CONSTRAINT PK_Supplier      PRIMARY KEY (SupplierID),
    CONSTRAINT UQ_Supplier_Name UNIQUE (CompanyName)
);
GO

/* ---------- 3. Employee ---------- */
CREATE TABLE Employee (
    EmployeeID INT IDENTITY(1,1) NOT NULL,
    FirstName  NVARCHAR(50)      NOT NULL,
    LastName   NVARCHAR(50)      NOT NULL,
    Role       VARCHAR(20)       NOT NULL,
    Phone      VARCHAR(15)       NOT NULL,
    HireDate   DATE              NOT NULL,
    IsActive   BIT               NOT NULL CONSTRAINT DF_Employee_IsActive DEFAULT (1),
    CONSTRAINT PK_Employee       PRIMARY KEY (EmployeeID),
    CONSTRAINT UQ_Employee_Phone UNIQUE (Phone),
    -- Business rule: only these five jobs exist in the shop.
    CONSTRAINT CK_Employee_Role  CHECK (Role IN ('Manager','Cashier','Greengrocer','Courier','StockClerk'))
);
GO

/* ---------- 4. Member (loyalty card / subscription) ---------- */
CREATE TABLE Member (
    MemberID        INT IDENTITY(1,1) NOT NULL,
    FirstName       NVARCHAR(50)      NOT NULL,
    LastName        NVARCHAR(50)      NOT NULL,
    Phone           VARCHAR(15)       NOT NULL,
    Address         NVARCHAR(200)     NULL,
    MonthlyFee      DECIMAL(10,2)     NOT NULL,
    MembershipStart DATE              NOT NULL,
    MembershipEnd   DATE              NOT NULL,
    CONSTRAINT PK_Member        PRIMARY KEY (MemberID),
    CONSTRAINT UQ_Member_Phone  UNIQUE (Phone),
    CONSTRAINT CK_Member_Fee    CHECK (MonthlyFee >= 0),
    CONSTRAINT CK_Member_Dates  CHECK (MembershipEnd > MembershipStart)
);
GO

/* ---------- 5. PaymentType ---------- */
CREATE TABLE PaymentType (
    PaymentTypeID INT IDENTITY(1,1) NOT NULL,
    TypeName      NVARCHAR(30)      NOT NULL,
    CONSTRAINT PK_PaymentType      PRIMARY KEY (PaymentTypeID),
    CONSTRAINT UQ_PaymentType_Name UNIQUE (TypeName)
);
GO

/* ---------- 6. Product ---------- */
CREATE TABLE Product (
    ProductID   INT IDENTITY(1,1) NOT NULL,
    Barcode     VARCHAR(13)       NULL,            -- fresh produce has no barcode
    ProductName NVARCHAR(100)     NOT NULL,
    Unit        VARCHAR(10)       NOT NULL,
    SalePrice   DECIMAL(10,2)     NOT NULL,
    VatRate     TINYINT           NOT NULL,
    MinStock    INT               NOT NULL CONSTRAINT DF_Product_MinStock DEFAULT (0),
    CategoryID  INT               NOT NULL,
    CONSTRAINT PK_Product          PRIMARY KEY (ProductID),
    CONSTRAINT FK_Product_Category FOREIGN KEY (CategoryID) REFERENCES Category(CategoryID),
    CONSTRAINT CK_Product_Unit     CHECK (Unit IN ('piece','kg')),
    CONSTRAINT CK_Product_Price    CHECK (SalePrice > 0),
    CONSTRAINT CK_Product_Vat      CHECK (VatRate IN (1,10,20)),
    CONSTRAINT CK_Product_MinStock CHECK (MinStock >= 0),
    CONSTRAINT CK_Product_Barcode  CHECK (Barcode IS NULL OR LEN(Barcode) = 13)
);
GO

/* ---------- 7. Purchase (goods received from a supplier) ---------- */
CREATE TABLE Purchase (
    PurchaseID   INT IDENTITY(1,1) NOT NULL,
    PurchaseDate DATE              NOT NULL CONSTRAINT DF_Purchase_Date DEFAULT (CAST(SYSDATETIME() AS DATE)),
    SupplierID   INT               NOT NULL,
    EmployeeID   INT               NOT NULL,       -- who received the goods
    CONSTRAINT PK_Purchase          PRIMARY KEY (PurchaseID),
    CONSTRAINT FK_Purchase_Supplier FOREIGN KEY (SupplierID) REFERENCES Supplier(SupplierID),
    CONSTRAINT FK_Purchase_Employee FOREIGN KEY (EmployeeID) REFERENCES Employee(EmployeeID)
);
GO

/* ---------- 8. PurchaseItem (N:M between Purchase and Product) ---------- */
CREATE TABLE PurchaseItem (
    PurchaseID INT           NOT NULL,
    ProductID  INT           NOT NULL,
    Quantity   DECIMAL(10,2) NOT NULL,
    UnitCost   DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_PurchaseItem          PRIMARY KEY (PurchaseID, ProductID),
    CONSTRAINT FK_PurchaseItem_Purchase FOREIGN KEY (PurchaseID) REFERENCES Purchase(PurchaseID) ON DELETE CASCADE,
    CONSTRAINT FK_PurchaseItem_Product  FOREIGN KEY (ProductID)  REFERENCES Product(ProductID),
    CONSTRAINT CK_PurchaseItem_Qty      CHECK (Quantity > 0),
    CONSTRAINT CK_PurchaseItem_Cost     CHECK (UnitCost > 0)
);
GO

/* ---------- 9. WarehouseStock (1:1 with Product) ---------- */
CREATE TABLE WarehouseStock (
    ProductID   INT           NOT NULL,
    Quantity    DECIMAL(10,2) NOT NULL,
    LastUpdated DATE          NOT NULL CONSTRAINT DF_WStock_Updated DEFAULT (CAST(SYSDATETIME() AS DATE)),
    CONSTRAINT PK_WarehouseStock         PRIMARY KEY (ProductID),
    CONSTRAINT FK_WarehouseStock_Product FOREIGN KEY (ProductID) REFERENCES Product(ProductID),
    CONSTRAINT CK_WarehouseStock_Qty     CHECK (Quantity >= 0)
);
GO

/* ---------- 10. ShelfStock (a product can be on several shelves) ---------- */
CREATE TABLE ShelfStock (
    ProductID INT           NOT NULL,
    ShelfCode VARCHAR(10)   NOT NULL,
    Quantity  DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_ShelfStock         PRIMARY KEY (ProductID, ShelfCode),
    CONSTRAINT FK_ShelfStock_Product FOREIGN KEY (ProductID) REFERENCES Product(ProductID),
    CONSTRAINT CK_ShelfStock_Qty     CHECK (Quantity >= 0)
);
GO

/* ---------- 11. Sale (the receipt) ---------- */
CREATE TABLE Sale (
    SaleID        INT IDENTITY(1,1) NOT NULL,
    SaleDate      DATETIME2(0)      NOT NULL CONSTRAINT DF_Sale_Date DEFAULT (SYSDATETIME()),
    EmployeeID    INT               NOT NULL,       -- cashier
    MemberID      INT               NULL,           -- NULL = walk-in customer
    PaymentTypeID INT               NOT NULL,
    DueDate       DATE              NULL,           -- only for credit sales
    CONSTRAINT PK_Sale             PRIMARY KEY (SaleID),
    CONSTRAINT FK_Sale_Employee    FOREIGN KEY (EmployeeID)    REFERENCES Employee(EmployeeID),
    CONSTRAINT FK_Sale_Member      FOREIGN KEY (MemberID)      REFERENCES Member(MemberID),
    CONSTRAINT FK_Sale_PaymentType FOREIGN KEY (PaymentTypeID) REFERENCES PaymentType(PaymentTypeID),
    -- Business rule: credit (PaymentTypeID = 3) needs a member AND a due date;
    -- every other payment type must have no due date.
    CONSTRAINT CK_Sale_Credit CHECK (
        (PaymentTypeID = 3 AND MemberID IS NOT NULL AND DueDate IS NOT NULL)
     OR (PaymentTypeID <> 3 AND DueDate IS NULL)
    )
);
GO

/* ---------- 12. SaleItem (N:M between Sale and Product) ---------- */
CREATE TABLE SaleItem (
    SaleID    INT           NOT NULL,
    ProductID INT           NOT NULL,
    Quantity  DECIMAL(10,2) NOT NULL,
    UnitPrice DECIMAL(10,2) NOT NULL,   -- price at the moment of sale (history)
    CONSTRAINT PK_SaleItem         PRIMARY KEY (SaleID, ProductID),
    CONSTRAINT FK_SaleItem_Sale    FOREIGN KEY (SaleID)    REFERENCES Sale(SaleID) ON DELETE CASCADE,
    CONSTRAINT FK_SaleItem_Product FOREIGN KEY (ProductID) REFERENCES Product(ProductID),
    CONSTRAINT CK_SaleItem_Qty     CHECK (Quantity > 0),
    CONSTRAINT CK_SaleItem_Price   CHECK (UnitPrice > 0)
);
GO

/* ---------- 13. Delivery (home delivery by the courier) ---------- */
CREATE TABLE Delivery (
    DeliveryID  INT IDENTITY(1,1) NOT NULL,
    SaleID      INT               NOT NULL,
    EmployeeID  INT               NOT NULL,       -- courier
    Address     NVARCHAR(200)     NOT NULL,
    Status      VARCHAR(15)       NOT NULL CONSTRAINT DF_Delivery_Status DEFAULT ('Pending'),
    DeliveredAt DATETIME2(0)      NULL,
    CONSTRAINT PK_Delivery          PRIMARY KEY (DeliveryID),
    CONSTRAINT UQ_Delivery_Sale     UNIQUE (SaleID),            -- one delivery per sale
    CONSTRAINT FK_Delivery_Sale     FOREIGN KEY (SaleID)     REFERENCES Sale(SaleID),
    CONSTRAINT FK_Delivery_Employee FOREIGN KEY (EmployeeID) REFERENCES Employee(EmployeeID),
    CONSTRAINT CK_Delivery_Status   CHECK (Status IN ('Pending','OnTheWay','Delivered','Cancelled')),
    -- Business rule: a delivered order must have a delivery time.
    CONSTRAINT CK_Delivery_Time     CHECK ((Status = 'Delivered' AND DeliveredAt IS NOT NULL)
                                        OR (Status <> 'Delivered' AND DeliveredAt IS NULL))
);
GO

/* ---------- 14. CreditPayment (member pays back credit debt) ---------- */
CREATE TABLE CreditPayment (
    CreditPaymentID INT IDENTITY(1,1) NOT NULL,
    MemberID        INT               NOT NULL,
    PaymentDate     DATE              NOT NULL CONSTRAINT DF_CreditPayment_Date DEFAULT (CAST(SYSDATETIME() AS DATE)),
    Amount          DECIMAL(10,2)     NOT NULL,
    Note            NVARCHAR(100)     NULL,
    CONSTRAINT PK_CreditPayment        PRIMARY KEY (CreditPaymentID),
    CONSTRAINT FK_CreditPayment_Member FOREIGN KEY (MemberID) REFERENCES Member(MemberID),
    CONSTRAINT CK_CreditPayment_Amount CHECK (Amount > 0)
);
GO

/* ============================================================
   INDEXES (primary keys and UNIQUE constraints already have one)
   Rule of thumb: index the foreign keys and the columns we
   search or filter by often.
   ============================================================ */
-- Barcode must be unique, but many products may have NO barcode.
-- A filtered unique index ignores the NULL rows.
CREATE UNIQUE INDEX UX_Product_Barcode ON Product(Barcode) WHERE Barcode IS NOT NULL;
CREATE INDEX IX_Product_Category     ON Product(CategoryID);
CREATE INDEX IX_Product_Name         ON Product(ProductName);
CREATE INDEX IX_Purchase_Supplier    ON Purchase(SupplierID);
CREATE INDEX IX_Purchase_Date        ON Purchase(PurchaseDate);
CREATE INDEX IX_PurchaseItem_Product ON PurchaseItem(ProductID);
CREATE INDEX IX_Sale_Date            ON Sale(SaleDate);
CREATE INDEX IX_Sale_Employee        ON Sale(EmployeeID);
CREATE INDEX IX_Sale_Member          ON Sale(MemberID);
CREATE INDEX IX_SaleItem_Product     ON SaleItem(ProductID);
CREATE INDEX IX_Delivery_Employee    ON Delivery(EmployeeID);
CREATE INDEX IX_CreditPayment_Member ON CreditPayment(MemberID);
GO

/* ============================================================
   TRIGGERS - business rules that a CHECK cannot express because
   they need to look at ANOTHER table.
   ============================================================ */

-- Only a Cashier, Greengrocer or Manager may complete a sale.
CREATE TRIGGER trg_Sale_EmployeeRole ON Sale
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Employee e ON e.EmployeeID = i.EmployeeID
               WHERE e.Role NOT IN ('Cashier','Greengrocer','Manager'))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50001, 'Business rule violated: only a Cashier, Greengrocer or Manager can make a sale.', 1;
    END
END
GO

-- Only a Courier may be assigned to a delivery.
CREATE TRIGGER trg_Delivery_Courier ON Delivery
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Employee e ON e.EmployeeID = i.EmployeeID
               WHERE e.Role <> 'Courier')
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50002, 'Business rule violated: only a Courier can be assigned to a delivery.', 1;
    END
END
GO

-- Only a StockClerk or Manager may receive goods from a supplier.
CREATE TRIGGER trg_Purchase_Receiver ON Purchase
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Employee e ON e.EmployeeID = i.EmployeeID
               WHERE e.Role NOT IN ('StockClerk','Manager'))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50003, 'Business rule violated: only a StockClerk or Manager can receive goods.', 1;
    END
END
GO

/* ============================================================
   VIEWS - saved queries for values we deliberately do NOT store
   (totals and debts are calculated, which keeps the tables in 3NF)
   ============================================================ */

-- Total amount of every receipt.
CREATE VIEW vw_SaleTotal AS
SELECT s.SaleID,
       s.SaleDate,
       s.EmployeeID,
       s.MemberID,
       s.PaymentTypeID,
       SUM(si.Quantity * si.UnitPrice) AS TotalAmount
FROM Sale s
JOIN SaleItem si ON si.SaleID = s.SaleID
GROUP BY s.SaleID, s.SaleDate, s.EmployeeID, s.MemberID, s.PaymentTypeID;
GO

-- Credit debt of every member = credit sales - payments made.
CREATE VIEW vw_MemberDebt AS
SELECT m.MemberID,
       m.FirstName + N' ' + m.LastName              AS MemberName,
       ISNULL(c.TotalCredit, 0)                      AS TotalCredit,
       ISNULL(p.TotalPaid, 0)                        AS TotalPaid,
       ISNULL(c.TotalCredit, 0) - ISNULL(p.TotalPaid, 0) AS Balance
FROM Member m
LEFT JOIN (SELECT MemberID, SUM(TotalAmount) AS TotalCredit
           FROM vw_SaleTotal
           WHERE PaymentTypeID = 3
           GROUP BY MemberID) c ON c.MemberID = m.MemberID
LEFT JOIN (SELECT MemberID, SUM(Amount) AS TotalPaid
           FROM CreditPayment
           GROUP BY MemberID) p ON p.MemberID = m.MemberID;
GO

-- Products whose warehouse stock is below the minimum level (re-order list).
CREATE VIEW vw_LowStock AS
SELECT p.ProductID,
       p.ProductName,
       p.MinStock,
       w.Quantity AS WarehouseQty
FROM Product p
JOIN WarehouseStock w ON w.ProductID = p.ProductID
WHERE w.Quantity < p.MinStock;
GO

PRINT 'All tables, indexes, triggers and views created.';
GO
