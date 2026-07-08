# PHẦN 1 — THIẾT KẾ PHÂN MẢNH CSDL NGANHANG

## 1. Sơ đồ hệ thống phân tán

| Server | Vai trò replication | Máy / cổng (docker) | Nội dung |
|---|---|---|---|
| **SERVER1** (sql1) | Publisher + Distributor | localhost,14331 | Mảnh **BENTHANH**: KH đăng ký tại BENTHANH + giao dịch thực hiện tại BENTHANH |
| **SERVER2** (sql2) | Publisher + Distributor | localhost,14332 | Mảnh **TANDINH**: KH đăng ký tại TANDINH + giao dịch thực hiện tại TANDINH |
| **SERVER3** (sql3) | Subscriber | localhost,14333 | **Tổng hợp**: khách hàng của cả 2 chi nhánh |

- SERVER1 và SERVER2 tự làm Distributor cho chính mình (local distributor).
- SERVER3 nhận 2 push subscription: `PUB_KH_BENTHANH` (từ SERVER1) và `PUB_KH_TANDINH` (từ SERVER2), đổ chung vào bảng `KhachHang`. Hai mảnh rời nhau theo `MACN` nên không đụng khóa chính.

## 2. Phương án phân mảnh từng bảng

### 2.1. ChiNhanh — nhân bản toàn phần (full replication)
Bảng nhỏ, chỉ đọc, mọi bảng khác tham chiếu tới → chép nguyên vẹn lên cả 3 server.

### 2.2. KhachHang — phân mảnh ngang chính (primary horizontal)
Mỗi khách hàng đăng ký đúng 1 chi nhánh → phân theo `MACN`:

```
KhachHang_BT = σ (MACN = 'BENTHANH') (KhachHang)   → SERVER1
KhachHang_TD = σ (MACN = 'TANDINH')  (KhachHang)   → SERVER2
KhachHang    = KhachHang_BT ∪ KhachHang_TD          → SERVER3 (qua replication)
```

Tính chất: **đầy đủ** (mọi KH có MACN thuộc {BENTHANH, TANDINH}), **rời nhau** (1 KH 1 chi nhánh), **tái tạo được** (hợp 2 mảnh = quan hệ gốc).

### 2.3. NhanVien — phân mảnh ngang chính theo `MACN`
```
NhanVien_BT = σ (MACN = 'BENTHANH') (NhanVien)  → SERVER1
NhanVien_TD = σ (MACN = 'TANDINH')  (NhanVien)  → SERVER2
```
Xóa nhân viên = xóa mềm (`TrangThaiXoa = 1`) vì các bảng giao dịch tham chiếu `MANV`.
Chuyển nhân viên sang chi nhánh khác = chèn bản ghi vào mảnh mới + xóa (hoặc xóa mềm nếu còn giao dịch tham chiếu) ở mảnh cũ — thực hiện trong 1 giao dịch phân tán.

### 2.4. TaiKhoan — phân mảnh ngang chính theo `TaiKhoan.MACN`
```
TaiKhoan_BT = σ (MACN = 'BENTHANH') (TaiKhoan)  → SERVER1
TaiKhoan_TD = σ (MACN = 'TANDINH')  (TaiKhoan)  → SERVER2
```
**Lưu ý quan trọng:** phân theo `MACN` của *tài khoản* (nơi mở TK), không theo chi nhánh của khách hàng, vì 1 KH có thể mở TK ở nhiều chi nhánh. Hệ quả: TK có thể nằm khác server với bản ghi KH chủ TK → **không giữ được FK cứng `TaiKhoan.CMND → KhachHang.CMND` trong nội bộ mảnh**. Thay bằng trigger kiểm tra CMND tồn tại trên hợp 2 mảnh KH (view `V_KhachHang_ALL` qua linked server).

### 2.5. GD_GOIRUT — phân mảnh ngang dẫn xuất (derived) theo TaiKhoan
Giao dịch gửi/rút thao tác trực tiếp trên tài khoản, thực hiện tại chi nhánh quản lý tài khoản đó:
```
GD_GOIRUT_BT = GD_GOIRUT ⋉ (SOTK) TaiKhoan_BT   → SERVER1
GD_GOIRUT_TD = GD_GOIRUT ⋉ (SOTK) TaiKhoan_TD   → SERVER2
```
Chọn dẫn xuất theo `TaiKhoan` (không theo `NhanVien`) để FK `SOTK → TaiKhoan` luôn thỏa trong nội bộ mảnh, và cập nhật `SODU` + ghi giao dịch nằm cùng 1 server (giao dịch cục bộ, nhanh, không cần 2PC).

### 2.6. GD_CHUYENTIEN — phân mảnh ngang dẫn xuất theo tài khoản CHUYỂN
```
GD_CHUYENTIEN_BT = GD_CHUYENTIEN ⋉ (SOTK_CHUYEN) TaiKhoan_BT   → SERVER1
GD_CHUYENTIEN_TD = GD_CHUYENTIEN ⋉ (SOTK_CHUYEN) TaiKhoan_TD   → SERVER2
```
Bản ghi lưu tại mảnh của **tài khoản chuyển** (nơi phát sinh giao dịch). `SOTK_NHAN` có thể thuộc server khác → bỏ FK cứng `SOTK_NHAN → TaiKhoan`, kiểm tra bằng trigger qua view hợp toàn cục; cộng tiền TK nhận ở server khác dùng **giao dịch phân tán (MSDTC, 2PC)**.
Sao kê 1 tài khoản phải quét `GD_CHUYENTIEN` trên **cả 2 mảnh** (tiền nhận về nằm ở mảnh bên chuyển) → dùng view `V_GD_CHUYENTIEN_ALL`.

## 3. Cây dẫn xuất của các phân mảnh ngang

```
                         ChiNhanh (nhân bản toàn phần)
                              │  σ MACN
        ┌─────────────────────┼──────────────────────┐
        │                     │                      │
   KhachHang_i           NhanVien_i             TaiKhoan_i
 (σ MACN = CN_i)       (σ MACN = CN_i)        (σ MACN = CN_i)
                                                     │  ⋉ SOTK / SOTK_CHUYEN
                                        ┌────────────┴────────────┐
                                        │                         │
                                  GD_GOIRUT_i              GD_CHUYENTIEN_i
                              (⋉ SOTK TaiKhoan_i)     (⋉ SOTK_CHUYEN TaiKhoan_i)

        i ∈ { BENTHANH (SERVER1), TANDINH (SERVER2) }
```

## 4. Danh sách Articles của từng publication

| Publication | Server | Articles | Filter |
|---|---|---|---|
| PUB_KH_BENTHANH | SERVER1 | KhachHang | `MACN = N'BENTHANH'` |
| PUB_KH_TANDINH | SERVER2 | KhachHang | `MACN = N'TANDINH'` |

(SERVER3 subscribe cả 2 → có KH của 2 chi nhánh. `ChiNhanh` chép tĩnh lên cả 3 server.)

## 5. Các ràng buộc toàn cục phải kiểm tra bằng trigger / thủ tục (do phân mảnh)

| Ràng buộc | Lý do không dùng FK/CHECK thường | Cách xử lý |
|---|---|---|
| `TaiKhoan.CMND` tồn tại trong KhachHang | KH có thể ở server khác | Trigger tra `V_KhachHang_ALL` |
| `GD_CHUYENTIEN.SOTK_NHAN` tồn tại | TK nhận có thể ở server khác | Trigger tra `V_TaiKhoan_ALL` |
| `CMND` khách hàng duy nhất toàn hệ thống | PK chỉ hiệu lực trong 1 mảnh | Trigger tra mảnh còn lại khi thêm KH |
| `SODU >= 0` khi rút/chuyển | — | CHECK + kiểm tra trong SP trước khi trừ |
| Chuyển tiền trừ/cộng 2 server | Cập nhật 2 mảnh | `BEGIN DISTRIBUTED TRANSACTION` (2PC) |

## 6. Các điểm sửa schema so với script NGANHANG.sql gốc

1. `TaiKhoan`: thêm cột `NGAYMOTK datetime NOT NULL DEFAULT GETDATE()` (đề yêu cầu, report "TK mở trong khoảng thời gian" cần); thêm `CHECK (SODU >= 0)`, `SODU NOT NULL`.
2. `KhachHang`, `NhanVien`: thêm `CHECK (PHAI IN (N'Nam', N'Nữ'))`.
3. `NhanVien`: thêm `UNIQUE (CMND)`, `TrangThaiXoa DEFAULT 0`.
4. Mỗi bảng phân mảnh thêm `CHECK (MACN = N'<chi nhánh>')` — vừa là vị từ phân mảnh, vừa chống ghi nhầm mảnh.
