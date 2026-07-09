/* ============================================================
   STORED PROCEDURES GIAO DỊCH — chạy trên CẢ server1 và server2
    Cấu hình site được lấy từ dbo.THAMSO(MACN_LOCAL, REMOTE_SERVER)
    nên cùng một bản script có thể chạy lại trên từng mảnh.
   ============================================================ */
USE NGANHANG;
GO

/* ---------- Gửi tiền: cập nhật số dư + ghi nhật ký, 1 giao dịch cục bộ ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_GoiTien
    @sotk nchar(9), @sotien money, @manv nchar(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @sotien < 100000
        BEGIN RAISERROR(N'Số tiền gửi tối thiểu 100.000!', 16, 1); RETURN; END
    IF NOT EXISTS (SELECT 1 FROM dbo.TaiKhoan WHERE SOTK = @sotk)
        BEGIN RAISERROR(N'Tài khoản không tồn tại tại chi nhánh này!', 16, 1); RETURN; END

    BEGIN TRAN;
        UPDATE dbo.TaiKhoan SET SODU = SODU + @sotien WHERE SOTK = @sotk;
        INSERT dbo.GD_GOIRUT (SOTK, LOAIGD, SOTIEN, MANV)
        VALUES (@sotk, 'GT', @sotien, @manv);
    COMMIT;
END;
GO

/* ---------- Rút tiền: kiểm tra số dư trước khi trừ ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_RutTien
    @sotk nchar(9), @sotien money, @manv nchar(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @sotien < 100000
        BEGIN RAISERROR(N'Số tiền rút tối thiểu 100.000!', 16, 1); RETURN; END

    BEGIN TRAN;
        /* UPDLOCK: khóa dòng ngay khi đọc, tránh 2 lệnh rút song song
           cùng qua bước kiểm tra số dư */
        DECLARE @sodu money =
            (SELECT SODU FROM dbo.TaiKhoan WITH (UPDLOCK) WHERE SOTK = @sotk);
        IF @sodu IS NULL
            BEGIN ROLLBACK; RAISERROR(N'Tài khoản không tồn tại tại chi nhánh này!', 16, 1); RETURN; END
        IF @sodu < @sotien
            BEGIN ROLLBACK; RAISERROR(N'Số dư không đủ để rút!', 16, 1); RETURN; END

        UPDATE dbo.TaiKhoan SET SODU = SODU - @sotien WHERE SOTK = @sotk;
        INSERT dbo.GD_GOIRUT (SOTK, LOAIGD, SOTIEN, MANV)
        VALUES (@sotk, 'RT', @sotien, @manv);
    COMMIT;
END;
GO

/* ---------- Chuyển tiền ----------
   TK chuyển bắt buộc thuộc mảnh cục bộ. TK nhận:
     - cùng server  -> giao dịch cục bộ thường
     - khác server  -> BEGIN DISTRIBUTED TRANSACTION (2PC qua MSDTC):
                                             trừ tiền cục bộ + cộng tiền trên server đối ứng là
                                             1 đơn vị nguyên tử, hỏng bên nào rollback cả hai. */
CREATE OR ALTER PROCEDURE dbo.sp_ChuyenTien
    @sotk_chuyen nchar(9), @sotk_nhan nchar(9), @sotien money, @manv nchar(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @sotien <= 0
        BEGIN RAISERROR(N'Số tiền chuyển phải > 0!', 16, 1); RETURN; END
    IF @sotk_chuyen = @sotk_nhan
        BEGIN RAISERROR(N'Tài khoản chuyển và nhận phải khác nhau!', 16, 1); RETURN; END

    DECLARE @remote sysname,
            @sql nvarchar(max),
            @remote_exists bit = 0;
    SELECT TOP (1)
        @remote = REMOTE_SERVER
    FROM dbo.THAMSO;
    IF @remote IS NULL
        BEGIN RAISERROR(N'Chưa cấu hình dbo.THAMSO cho server hiện tại!', 16, 1); RETURN; END

    DECLARE @sodu money =
        (SELECT SODU FROM dbo.TaiKhoan WHERE SOTK = @sotk_chuyen);
    IF @sodu IS NULL
        BEGIN RAISERROR(N'Tài khoản chuyển không thuộc chi nhánh này!', 16, 1); RETURN; END
    IF @sodu < @sotien
        BEGIN RAISERROR(N'Số dư không đủ để chuyển!', 16, 1); RETURN; END

    SET @sql = N'SELECT @found = CASE WHEN EXISTS (
                    SELECT 1 FROM ' + QUOTENAME(@remote) + N'.NGANHANG.dbo.TaiKhoan
                    WHERE SOTK = @sotk_nhan
                ) THEN 1 ELSE 0 END;';
    EXEC sp_executesql
        @sql,
        N'@sotk_nhan nchar(9), @found bit OUTPUT',
        @sotk_nhan = @sotk_nhan,
        @found = @remote_exists OUTPUT;

    IF EXISTS (SELECT 1 FROM dbo.TaiKhoan WHERE SOTK = @sotk_nhan)
    BEGIN   /* TK nhận cùng chi nhánh: giao dịch cục bộ */
        BEGIN TRAN;
            UPDATE dbo.TaiKhoan SET SODU = SODU - @sotien WHERE SOTK = @sotk_chuyen;
            UPDATE dbo.TaiKhoan SET SODU = SODU + @sotien WHERE SOTK = @sotk_nhan;
            INSERT dbo.GD_CHUYENTIEN (SOTK_CHUYEN, SOTIEN, SOTK_NHAN, MANV)
            VALUES (@sotk_chuyen, @sotien, @sotk_nhan, @manv);
        COMMIT;
    END
    ELSE IF @remote_exists = 1
    BEGIN   /* TK nhận ở chi nhánh kia: giao dịch phân tán 2PC */
        BEGIN DISTRIBUTED TRANSACTION;
            UPDATE dbo.TaiKhoan SET SODU = SODU - @sotien WHERE SOTK = @sotk_chuyen;
            SET @sql = N'UPDATE ' + QUOTENAME(@remote) + N'.NGANHANG.dbo.TaiKhoan
                           SET SODU = SODU + @sotien
                         WHERE SOTK = @sotk_nhan;';
            EXEC sp_executesql
                @sql,
                N'@sotien money, @sotk_nhan nchar(9)',
                @sotien = @sotien,
                @sotk_nhan = @sotk_nhan;
            INSERT dbo.GD_CHUYENTIEN (SOTK_CHUYEN, SOTIEN, SOTK_NHAN, MANV)
            VALUES (@sotk_chuyen, @sotien, @sotk_nhan, @manv);
        COMMIT;
    END
    ELSE
        RAISERROR(N'Tài khoản nhận không tồn tại trong hệ thống!', 16, 1);
END;
GO

/* ---------- Chuyển nhân viên sang chi nhánh khác ----------
   Bản chất: dòng dữ liệu di chuyển giữa 2 mảnh (xóa mảnh cũ,
   chèn mảnh mới) trong 1 giao dịch phân tán. Nếu NV còn giao
   dịch tham chiếu (FK MANV) thì không xóa được -> xóa mềm. */
CREATE OR ALTER PROCEDURE dbo.sp_ChuyenNhanVien
    @manv nchar(10), @macn_moi nchar(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @remote sysname,
            @localcn nchar(10),
            @sql nvarchar(max);
    SELECT TOP (1)
        @remote = REMOTE_SERVER,
        @localcn = MACN_LOCAL
    FROM dbo.THAMSO;
    IF @remote IS NULL OR @localcn IS NULL
        BEGIN RAISERROR(N'Chưa cấu hình dbo.THAMSO cho server hiện tại!', 16, 1); RETURN; END

    IF @macn_moi = @localcn
        BEGIN RAISERROR(N'Nhân viên đã thuộc chi nhánh này!', 16, 1); RETURN; END
    IF NOT EXISTS (SELECT 1 FROM dbo.NhanVien WHERE MANV = @manv AND TrangThaiXoa = 0)
        BEGIN RAISERROR(N'Nhân viên không tồn tại tại chi nhánh này!', 16, 1); RETURN; END

    BEGIN DISTRIBUTED TRANSACTION;
        /* chèn sang mảnh mới với MACN mới */
        SET @sql = N'INSERT INTO ' + QUOTENAME(@remote) + N'.NGANHANG.dbo.NhanVien
                        (MANV, HO, TEN, DIACHI, CMND, PHAI, SODT, MACN, TrangThaiXoa)
                     SELECT MANV, HO, TEN, DIACHI, CMND, PHAI, SODT, @macn_moi, 0
                       FROM dbo.NhanVien
                      WHERE MANV = @manv;';
        EXEC sp_executesql
            @sql,
            N'@manv nchar(10), @macn_moi nchar(10)',
            @manv = @manv,
            @macn_moi = @macn_moi;

        /* mảnh cũ: còn giao dịch tham chiếu -> xóa mềm, không thì xóa hẳn */
        IF EXISTS (SELECT 1 FROM dbo.GD_GOIRUT WHERE MANV = @manv)
           OR EXISTS (SELECT 1 FROM dbo.GD_CHUYENTIEN WHERE MANV = @manv)
            UPDATE dbo.NhanVien SET TrangThaiXoa = 1 WHERE MANV = @manv;
        ELSE
            DELETE dbo.NhanVien WHERE MANV = @manv;
    COMMIT;
END;
GO

/* ---------- Phục hồi nhân viên đã xóa mềm ----------
   Chỉ cho phép khôi phục khi không có bản ghi đang hoạt động ở
   chi nhánh còn lại, tránh một MANV bị bật sống ở 2 nơi. */
CREATE OR ALTER PROCEDURE dbo.sp_PhuHoiNhanVien
    @manv nchar(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @remote sysname,
            @sql nvarchar(max),
            @remote_active bit = 0;

    SELECT TOP (1) @remote = REMOTE_SERVER
    FROM dbo.THAMSO;
    IF @remote IS NULL
        BEGIN RAISERROR(N'Chưa cấu hình dbo.THAMSO cho server hiện tại!', 16, 1); RETURN; END

    IF NOT EXISTS (SELECT 1 FROM dbo.NhanVien WHERE MANV = @manv AND TrangThaiXoa = 1)
        BEGIN RAISERROR(N'Nhân viên không tồn tại hoặc chưa bị xóa mềm!', 16, 1); RETURN; END

    SET @sql = N'SELECT @found = CASE WHEN EXISTS (
                    SELECT 1 FROM ' + QUOTENAME(@remote) + N'.NGANHANG.dbo.NhanVien
                    WHERE MANV = @manv AND TrangThaiXoa = 0
                ) THEN 1 ELSE 0 END;';
    EXEC sp_executesql
        @sql,
        N'@manv nchar(10), @found bit OUTPUT',
        @manv = @manv,
        @found = @remote_active OUTPUT;

    IF @remote_active = 1
        BEGIN RAISERROR(N'Nhân viên đang hoạt động ở chi nhánh khác, không thể phục hồi!', 16, 1); RETURN; END

    UPDATE dbo.NhanVien
       SET TrangThaiXoa = 0
     WHERE MANV = @manv;
END;
GO

/* Lưu ý xóa mềm khi chuyển: MANV là khóa chính toàn cục, bản ghi
   xóa mềm ở mảnh cũ và bản ghi mới ở mảnh mới cùng MANV — hợp mảnh
   phải lọc TrangThaiXoa = 0 khi hiển thị danh sách nhân viên. */
