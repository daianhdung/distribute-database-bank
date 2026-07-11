/* ============================================================
   LOGIN DEMO — chạy SAU CÙNG (cần sp_TaoLogin đã deploy ở cả
   2 server, vì login NganHang tự lan truyền qua linked server).
   Chạy trên SERVER1 bằng sa.
   ============================================================ */
USE NGANHANG;
GO

/* NganHang: @lan_truyen mặc định = 1 -> tự tạo bản sao trên server kia */
EXEC dbo.sp_TaoLogin @login = N'admin_nh', @pass = N'Admin@123', @nhom = N'NganHang';

/* ChiNhanh: chỉ tồn tại trên server chi nhánh này */
EXEC dbo.sp_TaoLogin @login = N'nv_cn', @pass = N'ChiNhanh@123',
                     @nhom = N'ChiNhanh', @lan_truyen = 0;

/* KhachHang: gắn CMND, không lan truyền */
EXEC dbo.sp_TaoLogin @login = N'kh_an', @pass = N'KhachHang@123',
                     @nhom = N'KhachHang', @cmnd = N'0251111111', @lan_truyen = 0;
GO

/* Muốn có login ChiNhanh cho TANDINH: chạy trên SERVER2 (bằng sa):
   EXEC NGANHANG.dbo.sp_TaoLogin N'nv_td', N'ChiNhanh@123', N'ChiNhanh', NULL, 0;
*/
