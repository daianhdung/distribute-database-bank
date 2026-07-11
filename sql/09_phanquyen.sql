/* ============================================================
   PHẦN C — HẠ TẦNG PHÂN QUYỀN (roles, bảng ánh xạ, TRUSTWORTHY)
   Chạy NGUYÊN VĂN trên cả SERVER1 và SERVER2 — không sửa gì.

   File này CHỈ chứa hạ tầng. 3 stored procedure của phần C
   (sp_GetNhom, sp_TaoLogin, sp_SaoKe_KH) nằm trong thư mục
   09_phanquyen/ và được deploy qua 10_server_goc.sql — mỗi SP
   tự GRANT quyền của nó ở cuối file.

   Thứ tự bắt buộc: chạy file này TRƯỚC 10_server_goc.sql
   (SP cần role tồn tại sẵn để GRANT), login demo tạo sau cùng
   bằng 11_demo_logins.sql.

   Mô hình:
     - Nhóm = server role (R_NGANHANG, R_CHINHANH) + database role
       (r_NganHang, r_ChiNhanh, r_KhachHang) để cấp quyền.
     - App đăng nhập bằng login SQL -> gọi sp_GetNhom để biết nhóm
       -> bật/tắt menu + chọn server kết nối.
     - KhachHang: ánh xạ login -> CMND qua bảng LOGIN_KH, chỉ được
       gọi sp_SaoKe_KH trên tài khoản của chính mình.
   ============================================================ */

USE master;
GO
/* Server roles đánh dấu nhóm mức server */
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'R_NGANHANG' AND type = 'R')
    CREATE SERVER ROLE R_NGANHANG;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'R_CHINHANH' AND type = 'R')
    CREATE SERVER ROLE R_CHINHANH;
GO

/* TRUSTWORTHY + db owner sa: cho phép sp_TaoLogin (EXECUTE AS OWNER)
   thực hiện CREATE LOGIN mức server thay người gọi, sau khi đã tự
   kiểm tra quyền. Nhờ vậy KHÔNG phải cấp ALTER ANY LOGIN trực tiếp
   cho user thường. */
ALTER DATABASE NGANHANG SET TRUSTWORTHY ON;
ALTER AUTHORIZATION ON DATABASE::NGANHANG TO sa;
GO

USE NGANHANG;
GO
/* Database roles */
IF DATABASE_PRINCIPAL_ID('r_NganHang') IS NULL CREATE ROLE r_NganHang;
IF DATABASE_PRINCIPAL_ID('r_ChiNhanh') IS NULL CREATE ROLE r_ChiNhanh;
IF DATABASE_PRINCIPAL_ID('r_KhachHang') IS NULL CREATE ROLE r_KhachHang;
GO

/* NganHang: xem báo cáo mọi chi nhánh — chỉ đọc.
   (EXECUTE trên từng SP báo cáo được GRANT trong chính file SP đó) */
GRANT SELECT ON SCHEMA::dbo TO r_NganHang;

/* ChiNhanh: toàn quyền nghiệp vụ trên chi nhánh đã đăng nhập */
GRANT SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO r_ChiNhanh;
GRANT EXECUTE ON SCHEMA::dbo TO r_ChiNhanh;
GO

/* Ánh xạ login khách hàng -> CMND */
IF OBJECT_ID(N'dbo.LOGIN_KH', N'U') IS NULL
    CREATE TABLE dbo.LOGIN_KH (
        LOGINNAME sysname   NOT NULL PRIMARY KEY,
        CMND      nchar(10) NOT NULL
    );
GO
