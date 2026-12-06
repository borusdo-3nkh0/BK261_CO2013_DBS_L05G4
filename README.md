# BK261_CO2013_DBS_L05G4
Database Systems Assignment 2: Cinema Management System

Hệ thống rạp chiếu phim – BTL2 môn Hệ cơ sở dữ liệu (CO2013), lớp L05, nhóm 4.
DBMS: **MySQL 8** · Ứng dụng: **Web (Node.js + Express + mysql2, HTML/JS thuần)**.

## Cấu trúc

| File | Nội dung | Mục spec |
|---|---|---|
| `btl_database.sql` | Tạo CSDL `CINEMA_DB`, 22 bảng, PK/FK/CHECK/UNIQUE | 1.1 |
| `constrains.sql` | Trigger + thủ tục phụ cho 17 ràng buộc ngữ nghĩa BTL1, disjoint NGUOI, `DAO_DIEN.so_phim` | 1.1, 2.2 |
| `thu_tuc_phim.sql` | `sp_them_phim`, `sp_sua_phim`, `sp_xoa_phim` (bảng PHIM) | 2.1 |
| `truy_van.sql` | `sp_tim_kiem_phim`, `sp_thong_ke_doanh_thu_phim` | 2.3 |
| `ham.sql` | `fn_doanh_thu_thuc_phim`, `fn_hang_thanh_vien` (con trỏ) | 2.4 |
| `du_lieu_mau.sql` | Dữ liệu mẫu theo kịch bản (mốc "hôm nay" 05/12/2026) | 1.2 |
| `kiem_thu.sql` | Câu lệnh minh họa khi báo cáo, có ghi kết quả kỳ vọng | 2.1–2.4 |
| `app/` | Ứng dụng web | 3.1–3.3 |
| `docker-compose.yml` | MySQL 8 tự nạp toàn bộ script | – |

**Thứ tự chạy script:** `btl_database` → `constrains` → `thu_tuc_phim` → `truy_van` → `ham` → `du_lieu_mau`.
`btl_database.sql` xóa và tạo lại CSDL, nên chạy lại cả chuỗi là reset dữ liệu về ban đầu (nên làm trước buổi báo cáo).

## Cài CSDL

**Cách 1 – Docker (khuyên dùng):**
```bash
docker compose up -d                          # MySQL ở cổng 3306, mật khẩu root: root
MYSQL_PORT=3307 docker compose up -d          # nếu cổng 3306 đã bị chiếm
docker compose down -v && docker compose up -d   # reset dữ liệu
```

**Cách 2 – MySQL cài sẵn trên máy (Workbench hoặc CLI):** mở và chạy lần lượt 6 file theo thứ tự trên. Với CLI:
```bash
for f in btl_database constrains thu_tuc_phim truy_van ham du_lieu_mau; do
  mysql -uroot -p --default-character-set=utf8mb4 < $f.sql
done
```

## Chạy ứng dụng

Cần Node.js ≥ 22.
```bash
cd app
cp .env.example .env      # sửa DB_PORT / DB_PASSWORD cho đúng máy
npm install
npm start                 # hoặc: node --env-file-if-exists=.env server.js
```
Mở http://localhost:3000.

- **Danh mục phim** (3.1 + 3.2): danh sách gọi `sp_tim_kiem_phim`, có tìm kiếm (không phân biệt dấu), lọc theo thể loại / phân loại / khoảng ngày, sắp xếp (combo box hoặc bấm tiêu đề cột). Nút Thêm / Sửa / Xóa gọi các thủ tục 2.1; lỗi nghiệp vụ từ CSDL hiện nguyên văn trong form hoặc thông báo.
- **Thống kê** (3.3): doanh thu theo phim (`sp_thong_ke_doanh_thu_phim` + cột thực thu từ `fn_doanh_thu_thuc_phim`) và hạng thành viên theo năm (`fn_hang_thanh_vien`).

## Ghi chú thiết kế

- **2.1 – Bảng PHIM.** Kiểm tra: định dạng mã (để trống thì tự sinh), tên không rỗng và không trùng tên trong cùng năm khởi chiếu, quốc gia chỉ gồm chữ, phân loại thuộc {0, 13, 16, 18}, thời lượng 30–300 phút, ngày khởi chiếu hợp lý. Khi sửa thì chặn: dời ngày khởi chiếu sau một suất đã xếp, đổi thời lượng khi đã bán vé hoặc khi gây trùng lịch, nâng độ tuổi khi đã bán vé cho khách chưa đủ tuổi. Khi xóa: chỉ xóa được phim chưa từng có suất chiếu (phim nhập sai hoặc bị hủy phát hành); phim đã bán vé phải giữ lại để đối soát doanh thu.
- **2.2.1 – Ràng buộc nghiệp vụ:** (4) chống trùng lịch phòng chiếu (`rb_lap_lich`, `rb_suat_bi`, `rb_suat_bu`, `rb_phim_au`).
- **2.2.2 – Thuộc tính dẫn xuất:** `HOA_DON_DAT_VE.tong_tien` được tính trước từ các vé, sau đó `KHACH_HANG.diem_tich_luy` cập nhật từ `tong_tien` (`rb_ve_*`, `rb_hddv_bu`, `rb_hddv_au`).
- **2.4:** `fn_doanh_thu_thuc_phim` phân bổ khuyến mãi của hóa đơn có nhiều phim theo tỉ lệ. Kiểm chứng: tổng thực thu của mọi phim bằng đúng tổng tiền mọi hóa đơn (xem `kiem_thu.sql`).
