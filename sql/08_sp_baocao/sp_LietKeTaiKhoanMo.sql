USE NGANHANG;
GO

CREATE OR ALTER PROCEDURE dbo.sp_LietKeTaiKhoanMo
    @tungay date, @denngay date, @macn nchar(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT t.MACN, cn.TENCN, t.SOTK, t.NGAYMOTK, t.SODU,
           t.CMND, HoTenKH = RTRIM(k.HO) + N' ' + RTRIM(k.TEN)
    FROM dbo.V_TaiKhoan_ALL t
    JOIN dbo.ChiNhanh cn ON cn.MACN = t.MACN
    LEFT JOIN dbo.V_KhachHang_ALL k ON k.CMND = t.CMND
    WHERE t.NGAYMOTK >= @tungay
      AND t.NGAYMOTK <  DATEADD(day, 1, @denngay)
      AND (@macn IS NULL OR t.MACN = @macn)
    ORDER BY t.MACN, t.NGAYMOTK;
END;
GO
GRANT EXECUTE ON dbo.sp_LietKeTaiKhoanMo TO r_NganHang;
GO
