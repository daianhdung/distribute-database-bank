USE NGANHANG;
GO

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