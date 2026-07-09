/* ============================================================
   SERVER2 (sql2, localhost:14332) — MẢNH TANDINH
   Giống server1, chỉ khác vị từ phân mảnh MACN = 'TANDINH'
   ============================================================ */
IF DB_ID(N'NGANHANG') IS NULL CREATE DATABASE NGANHANG;
GO
USE NGANHANG;
GO

CREATE TABLE dbo.ChiNhanh (
    MACN    nchar(10)     NOT NULL CONSTRAINT PK_ChiNhanh PRIMARY KEY,
    TENCN   nvarchar(100) NOT NULL CONSTRAINT UK_ChiNhanh UNIQUE,
    DIACHI  nvarchar(100) NULL,
    SoDT    nvarchar(15)  NULL
);
GO

CREATE TABLE dbo.KhachHang (
    CMND    nchar(10)     NOT NULL CONSTRAINT PK_KhachHang PRIMARY KEY,
    HO      nvarchar(50)  NOT NULL,
    TEN     nvarchar(10)  NOT NULL,
    DIACHI  nvarchar(100) NOT NULL,
    NGAYCAP date          NOT NULL,
    SODT    nvarchar(15)  NULL,
    PHAI    nvarchar(3)   NULL CONSTRAINT CK_KH_PHAI CHECK (PHAI IN (N'Nam', N'Nữ')),
    MACN    nchar(10)     NOT NULL
        CONSTRAINT FK_KhachHang_ChiNhanh REFERENCES dbo.ChiNhanh(MACN),
    CONSTRAINT CK_KH_Manh CHECK (MACN = N'TANDINH')
);
GO

CREATE TABLE dbo.NhanVien (
    MANV         nchar(10)     NOT NULL CONSTRAINT PK_NhanVien PRIMARY KEY,
    HO           nvarchar(50)  NOT NULL,
    TEN          nvarchar(10)  NOT NULL,
    DIACHI       nvarchar(100) NOT NULL,
    CMND         nchar(10)     NOT NULL CONSTRAINT UK_NhanVien_CMND UNIQUE,
    PHAI         nvarchar(3)   NOT NULL CONSTRAINT DF_NV_PHAI DEFAULT (N'Nam')
                               CONSTRAINT CK_NV_PHAI CHECK (PHAI IN (N'Nam', N'Nữ')),
    SODT         nvarchar(15)  NULL,
    MACN         nchar(10)     NOT NULL
        CONSTRAINT FK_NhanVien_ChiNhanh REFERENCES dbo.ChiNhanh(MACN),
    TrangThaiXoa int           NOT NULL CONSTRAINT DF_NV_TTX DEFAULT (0),
    CONSTRAINT CK_NV_Manh CHECK (MACN = N'TANDINH')
);
GO

CREATE TABLE dbo.TaiKhoan (
    SOTK     nchar(9)  NOT NULL CONSTRAINT PK_TaiKhoan PRIMARY KEY,
    CMND     nchar(10) NOT NULL,
    SODU     money     NOT NULL CONSTRAINT DF_TK_SODU DEFAULT (0)
                       CONSTRAINT CK_TK_SODU CHECK (SODU >= 0),
    MACN     nchar(10) NOT NULL
        CONSTRAINT FK_TaiKhoan_ChiNhanh REFERENCES dbo.ChiNhanh(MACN),
    NGAYMOTK datetime  NOT NULL CONSTRAINT DF_TK_NGAYMOTK DEFAULT (GETDATE()),
    CONSTRAINT CK_TK_Manh CHECK (MACN = N'TANDINH')
);
GO

/* IDENTITY(2,2): MAGD chẵn tại SERVER2 (SERVER1 lẻ)
   -> khóa duy nhất toàn cục khi hợp 2 mảnh */
CREATE TABLE dbo.GD_GOIRUT (
    MAGD   int       IDENTITY(2,2) NOT NULL CONSTRAINT PK_GD_GOIRUT PRIMARY KEY,
    SOTK   nchar(9)  NOT NULL
        CONSTRAINT FK_GDGR_TaiKhoan REFERENCES dbo.TaiKhoan(SOTK),
    LOAIGD nchar(2)  NOT NULL CONSTRAINT CK_GDGR_LOAIGD CHECK (LOAIGD IN ('GT','RT')),
    NGAYGD datetime  NOT NULL CONSTRAINT DF_GDGR_NGAYGD DEFAULT (GETDATE()),
    SOTIEN money     NOT NULL CONSTRAINT DF_GDGR_SOTIEN DEFAULT (100000)
                     CONSTRAINT CK_GDGR_SOTIEN CHECK (SOTIEN >= 100000),
    MANV   nchar(10) NOT NULL
        CONSTRAINT FK_GDGR_NhanVien REFERENCES dbo.NhanVien(MANV)
);
GO

CREATE TABLE dbo.GD_CHUYENTIEN (
    MAGD        int       IDENTITY(2,2) NOT NULL CONSTRAINT PK_GD_CHUYENTIEN PRIMARY KEY,
    SOTK_CHUYEN nchar(9)  NOT NULL
        CONSTRAINT FK_GDCT_TaiKhoan REFERENCES dbo.TaiKhoan(SOTK),
    NGAYGD      datetime  NOT NULL CONSTRAINT DF_GDCT_NGAYGD DEFAULT (GETDATE()),
    SOTIEN      money     NOT NULL CONSTRAINT CK_GDCT_SOTIEN CHECK (SOTIEN > 0),
    SOTK_NHAN   nchar(9)  NOT NULL,
    MANV        nchar(10) NOT NULL
        CONSTRAINT FK_GDCT_NhanVien REFERENCES dbo.NhanVien(MANV),
    CONSTRAINT CK_GDCT_KhacTK CHECK (SOTK_CHUYEN <> SOTK_NHAN)
);
GO

/* ---------- Dữ liệu mẫu ---------- */
INSERT dbo.ChiNhanh (MACN, TENCN, DIACHI, SoDT) VALUES
 (N'BENTHANH', N'Chi nhánh Bến Thành', N'211 Lê Lợi, Quận 1, TPHCM', N'0283822111'),
 (N'TANDINH',  N'Chi nhánh Tân Định',  N'234 Hai Bà Trưng, Quận 1, TPHCM', N'0283822222');

INSERT dbo.NhanVien (MANV, HO, TEN, DIACHI, CMND, PHAI, SODT, MACN) VALUES
 (N'NV02', N'Lê Văn',     N'Anh',  N'Quận Phú Nhuận, TPHCM', N'1234567890', N'Nam', N'0922222222', N'TANDINH'),
 (N'NV04', N'Nguyễn Thị', N'Lan',  N'Quận Bình Thạnh, TPHCM', N'1234567891', N'Nữ', N'0944444444', N'TANDINH');

INSERT dbo.KhachHang (CMND, HO, TEN, DIACHI, NGAYCAP, SODT, PHAI, MACN) VALUES
 (N'0252222221', N'Phạm Thị',  N'Dung',  N'10 Hai Bà Trưng, Q1', '2021-07-19', N'0905555555', N'Nữ',  N'TANDINH'),
 (N'0252222222', N'Hoàng Văn', N'Em',    N'25 Trần Quang Khải',  '2017-03-08', N'0906666666', N'Nam', N'TANDINH'),
 (N'0252222223', N'Võ Thị',    N'Giang', N'99 Đinh Tiên Hoàng',  '2022-09-25', NULL,          N'Nữ',  N'TANDINH');

/* TK0000005: khách hàng BENTHANH (0251111111) mở TK tại TANDINH */
INSERT dbo.TaiKhoan (SOTK, CMND, SODU, MACN, NGAYMOTK) VALUES
 (N'TK0000004', N'0252222221', 1500000, N'TANDINH', '2026-01-15'),
 (N'TK0000005', N'0251111111', 2000000, N'TANDINH', '2026-02-20'),
 (N'TK0000006', N'0252222222',  800000, N'TANDINH', '2026-03-10');

SET IDENTITY_INSERT dbo.GD_GOIRUT ON;
INSERT dbo.GD_GOIRUT (MAGD, SOTK, LOAIGD, NGAYGD, SOTIEN, MANV) VALUES
 (2, N'TK0000004', 'GT', '2026-01-15', 1000000, N'NV02'),
 (4, N'TK0000005', 'GT', '2026-02-20', 2000000, N'NV02'),
 (6, N'TK0000006', 'GT', '2026-03-10', 1000000, N'NV04'),
 (8, N'TK0000006', 'RT', '2026-03-20',  200000, N'NV04');
SET IDENTITY_INSERT dbo.GD_GOIRUT OFF;

IF OBJECT_ID(N'dbo.THAMSO', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.THAMSO (
        MACN_LOCAL    nchar(10) NOT NULL CONSTRAINT PK_THAMSO PRIMARY KEY,
        REMOTE_SERVER sysname   NOT NULL
    );
END
ELSE
BEGIN
    DELETE dbo.THAMSO;
END

INSERT dbo.THAMSO (MACN_LOCAL, REMOTE_SERVER) VALUES (N'TANDINH', N'SV_BENTHANH');
/* Lưu ý: TK0000004 có SODU 1.500.000 = 1.000.000 (GT) + 500.000
   (nhận chuyển từ TK0000001, bản ghi GD_CHUYENTIEN nằm ở SERVER1). */
GO
