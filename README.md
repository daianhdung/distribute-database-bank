# Đồ án CSDL Phân Tán — Đề 3 NGÂN HÀNG

## Kiến trúc

| Server | Container | Cổng host | Nội dung |
|---|---|---|---|
| SERVER1 | sql1 | 14331 | Mảnh BENTHANH (Publisher + Distributor) |
| SERVER2 | sql2 | 14332 | Mảnh TANDINH (Publisher + Distributor) |
| SERVER3 | sql3 | 14333 | KH cả 2 chi nhánh (Subscriber) |

Thiết kế phân mảnh chi tiết: `docs/01_ThietKe_PhanManh.md` (chép vào báo cáo được).

## Tổ chức code theo nguyên tắc "viết ở server gốc, đẩy xuống site"

- **Mỗi procedure 1 file** trong `sql/07_sp_giaodich/`, `sql/08_sp_baocao/`, `sql/09_phanquyen/` — thân SP **không chứa tên server nào**, mọi khác biệt per-site nằm ở bảng `dbo.THAMSO` (file 01/02) và các SYNONYM `*_Remote` (file 04).
- `sql/10_server_goc.sql` = manifest gốc: `:r` toàn bộ SP, chạy nguyên văn trên từng site để deploy cùng một bộ code.
- `sql/09_phanquyen.sql` chỉ còn hạ tầng (server/database role, `LOGIN_KH`, TRUSTWORTHY); `sql/11_demo_logins.sql` tạo login mẫu sau cùng.

## Thứ tự chạy

```bash
# 1. Bật 3 server (compose ở thư mục cha, đã bật SQL Agent + MSDTC)
cd .. && docker compose up -d sql1 sql2 sql3

PW='YourStrong!Passw0rd1'
SQL () { docker exec -i "$1" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$PW" -C -i /dev/stdin; }

# 2. Tạo mảnh + dữ liệu mẫu + THAMSO
SQL sql1 < DoAn_NGANHANG/sql/01_server1_BENTHANH.sql
SQL sql2 < DoAn_NGANHANG/sql/02_server2_TANDINH.sql
SQL sql3 < DoAn_NGANHANG/sql/03_server3_TONGHOP.sql

# 3. Linked servers + synonym: chạy đúng KHỐI tương ứng trong 04 trên từng server
# 4. View + trigger (05): chạy NGUYÊN VĂN trên cả sql1 và sql2 (đã dùng synonym)
SQL sql1 < DoAn_NGANHANG/sql/05_views_triggers.sql
SQL sql2 < DoAn_NGANHANG/sql/05_views_triggers.sql
# 5. Replication (06): khối SERVER1 trên sql1, khối SERVER2 (comment) trên sql2
#    (hoặc làm bằng SSMS GUI để chụp hình Publication/Subscription cho báo cáo)
# 6. Hạ tầng phân quyền (09): chạy nguyên văn trên cả sql1 và sql2
SQL sql1 < DoAn_NGANHANG/sql/09_phanquyen.sql
SQL sql2 < DoAn_NGANHANG/sql/09_phanquyen.sql

# 7. DEPLOY TOÀN BỘ SP từ manifest gốc (file 10 dùng :r nên phải chạy
#    trong container với thư mục sql/ copy vào, hoặc SSMS SQLCMD Mode)
docker cp DoAn_NGANHANG/sql sql1:/tmp/sql
docker cp DoAn_NGANHANG/sql sql2:/tmp/sql
docker exec -w /tmp/sql sql1 /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$PW" -C -i 10_server_goc.sql
docker exec -w /tmp/sql sql2 /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$PW" -C -i 10_server_goc.sql

# 8. Login demo (sau cùng — cần sp_TaoLogin có mặt ở cả 2 server)
SQL sql1 < DoAn_NGANHANG/sql/11_demo_logins.sql
```

Ghi chú SSMS/Azure Data Studio: kết nối `localhost,14331 / 14332 / 14333`, user `sa`.

## Ghi chú kỹ thuật

- **Chuyển tiền khác chi nhánh** dùng `BEGIN DISTRIBUTED TRANSACTION` (2PC qua MSDTC). Compose đã set `MSSQL_RPC_PORT`, `MSSQL_DTC_TCP_PORT`. Nếu MSDTC trong docker trục trặc, demo giao dịch phân tán trên máy Windows 2 instance, hoặc demo chuyển tiền cùng chi nhánh (nhánh cục bộ của SP vẫn chạy).
- **Replication cần SQL Server Agent** — compose đã bật `MSSQL_AGENT_ENABLED=true`. Chụp hình cho báo cáo: SSMS > Replication > Local Publications/Subscriptions.
- **Chưa cấu hình replication vẫn demo được app**: mở comment khối FALLBACK trong `03_server3_TONGHOP.sql` để nạp tay KH về server3 qua linked server.
- **Sao kê** phải dùng view `V_GD_CHUYENTIEN_ALL` (hợp 2 mảnh) vì bản ghi chuyển tiền nằm ở mảnh của TK chuyển — tiền "nhận về" của TK cục bộ có thể nằm ở server kia.

## Phân quyền (phần C) — dùng cho form đăng nhập

| Nhóm | Mức server | Mức DB | Được làm |
|---|---|---|---|
| NganHang | server role `R_NGANHANG` (tồn tại trên cả sql1, sql2) | `r_NganHang` (SELECT + EXEC SP báo cáo) | Chọn chi nhánh bất kỳ → app đổi connection string sang server tương ứng; xem mọi báo cáo; tạo login cùng nhóm |
| ChiNhanh | server role `R_CHINHANH` (chỉ trên server chi nhánh đó) | `r_ChiNhanh` (CRUD + EXEC toàn bộ) | Toàn quyền trên chi nhánh đăng nhập; tạo login cùng nhóm |
| KhachHang | không | `r_KhachHang` (chỉ EXEC `sp_SaoKe_KH`) | Chỉ xem sao kê TK của mình (bảng `LOGIN_KH` ánh xạ login → CMND) |

Luồng app: đăng nhập bằng login SQL → gọi `sp_GetNhom` → bật/tắt menu theo nhóm → NganHang chọn chi nhánh thì connect server mảnh đó. Tạo login mới trong app = gọi `sp_TaoLogin` (tự kiểm tra người gọi có quyền tạo nhóm đó không; login NganHang tự nhân sang server kia).

Login demo có sẵn: `admin_nh/Admin@123` (NganHang), `nv_cn/ChiNhanh@123` (ChiNhanh), `kh_an/KhachHang@123` (KhachHang của CMND 0251111111).

## Kịch bản demo nhanh

```sql
-- sql1: chuyển 300k từ TK0000001 (BENTHANH) sang TK0000006 (TANDINH) — 2PC
EXEC NGANHANG.dbo.sp_ChuyenTien N'TK0000001', N'TK0000006', 300000, N'NV01';

-- sql1: sao kê TK0000001 (thấy cả Gởi/Rút/Chuyển)
EXEC NGANHANG.dbo.sp_SaoKe N'TK0000001', '2026-01-01', '2026-12-31';

-- sql2: sao kê TK0000004 — dòng "Nhận tiền 500.000" lấy từ server1 qua view
EXEC NGANHANG.dbo.sp_SaoKe N'TK0000004', '2026-01-01', '2026-12-31';

-- sql1: chuyển NV03 sang TANDINH (di chuyển dòng giữa 2 mảnh, 2PC)
EXEC NGANHANG.dbo.sp_ChuyenNhanVien N'NV03', N'TANDINH';

-- các trường hợp báo lỗi để chụp hình báo cáo:
EXEC NGANHANG.dbo.sp_RutTien N'TK0000003', 99000000, N'NV01';  -- số dư không đủ
EXEC NGANHANG.dbo.sp_GoiTien N'TK0000003', 50000, N'NV01';     -- dưới 100k
INSERT NGANHANG.dbo.KhachHang VALUES (N'0252222221', N'A', N'B', N'C', '2020-01-01', NULL, N'Nam', N'BENTHANH');
-- ^ trigger chặn: CMND đã tồn tại ở chi nhánh khác
```
