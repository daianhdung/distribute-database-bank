/* ============================================================
   SERVER3 (sql3, localhost:14333) — SUBSCRIBER TỔNG HỢP
   Chứa: ChiNhanh (nhân bản) + KhachHang của CẢ 2 chi nhánh.
   Dữ liệu KhachHang đổ về tự động qua replication từ SERVER1
   và SERVER2 (xem 05_replication.sql).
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

/* Không CHECK vị từ mảnh: bảng này chứa KH của cả 2 chi nhánh */
CREATE TABLE dbo.KhachHang (
    CMND    nchar(10)     NOT NULL CONSTRAINT PK_KhachHang PRIMARY KEY,
    HO      nvarchar(50)  NOT NULL,
    TEN     nvarchar(10)  NOT NULL,
    DIACHI  nvarchar(100) NOT NULL,
    NGAYCAP date          NOT NULL,
    SODT    nvarchar(15)  NULL,
    PHAI    nvarchar(3)   NULL CONSTRAINT CK_KH_PHAI CHECK (PHAI IN (N'Nam', N'Nữ')),
    MACN    nchar(10)     NOT NULL
        CONSTRAINT FK_KhachHang_ChiNhanh REFERENCES dbo.ChiNhanh(MACN)
);
GO

INSERT dbo.ChiNhanh (MACN, TENCN, DIACHI, SoDT) VALUES
 (N'BENTHANH', N'Chi nhánh Bến Thành', N'211 Lê Lợi, Quận 1, TPHCM', N'0283822111'),
 (N'TANDINH',  N'Chi nhánh Tân Định',  N'234 Hai Bà Trưng, Quận 1, TPHCM', N'0283822222');
GO

/* --- FALLBACK khi chưa cấu hình xong replication (demo tạm) ---
   Bỏ comment để nạp tay dữ liệu KH từ 2 server qua linked server:

INSERT dbo.KhachHang SELECT * FROM SV_BENTHANH.NGANHANG.dbo.KhachHang;
INSERT dbo.KhachHang SELECT * FROM SV_TANDINH.NGANHANG.dbo.KhachHang;
*/
GO
