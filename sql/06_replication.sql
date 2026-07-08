/* ============================================================
   REPLICATION (transactional) — KhachHang đổ về SERVER3
     SERVER1 = Publisher + Distributor, publication PUB_KH_BENTHANH
     SERVER2 = Publisher + Distributor, publication PUB_KH_TANDINH
     SERVER3 = Subscriber (push subscription)
   Yêu cầu: SQL Server Agent đang chạy (MSSQL_AGENT_ENABLED=true).
   Có thể làm bằng SSMS (Replication > New Publication) để chụp
   hình cho báo cáo — script dưới đây là bản T-SQL tương đương.
   ============================================================ */

/* ##################### Chạy trên SERVER1 ##################### */
USE master;
EXEC sp_adddistributor @distributor = @@SERVERNAME, @password = N'YourStrong!Passw0rd1';
EXEC sp_adddistributiondb @database = N'distribution', @security_mode = 1;
EXEC sp_adddistpublisher
     @publisher = @@SERVERNAME, @distribution_db = N'distribution',
     @working_directory = N'/var/opt/mssql/data/repldata', @security_mode = 1;
GO
EXEC NGANHANG.dbo.sp_replicationdboption
     @dbname = N'NGANHANG', @optname = N'publish', @value = N'true';
GO
USE NGANHANG;
EXEC sp_addpublication
     @publication = N'PUB_KH_BENTHANH', @description = N'KH dang ky tai BENTHANH',
     @sync_method = N'concurrent', @repl_freq = N'continuous',
     @status = N'active', @allow_push = N'true', @independent_agent = N'true';
EXEC sp_addpublication_snapshot
     @publication = N'PUB_KH_BENTHANH', @frequency_type = 1;  -- chạy 1 lần
GO
/* Article KhachHang, lọc ngang theo vị từ phân mảnh.
   @pre_creation_cmd='none': bảng đích trên SERVER3 đã tạo sẵn,
   không drop để publication kia không mất dữ liệu. */
EXEC sp_addarticle
     @publication = N'PUB_KH_BENTHANH', @article = N'KhachHang',
     @source_owner = N'dbo', @source_object = N'KhachHang',
     @type = N'logbased', @pre_creation_cmd = N'none';
EXEC sp_articlefilter
     @publication = N'PUB_KH_BENTHANH', @article = N'KhachHang',
     @filter_name = N'FLT_KhachHang_BT',
     @filter_clause = N'MACN = N''BENTHANH''';
EXEC sp_articleview
     @publication = N'PUB_KH_BENTHANH', @article = N'KhachHang',
     @view_name = N'VW_KhachHang_BT',
     @filter_clause = N'MACN = N''BENTHANH''';
GO
EXEC sp_addsubscription
     @publication = N'PUB_KH_BENTHANH', @subscriber = N'sql3',
     @destination_db = N'NGANHANG', @subscription_type = N'Push',
     @sync_type = N'automatic';
EXEC sp_addpushsubscription_agent
     @publication = N'PUB_KH_BENTHANH', @subscriber = N'sql3',
     @subscriber_db = N'NGANHANG', @subscriber_security_mode = 0,
     @subscriber_login = N'sa', @subscriber_password = N'YourStrong!Passw0rd1';
GO
EXEC sp_startpublication_snapshot @publication = N'PUB_KH_BENTHANH';
GO


/* ##################### Chạy trên SERVER2 ##################### */
/*
USE master;
EXEC sp_adddistributor @distributor = @@SERVERNAME, @password = N'YourStrong!Passw0rd1';
EXEC sp_adddistributiondb @database = N'distribution', @security_mode = 1;
EXEC sp_adddistpublisher
     @publisher = @@SERVERNAME, @distribution_db = N'distribution',
     @working_directory = N'/var/opt/mssql/data/repldata', @security_mode = 1;
GO
EXEC NGANHANG.dbo.sp_replicationdboption
     @dbname = N'NGANHANG', @optname = N'publish', @value = N'true';
GO
USE NGANHANG;
EXEC sp_addpublication
     @publication = N'PUB_KH_TANDINH', @description = N'KH dang ky tai TANDINH',
     @sync_method = N'concurrent', @repl_freq = N'continuous',
     @status = N'active', @allow_push = N'true', @independent_agent = N'true';
EXEC sp_addpublication_snapshot
     @publication = N'PUB_KH_TANDINH', @frequency_type = 1;
GO
EXEC sp_addarticle
     @publication = N'PUB_KH_TANDINH', @article = N'KhachHang',
     @source_owner = N'dbo', @source_object = N'KhachHang',
     @type = N'logbased', @pre_creation_cmd = N'none';
EXEC sp_articlefilter
     @publication = N'PUB_KH_TANDINH', @article = N'KhachHang',
     @filter_name = N'FLT_KhachHang_TD',
     @filter_clause = N'MACN = N''TANDINH''';
EXEC sp_articleview
     @publication = N'PUB_KH_TANDINH', @article = N'KhachHang',
     @view_name = N'VW_KhachHang_TD',
     @filter_clause = N'MACN = N''TANDINH''';
GO
EXEC sp_addsubscription
     @publication = N'PUB_KH_TANDINH', @subscriber = N'sql3',
     @destination_db = N'NGANHANG', @subscription_type = N'Push',
     @sync_type = N'automatic';
EXEC sp_addpushsubscription_agent
     @publication = N'PUB_KH_TANDINH', @subscriber = N'sql3',
     @subscriber_db = N'NGANHANG', @subscriber_security_mode = 0,
     @subscriber_login = N'sa', @subscriber_password = N'YourStrong!Passw0rd1';
GO
EXEC sp_startpublication_snapshot @publication = N'PUB_KH_TANDINH';
GO
*/

/* Kiểm tra: trên SERVER3 chạy
   SELECT MACN, COUNT(*) FROM NGANHANG.dbo.KhachHang GROUP BY MACN;
   -> phải thấy KH của cả BENTHANH lẫn TANDINH. */
