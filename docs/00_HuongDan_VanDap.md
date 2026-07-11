# TÀI LIỆU TỔNG HỢP — ĐỒ ÁN CSDL PHÂN TÁN ĐỀ 3 (NGÂN HÀNG)
### Dùng để: hiểu bài làm, chạy demo, thuyết trình, trả lời vấn đáp

---

# PHẦN I. ĐÃ LÀM RA NHỮNG GÌ

## 1. Bức tranh tổng thể

Đề bài yêu cầu: lấy CSDL `NGANHANG` (1 ngân hàng, 2 chi nhánh **BENTHANH** và **TANDINH**) rồi **chia nhỏ (phân mảnh) ra 3 server**:

```
                    ┌──────────────────────────────────────────┐
                    │              ỨNG DỤNG (C# WinForms)       │
                    │   đăng nhập → biết nhóm quyền → nối vào   │
                    │          đúng server bên dưới             │
                    └───────┬──────────────┬──────────────┬────┘
                            │              │              │
                    ┌───────▼──────┐ ┌─────▼────────┐ ┌───▼──────────┐
                    │   SERVER1    │ │   SERVER2    │ │   SERVER3    │
                    │ (sql1:14331) │ │ (sql2:14332) │ │ (sql3:14333) │
                    │ Mảnh BENTHANH│ │ Mảnh TANDINH │ │  Tổng hợp KH │
                    │  KH, NV, TK, │ │  KH, NV, TK, │ │  của CẢ 2    │
                    │  giao dịch   │ │  giao dịch   │ │  chi nhánh   │
                    │ của Bến Thành│ │ của Tân Định │ │(nhận qua     │
                    │              │ │              │ │ replication) │
                    └──────┬───────┘ └──────┬───────┘ └──────────────┘
                           │   linked server │
                           └────────◄───────►┘
                        (2 server "nhìn thấy" nhau để:
                         chuyển tiền chéo, kiểm tra ràng buộc,
                         sao kê gộp dữ liệu 2 nơi)
```

- **SERVER1, SERVER2**: mỗi server giữ **một mảnh** — dữ liệu của đúng 1 chi nhánh. Đây là nơi nghiệp vụ diễn ra (mở TK, gửi/rút/chuyển tiền).
- **SERVER3**: chỉ giữ **danh sách khách hàng của cả 2 chi nhánh**, dữ liệu tự động chảy về nhờ **replication** (nhân bản). Server này phục vụ tra cứu/tổng hợp.

## 2. Danh sách file đã tạo và vai trò từng file

| # | File | Chạy ở đâu | Vai trò |
|---|---|---|---|
| — | `../docker-compose.yml` (đã sửa) | máy bạn | Dựng 3 SQL Server bằng Docker. Đã bật thêm 2 thứ: **SQL Server Agent** (bắt buộc để replication chạy) và **MSDTC** (bắt buộc để giao dịch phân tán 2 server chạy) |
| 1 | `docs/01_ThietKe_PhanManh.md` | — (tài liệu) | Bản thiết kế phân mảnh: bảng nào chia thế nào, tại sao. **Chép vào chương thiết kế của báo cáo** |
| 2 | `sql/01_server1_BENTHANH.sql` | SERVER1 | Tạo database + 6 bảng (mảnh BENTHANH) + dữ liệu mẫu |
| 3 | `sql/02_server2_TANDINH.sql` | SERVER2 | Y hệt file trên nhưng cho mảnh TANDINH |
| 4 | `sql/03_server3_TONGHOP.sql` | SERVER3 | Tạo bảng `ChiNhanh` + `KhachHang` (rỗng — chờ replication đổ dữ liệu về) |
| 5 | `sql/04_linked_servers.sql` | cả 3 server | Khai báo "đường dây nóng" giữa các server (linked server) + **SYNONYM `*_Remote`** — tên cục bộ trỏ sang bảng server kia, là lớp cấu hình per-site để mọi code phía trên viết 1 lần |
| 6 | `sql/05_views_triggers.sql` | SERVER1 + SERVER2 | View toàn cục (`V_..._ALL` = gộp dữ liệu 2 mảnh) + 3 trigger giữ ràng buộc xuyên server — **chạy nguyên văn cả 2 server** (dùng synonym, không hard-code tên server) |
| 7 | `sql/06_replication.sql` | SERVER1 + SERVER2 | Cấu hình replication đẩy `KhachHang` về SERVER3 |
| 8 | `sql/07_sp_giaodich/` (5 file, mỗi SP 1 file) | qua manifest 10 | Gửi tiền, rút tiền, chuyển tiền (2PC), chuyển nhân viên (2PC), phục hồi nhân viên — thân SP đọc `dbo.THAMSO` thay vì hard-code server |
| 9 | `sql/08_sp_baocao/` (3 file) | qua manifest 10 | 3 SP báo cáo phần B: sao kê, liệt kê TK mở, DS khách hàng (kèm GRANT ngay trong file) |
| 10 | `sql/09_phanquyen.sql` | SERVER1 + SERVER2 | **Chỉ hạ tầng** phần C: server/database role, bảng `LOGIN_KH`, TRUSTWORTHY — chạy nguyên văn |
| 11 | `sql/09_phanquyen/` (3 file) | qua manifest 10 | 3 SP phần C: `sp_GetNhom`, `sp_TaoLogin`, `sp_SaoKe_KH` |
| 12 | `sql/10_server_goc.sql` | SERVER1 + SERVER2 | **Manifest server gốc**: `:r` toàn bộ 11 SP — điểm deploy duy nhất, mọi site nhận cùng một bộ code |
| 13 | `sql/11_demo_logins.sql` | SERVER1, chạy sau cùng | Tạo 3 login demo qua `sp_TaoLogin` |
| 14 | `README.md` | — | Thứ tự chạy + kịch bản demo nhanh |

## 3. Khớp nối giữa các file (file nào phụ thuộc file nào)

```
docker-compose.yml  ──dựng──►  sql1, sql2, sql3 (3 container SQL Server)
        │
        ▼  (phải chạy trước tiên)
01 / 02 / 03  ──tạo──►  database NGANHANG + bảng + dữ liệu trên từng server
        │
        ▼  (bảng phải có trước thì linked server mới có gì để truy vấn;
            01/02 còn nạp dbo.THAMSO — cấu hình per-site cho SP)
04_linked_servers  ──tạo──►  tên SV_BENTHANH / SV_TANDINH / SV_TONGHOP
        │                    + SYNONYM *_Remote (trỏ sang bảng server kia)
        │
        ▼  (view/trigger chỉ gọi tên synonym -> cùng 1 văn bản chạy mọi site)
05_views_triggers  ──tạo──►  V_KhachHang_ALL, V_TaiKhoan_ALL,
        │                    V_GD_CHUYENTIEN_ALL + 3 trigger
        │
        ├──► 06_replication:  đẩy KhachHang về server3 (độc lập nhánh dưới)
        │
        ▼  (role phải có trước, vì file SP có GRANT tới role)
09_phanquyen (hạ tầng)  ──►  R_NGANHANG/R_CHINHANH, r_*, LOGIN_KH
        │
        ▼  (deploy SP: 1 manifest kéo 11 file, chạy y hệt trên 2 site)
10_server_goc  ──:r──►  07_sp_giaodich/*  (sp_ChuyenTien đọc THAMSO,
        │                trigger file 05 tự kiểm tra khi SP insert)
        │               08_sp_baocao/*    (sp_SaoKe dùng V_GD_CHUYENTIEN_ALL)
        │               09_phanquyen/*    (sp_SaoKe_KH gọi sp_SaoKe;
        │                sp_TaoLogin gọi chính nó trên server kia qua THAMSO)
        ▼
11_demo_logins  ──►  gọi sp_TaoLogin tạo admin_nh / nv_cn / kh_an
```

**Tóm tắt bằng lời:** compose dựng máy → 01-03 tạo dữ liệu + `THAMSO` → 04 nối dây (linked server) và đặt "biệt danh" (synonym) cho bảng server kia → 05 tạo "kính nhìn xuyên server" (view) và "hàng rào" (trigger) → 06 bật dòng chảy dữ liệu về server3 → 09 dựng khung quyền → 10 deploy toàn bộ SP từ manifest gốc → 11 tạo login demo. **Sai thứ tự là lỗi** (chạy 05 trước 04 → "could not find object KhachHang_Remote"; chạy 10 trước 09 → GRANT tới role chưa tồn tại).

**Vì sao SP viết 1 lần chạy được mọi site?** Thân SP không chứa tên server nào. Hai chỗ "khác nhau giữa các site" bị đẩy xuống tầng cấu hình: bảng `dbo.THAMSO` (MACN cục bộ + tên linked server kia — SP đọc lúc chạy) và SYNONYM `*_Remote` (view/trigger dùng lúc tạo). Đây chính là nguyên tắc "viết SP ở server gốc rồi đẩy xuống site phân mảnh": `10_server_goc.sql` là điểm hội tụ, các site chỉ nhận bản sao.

---

# PHẦN II. GIẢI THÍCH ĐỊNH NGHĨA — KÈM "TRONG BÀI NÀY LÀ GÌ"

> Đây là phần quan trọng nhất khi vấn đáp: mỗi khái niệm nêu **định nghĩa** + **chỗ dùng cụ thể trong bài**.

## 1. Phân mảnh (Fragmentation)

**Định nghĩa:** chia 1 quan hệ (bảng) thành nhiều mảnh nhỏ đặt ở các trạm khác nhau, sao cho hợp các mảnh khôi phục lại được bảng gốc.

Một phép phân mảnh đúng phải thỏa **3 tính chất**:
1. **Tính đầy đủ (completeness):** mỗi bộ (dòng) của bảng gốc phải nằm trong ít nhất 1 mảnh — không mất dữ liệu.
2. **Tính tái tạo (reconstruction):** có phép toán (với phân mảnh ngang là phép **hợp ∪**) ghép các mảnh lại ra đúng bảng gốc.
3. **Tính rời nhau (disjointness):** 1 dòng không nằm ở 2 mảnh (trừ khi cố tình nhân bản).

**Trong bài:** `KhachHang` chia 2 mảnh theo `MACN`. Đầy đủ vì mọi KH đều có `MACN` ∈ {BENTHANH, TANDINH} (cột NOT NULL + FK). Rời nhau vì đề cho "1 KH chỉ đăng ký 1 chi nhánh". Tái tạo: `KhachHang = mảnh_BT ∪ mảnh_TD` — chính là bảng trên SERVER3.

## 2. Phân mảnh ngang chính (Primary Horizontal Fragmentation)

**Định nghĩa:** chia bảng **theo dòng**, dùng phép chọn σ (selection) với 1 vị từ (điều kiện) trên chính bảng đó.

**Trong bài:** 3 bảng chia kiểu này, vị từ là `MACN`:
```
KhachHang_BT = σ (MACN='BENTHANH') KhachHang     → SERVER1
NhanVien_BT  = σ (MACN='BENTHANH') NhanVien      → SERVER1
TaiKhoan_BT  = σ (MACN='BENTHANH') TaiKhoan      → SERVER1
(TANDINH tương tự → SERVER2)
```
Trong SQL, vị từ này được "đóng đinh" bằng `CONSTRAINT CK_KH_Manh CHECK (MACN = N'BENTHANH')` — server BENTHANH **từ chối** dòng của chi nhánh khác. Vừa là tài liệu sống của vị từ phân mảnh, vừa chống ghi nhầm mảnh.

## 3. Phân mảnh ngang dẫn xuất (Derived Horizontal Fragmentation)

**Định nghĩa:** bảng con không có cột điều kiện để tự chia, nên chia **"ăn theo"** bảng cha đã phân mảnh, bằng phép **nửa kết ⋉ (semi-join)**: dòng con đi theo mảnh chứa dòng cha mà nó tham chiếu.

**Trong bài:** `GD_GOIRUT` và `GD_CHUYENTIEN` **không có cột MACN** → không tự chia được. Chia theo bảng cha `TaiKhoan`:
```
GD_GOIRUT_BT     = GD_GOIRUT     ⋉ (SOTK)        TaiKhoan_BT
GD_CHUYENTIEN_BT = GD_CHUYENTIEN ⋉ (SOTK_CHUYEN) TaiKhoan_BT
```
Nghĩa là: giao dịch nằm ở server nào thì **tài khoản của nó nằm ở server đó**.

**Vì sao chọn dẫn xuất theo `TaiKhoan` mà không theo `NhanVien`?** (câu hỏi vấn đáp kinh điển)
- Gửi/rút/chuyển đều phải **cập nhật `SODU` của tài khoản**. Nếu giao dịch nằm cùng server với TK → update số dư + ghi nhật ký là **1 giao dịch cục bộ**, nhanh, không cần 2PC.
- FK `GD_GOIRUT.SOTK → TaiKhoan.SOTK` luôn thỏa **trong nội bộ mảnh** → giữ được khóa ngoại thật.
- Nếu chia theo `NhanVien` (nơi NV làm việc): TK có thể ở server khác → mọi giao dịch gửi/rút đều thành giao dịch phân tán → chậm và phức tạp vô ích.

**Cây dẫn xuất** (vẽ vào báo cáo — thể hiện "ai ăn theo ai"):
```
                ChiNhanh (nhân bản toàn phần)
                     │ σ MACN
     ┌───────────────┼───────────────┐
KhachHang_i      NhanVien_i      TaiKhoan_i
                                     │ ⋉ SOTK / SOTK_CHUYEN
                              ┌──────┴──────┐
                        GD_GOIRUT_i   GD_CHUYENTIEN_i
```

## 4. Nhân bản (Replication) — bảng `ChiNhanh` và SERVER3

**Định nghĩa:** cùng 1 dữ liệu được **chép ra nhiều trạm**. Đánh đổi: đọc nhanh, sẵn sàng cao ↔ ghi phải đồng bộ nhiều nơi.

**Trong bài dùng 2 chỗ:**
- `ChiNhanh` **nhân bản toàn phần tĩnh** lên cả 3 server: bảng bé (2 dòng), gần như không đổi, mọi bảng khác FK tới nó → chép hẳn ra cho FK cục bộ hoạt động.
- `KhachHang` → SERVER3 bằng **SQL Server Transactional Replication** (nhân bản giao dịch): mọi INSERT/UPDATE/DELETE trên mảnh nguồn được đọc từ **transaction log** rồi phát lại sang subscriber gần như tức thời.

**3 vai trò trong replication của SQL Server** (báo cáo yêu cầu chỉ rõ):
- **Publisher** (nhà xuất bản): server sở hữu dữ liệu gốc, "đăng" dữ liệu lên. Trong bài: **SERVER1 và SERVER2**.
- **Distributor** (nhà phân phối): trung gian lưu tạm các thay đổi (database `distribution`) rồi chuyển đi. Trong bài: **mỗi publisher tự làm distributor cho mình** (local distributor).
- **Subscriber** (người đăng ký): server nhận dữ liệu. Trong bài: **SERVER3**, nhận 2 publication `PUB_KH_BENTHANH` + `PUB_KH_TANDINH` đổ chung vào 1 bảng `KhachHang`.
- **Article** (bài báo): đơn vị được publish — 1 bảng/1 phần bảng. Trong bài: article `KhachHang` **có lọc ngang** `filter_clause = MACN='BENTHANH'` — chính vị từ phân mảnh xuất hiện lần nữa ở tầng replication.
- **Push subscription**: distributor chủ động **đẩy** dữ liệu sang subscriber (ngược với pull — subscriber tự kéo).

Hai mảnh **rời nhau theo MACN** nên đổ chung 1 bảng không bao giờ đụng khóa chính — đây là lý do tính rời nhau quan trọng trong thực tế.

## 5. Linked Server và truy vấn phân tán

**Định nghĩa:** khai báo trong SQL Server cho phép server A thực hiện truy vấn trên server B như bảng của mình, qua tên 4 phần: `[TênLink].[Database].[Schema].[Bảng]`.

**Trong bài:** `SV_BENTHANH`, `SV_TANDINH`, `SV_TONGHOP` (file 04). Dùng ở:
- **SYNONYM** `*_Remote` (cũng ở file 04): bí danh cục bộ trỏ sang bảng server kia, ví dụ trên server1 `dbo.TaiKhoan_Remote → SV_TANDINH.NGANHANG.dbo.TaiKhoan`. Nhờ đó view/trigger chỉ gọi tên bí danh, không dính tên server.
- View toàn cục: `V_TaiKhoan_ALL = TaiKhoan (local) ∪ TaiKhoan_Remote`
- `sp_ChuyenTien` cộng tiền vào TK ở server kia (đọc tên linked server từ `dbo.THAMSO`)
- Trigger kiểm tra CMND/số TK bên server kia
- `rpc out = true`: cho phép **gọi thủ tục** của server kia (dùng khi `sp_TaoLogin` tự nhân login sang server còn lại).

**Nếu cần giải thích "server gốc":** đây là điểm hội tụ nguồn code/SP để phát hành và kiểm tra một chỗ, không phải nơi chạy nghiệp vụ lâu dài. Trong repo, file chỉ mục là `sql/10_server_goc.sql`.

**View toàn cục = "trong suốt phân tán" (distribution transparency):** người dùng/app truy vấn `V_TaiKhoan_ALL` như 1 bảng bình thường, **không cần biết** dữ liệu thật nằm rải 2 server. Đây là mục tiêu lớn của CSDL phân tán: che giấu vị trí dữ liệu.

## 6. Giao dịch phân tán và 2PC (Two-Phase Commit)

**Định nghĩa:** giao dịch cập nhật dữ liệu ở **≥ 2 server**, phải đảm bảo **nguyên tử toàn cục**: hoặc tất cả server cùng commit, hoặc tất cả cùng rollback.

**Giao thức 2 pha (2PC):** có 1 điều phối viên (coordinator — ở đây là **MSDTC**, Microsoft Distributed Transaction Coordinator):
- **Pha 1 — chuẩn bị (prepare/voting):** coordinator hỏi từng server "commit được không?"; mỗi server ghi log, khóa tài nguyên, trả lời YES/NO.
- **Pha 2 — quyết định (commit/abort):** tất cả YES → coordinator ra lệnh commit toàn bộ; chỉ cần 1 NO (hoặc mất kết nối) → rollback toàn bộ.

**Trong bài — `sp_ChuyenTien` (file 07), tình huống TK nhận ở chi nhánh kia:**
```sql
BEGIN DISTRIBUTED TRANSACTION;
    UPDATE dbo.TaiKhoan SET SODU = SODU - @sotien ...            -- trừ tiền: server này
    UPDATE SV_TANDINH.NGANHANG.dbo.TaiKhoan SET SODU = SODU + ... -- cộng tiền: server kia
    INSERT dbo.GD_CHUYENTIEN ...                                  -- ghi nhật ký: server này
COMMIT;   -- MSDTC chạy 2PC ngầm bên dưới
```
Nếu không có 2PC: trừ tiền xong, server kia chết trước khi cộng → **tiền bốc hơi**. 2PC bảo đảm không bao giờ xảy ra: một bên hỏng thì bên trừ tiền cũng rollback.

`sp_ChuyenNhanVien` cũng dùng 2PC: chèn NV vào mảnh mới + xóa (hoặc xóa mềm) ở mảnh cũ phải là 1 khối nguyên tử — không thì NV tồn tại 2 nơi hoặc biến mất.

## 7. Ràng buộc toàn cục — vì sao cần trigger thay FK

**Vấn đề cốt lõi:** FK, PK, UNIQUE của SQL Server **chỉ hiệu lực trong 1 database**. Phân mảnh xong, nhiều ràng buộc "gãy" vì 2 đầu tham chiếu nằm 2 server:

| Ràng buộc gốc | Vì sao gãy | Vá bằng gì (file 05) |
|---|---|---|
| `TaiKhoan.CMND → KhachHang.CMND` | KH đăng ký BENTHANH nhưng mở TK tại TANDINH → dòng KH ở server1, dòng TK ở server2 | trigger `trg_TK_CheckCMND`: tra `V_KhachHang_ALL` |
| PK `CMND` duy nhất toàn hệ thống | PK chỉ chặn trùng trong 1 mảnh | trigger `trg_KH_CMND_ToanCuc`: tra mảnh bên kia trước khi cho insert |
| `GD_CHUYENTIEN.SOTK_NHAN → TaiKhoan` | TK nhận có thể ở server kia | trigger `trg_GDCT_CheckTKNhan`: tra `V_TaiKhoan_ALL` |
| `MAGD` tự tăng duy nhất toàn cục | 2 server cùng đếm 1,2,3… → trùng khi hợp mảnh | `IDENTITY(1,2)` server1 (lẻ) / `IDENTITY(2,2)` server2 (chẵn) |

Trigger `AFTER INSERT` + `ROLLBACK`: cho insert vào tạm, kiểm tra, sai thì hủy cả giao dịch kèm `RAISERROR` tiếng Việt — app bắt message này hiển thị cho người dùng (báo cáo yêu cầu chụp các case lỗi này).

## 8. Xóa mềm (soft delete) — cột `TrangThaiXoa`

**Định nghĩa:** không DELETE vật lý mà đánh dấu `TrangThaiXoa = 1`; mọi màn hình lọc `TrangThaiXoa = 0`.

**Vì sao bắt buộc trong bài:** `GD_GOIRUT.MANV` FK tới `NhanVien` — NV từng lập giao dịch thì DELETE sẽ vi phạm FK (và mất dấu vết kiểm toán ngân hàng). Nút "Xóa" trên form NV = xóa mềm; nút "Phục hồi" = set lại 0. Khi **chuyển chi nhánh**: NV còn giao dịch → mảnh cũ giữ bản ghi xóa mềm, mảnh mới nhận bản ghi sống (cùng `MANV`) → danh sách toàn cục phải lọc `TrangThaiXoa = 0` để không thấy trùng.

## 9. Sao kê — thuật toán tính số dư (SP khó nhất, file 08)

**Bài toán:** in biến động của 1 TK trong `[@tungay, @denngay]` kèm số dư trước/sau từng dòng, và số dư đầu kỳ/cuối kỳ.

**Ý tưởng then chốt:** `SODU` hiện tại luôn = tổng tích lũy mọi biến động từ lúc mở TK. Suy ra **tính lùi**:
```
SốDưĐầuKỳ  (đến @tungay − 1) = SODU hiện tại − Σ(biến động từ @tungay trở đi)
SốDưCuốiKỳ (tới @denngay)    = SODU hiện tại − Σ(biến động sau @denngay)
```
Biến động gộp từ 2 bảng, quy về dấu +/−: GT (+), RT (−), chuyển đi (−), nhận về (+). Số dư sau từng dòng = đầu kỳ + tổng chạy (window function `SUM(...) OVER (ORDER BY NGAYGD ROWS UNBOUNDED PRECEDING)`).

**Điểm phân tán cần nói khi vấn đáp:** bản ghi chuyển tiền lưu ở **mảnh của TK chuyển**. TK mình *nhận* tiền từ TK server kia → bản ghi nằm server kia → sao kê **bắt buộc** đọc `V_GD_CHUYENTIEN_ALL` (hợp 2 mảnh). Quên điều này → sao kê thiếu dòng "Nhận tiền", số dư lệch. Demo được ngay: sao kê `TK0000004` trên server2 ra dòng nhận 500.000 lấy từ server1.

## 10. Phân quyền (phần C, file 09)

**Mô hình:** quyền gán cho **role (vai trò)**, user chỉ được "bỏ vào" role — không gán quyền trực tiếp cho từng user (chuẩn RBAC).

| Nhóm | Server role | Database role | Quyền thực tế |
|---|---|---|---|
| NganHang | `R_NGANHANG` (có mặt trên CẢ sql1 + sql2) | `r_NganHang` | Chỉ SELECT + EXEC 3 SP báo cáo. Login tồn tại mọi server → app cho chọn chi nhánh nào cũng được |
| ChiNhanh | `R_CHINHANH` (chỉ trên server chi nhánh mình) | `r_ChiNhanh` | CRUD + EXEC mọi SP, nhưng chỉ trên server đó — **không đăng nhập nổi server kia** vì login không tồn tại ở đó |
| KhachHang | (không có) | `r_KhachHang` | Duy nhất EXEC `sp_SaoKe_KH` |

**3 cơ chế đáng nói khi vấn đáp:**
1. **Cách ly chi nhánh bằng sự tồn tại của login:** nhóm ChiNhanh bị giới hạn không phải bằng lệnh cấm, mà vì login của họ **chỉ được tạo trên server chi nhánh đó** — sang server kia là "Login failed". Đơn giản, không lách được.
2. **Khách hàng chỉ xem TK của mình:** bảng `LOGIN_KH` ánh xạ login → CMND. `sp_SaoKe_KH` lấy `ORIGINAL_LOGIN()` (tên login thật đang gọi), tra ra CMND, kiểm tra TK thuộc CMND đó rồi mới gọi `sp_SaoKe`. Chặn ở **tầng database** — kể cả khách mở SSMS gõ tay cũng không xem trộm được TK người khác (họ không có quyền SELECT bảng, không có quyền EXEC `sp_SaoKe` gốc).
3. **User thường tạo được login mà không cần quyền quản trị:** `sp_TaoLogin` khai báo `WITH EXECUTE AS OWNER` + database `TRUSTWORTHY ON` → khi chạy, SP mượn quyền chủ database (sa) để `CREATE LOGIN`, nhưng **tự kiểm tra trước** người gọi thuộc nhóm nào: NganHang chỉ tạo NganHang (và tự nhân login sang server kia qua `rpc out`), ChiNhanh chỉ tạo ChiNhanh, KhachHang gọi là bị `RAISERROR` chặn. Đúng từng chữ yêu cầu đề.

---

# PHẦN III. CÁCH SỬ DỤNG (VẬN HÀNH TỪ ĐẦU)

## Bước 0. Yêu cầu
Docker Desktop đang chạy. Mọi lệnh chạy từ thư mục `HKVI_Database phân tán`.

## Bước 1. Dựng 3 server
```bash
docker compose up -d sql1 sql2 sql3
docker ps          # chờ 3 container "healthy"/Up
```

## Bước 2. Nạp script theo đúng thứ tự
Nối SSMS / Azure Data Studio vào `localhost,14331` (sql1), `localhost,14332` (sql2), `localhost,14333` (sql3) — user `sa`, pass `YourStrong!Passw0rd1`.

| Thứ tự | File | sql1 | sql2 | sql3 | Lưu ý |
|---|---|---|---|---|---|
| 1 | `01_server1_BENTHANH.sql` | ✅ | | | |
| 2 | `02_server2_TANDINH.sql` | | ✅ | | |
| 3 | `03_server3_TONGHOP.sql` | | | ✅ | |
| 4 | `04_linked_servers.sql` | ✅ | ✅ | ✅ | mỗi server chạy **đúng khối của mình** trong file (linked server + synonym) |
| 5 | `05_views_triggers.sql` | ✅ | ✅ | | chạy **nguyên văn**, không sửa gì (đã dùng synonym) |
| 6 | `06_replication.sql` | ✅ khối 1 | ✅ khối 2 | | hoặc làm bằng SSMS GUI để chụp hình báo cáo |
| 7 | `09_phanquyen.sql` | ✅ | ✅ | | hạ tầng role — chạy nguyên văn, TRƯỚC bước 8 |
| 8 | `10_server_goc.sql` | ✅ | ✅ | | **bật SQLCMD Mode** (SSMS: Query > SQLCMD Mode) vì dùng `:r`; mở file từ thư mục `sql/` để đường dẫn tương đối đúng. Deploy 1 lần đủ 11 SP |
| 9 | `11_demo_logins.sql` | ✅ | | | chạy bằng `sa`, sau cùng (login NganHang tự lan sang sql2) |

Chưa kịp cấu hình replication mà cần demo server3: mở comment khối FALLBACK trong file 03 (nạp tay KH qua linked server).

## Bước 3. Kiểm tra hệ thống sống
```sql
-- sql3: replication chạy chưa? phải thấy KH của cả 2 chi nhánh
SELECT MACN, COUNT(*) FROM NGANHANG.dbo.KhachHang GROUP BY MACN;

-- sql1: view toàn cục thấy đủ 6 tài khoản của cả 2 server?
SELECT * FROM NGANHANG.dbo.V_TaiKhoan_ALL;
```

## Bước 4. Chạy kịch bản demo (trong README.md)
Chuyển tiền chéo server, sao kê, chuyển nhân viên, các case lỗi — mỗi lệnh đều có sẵn.

---

# PHẦN IV. KỊCH BẢN THUYẾT TRÌNH (10–15 PHÚT)

## Cấu trúc trình bày đề xuất

**1. Mở bài (1 phút).** "Đề bài: phân tán CSDL ngân hàng 2 chi nhánh ra 3 server — server1 giữ dữ liệu Bến Thành, server2 Tân Định, server3 tổng hợp khách hàng." Chiếu sơ đồ 3 server ở Phần I.

**2. Thiết kế phân mảnh (3 phút) — phần lý thuyết ăn điểm.**
- Chiếu bảng phân mảnh: 3 bảng phân ngang chính theo `MACN`, 2 bảng giao dịch **dẫn xuất theo TaiKhoan**, `ChiNhanh` nhân bản toàn phần.
- Chiếu cây dẫn xuất, giải thích 1 câu: "giao dịch đi theo tài khoản để cập nhật số dư luôn là giao dịch cục bộ".
- Nêu chủ động điểm tinh tế: "1 KH mở TK được ở nhiều chi nhánh → TaiKhoan phân theo MACN của TK, kéo theo FK sang KhachHang phải thay bằng trigger toàn cục" — nói trước sẽ ghi điểm hơn để bị hỏi.

**3. Hạ tầng (2 phút).** Chiếu SSMS: 3 server, Local Publications trên sql1/sql2, Subscription trỏ sql3. Nói rõ: Publisher = server1+2, Distributor = local, Subscriber = server3, article `KhachHang` có filter `MACN`. Mở bảng KhachHang trên sql3 cho thấy dữ liệu 2 chi nhánh đã gộp.

**4. Demo nghiệp vụ (4 phút) — theo kịch bản README:**
1. Thêm 1 KH mới trên server1 → **F5 bảng trên server3** thấy tự xuất hiện (replication sống — khoảnh khắc "wow").
2. `sp_ChuyenTien` từ TK Bến Thành sang TK Tân Định → mở 2 server chỉ ra 2 số dư cùng thay đổi → nói chữ "giao dịch phân tán 2 pha".
3. `sp_SaoKe` TK0000004 trên server2 → chỉ dòng "Nhận tiền 500.000": "bản ghi này vật lý nằm ở server1, view toàn cục gộp về".
4. Các case lỗi: rút quá số dư, gửi dưới 100k, CMND trùng chi nhánh khác (trigger chặn).

**5. Phân quyền (2 phút).** Đăng nhập lần lượt 3 login demo (`admin_nh`, `nv_cn`, `kh_an`): admin_nh vào được cả 2 server; nv_cn đăng nhập server kia bị "Login failed"; kh_an gọi `sp_SaoKe_KH` với TK người khác bị chặn, `SELECT * FROM TaiKhoan` bị từ chối quyền.

**6. Kết (30 giây).** "Hệ thống đạt: phân mảnh đúng 3 tính chất, trong suốt phân tán qua view toàn cục, nguyên tử toàn cục qua 2PC, ràng buộc toàn cục qua trigger, phân quyền 3 nhóm đúng đề."

## Mẹo khi demo
- Mở sẵn 3 tab kết nối 3 server, đặt tên tab rõ ràng (SQL1-BENTHANH…) — lẫn tab là lẫn cả bài.
- Mỗi lệnh demo chuẩn bị sẵn trong 1 file .sql, chỉ bôi đen + F5, không gõ tay.
- Docker khởi động lại thì linked server, replication vẫn còn (volume) — nhưng vào lớp nên `docker compose up -d` trước 10 phút và chạy Bước 3 kiểm tra.

---

# PHẦN V. CÂU HỎI VẤN ĐÁP DỰ KIẾN + Ý TRẢ LỜI

**1. Vì sao GD_GOIRUT không phân mảnh ngang chính được?**
Không có cột `MACN` — không tồn tại vị từ chọn trên chính nó. Phải dẫn xuất theo bảng cha `TaiKhoan` bằng semi-join trên `SOTK`.

**2. Vì sao dẫn xuất theo TaiKhoan mà không theo NhanVien?**
Giao dịch nào cũng cập nhật `SODU` → cùng server với TK thì update + ghi log là giao dịch cục bộ, giữ được FK `SOTK` nội mảnh. Theo NhanVien thì gửi/rút thường xuyên phải sang server khác sửa số dư → mọi giao dịch thành phân tán, chậm.

**3. Phân mảnh của bạn có thỏa 3 tính chất không? Chứng minh.**
Đầy đủ: `MACN NOT NULL` + FK về `ChiNhanh` chỉ có 2 giá trị → dòng nào cũng rơi vào 1 mảnh. Rời nhau: 1 dòng có đúng 1 giá trị `MACN`, hai vị từ loại trừ nhau. Tái tạo: hợp 2 mảnh = bảng gốc — chính là bảng `KhachHang` trên server3.

**4. Nếu 2 chi nhánh cùng lúc thêm khách hàng trùng CMND thì sao?**
PK chỉ chặn trong mảnh; liên mảnh do trigger `trg_KH_CMND_ToanCuc` tra mảnh bên kia lúc insert. Cửa sổ đua (2 insert đúng cùng mili-giây) về lý thuyết vẫn có — khắc phục triệt để thì khóa toàn cục/ràng buộc tại server tổng — chấp nhận được trong phạm vi đồ án, và nêu được hạn chế này là điểm cộng.

**5. Chuyển tiền đang chạy mà server nhận sập thì tiền có mất không?**
Không. `BEGIN DISTRIBUTED TRANSACTION` → MSDTC chạy 2PC: pha 1 hỏi cả 2 server chuẩn bị; server nhận không trả lời/NO → pha 2 ra lệnh rollback tất cả, tiền bên chuyển được hoàn lại. Chỉ commit khi cả 2 cùng YES.

**6. Replication ở đây là loại gì, vì sao chọn?**
Transactional (nhân bản giao dịch), đẩy thay đổi từ transaction log liên tục. Chọn vì: dữ liệu chảy 1 chiều (chi nhánh → tổng hợp), server3 chỉ đọc → không cần merge replication (2 chiều, giải xung đột phức tạp); độ trễ thấp hơn snapshot.

**7. Server3 dùng làm gì, sao không cho nghiệp vụ chạy trên đó?**
Nơi tra cứu/báo cáo toàn hàng (nhóm NganHang) và là bằng chứng tính tái tạo. Không chạy nghiệp vụ vì dữ liệu ở đây là bản sao có độ trễ; nguồn ghi duy nhất là 2 server chi nhánh (single source of truth).

**8. Login nhóm ChiNhanh bị giới hạn trên 1 chi nhánh bằng cơ chế gì?**
Login chỉ được tạo trên server chi nhánh đó. Server kia không có login → "Login failed" ngay tầng xác thực, không cần cấm gì thêm.

**9. Khách hàng lấy connection string, tự mở SSMS thì xem trộm được không?**
Không. Login nhóm KhachHang chỉ có EXEC `sp_SaoKe_KH`; không có SELECT bảng nào, không có EXEC `sp_SaoKe` gốc. `sp_SaoKe_KH` tra CMND từ `ORIGINAL_LOGIN()` qua bảng `LOGIN_KH`, TK không thuộc CMND đó là `RAISERROR`. Chốt chặn nằm trong database.

**10. `WITH EXECUTE AS OWNER` trong sp_TaoLogin để làm gì? Rủi ro?**
`CREATE LOGIN` là lệnh mức server, user thường không có quyền. SP mượn quyền owner (sa, nhờ `TRUSTWORTHY ON`) để thực thi, nhưng dòng đầu tự kiểm tra `ORIGINAL_LOGIN()` thuộc nhóm nào rồi mới cho tạo đúng nhóm đó. Rủi ro: TRUSTWORTHY mở rộng bề mặt tấn công nếu SP viết ẩu — chấp nhận trong đồ án, nêu được là hiểu bài.

**11. Vì sao MAGD dùng IDENTITY(1,2) và (2,2)?**
Hai server đếm độc lập → trùng mã khi hợp mảnh. Cho server1 sinh số lẻ, server2 số chẵn → duy nhất toàn cục không cần hỏi nhau (kỹ thuật identity range, replication thực tế cũng dùng).

**12. Sao kê vì sao phải đọc cả server kia?**
Bản ghi chuyển tiền lưu tại mảnh TK **chuyển**. TK của tôi nhận tiền từ TK server kia → bằng chứng nằm server kia → phải hợp 2 mảnh (`V_GD_CHUYENTIEN_ALL`), không thì thiếu dòng "Nhận tiền", số dư sai.

**13. Chuyển nhân viên sang chi nhánh khác thực chất là gì?**
Dòng dữ liệu đổi mảnh: chèn bản ghi (MACN mới) vào server mới + xóa ở server cũ, gói trong 1 giao dịch phân tán. NV còn giao dịch tham chiếu (FK MANV) → không xóa vật lý được → xóa mềm `TrangThaiXoa=1`, vừa giữ FK vừa giữ vết kiểm toán.

**14. Điểm yếu của hệ thống này?**
Trung thực nêu 3 điểm: (1) trigger toàn cục phụ thuộc linked server — server kia chết là insert bị chặn (đánh đổi nhất quán ↔ sẵn sàng, đúng tinh thần CAP); (2) race condition kiểm tra CMND liên mảnh (câu 4); (3) TRUSTWORTHY ON là thỏa hiệp bảo mật. Biết điểm yếu = hiểu bài sâu.

---

# PHỤ LỤC. DỮ LIỆU MẪU ĐỂ ĐỐI CHIẾU KHI DEMO

| TK | Chủ (CMND) | KH đăng ký tại | TK mở tại | SODU |
|---|---|---|---|---|
| TK0000001 | 0251111111 (Nguyễn Văn An) | BENTHANH | BENTHANH | 5.500.000 |
| TK0000002 | 0252222221 (Phạm Thị Dung) | **TANDINH** | **BENTHANH** | 3.000.000 |
| TK0000003 | 0251111112 (Trần Thị Bình) | BENTHANH | BENTHANH | 1.000.000 |
| TK0000004 | 0252222221 (Phạm Thị Dung) | TANDINH | TANDINH | 1.500.000 |
| TK0000005 | 0251111111 (Nguyễn Văn An) | **BENTHANH** | **TANDINH** | 2.000.000 |
| TK0000006 | 0252222222 (Hoàng Văn Em) | TANDINH | TANDINH | 800.000 |

- Dòng in đậm = case "KH mở TK ở chi nhánh khác" — dùng để giải thích vì sao bỏ FK cứng CMND.
- TK0000001 đã chuyển 500.000 sang TK0000004 (bản ghi GD_CHUYENTIEN nằm server1) → TK1 = 5tr+2tr−1tr−0,5tr = 5,5tr; TK4 = 1tr+0,5tr = 1,5tr. Số nào cũng khớp tổng biến động — sao kê demo ra đúng.
- Nhân viên: NV01, NV03 (BENTHANH) / NV02, NV04 (TANDINH).
- Login demo: `admin_nh/Admin@123`, `nv_cn/ChiNhanh@123`, `kh_an/KhachHang@123` (gắn CMND 0251111111).
