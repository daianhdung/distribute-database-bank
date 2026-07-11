/* ============================================================
   VIEW TOÀN CỤC + TRIGGER RÀNG BUỘC LIÊN MẢNH
   Chạy NGUYÊN VĂN trên cả SERVER1 và SERVER2 — không sửa gì.
   Tham chiếu server kia qua SYNONYM *_Remote (khai báo per-site
   trong 04_linked_servers.sql), nên văn bản script giống hệt
   nhau ở mọi site: viết 1 lần ở gốc, đẩy xuống các site.
   ============================================================ */
USE NGANHANG;
GO

/* ---------- View toàn cục: hợp mảnh cục bộ + mảnh server kia ---------- */
CREATE OR ALTER VIEW dbo.V_KhachHang_ALL AS
    SELECT * FROM dbo.KhachHang
    UNION ALL
    SELECT * FROM dbo.KhachHang_Remote;
GO
CREATE OR ALTER VIEW dbo.V_TaiKhoan_ALL AS
    SELECT * FROM dbo.TaiKhoan
    UNION ALL
    SELECT * FROM dbo.TaiKhoan_Remote;
GO
CREATE OR ALTER VIEW dbo.V_GD_CHUYENTIEN_ALL AS
    SELECT * FROM dbo.GD_CHUYENTIEN
    UNION ALL
    SELECT * FROM dbo.GD_CHUYENTIEN_Remote;
GO
CREATE OR ALTER VIEW dbo.V_NhanVien_ALL AS
    SELECT * FROM dbo.NhanVien
    UNION ALL
    SELECT * FROM dbo.NhanVien_Remote;
GO

/* ---------- Trigger ràng buộc toàn cục ---------- */

/* CMND khách hàng duy nhất TOÀN HỆ THỐNG (PK chỉ giữ trong 1 mảnh) */
CREATE OR ALTER TRIGGER dbo.trg_KH_CMND_ToanCuc ON dbo.KhachHang
AFTER INSERT AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN dbo.KhachHang_Remote r ON r.CMND = i.CMND)
    BEGIN
        RAISERROR(N'CMND đã tồn tại ở chi nhánh khác!', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO

/* Chủ tài khoản phải tồn tại trong KhachHang (có thể ở mảnh khác) */
CREATE OR ALTER TRIGGER dbo.trg_TK_CheckCMND ON dbo.TaiKhoan
AFTER INSERT, UPDATE AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted i
               WHERE NOT EXISTS (SELECT 1 FROM dbo.V_KhachHang_ALL k
                                 WHERE k.CMND = i.CMND))
    BEGIN
        RAISERROR(N'CMND chủ tài khoản không tồn tại trong hệ thống!', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO

/* Tài khoản nhận chuyển tiền phải tồn tại (có thể ở mảnh khác) */
CREATE OR ALTER TRIGGER dbo.trg_GDCT_CheckTKNhan ON dbo.GD_CHUYENTIEN
AFTER INSERT, UPDATE AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted i
               WHERE NOT EXISTS (SELECT 1 FROM dbo.V_TaiKhoan_ALL t
                                 WHERE t.SOTK = i.SOTK_NHAN))
    BEGIN
        RAISERROR(N'Số tài khoản nhận không tồn tại trong hệ thống!', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO
