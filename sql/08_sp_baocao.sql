/* ============================================================
   STORED PROCEDURES BÁO CÁO (phần B) — chạy y hệt trên
    server1 và server2 (dùng view *_ALL nên không cần đổi gì).
    Mỗi procedure cũng có bản riêng trong thư mục con cùng tên.
   ============================================================ */
USE NGANHANG;
GO

/* ---------- B1. Sao kê giao dịch 1 tài khoản trong [@tungay, @denngay] ----------
   Kết quả:
     Result set 1: SoDuDauKy (số dư đến @tungay - 1), SoDuCuoiKy (số dư tới @denngay)
     Result set 2: SoDuDau | NgayGD | LoaiGD | SoTien | SoDuSau (running balance)
   Cách tính: SODU hiện tại luôn = tổng tích lũy mọi biến động, nên
     SoDuCuoiKy = SODU hiện tại - tổng biến động SAU @denngay
     SoDuDauKy  = SODU hiện tại - tổng biến động TỪ @tungay trở đi
   Biến động gồm: GT (+), RT (-), chuyển đi (-), nhận về (+).
   Chuyển/nhận lấy từ V_GD_CHUYENTIEN_ALL vì bản ghi chuyển tiền
   lưu ở mảnh của TK CHUYỂN — tiền nhận về có thể nằm server kia. */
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

/* ---------- B2. Liệt kê tài khoản mở trong khoảng thời gian ----------
   @macn = NULL -> tất cả chi nhánh (quét cả 2 mảnh qua view) */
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

/* ---------- B3. Danh sách khách hàng theo từng chi nhánh ----------
   Trong từng chi nhánh sắp tăng dần theo họ tên */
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
