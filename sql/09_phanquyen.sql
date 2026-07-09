/* ============================================================
   PHẦN C — PHÂN QUYỀN: 3 nhóm NganHang / ChiNhanh / KhachHang
    Chạy trên CẢ server1 và server2.
    Cấu hình site lấy từ dbo.THAMSO(MACN_LOCAL, REMOTE_SERVER).
   Mô hình:
     - Nhóm = server role (R_NGANHANG, R_CHINHANH) + database role
       (r_NganHang, r_ChiNhanh, r_KhachHang) để cấp quyền.
     - App đăng nhập bằng login SQL -> gọi sp_GetNhom để biết nhóm
       -> bật/tắt menu + chọn server kết nối.
     - KhachHang: ánh xạ login -> CMND qua bảng LOGIN_KH, chỉ được
       gọi sp_SaoKe_KH trên tài khoản của chính mình.
     - sp_TaoLogin kiểm tra quyền người gọi đúng luật của đề:
         NganHang tạo login nhóm NganHang;
         ChiNhanh tạo login nhóm ChiNhanh;
         KhachHang không được tạo login.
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
/* Database roles + cấp quyền */
IF DATABASE_PRINCIPAL_ID('r_NganHang') IS NULL CREATE ROLE r_NganHang;
IF DATABASE_PRINCIPAL_ID('r_ChiNhanh') IS NULL CREATE ROLE r_ChiNhanh;
IF DATABASE_PRINCIPAL_ID('r_KhachHang') IS NULL CREATE ROLE r_KhachHang;
GO
/* NganHang: xem báo cáo mọi chi nhánh (đọc + exec SP báo cáo) */
GRANT SELECT ON SCHEMA::dbo TO r_NganHang;
GRANT EXECUTE ON dbo.sp_SaoKe            TO r_NganHang;
GRANT EXECUTE ON dbo.sp_LietKeTaiKhoanMo TO r_NganHang;
GRANT EXECUTE ON dbo.sp_DSKhachHang      TO r_NganHang;

/* ChiNhanh: toàn quyền nghiệp vụ trên chi nhánh đã đăng nhập */
GRANT SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO r_ChiNhanh;
GRANT EXECUTE ON SCHEMA::dbo TO r_ChiNhanh;
GO

/* Ánh xạ login khách hàng -> CMND */
CREATE TABLE dbo.LOGIN_KH (
    LOGINNAME sysname   NOT NULL PRIMARY KEY,
    CMND      nchar(10) NOT NULL
);
GO

/* ---------- Trả về nhóm của login hiện tại (app gọi sau đăng nhập) ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_GetNhom
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Nhom = CASE
        WHEN IS_SRVROLEMEMBER('sysadmin')   = 1 THEN N'NganHang'
        WHEN IS_SRVROLEMEMBER('R_NGANHANG') = 1 THEN N'NganHang'
        WHEN IS_SRVROLEMEMBER('R_CHINHANH') = 1 THEN N'ChiNhanh'
        WHEN IS_ROLEMEMBER('r_KhachHang')   = 1 THEN N'KhachHang'
        ELSE N'KhongCoQuyen' END,
        LoginName = ORIGINAL_LOGIN();
END;
GRANT EXECUTE ON dbo.sp_GetNhom TO PUBLIC;
GO

/* ---------- Tạo login + gán nhóm ----------
   @nhom: 'NganHang' | 'ChiNhanh' | 'KhachHang'
   @cmnd: bắt buộc khi @nhom = 'KhachHang'
   @lan_truyen = 1: với nhóm NganHang, tự tạo login giống hệt trên
   server kia (qua linked server) để login đó vào được mọi chi nhánh. */
CREATE OR ALTER PROCEDURE dbo.sp_TaoLogin
    @login sysname, @pass nvarchar(128), @nhom nvarchar(20),
    @cmnd nchar(10) = NULL, @lan_truyen bit = 1
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @nguoigoi sysname = ORIGINAL_LOGIN();

    /* --- kiểm tra quyền người gọi theo đúng luật của đề --- */
    IF IS_SRVROLEMEMBER('sysadmin', @nguoigoi) <> 1
    BEGIN
        IF @nhom = N'NganHang' AND IS_SRVROLEMEMBER('R_NGANHANG', @nguoigoi) <> 1
            BEGIN RAISERROR(N'Chỉ nhóm NganHang được tạo login nhóm NganHang!', 16, 1); RETURN; END
        IF @nhom = N'ChiNhanh' AND IS_SRVROLEMEMBER('R_CHINHANH', @nguoigoi) <> 1
            BEGIN RAISERROR(N'Chỉ nhóm ChiNhanh được tạo login nhóm ChiNhanh!', 16, 1); RETURN; END
        IF @nhom = N'KhachHang'
           AND IS_SRVROLEMEMBER('R_NGANHANG', @nguoigoi) <> 1
           AND IS_SRVROLEMEMBER('R_CHINHANH', @nguoigoi) <> 1
            BEGIN RAISERROR(N'Nhóm KhachHang không được tự tạo login!', 16, 1); RETURN; END
    END
    IF @nhom NOT IN (N'NganHang', N'ChiNhanh', N'KhachHang')
        BEGIN RAISERROR(N'Nhóm không hợp lệ!', 16, 1); RETURN; END
    IF @nhom = N'KhachHang' AND @cmnd IS NULL
        BEGIN RAISERROR(N'Login khách hàng phải kèm CMND!', 16, 1); RETURN; END

    DECLARE @remote sysname,
            @sql_remote nvarchar(max);
    SELECT TOP (1)
        @remote = REMOTE_SERVER
    FROM dbo.THAMSO;
    IF @remote IS NULL
        BEGIN RAISERROR(N'Chưa cấu hình dbo.THAMSO cho server hiện tại!', 16, 1); RETURN; END

    /* --- tạo login + user --- */
    DECLARE @sql nvarchar(max);
    IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = @login)
    BEGIN
        SET @sql = N'CREATE LOGIN ' + QUOTENAME(@login)
                 + N' WITH PASSWORD = ' + QUOTENAME(@pass, '''')
                 + N', CHECK_POLICY = OFF, DEFAULT_DATABASE = NGANHANG';
        EXEC (@sql);
    END
    IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = @login)
    BEGIN
        SET @sql = N'CREATE USER ' + QUOTENAME(@login) + N' FOR LOGIN ' + QUOTENAME(@login);
        EXEC (@sql);
    END

    /* --- gán nhóm --- */
    IF @nhom = N'NganHang'
    BEGIN
        IF IS_SRVROLEMEMBER('R_NGANHANG', @login) <> 1
        BEGIN
            SET @sql = N'ALTER SERVER ROLE R_NGANHANG ADD MEMBER ' + QUOTENAME(@login); EXEC (@sql);
        END
        IF IS_ROLEMEMBER('r_NganHang', @login) <> 1
        BEGIN
            SET @sql = N'ALTER ROLE r_NganHang ADD MEMBER ' + QUOTENAME(@login);        EXEC (@sql);
        END
        /* login NganHang phải vào được mọi chi nhánh -> nhân sang server kia */
        IF @lan_truyen = 1
        BEGIN
            SET @sql_remote = N'EXEC ' + QUOTENAME(@remote) + N'.NGANHANG.dbo.sp_TaoLogin
                                   @login, @pass, @nhom, NULL, 0;';
            EXEC sp_executesql
                @sql_remote,
                N'@login sysname, @pass nvarchar(128), @nhom nvarchar(20)',
                @login = @login,
                @pass = @pass,
                @nhom = @nhom;
        END
    END
    ELSE IF @nhom = N'ChiNhanh'
    BEGIN
        IF IS_SRVROLEMEMBER('R_CHINHANH', @login) <> 1
        BEGIN
            SET @sql = N'ALTER SERVER ROLE R_CHINHANH ADD MEMBER ' + QUOTENAME(@login); EXEC (@sql);
        END
        IF IS_ROLEMEMBER('r_ChiNhanh', @login) <> 1
        BEGIN
            SET @sql = N'ALTER ROLE r_ChiNhanh ADD MEMBER ' + QUOTENAME(@login);        EXEC (@sql);
        END
    END
    ELSE
    BEGIN
        IF IS_ROLEMEMBER('r_KhachHang', @login) <> 1
        BEGIN
            SET @sql = N'ALTER ROLE r_KhachHang ADD MEMBER ' + QUOTENAME(@login);       EXEC (@sql);
        END
        IF NOT EXISTS (SELECT 1 FROM dbo.LOGIN_KH WHERE LOGINNAME = @login)
        BEGIN
            INSERT dbo.LOGIN_KH (LOGINNAME, CMND) VALUES (@login, @cmnd);
        END
    END
END;
GO
GRANT EXECUTE ON dbo.sp_TaoLogin TO r_NganHang, r_ChiNhanh;
GO

/* ---------- Sao kê dành cho khách hàng: chỉ TK của chính mình ---------- */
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

/* ---------- Login mẫu để demo (chạy bằng sa) ---------- */
EXEC dbo.sp_TaoLogin @login = N'admin_nh',  @pass = N'Admin@123',  @nhom = N'NganHang';
EXEC dbo.sp_TaoLogin @login = N'nv_cn',     @pass = N'ChiNhanh@123', @nhom = N'ChiNhanh', @lan_truyen = 0;
EXEC dbo.sp_TaoLogin @login = N'kh_an',     @pass = N'KhachHang@123', @nhom = N'KhachHang',
                     @cmnd = N'0251111111', @lan_truyen = 0;
GO
