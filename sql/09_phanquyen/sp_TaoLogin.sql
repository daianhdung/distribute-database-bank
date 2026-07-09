USE NGANHANG;
GO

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
    SET @sql = N'CREATE LOGIN ' + QUOTENAME(@login)
             + N' WITH PASSWORD = ' + QUOTENAME(@pass, '''')
             + N', CHECK_POLICY = OFF, DEFAULT_DATABASE = NGANHANG';
    EXEC (@sql);
    SET @sql = N'CREATE USER ' + QUOTENAME(@login) + N' FOR LOGIN ' + QUOTENAME(@login);
    EXEC (@sql);

    /* --- gán nhóm --- */
    IF @nhom = N'NganHang'
    BEGIN
        SET @sql = N'ALTER SERVER ROLE R_NGANHANG ADD MEMBER ' + QUOTENAME(@login); EXEC (@sql);
        SET @sql = N'ALTER ROLE r_NganHang ADD MEMBER ' + QUOTENAME(@login);        EXEC (@sql);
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
        SET @sql = N'ALTER SERVER ROLE R_CHINHANH ADD MEMBER ' + QUOTENAME(@login); EXEC (@sql);
        SET @sql = N'ALTER ROLE r_ChiNhanh ADD MEMBER ' + QUOTENAME(@login);        EXEC (@sql);
    END
    ELSE
    BEGIN
        SET @sql = N'ALTER ROLE r_KhachHang ADD MEMBER ' + QUOTENAME(@login);       EXEC (@sql);
        INSERT dbo.LOGIN_KH (LOGINNAME, CMND) VALUES (@login, @cmnd);
    END
END;
GO
GRANT EXECUTE ON dbo.sp_TaoLogin TO r_NganHang, r_ChiNhanh;
GO