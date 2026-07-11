/* ============================================================
   SERVER GỐC — MANIFEST DEPLOY TOÀN BỘ STORED PROCEDURE
   Nguyên tắc: SP viết MỘT LẦN (mỗi proc 1 file trong 07/08/09),
   file này là điểm hội tụ nguồn code, đẩy nguyên bộ xuống từng
   site phân mảnh. Site nào cũng nhận đúng cùng một bộ SP —
   khác biệt per-site nằm ở dbo.THAMSO và các SYNONYM (file 04),
   không nằm trong thân SP.

   CÁCH CHẠY (bắt buộc SQLCMD mode, đứng tại thư mục sql/):
     docker exec -i sql1 ... sqlcmd  ->  không dùng được :r qua stdin,
     nên chạy từ máy host bằng sqlcmd cài sẵn hoặc SSMS:
       sqlcmd -S localhost,14331 -U sa -P 'YourStrong!Passw0rd1' -C -i 10_server_goc.sql
       sqlcmd -S localhost,14332 -U sa -P 'YourStrong!Passw0rd1' -C -i 10_server_goc.sql
     (SSMS: mở file, bật Query > SQLCMD Mode, kết nối từng server rồi F5.
      Lưu ý :r resolve đường dẫn theo THƯ MỤC LÀM VIỆC của sqlcmd —
      phải cd vào thư mục sql/ trước khi chạy.)

   Điều kiện trước đó: 01/02 (bảng + THAMSO), 04 (linked server +
   synonym), 05 (view), 09 (role — SP có GRANT tới role).
   ============================================================ */

/* SP giao dịch (phần A) */
:r ./07_sp_giaodich/sp_GoiTien.sql
:r ./07_sp_giaodich/sp_RutTien.sql
:r ./07_sp_giaodich/sp_ChuyenTien.sql
:r ./07_sp_giaodich/sp_ChuyenNhanVien.sql
:r ./07_sp_giaodich/sp_PhuHoiNhanVien.sql

/* SP báo cáo (phần B) */
:r ./08_sp_baocao/sp_SaoKe.sql
:r ./08_sp_baocao/sp_LietKeTaiKhoanMo.sql
:r ./08_sp_baocao/sp_DSKhachHang.sql

/* SP phân quyền (phần C — hạ tầng role nằm ở 09_phanquyen.sql) */
:r ./09_phanquyen/sp_GetNhom.sql
:r ./09_phanquyen/sp_TaoLogin.sql
:r ./09_phanquyen/sp_SaoKe_KH.sql
