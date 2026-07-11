USE NGANHANG;
GO

CREATE OR ALTER PROCEDURE dbo.sp_DSKhachHang
    @macn nchar(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT k.MACN, cn.TENCN, k.CMND,
           HoTen = RTRIM(k.HO) + N' ' + RTRIM(k.TEN),
           k.DIACHI, k.PHAI, k.SODT, k.NGAYCAP
    FROM dbo.V_KhachHang_ALL k
    JOIN dbo.ChiNhanh cn ON cn.MACN = k.MACN
    WHERE (@macn IS NULL OR k.MACN = @macn)
    ORDER BY k.MACN, RTRIM(k.HO) + N' ' + RTRIM(k.TEN);
END;
GO
GRANT EXECUTE ON dbo.sp_DSKhachHang TO r_NganHang;
GO
