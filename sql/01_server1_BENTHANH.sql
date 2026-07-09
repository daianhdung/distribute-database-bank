/* ============================================================
   SERVER1 (sql1, localhost:14331) — MẢNH BENTHANH
   CSDL NGANHANG: schema gốc + các sửa đổi theo đề
   (NGAYMOTK, CHECK SODU>=0, CHECK PHAI, UNIQUE CMND NV,
    CHECK vị từ phân mảnh MACN = 'BENTHANH')
   ============================================================ */
IF DB_ID(N'NGANHANG') IS NULL CREATE DATABASE NGANHANG;
GO
USE NGANHANG;
GO

/* ---------- ChiNhanh: nhân bản toàn phần ---------- */
CREATE TABLE dbo.ChiNhanh (
    MACN    nchar(10)     NOT NULL CONSTRAINT PK_ChiNhanh PRIMARY KEY,
    TENCN   nvarchar(100) NOT NULL CONSTRAINT UK_ChiNhanh UNIQUE,
    DIACHI  nvarchar(100) NULL,
    SoDT    nvarchar(15)  NULL
);
GO

/* ---------- KhachHang: mảnh sigma(MACN='BENTHANH') ---------- */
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
    CONSTRAINT CK_KH_Manh CHECK (MACN = N'BENTHANH')   -- vị từ phân mảnh
);
GO

/* ---------- NhanVien: mảnh sigma(MACN='BENTHANH') ---------- */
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
    CONSTRAINT CK_NV_Manh CHECK (MACN = N'BENTHANH')
);
GO

/* ---------- TaiKhoan: mảnh sigma(MACN='BENTHANH') ----------
   KHÔNG có FK cứng CMND -> KhachHang: chủ TK có thể đăng ký ở
   chi nhánh khác (mảnh khác). Kiểm tra bằng trigger bên dưới. */
CREATE TABLE dbo.TaiKhoan (
    SOTK     nchar(9)  NOT NULL CONSTRAINT PK_TaiKhoan PRIMARY KEY,
    CMND     nchar(10) NOT NULL,
    SODU     money     NOT NULL CONSTRAINT DF_TK_SODU DEFAULT (0)
                       CONSTRAINT CK_TK_SODU CHECK (SODU >= 0),
    MACN     nchar(10) NOT NULL
        CONSTRAINT FK_TaiKhoan_ChiNhanh REFERENCES dbo.ChiNhanh(MACN),
    NGAYMOTK datetime  NOT NULL CONSTRAINT DF_TK_NGAYMOTK DEFAULT (GETDATE()),
    CONSTRAINT CK_TK_Manh CHECK (MACN = N'BENTHANH')
);
GO

/* ---------- GD_GOIRUT: dẫn xuất theo TaiKhoan (semi-join SOTK) ---------- */
/* IDENTITY(1,2): MAGD lẻ tại SERVER1, chẵn tại SERVER2
   -> khóa duy nhất toàn cục khi hợp 2 mảnh */
CREATE TABLE dbo.GD_GOIRUT (
    MAGD   int       IDENTITY(1,2) NOT NULL CONSTRAINT PK_GD_GOIRUT PRIMARY KEY,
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

/* ---------- GD_CHUYENTIEN: dẫn xuất theo TK CHUYỂN ----------
   SOTK_NHAN có thể ở server khác -> không FK cứng, trigger kiểm tra. */
CREATE TABLE dbo.GD_CHUYENTIEN (
    MAGD        int       IDENTITY(1,2) NOT NULL CONSTRAINT PK_GD_CHUYENTIEN PRIMARY KEY,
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
 (N'NV01', N'Trần Minh', N'Nguyên', N'Quận 1, TPHCM',  N'0123456789', N'Nam', N'0911111111', N'BENTHANH'),
 (N'NV03', N'Phạm Thị',  N'Hoa',    N'Quận 3, TPHCM',  N'0123456790', N'Nữ',  N'0933333333', N'BENTHANH');

INSERT dbo.KhachHang (CMND, HO, TEN, DIACHI, NGAYCAP, SODT, PHAI, MACN) VALUES
 (N'0251111111', N'Nguyễn Văn', N'An',    N'12 Lê Lợi, Q1',      '2019-05-10', N'0901111111', N'Nam', N'BENTHANH'),
 (N'0251111112', N'Trần Thị',   N'Bình',  N'45 Nguyễn Huệ, Q1',  '2020-02-14', N'0902222222', N'Nữ',  N'BENTHANH'),
 (N'0251111113', N'Lê Văn',     N'Cường', N'78 Pasteur, Q3',     '2018-11-30', NULL,          N'Nam', N'BENTHANH');

/* TK0000002: khách hàng TANDINH (0252222221) mở TK tại BENTHANH
   -> minh họa "1 KH mở nhiều TK ở các chi nhánh" */
INSERT dbo.TaiKhoan (SOTK, CMND, SODU, MACN, NGAYMOTK) VALUES
 (N'TK0000001', N'0251111111', 5500000, N'BENTHANH', '2026-01-05'),
 (N'TK0000002', N'0252222221', 3000000, N'BENTHANH', '2026-02-10'),
 (N'TK0000003', N'0251111112', 1000000, N'BENTHANH', '2026-03-01');

SET IDENTITY_INSERT dbo.GD_GOIRUT ON;
INSERT dbo.GD_GOIRUT (MAGD, SOTK, LOAIGD, NGAYGD, SOTIEN, MANV) VALUES
 (1, N'TK0000001', 'GT', '2026-01-05', 5000000, N'NV01'),
 (3, N'TK0000001', 'GT', '2026-02-01', 2000000, N'NV01'),
 (5, N'TK0000001', 'RT', '2026-02-20', 1000000, N'NV03'),
 (7, N'TK0000002', 'GT', '2026-02-10', 3000000, N'NV01'),
 (9, N'TK0000003', 'GT', '2026-03-01', 1000000, N'NV03');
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

INSERT dbo.THAMSO (MACN_LOCAL, REMOTE_SERVER) VALUES (N'BENTHANH', N'SV_TANDINH');

/* Chuyển 500k: TK0000001 (BENTHANH) -> TK0000004 (TANDINH, server2) */
SET IDENTITY_INSERT dbo.GD_CHUYENTIEN ON;
INSERT dbo.GD_CHUYENTIEN (MAGD, SOTK_CHUYEN, NGAYGD, SOTIEN, SOTK_NHAN, MANV) VALUES
 (1, N'TK0000001', '2026-03-05', 500000, N'TK0000004', N'NV01');
SET IDENTITY_INSERT dbo.GD_CHUYENTIEN OFF;
GO
