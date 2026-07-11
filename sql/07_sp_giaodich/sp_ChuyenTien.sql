USE NGANHANG;
GO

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
        (SELECT SODU FROM dbo.TaiKhoan WITH (UPDLOCK) WHERE SOTK = @sotk_chuyen);
    IF @sodu IS NULL
        BEGIN RAISERROR(N'Tài khoản chuyển không thuộc chi nhánh này!', 16, 1); RETURN; END
    IF @sodu < @sotien
        BEGIN RAISERROR(N'Số dư không đủ để chuyển!', 16, 1); RETURN; END

    IF EXISTS (SELECT 1 FROM dbo.TaiKhoan WHERE SOTK = @sotk_nhan)
    BEGIN   /* TK nhận cùng chi nhánh: giao dịch cục bộ, KHÔNG đụng server kia
               -> chi nhánh vẫn tự vận hành được khi server kia sập */
        BEGIN TRAN;
            UPDATE dbo.TaiKhoan SET SODU = SODU - @sotien WHERE SOTK = @sotk_chuyen;
            UPDATE dbo.TaiKhoan SET SODU = SODU + @sotien WHERE SOTK = @sotk_nhan;
            INSERT dbo.GD_CHUYENTIEN (SOTK_CHUYEN, SOTIEN, SOTK_NHAN, MANV)
            VALUES (@sotk_chuyen, @sotien, @sotk_nhan, @manv);
        COMMIT;
        RETURN;
    END

    /* chỉ khi TK nhận không có ở local mới hỏi sang server kia */
    SET @sql = N'SELECT @found = CASE WHEN EXISTS (
                    SELECT 1 FROM ' + QUOTENAME(@remote) + N'.NGANHANG.dbo.TaiKhoan
                    WHERE SOTK = @sotk_nhan
                ) THEN 1 ELSE 0 END;';
    EXEC sp_executesql
        @sql,
        N'@sotk_nhan nchar(9), @found bit OUTPUT',
        @sotk_nhan = @sotk_nhan,
        @found = @remote_exists OUTPUT;

    IF @remote_exists = 1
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