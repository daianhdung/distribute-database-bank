USE NGANHANG;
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