USE NGANHANG;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SaoKe
    @sotk nchar(9), @tungay date, @denngay date
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @sodu_hientai money =
        (SELECT SODU FROM dbo.TaiKhoan WHERE SOTK = @sotk);
    IF @sodu_hientai IS NULL
        BEGIN RAISERROR(N'Tài khoản không tồn tại tại chi nhánh này!', 16, 1); RETURN; END

    /* gom mọi biến động của TK về 1 bảng tạm, DAU = dấu (+/-) */
    SELECT NGAYGD, LOAIGD, SOTIEN, DAU
    INTO #BienDong
    FROM (
        SELECT NGAYGD,
               LOAIGD = CASE LOAIGD WHEN 'GT' THEN N'Gởi tiền' ELSE N'Rút tiền' END,
               SOTIEN,
               DAU = CASE LOAIGD WHEN 'GT' THEN 1 ELSE -1 END
        FROM dbo.GD_GOIRUT WHERE SOTK = @sotk
        UNION ALL
        SELECT NGAYGD, N'Chuyển tiền', SOTIEN, -1
        FROM dbo.V_GD_CHUYENTIEN_ALL WHERE SOTK_CHUYEN = @sotk
        UNION ALL
        SELECT NGAYGD, N'Nhận tiền', SOTIEN, 1
        FROM dbo.V_GD_CHUYENTIEN_ALL WHERE SOTK_NHAN = @sotk
    ) x;

    DECLARE @denngay_exclusive datetime = DATEADD(day, 1, @denngay);
    DECLARE @sodu_dau money = @sodu_hientai -
        (SELECT ISNULL(SUM(DAU * SOTIEN), 0) FROM #BienDong WHERE NGAYGD >= @tungay);
    DECLARE @sodu_cuoi money = @sodu_hientai -
        (SELECT ISNULL(SUM(DAU * SOTIEN), 0) FROM #BienDong WHERE NGAYGD >= @denngay_exclusive);

    SELECT SoDuDauKy = @sodu_dau, SoDuCuoiKy = @sodu_cuoi;

    SELECT SoDuDau = @sodu_dau
                   + SUM(DAU * SOTIEN) OVER (ORDER BY NGAYGD, LOAIGD
                         ROWS UNBOUNDED PRECEDING) - DAU * SOTIEN,
           NgayGD  = NGAYGD,
           LoaiGD  = LOAIGD,
           SoTien  = SOTIEN,
           SoDuSau = @sodu_dau
                   + SUM(DAU * SOTIEN) OVER (ORDER BY NGAYGD, LOAIGD
                         ROWS UNBOUNDED PRECEDING)
    FROM #BienDong
    WHERE NGAYGD >= @tungay AND NGAYGD < @denngay_exclusive
    ORDER BY NGAYGD;
END;
GO
GRANT EXECUTE ON dbo.sp_SaoKe TO r_NganHang;
GO
