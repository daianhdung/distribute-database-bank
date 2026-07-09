/* ============================================================
   SERVER GOC / SOURCE MANIFEST
   Mục đích:
     - Là 1 điểm tham chiếu duy nhất cho toàn bộ SP của bài.
     - Không thay thế 3 server vận hành (sql1/sql2/sql3).
     - Dùng để báo cáo rằng code được viết một lần, sau đó phát xuống
       các site phân mảnh.

   Cách dùng:
     - Mở bằng SQLCMD mode nếu muốn dùng các dòng :r.
     - Hoặc đọc như 1 checklist deploy/source-of-truth.
   ============================================================ */

/* SP giao dịch */
-- :r ./07_sp_giaodich/sp_GoiTien.sql
-- :r ./07_sp_giaodich/sp_RutTien.sql
-- :r ./07_sp_giaodich/sp_ChuyenTien.sql
-- :r ./07_sp_giaodich/sp_ChuyenNhanVien.sql
-- :r ./07_sp_giaodich/sp_PhuHoiNhanVien.sql

/* SP báo cáo */
-- :r ./08_sp_baocao/sp_SaoKe.sql
-- :r ./08_sp_baocao/sp_LietKeTaiKhoanMo.sql
-- :r ./08_sp_baocao/sp_DSKhachHang.sql

/* SP phân quyền */
-- :r ./09_phanquyen/sp_GetNhom.sql
-- :r ./09_phanquyen/sp_TaoLogin.sql
-- :r ./09_phanquyen/sp_SaoKe_KH.sql

/* Ghi chú triển khai:
   1. Các script SP ở trên đã được tách riêng theo từng procedure.
   2. Chạy 3 script site (`01`, `02`, `03`) cho dữ liệu nền.
   3. Chạy `04`, `05`, `06` để dựng linked server, view/trigger, replication.
   4. Chạy `07`, `08`, `09` trên từng site để tạo SP đồng nhất.
   5. Nếu cần trình bày "server gốc", dùng file này làm điểm
      hội tụ nguồn code, còn runtime vẫn là 3 site phân mảnh.
*/