-- ============================================================
-- kiem_thu.sql | CINEMA_DB | MySQL 8
-- Câu lệnh minh họa khi báo cáo cho các mục 1.1, 2.1, 2.2, 2.3, 2.4.
--
-- Cách chạy:
--   * Workbench: chạy TỪNG câu lệnh (Ctrl+Enter) để xem kết quả / lỗi.
--   * CLI: mysql --force -uroot -p < kiem_thu.sql
--     (--force để tiếp tục chạy sau các câu lệnh cố tình gây lỗi).
-- Các thao tác làm thay đổi dữ liệu được bọc trong
-- START TRANSACTION ... ROLLBACK, nên chạy xong dữ liệu mẫu vẫn giữ nguyên.
-- Dòng "-- Kỳ vọng:" ghi kết quả đúng cần thấy.
-- ============================================================

USE CINEMA_DB;
SET NAMES utf8mb4;


-- ============================================================
-- 1.1  RÀNG BUỘC BẰNG CHECK / UNIQUE / FOREIGN KEY
-- ============================================================

-- (2) Trùng số điện thoại
INSERT INTO NGUOI VALUES ('KH90', 'Người thử', '2000-01-01', 'Nam', '0901000001', 'thu90@example.com');
-- Kỳ vọng: LỖI Duplicate entry '0901000001' for key 'uq_nguoi_sdt'

-- Định dạng SĐT / email
INSERT INTO NGUOI VALUES ('KH90', 'Người thử', '2000-01-01', 'Nam', '123', 'thu90@example.com');
-- Kỳ vọng: LỖI Check constraint 'chk_nguoi_sdt' is violated
INSERT INTO NGUOI VALUES ('KH90', 'Người thử', '2000-01-01', 'Nam', '0909999990', 'thu90@');
-- Kỳ vọng: LỖI Check constraint 'chk_nguoi_email' is violated

-- (14) Giá trị phải > 0
UPDATE BAP_NUOC SET gia = 0 WHERE ma_mon = 'M01';
-- Kỳ vọng: LỖI Check constraint 'chk_bap_nuoc_gia' is violated

-- (9) Ghế phải thuộc đúng phòng của suất chiếu (khóa ngoại ghép)
INSERT INTO VE_XEM_PHIM (ma_ve, ma_hddv, ma_suat, ma_rap, ma_phong, ma_ghe, gia_ve)
VALUES ('VE990', 'HDV16', 'SC14', 'R01', 'PC01', 'A01', 120000);
-- Kỳ vọng: LỖI foreign key constraint fails (SC14 chiếu ở R01/PC02, không phải PC01)

-- (10) Không bán trùng ghế trong cùng suất
INSERT INTO VE_XEM_PHIM (ma_ve, ma_hddv, ma_suat, ma_rap, ma_phong, ma_ghe, gia_ve)
VALUES ('VE990', 'HDV16', 'SC14', 'R01', 'PC02', 'A01', 120000);
-- Kỳ vọng: LỖI Duplicate entry ... for key 'uq_ve_suat_ghe' (ghế A01 đã bán cho HDV21)


-- ============================================================
-- 1.1  RÀNG BUỘC NGỮ NGHĨA BẰNG TRIGGER
-- ============================================================

-- (1) Khách 14 tuổi (KH13) mua vé phim T18 (P06, suất SC14)
START TRANSACTION;
INSERT INTO HOA_DON_DAT_VE (ma_hddv, ma_kh, hinh_thuc_thanh_toan, ngay_thanh_toan)
VALUES ('HDV90', 'KH13', 'Tiền mặt', '2026-12-05 10:00:00');
INSERT INTO VE_XEM_PHIM (ma_ve, ma_hddv, ma_suat, ma_rap, ma_phong, ma_ghe, gia_ve)
VALUES ('VE990', 'HDV90', 'SC14', 'R01', 'PC02', 'B01', 120000);
-- Kỳ vọng: LỖI Khách hàng chưa đủ tuổi xem phim tại thời điểm thanh toán
ROLLBACK;

-- (16) Mua vé sau khi suất chiếu đã bắt đầu (SC14 bắt đầu 18:00 06/12)
START TRANSACTION;
INSERT INTO HOA_DON_DAT_VE (ma_hddv, ma_kh, hinh_thuc_thanh_toan, ngay_thanh_toan)
VALUES ('HDV90', 'KH02', 'Thẻ', '2026-12-06 18:30:00');
INSERT INTO VE_XEM_PHIM (ma_ve, ma_hddv, ma_suat, ma_rap, ma_phong, ma_ghe, gia_ve)
VALUES ('VE990', 'HDV90', 'SC14', 'R01', 'PC02', 'B01', 120000);
-- Kỳ vọng: LỖI Vé phải được thanh toán trước giờ bắt đầu suất chiếu
ROLLBACK;

-- (8) Khuyến mãi Black Friday (27–30/11) không dùng được ngày 05/12
INSERT INTO HOA_DON_DAT_VE (ma_hddv, ma_kh, hinh_thuc_thanh_toan, ngay_thanh_toan, ma_km)
VALUES ('HDV90', 'KH02', 'Thẻ', '2026-12-05 10:00:00', 'KM04');
-- Kỳ vọng: LỖI Khuyến mãi không có hiệu lực vào ngày thanh toán

-- (5) Xếp suất chiếu trước ngày khởi chiếu (P11 khởi chiếu 10/12)
INSERT INTO SUAT_CHIEU (ma_suat, ngay_chieu, gio_bat_dau, ma_phim, ma_rap, ma_phong)
VALUES ('SC90', '2026-12-08', '10:00:00', 'P11', 'R02', 'PC01');
-- Kỳ vọng: LỖI Ngày chiếu không thể trước ngày khởi chiếu của phim

-- (7) Thẻ phát hành trước ngày đăng ký của khách (KH15 đăng ký 20/11/2026)
INSERT INTO THE_THANH_VIEN VALUES ('TV000015', 'KH15', 'Thành viên', '2026-11-01', '2027-11-01');
-- Kỳ vọng: LỖI Ngày phát hành thẻ phải từ ngày đăng ký của khách trở đi

-- (12) Tự quản lý / quản lý khác rạp
UPDATE NHAN_VIEN SET ma_nvql = 'NV06' WHERE ma_nv = 'NV06';
-- Kỳ vọng: LỖI Nhân viên không thể tự quản lý chính mình
UPDATE NHAN_VIEN SET ma_nvql = 'NV02' WHERE ma_nv = 'NV06';
-- Kỳ vọng: LỖI Người quản lý và nhân viên phải làm cùng rạp

-- (EERD) Disjoint: khách hàng KH01 không thể đồng thời là nhân viên
INSERT INTO NHAN_VIEN VALUES ('KH01', 'Thu ngân', '2026-12-01', 8000000, 'NV01', 'R01');
-- Kỳ vọng: LỖI Người này đã là khách hàng, không thể đồng thời là nhân viên

-- (11) Sức chứa: phòng Gold Class (R01/PC03) có 8 ghế, suất SC13 đã bán 3 vé
UPDATE PHONG_CHIEU SET tong_so_ghe = 2 WHERE ma_rap = 'R01' AND ma_phong = 'PC03';
-- Kỳ vọng: LỖI Số vé bán của suất chiếu vượt sức chứa của phòng

-- (17) Tổng tiền hóa đơn bắp nước tự tính lại khi thêm món
START TRANSACTION;
SELECT ma_hdbn, tong_tien FROM HOA_DON_BAP_NUOC WHERE ma_hdbn = 'HDB04';
-- Kỳ vọng: 32000.00 (1 nước ngọt)
INSERT INTO CHI_TIET_HDBN VALUES ('HDB04', 'M01', 2);
SELECT ma_hdbn, tong_tien FROM HOA_DON_BAP_NUOC WHERE ma_hdbn = 'HDB04';
-- Kỳ vọng: 122000.00 (= 32000 + 2 x 45000)
ROLLBACK;

-- Thuộc tính dẫn xuất DAO_DIEN.so_phim
START TRANSACTION;
SELECT ma_dd, so_phim FROM DAO_DIEN WHERE ma_dd = 'DL05';     -- Kỳ vọng: 1
INSERT INTO CHI_DAO VALUES ('P11', 'DL05', 'Đồng đạo diễn');
SELECT ma_dd, so_phim FROM DAO_DIEN WHERE ma_dd = 'DL05';     -- Kỳ vọng: 2
UPDATE DAO_DIEN SET so_phim = 99 WHERE ma_dd = 'DL05';
SELECT ma_dd, so_phim FROM DAO_DIEN WHERE ma_dd = 'DL05';     -- Kỳ vọng: vẫn 2 (không sửa tay được)
ROLLBACK;


-- ============================================================
-- 2.1  THỦ TỤC THÊM / SỬA / XÓA PHIM
-- ============================================================

-- ---------- THÊM ----------
START TRANSACTION;
CALL sp_them_phim(NULL, 'Ánh trăng phương Nam', 'Việt Nam', '2026-12-24', 13,
                  'Chuyện tình trên dòng sông Hậu.', 115);
-- Kỳ vọng: thành công, mã tự sinh P12
CALL sp_tim_kiem_phim('Ánh trăng', NULL, NULL, NULL, NULL, NULL);
ROLLBACK;

CALL sp_them_phim('P5', 'Phim A', 'Việt Nam', '2026-12-24', 13, NULL, 100);
-- Kỳ vọng: LỖI Mã phim "P5" không hợp lệ: phải có dạng P và 2–9 chữ số
CALL sp_them_phim('P01', 'Phim A', 'Việt Nam', '2026-12-24', 13, NULL, 100);
-- Kỳ vọng: LỖI Mã phim P01 đã tồn tại
CALL sp_them_phim(NULL, '   ', 'Việt Nam', '2026-12-24', 13, NULL, 100);
-- Kỳ vọng: LỖI Tên phim không được để trống
CALL sp_them_phim(NULL, 'Phim A', 'Việt Nam', '2026-12-24', 15, NULL, 100);
-- Kỳ vọng: LỖI Độ tuổi 15 không hợp lệ: chỉ nhận 0 (P), 13 (T13), 16 (T16) hoặc 18 (T18)
CALL sp_them_phim(NULL, 'Phim A', 'Việt Nam', '2026-12-24', 13, NULL, 20);
-- Kỳ vọng: LỖI Thời lượng 20 phút không hợp lệ: phim chiếu rạp phải dài từ 30 đến 300 phút
CALL sp_them_phim(NULL, 'Phim A', 'Việt Nam 2', '2026-12-24', 13, NULL, 100);
-- Kỳ vọng: LỖI Quốc gia "Việt Nam 2" không hợp lệ
CALL sp_them_phim(NULL, 'Phim A', 'Việt Nam', '2035-01-01', 13, NULL, 100);
-- Kỳ vọng: LỖI Ngày khởi chiếu 01/01/2035 quá xa
CALL sp_them_phim(NULL, 'chuyen tau cuoi', 'Việt Nam', '2026-03-01', 13, NULL, 100);
-- Kỳ vọng: LỖI Đã có phim "chuyen tau cuoi" khởi chiếu năm 2026 (mã P01)
--          (so sánh không phân biệt hoa thường, dấu)

-- ---------- SỬA ----------
START TRANSACTION;
CALL sp_sua_phim('P11', 'Người gác hải đăng', 'Pháp', '2026-12-10', 16,
                 'Bản phục dựng 4K.', 100);
-- Kỳ vọng: thành công. Giờ kết thúc SC18 tự tính lại 19:00 -> 20:55
SELECT ma_suat, gio_bat_dau, gio_ket_thuc FROM SUAT_CHIEU WHERE ma_suat = 'SC18';
ROLLBACK;

CALL sp_sua_phim('P99', 'Phim A', 'Việt Nam', '2026-12-24', 13, NULL, 100);
-- Kỳ vọng: LỖI Không tìm thấy phim có mã P99
CALL sp_sua_phim('P06', 'Thành phố không ngủ', 'Hàn Quốc', '2026-11-10', 18, NULL, 125);
-- Kỳ vọng: LỖI Không thể dời ngày khởi chiếu sang 10/11/2026: phim đã có suất SC06 chiếu ngày 08/11/2026
CALL sp_sua_phim('P06', 'Thành phố không ngủ', 'Hàn Quốc', '2026-11-01', 18, NULL, 140);
-- Kỳ vọng: LỖI Không thể đổi thời lượng: phim đã bán 10 vé
CALL sp_sua_phim('P04', 'Bếp nhà ngoại', 'Việt Nam', '2026-10-15', 16, NULL, 90);
-- Kỳ vọng: LỖI Không thể nâng độ tuổi lên 16: đã bán 1 vé cho khách chưa đủ 16 tuổi (hóa đơn HDV05)

START TRANSACTION;
INSERT INTO SUAT_CHIEU (ma_suat, ngay_chieu, gio_bat_dau, ma_phim, ma_rap, ma_phong)
VALUES ('SC90', '2026-12-12', '21:30:00', 'P02', 'R02', 'PC01');
CALL sp_sua_phim('P11', 'Người gác hải đăng', 'Pháp', '2026-12-10', 16, NULL, 180);
-- Kỳ vọng: LỖI Thời lượng 180 phút làm suất SC18 bị trùng giờ với suất SC90
ROLLBACK;

-- ---------- XÓA ----------
START TRANSACTION;
CALL sp_xoa_phim('P10');
-- Kỳ vọng: thành công (phim sắp chiếu, chưa xếp suất).
-- Thể loại / đạo diễn / diễn viên của P10 bị xóa theo; so_phim của DL04 về 0.
SELECT ma_dd, so_phim FROM DAO_DIEN WHERE ma_dd = 'DL04';
ROLLBACK;

CALL sp_xoa_phim('P06');
-- Kỳ vọng: LỖI Không thể xóa phim P06: đã bán 10 vé trong 4 hóa đơn
CALL sp_xoa_phim('P11');
-- Kỳ vọng: LỖI Không thể xóa phim P11: còn 1 suất chiếu đã xếp lịch (ví dụ SC18)
CALL sp_xoa_phim('P99');
-- Kỳ vọng: LỖI Không tìm thấy phim có mã P99


-- ============================================================
-- 2.2.1  TRIGGER RÀNG BUỘC NGHIỆP VỤ: (4) CHỐNG TRÙNG LỊCH PHÒNG CHIẾU
-- Thao tác DML có thể gây vi phạm:
--   INSERT SUAT_CHIEU; UPDATE SUAT_CHIEU (ngày, giờ, phòng, phim);
--   UPDATE PHIM.thoi_luong (giờ kết thúc mọi suất của phim thay đổi).
-- Trigger: rb_suat_bi, rb_suat_bu (gọi rb_lap_lich), rb_phim_au.
-- ============================================================

-- INSERT trùng: SC14 đang chiếu 18:00–20:20 ở R01/PC02 ngày 06/12
INSERT INTO SUAT_CHIEU (ma_suat, ngay_chieu, gio_bat_dau, ma_phim, ma_rap, ma_phong)
VALUES ('SC90', '2026-12-06', '20:00:00', 'P02', 'R01', 'PC02');
-- Kỳ vọng: LỖI Suất 20:00–21:50 bị trùng với suất SC14 (18:00–20:20) cùng phòng R01/PC02 ngày 06/12/2026

-- INSERT hợp lệ: giờ kết thúc tự tính = 10:00 + 95 phút + 15 phút dọn phòng
START TRANSACTION;
INSERT INTO SUAT_CHIEU (ma_suat, ngay_chieu, gio_bat_dau, ma_phim, ma_rap, ma_phong)
VALUES ('SC90', '2026-12-06', '10:00:00', 'P02', 'R01', 'PC02');
SELECT ma_suat, gio_bat_dau, gio_ket_thuc FROM SUAT_CHIEU WHERE ma_suat = 'SC90';
-- Kỳ vọng: 10:00:00 – 11:50:00
ROLLBACK;

-- UPDATE dời giờ gây trùng: dời SC15 (P09) lên 19:00 -> đè lên SC14
UPDATE SUAT_CHIEU SET gio_bat_dau = '19:00:00' WHERE ma_suat = 'SC15';
-- Kỳ vọng: LỖI Suất 19:00–21:13 bị trùng với suất SC14 (18:00–20:20) ...

-- UPDATE PHIM kéo dài thời lượng làm các suất bị trùng
-- (P06 suất SC14 18:00 sẽ kết thúc 20:50, đè lên SC15 lúc 20:45)
UPDATE PHIM SET thoi_luong = 155 WHERE ma_phim = 'P06';
-- Kỳ vọng: LỖI Suất 18:00–20:50 bị trùng với suất SC15 (20:45–22:58) ...


-- ============================================================
-- 2.2.2  TRIGGER THUỘC TÍNH DẪN XUẤT
--   B = HOA_DON_DAT_VE.tong_tien
--       = thanh_tien_truoc_giam (SUM gia_ve * so_luong_ve) - so_tien_giam
--   A = KHACH_HANG.diem_tich_luy, cộng FLOOR(tong_tien / 10000) mỗi hóa đơn.
-- A phụ thuộc B, nên B được tính trước:
--   VE_XEM_PHIM thay đổi -> rb_ve_ai/au/ad chạm vào hóa đơn
--   -> rb_hddv_bu (BEFORE UPDATE) tính lại B từ toàn bộ vé
--   -> rb_hddv_au (AFTER UPDATE) dùng OLD.B và NEW.B để điều chỉnh A.
-- DML làm thay đổi: INSERT/UPDATE/DELETE VE_XEM_PHIM; INSERT/UPDATE/
-- DELETE HOA_DON_DAT_VE (đổi khuyến mãi, ngày, khách); UPDATE
-- CHUONG_TRINH_KHUYEN_MAI (phần trăm, mức tối đa, thời gian).
-- ============================================================

START TRANSACTION;

SELECT ma_kh, diem_tich_luy FROM KHACH_HANG WHERE ma_kh = 'KH08';
-- Kỳ vọng: 10

-- Tạo hóa đơn có KM01 (10%, tối đa 20.000): lúc này chưa có vé -> B = 0
INSERT INTO HOA_DON_DAT_VE (ma_hddv, ma_kh, hinh_thuc_thanh_toan, ngay_thanh_toan, ma_km)
VALUES ('HDV90', 'KH08', 'Thẻ', '2026-12-05 10:00:00', 'KM01');

-- Thêm 2 vé IMAX 120.000
INSERT INTO VE_XEM_PHIM (ma_ve, ma_hddv, ma_suat, ma_rap, ma_phong, ma_ghe, gia_ve) VALUES
    ('VE990', 'HDV90', 'SC15', 'R01', 'PC02', 'B01', 120000),
    ('VE991', 'HDV90', 'SC15', 'R01', 'PC02', 'B02', 120000);

SELECT ma_hddv, thanh_tien_truoc_giam, so_tien_giam, tong_tien
FROM HOA_DON_DAT_VE WHERE ma_hddv = 'HDV90';
-- Kỳ vọng: 240000 | 20000 (10% = 24000, bị chặn ở 20000) | 220000
SELECT ma_kh, diem_tich_luy FROM KHACH_HANG WHERE ma_kh = 'KH08';
-- Kỳ vọng: 10 + FLOOR(220000/10000) = 32

-- Xóa 1 vé -> B và A cùng giảm
DELETE FROM VE_XEM_PHIM WHERE ma_ve = 'VE991';
SELECT ma_hddv, thanh_tien_truoc_giam, so_tien_giam, tong_tien
FROM HOA_DON_DAT_VE WHERE ma_hddv = 'HDV90';
-- Kỳ vọng: 120000 | 12000 | 108000
SELECT ma_kh, diem_tich_luy FROM KHACH_HANG WHERE ma_kh = 'KH08';
-- Kỳ vọng: 10 + 10 = 20

-- Bỏ khuyến mãi khỏi hóa đơn -> B tăng
UPDATE HOA_DON_DAT_VE SET ma_km = NULL WHERE ma_hddv = 'HDV90';
SELECT tong_tien FROM HOA_DON_DAT_VE WHERE ma_hddv = 'HDV90';           -- Kỳ vọng: 120000
SELECT diem_tich_luy FROM KHACH_HANG WHERE ma_kh = 'KH08';             -- Kỳ vọng: 22

-- Thay đổi chương trình khuyến mãi -> mọi hóa đơn đang dùng được tính lại
SELECT ma_hddv, so_tien_giam, tong_tien FROM HOA_DON_DAT_VE WHERE ma_km = 'KM06';
UPDATE CHUONG_TRINH_KHUYEN_MAI SET phan_tram = 10 WHERE ma_km = 'KM06';
SELECT ma_hddv, so_tien_giam, tong_tien FROM HOA_DON_DAT_VE WHERE ma_km = 'KM06';
-- Kỳ vọng: HDV06 giảm 7500 -> 10000 (chặn ở mức tối đa), HDV15 giảm 4750 -> 9500

-- Xóa hóa đơn -> trả lại điểm
DELETE FROM HOA_DON_DAT_VE WHERE ma_hddv = 'HDV90';
SELECT diem_tich_luy FROM KHACH_HANG WHERE ma_kh = 'KH08';             -- Kỳ vọng: 10

ROLLBACK;


-- ============================================================
-- 2.3  THỦ TỤC TRUY VẤN
-- ============================================================

-- Toàn bộ danh mục, sắp theo tên
CALL sp_tim_kiem_phim(NULL, NULL, NULL, NULL, NULL, 'ten_asc');

-- Tìm theo tên đạo diễn, gõ không dấu
CALL sp_tim_kiem_phim('le minh son', NULL, NULL, NULL, NULL, NULL);
-- Kỳ vọng: P01, P03, P05

-- Phim gia đình khởi chiếu từ 10/10/2026, dài nhất trước
CALL sp_tim_kiem_phim(NULL, 'Gia đình', NULL, '2026-10-10', NULL, 'thoi_luong_desc');
-- Kỳ vọng: P04

-- Phim T18
CALL sp_tim_kiem_phim(NULL, NULL, 18, NULL, NULL, 'ten_asc');
-- Kỳ vọng: P08, P06

-- Thống kê toàn bộ
CALL sp_thong_ke_doanh_thu_phim(NULL, NULL, NULL, NULL, NULL);

-- Tháng 11/2026 tại rạp R01, chỉ phim có doanh thu >= 300.000 và >= 3 vé
CALL sp_thong_ke_doanh_thu_phim('2026-11-01', '2026-11-30', 'R01', 300000, 3);
-- Kỳ vọng: P08 (540.000, 3 vé), P06 (480.000, 4 vé). P07 bị HAVING loại (240.000).


-- ============================================================
-- 2.4  HÀM
-- ============================================================

-- fn_doanh_thu_thuc_phim: P01 năm 2026
SELECT fn_doanh_thu_thuc_phim('P01', '2026-01-01', '2026-12-31') AS thuc_thu_P01;
-- Kỳ vọng: 324583.33
--   HDV01: 150000 - 22500                     = 127500.00
--   HDV02: 75000 (không KM)                   =  75000.00
--   HDV03: 75000 - 22500 * 75000/150000       =  63750.00
--   HDV12: 75000 - 50000 * 75000/225000       =  58333.33

-- So sánh doanh thu gộp (2.3) với doanh thu thực thu (2.4)
SELECT p.ma_phim, p.ten_phim,
       fn_doanh_thu_thuc_phim(p.ma_phim, '2026-01-01', '2026-12-31') AS thuc_thu
FROM PHIM p
ORDER BY thuc_thu DESC;

-- Kiểm tra tính đúng: tổng thực thu của mọi phim = tổng tiền mọi hóa đơn
SELECT SUM(fn_doanh_thu_thuc_phim(ma_phim, '2000-01-01', '2100-12-31')) AS tong_theo_phim,
       (SELECT SUM(tong_tien) FROM HOA_DON_DAT_VE)                     AS tong_hoa_don
FROM PHIM;
-- Kỳ vọng: hai cột bằng nhau

SELECT fn_doanh_thu_thuc_phim('P99', '2026-01-01', '2026-12-31');
-- Kỳ vọng: LỖI Mã phim không tồn tại trong danh mục
SELECT fn_doanh_thu_thuc_phim('P01', '2026-12-31', '2026-01-01');
-- Kỳ vọng: LỖI Ngày bắt đầu phải trước hoặc bằng ngày kết thúc
SELECT fn_doanh_thu_thuc_phim('P01', NULL, '2026-12-31');
-- Kỳ vọng: LỖI Cần nhập đủ ngày bắt đầu và ngày kết thúc

-- fn_hang_thanh_vien: hạng năm 2026 của mọi khách
SELECT k.ma_kh, n.ho_ten, fn_hang_thanh_vien(k.ma_kh, 2026) AS hang_2026
FROM KHACH_HANG k
JOIN NGUOI n ON n.ma_nguoi = k.ma_kh
ORDER BY k.ma_kh;
-- Kỳ vọng: KH01 Kim cương (726.500đ, 5 ngày đến rạp);
--          KH06 Vàng (790.000đ nhưng chỉ 3 ngày -> không đạt Kim cương);
--          KH02 Bạc; KH08 Thành viên ...

SELECT fn_hang_thanh_vien('KH01', 2025);
-- Kỳ vọng: Thành viên (năm 2025 chưa có giao dịch)
SELECT fn_hang_thanh_vien('KH99', 2026);
-- Kỳ vọng: LỖI Mã khách hàng không tồn tại
SELECT fn_hang_thanh_vien('KH15', 2024);
-- Kỳ vọng: LỖI Năm xét hạng phải từ năm đăng ký của khách đến năm hiện tại
