USE NGANHANG;
GO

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