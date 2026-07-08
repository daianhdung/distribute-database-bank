/* ============================================================
   VIEW TOÀN CỤC + TRIGGER RÀNG BUỘC LIÊN MẢNH
   Chạy MỤC 1 trên SERVER1, MỤC 2 trên SERVER2.
   (giống hệt nhau, chỉ đảo tên linked server)
   ============================================================ */

/* ##################### MỤC 1 — SERVER1 ##################### */
USE NGANHANG;
GO
CREATE VIEW dbo.V_KhachHang_ALL AS
    SELECT * FROM dbo.KhachHang
    UNION ALL
    SELECT * FROM SV_TANDINH.NGANHANG.dbo.KhachHang;
GO
CREATE VIEW dbo.V_TaiKhoan_ALL AS
    SELECT * FROM dbo.TaiKhoan
    UNION ALL
    SELECT * FROM SV_TANDINH.NGANHANG.dbo.TaiKhoan;
GO
CREATE VIEW dbo.V_GD_CHUYENTIEN_ALL AS
    SELECT * FROM dbo.GD_CHUYENTIEN
    UNION ALL
    SELECT * FROM SV_TANDINH.NGANHANG.dbo.GD_CHUYENTIEN;
GO
CREATE VIEW dbo.V_NhanVien_ALL AS
    SELECT * FROM dbo.NhanVien
    UNION ALL
    SELECT * FROM SV_TANDINH.NGANHANG.dbo.NhanVien;
GO

/* CMND khách hàng duy nhất TOÀN HỆ THỐNG (PK chỉ giữ trong 1 mảnh) */
CREATE TRIGGER dbo.trg_KH_CMND_ToanCuc ON dbo.KhachHang
AFTER INSERT AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN SV_TANDINH.NGANHANG.dbo.KhachHang r ON r.CMND = i.CMND)
    BEGIN
        RAISERROR(N'CMND đã tồn tại ở chi nhánh khác!', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO

/* Chủ tài khoản phải tồn tại trong KhachHang (có thể ở mảnh khác) */
CREATE TRIGGER dbo.trg_TK_CheckCMND ON dbo.TaiKhoan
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
CREATE TRIGGER dbo.trg_GDCT_CheckTKNhan ON dbo.GD_CHUYENTIEN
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


/* ##################### MỤC 2 — SERVER2 #####################
   (chạy nguyên khối dưới đây trên sql2)                      */
/*
USE NGANHANG;
GO
CREATE VIEW dbo.V_KhachHang_ALL AS
    SELECT * FROM dbo.KhachHang
    UNION ALL
    SELECT * FROM SV_BENTHANH.NGANHANG.dbo.KhachHang;
GO
CREATE VIEW dbo.V_TaiKhoan_ALL AS
    SELECT * FROM dbo.TaiKhoan
    UNION ALL
    SELECT * FROM SV_BENTHANH.NGANHANG.dbo.TaiKhoan;
GO
CREATE VIEW dbo.V_GD_CHUYENTIEN_ALL AS
    SELECT * FROM dbo.GD_CHUYENTIEN
    UNION ALL
    SELECT * FROM SV_BENTHANH.NGANHANG.dbo.GD_CHUYENTIEN;
GO
CREATE VIEW dbo.V_NhanVien_ALL AS
    SELECT * FROM dbo.NhanVien
    UNION ALL
    SELECT * FROM SV_BENTHANH.NGANHANG.dbo.NhanVien;
GO
CREATE TRIGGER dbo.trg_KH_CMND_ToanCuc ON dbo.KhachHang
AFTER INSERT AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN SV_BENTHANH.NGANHANG.dbo.KhachHang r ON r.CMND = i.CMND)
    BEGIN
        RAISERROR(N'CMND đã tồn tại ở chi nhánh khác!', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO
CREATE TRIGGER dbo.trg_TK_CheckCMND ON dbo.TaiKhoan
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
CREATE TRIGGER dbo.trg_GDCT_CheckTKNhan ON dbo.GD_CHUYENTIEN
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
*/
