USE NGANHANG;
GO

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