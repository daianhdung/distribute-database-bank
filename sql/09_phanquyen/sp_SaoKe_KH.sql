USE NGANHANG;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SaoKe_KH
    @sotk nchar(9), @tungay date, @denngay date
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @cmnd nchar(10) =
        (SELECT CMND FROM dbo.LOGIN_KH WHERE LOGINNAME = ORIGINAL_LOGIN());
    IF @cmnd IS NULL
        BEGIN RAISERROR(N'Login này không gắn với khách hàng nào!', 16, 1); RETURN; END
    IF NOT EXISTS (SELECT 1 FROM dbo.TaiKhoan WHERE SOTK = @sotk AND CMND = @cmnd)
        BEGIN RAISERROR(N'Tài khoản không thuộc về bạn hoặc thuộc chi nhánh khác!', 16, 1); RETURN; END
    EXEC dbo.sp_SaoKe @sotk, @tungay, @denngay;
END;
GO
GRANT EXECUTE ON dbo.sp_SaoKe_KH TO r_KhachHang;
GO