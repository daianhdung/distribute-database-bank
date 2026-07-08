/* ============================================================
   LINKED SERVERS — chạy trên TỪNG server (mỗi server chạy phần
   tương ứng bên dưới). Tên linked server thống nhất:
     SV_BENTHANH -> sql1   SV_TANDINH -> sql2   SV_TONGHOP -> sql3
   Trong docker network, các container gọi nhau bằng hostname
   sql1/sql2/sql3. (Chạy trên máy Windows 3 instance thì thay
   @datasrc bằng tên instance tương ứng.)
   ============================================================ */

/* ============ Chạy trên SERVER1 (sql1) ============ */
EXEC master.dbo.sp_addlinkedserver
     @server = N'SV_TANDINH', @srvproduct = N'',
     @provider = N'SQLNCLI', @datasrc = N'sql2';
EXEC master.dbo.sp_addlinkedsrvlogin
     @rmtsrvname = N'SV_TANDINH', @useself = N'False',
     @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'YourStrong!Passw0rd1';

EXEC master.dbo.sp_addlinkedserver
     @server = N'SV_TONGHOP', @srvproduct = N'',
     @provider = N'SQLNCLI', @datasrc = N'sql3';
EXEC master.dbo.sp_addlinkedsrvlogin
     @rmtsrvname = N'SV_TONGHOP', @useself = N'False',
     @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'YourStrong!Passw0rd1';

EXEC master.dbo.sp_serveroption @server = N'SV_TANDINH', @optname = N'rpc out', @optvalue = N'true';
EXEC master.dbo.sp_serveroption @server = N'SV_TONGHOP', @optname = N'rpc out', @optvalue = N'true';
GO

/* ============ Chạy trên SERVER2 (sql2) ============ */
EXEC master.dbo.sp_addlinkedserver
     @server = N'SV_BENTHANH', @srvproduct = N'',
     @provider = N'SQLNCLI', @datasrc = N'sql1';
EXEC master.dbo.sp_addlinkedsrvlogin
     @rmtsrvname = N'SV_BENTHANH', @useself = N'False',
     @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'YourStrong!Passw0rd1';

EXEC master.dbo.sp_addlinkedserver
     @server = N'SV_TONGHOP', @srvproduct = N'',
     @provider = N'SQLNCLI', @datasrc = N'sql3';
EXEC master.dbo.sp_addlinkedsrvlogin
     @rmtsrvname = N'SV_TONGHOP', @useself = N'False',
     @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'YourStrong!Passw0rd1';

EXEC master.dbo.sp_serveroption @server = N'SV_BENTHANH', @optname = N'rpc out', @optvalue = N'true';
EXEC master.dbo.sp_serveroption @server = N'SV_TONGHOP', @optname = N'rpc out', @optvalue = N'true';
GO

/* ============ Chạy trên SERVER3 (sql3) ============ */
EXEC master.dbo.sp_addlinkedserver
     @server = N'SV_BENTHANH', @srvproduct = N'',
     @provider = N'SQLNCLI', @datasrc = N'sql1';
EXEC master.dbo.sp_addlinkedsrvlogin
     @rmtsrvname = N'SV_BENTHANH', @useself = N'False',
     @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'YourStrong!Passw0rd1';

EXEC master.dbo.sp_addlinkedserver
     @server = N'SV_TANDINH', @srvproduct = N'',
     @provider = N'SQLNCLI', @datasrc = N'sql2';
EXEC master.dbo.sp_addlinkedsrvlogin
     @rmtsrvname = N'SV_TANDINH', @useself = N'False',
     @locallogin = NULL, @rmtuser = N'sa', @rmtpassword = N'YourStrong!Passw0rd1';

EXEC master.dbo.sp_serveroption @server = N'SV_BENTHANH', @optname = N'rpc out', @optvalue = N'true';
EXEC master.dbo.sp_serveroption @server = N'SV_TANDINH', @optname = N'rpc out', @optvalue = N'true';
GO
