-- ============================================================
-- du_lieu_mau.sql | CINEMA_DB | MySQL 8
-- Dữ liệu mẫu (mục 1.2). Chạy SAU btl_database.sql và
-- constrains.sql, vì các cột dẫn xuất được trigger tự tính:
--   SUAT_CHIEU.gio_ket_thuc, HOA_DON_DAT_VE.thanh_tien_truoc_giam /
--   so_tien_giam / tong_tien, HOA_DON_BAP_NUOC.tong_tien,
--   KHACH_HANG.diem_tich_luy, DAO_DIEN.so_phim.
-- Vì vậy các cột này KHÔNG được nhập tay ở đây.
--
-- Kịch bản: chuỗi 5 rạp, mốc "hôm nay" là 05/12/2026.
--   - Suất chiếu tháng 10–11 đã diễn ra; suất 06–12/12 sắp chiếu.
--   - P10 "Lời hứa mùa xuân" chưa có suất -> xóa được (demo 2.1).
--   - P11 "Người gác hải đăng" có suất nhưng chưa bán vé.
--   - KH13 (14 tuổi), KH14 (17 tuổi) dùng để demo ràng buộc độ tuổi.
--   - Một số hóa đơn gồm vé của nhiều phim, có khuyến mãi,
--     dùng để demo hàm phân bổ doanh thu (2.4).
-- ============================================================

USE CINEMA_DB;
SET NAMES utf8mb4;

START TRANSACTION;

-- ------------------------------------------------------------
-- RẠP, HOTLINE, PHÒNG, GHẾ
-- ------------------------------------------------------------
INSERT INTO RAP_CHIEU (ma_rap, ten_rap, ten_duong, xa_phuong, tinh_tp) VALUES
    ('R01', 'Rạp Ánh Sao',  '235 Nguyễn Trãi',    'Phường Bến Thành', 'TP.HCM'),
    ('R02', 'Rạp Sông Hàn', '68 Bạch Đằng',       'Phường Hải Châu',  'Đà Nẵng'),
    ('R03', 'Rạp Hồ Gươm',  '27 Hàng Bài',        'Phường Hoàn Kiếm', 'Hà Nội'),
    ('R04', 'Rạp Tây Đô',   '12 Hai Bà Trưng',    'Phường Ninh Kiều', 'Cần Thơ'),
    ('R05', 'Rạp Phố Biển', '90 Trần Phú',        'Phường Nha Trang', 'Khánh Hòa');

INSERT INTO HOTLINE_RAP (ma_rap, so_hotline) VALUES
    ('R01', '02873001001'), ('R01', '19006017'),
    ('R02', '02363001002'),
    ('R03', '02473001003'), ('R03', '19006018'),
    ('R04', '02923001004'),
    ('R05', '02583001005');

-- tong_so_ghe khớp đúng số ghế được tạo bên dưới.
INSERT INTO PHONG_CHIEU (ma_rap, ma_phong, ten_phong, loai_man_hinh, tong_so_ghe) VALUES
    ('R01', 'PC01', 'Phòng 1',          '2D',         12),
    ('R01', 'PC02', 'Phòng IMAX',       'IMAX',       12),
    ('R01', 'PC03', 'Phòng Gold Class', 'Gold Class',  8),
    ('R02', 'PC01', 'Phòng 1',          '2D',         12),
    ('R02', 'PC02', 'Phòng 2',          '3D',         12),
    ('R03', 'PC01', 'Phòng 1',          '2D',         12),
    ('R03', 'PC02', 'Phòng 2',          '3D',         12),
    ('R04', 'PC01', 'Phòng 1',          '2D',         12),
    ('R04', 'PC02', 'Phòng 2',          '3D',         12),
    ('R05', 'PC01', 'Phòng 1',          '2D',         12),
    ('R05', 'PC02', 'Phòng 2',          '3D',         12);

-- Mỗi phòng xếp ghế theo hàng A, B, C..., 4 ghế mỗi hàng
-- (A01..A04, B01..B04, ...) cho đến đủ tong_so_ghe.
INSERT INTO GHE (ma_rap, ma_phong, ma_ghe)
SELECT p.ma_rap, p.ma_phong, CONCAT(h.hang, LPAD(c.cot, 2, '0'))
FROM PHONG_CHIEU p
JOIN (SELECT 'A' AS hang, 0 AS thu_tu UNION ALL SELECT 'B', 1
      UNION ALL SELECT 'C', 2) h
JOIN (SELECT 1 AS cot UNION ALL SELECT 2 UNION ALL SELECT 3
      UNION ALL SELECT 4) c
WHERE h.thu_tu * 4 + c.cot <= p.tong_so_ghe;

-- ------------------------------------------------------------
-- PHIM, THỂ LOẠI, ĐOÀN LÀM PHIM
-- ------------------------------------------------------------
INSERT INTO PHIM (ma_phim, ten_phim, quoc_gia, ngay_khoi_chieu, do_tuoi, tom_tat, thoi_luong) VALUES
    ('P01', 'Chuyến tàu cuối',       'Việt Nam',  '2026-10-01', 13,
     'Hai chị em thất lạc tìm lại nhau trên chuyến tàu Bắc – Nam cuối cùng trước Tết.', 100),
    ('P02', 'Mùa nước nổi',          'Việt Nam',  '2026-10-05',  0,
     'Một gia đình miền Tây đón mùa lũ đầu tiên sau khi chuyển về cù lao.', 95),
    ('P03', 'Tín hiệu đêm',          'Việt Nam',  '2026-10-12', 16,
     'Một kỹ thuật viên đài phát thanh lần theo tín hiệu vô tuyến bí ẩn lúc nửa đêm.', 110),
    ('P04', 'Bếp nhà ngoại',         'Việt Nam',  '2026-10-15',  0,
     'Ba thế hệ trong một gia đình cùng nhau mở lại quán ăn cũ của bà ngoại.', 90),
    ('P05', 'Qua đèo sương',         'Việt Nam',  '2026-10-20', 13,
     'Người dẫn đường đưa đoàn leo núi trở về an toàn sau một trận bão bất ngờ.', 105),
    ('P06', 'Thành phố không ngủ',   'Hàn Quốc',  '2026-11-01', 18,
     'Một thanh tra trẻ đối đầu đường dây tội phạm hoạt động về đêm ở Seoul.', 125),
    ('P07', 'Vũ điệu sao băng',      'Mỹ',        '2026-11-08',  0,
     'Chú cáo nhỏ băng qua dải ngân hà để mang ánh sáng về cho khu rừng.', 98),
    ('P08', 'Căn phòng số 9',        'Thái Lan',  '2026-11-15', 18,
     'Nhóm bạn trẻ thuê phải căn phòng khách sạn bị niêm phong suốt hai mươi năm.', 102),
    ('P09', 'Biển lặng',             'Nhật Bản',  '2026-11-22', 13,
     'Cô giáo trẻ về làng chài dạy học và học cách bắt đầu lại sau mất mát.', 118),
    ('P10', 'Lời hứa mùa xuân',      'Việt Nam',  '2027-01-20', 13,
     'Đôi bạn thanh mai trúc mã hẹn gặp lại nhau vào mùa xuân năm hai mươi lăm tuổi.', 112),
    ('P11', 'Người gác hải đăng',    'Pháp',      '2026-12-10', 16,
     'Người gác hải đăng già trên đảo vắng và lá thư bí ẩn trôi dạt vào bờ.', 108);

INSERT INTO THE_LOAI_PHIM (ma_phim, the_loai) VALUES
    ('P01', 'Tâm lý'),    ('P01', 'Gia đình'),
    ('P02', 'Gia đình'),
    ('P03', 'Trinh thám'), ('P03', 'Kinh dị'),
    ('P04', 'Hài'),       ('P04', 'Gia đình'),
    ('P05', 'Phiêu lưu'),
    ('P06', 'Hành động'), ('P06', 'Tội phạm'),
    ('P07', 'Hoạt hình'), ('P07', 'Phiêu lưu'),
    ('P08', 'Kinh dị'),
    ('P09', 'Tâm lý'),    ('P09', 'Lãng mạn'),
    ('P10', 'Lãng mạn'),  ('P10', 'Hài'),
    ('P11', 'Tâm lý');

-- DL01–DL09 là đạo diễn, DL10–DL20 là diễn viên.
-- DL04 vừa là đạo diễn vừa là diễn viên (chuyên biệt hóa overlap).
INSERT INTO DOAN_LAM_PHIM (ma_dlp, ten_dlp) VALUES
    ('DL01', 'Lê Minh Sơn'),     ('DL02', 'Trần Bảo Anh'),
    ('DL03', 'Phạm Khánh Vy'),   ('DL04', 'Đỗ Hoài Nam'),
    ('DL05', 'Kim Seo-jin'),     ('DL06', 'Emily Carter'),
    ('DL07', 'Somchai Prasert'), ('DL08', 'Sato Haruki'),
    ('DL09', 'Claire Dubois'),
    ('DL10', 'Ngô Mai Anh'),     ('DL11', 'Lý Thanh Tâm'),
    ('DL12', 'Bùi Hải Yến'),     ('DL13', 'Lê Đức Trí'),
    ('DL14', 'Võ Minh Khang'),   ('DL15', 'Park Ji-hoon'),
    ('DL16', 'Lisa Wong'),       ('DL17', 'Nattapong Chai'),
    ('DL18', 'Yamada Aoi'),      ('DL19', 'Hồ Thu Trang'),
    ('DL20', 'Antoine Moreau');

-- so_phim do trigger tính từ CHI_DAO.
INSERT INTO DAO_DIEN (ma_dd) VALUES
    ('DL01'), ('DL02'), ('DL03'), ('DL04'), ('DL05'),
    ('DL06'), ('DL07'), ('DL08'), ('DL09');

INSERT INTO DIEN_VIEN (ma_dv, danh_hieu) VALUES
    ('DL04', NULL),
    ('DL10', 'Nghệ sĩ Ưu tú'),
    ('DL11', NULL),
    ('DL12', 'Cánh diều vàng 2025 – Nữ chính xuất sắc'),
    ('DL13', NULL),
    ('DL14', NULL),
    ('DL15', 'Baeksang 2024 – Nam chính xuất sắc'),
    ('DL16', NULL),
    ('DL17', NULL),
    ('DL18', 'Viện Hàn lâm Nhật Bản – Nữ phụ xuất sắc'),
    ('DL19', 'Nghệ sĩ Nhân dân'),
    ('DL20', NULL);

INSERT INTO CHI_DAO (ma_phim, ma_dd, vai_tro) VALUES
    ('P01', 'DL01', 'Đạo diễn chính'),
    ('P03', 'DL03', 'Đạo diễn chính'),
    ('P03', 'DL01', 'Đồng đạo diễn'),
    ('P05', 'DL01', 'Đạo diễn chính'),
    ('P02', 'DL02', 'Đạo diễn chính'),
    ('P04', 'DL02', 'Đạo diễn chính'),
    ('P10', 'DL04', 'Đạo diễn chính'),
    ('P06', 'DL05', 'Đạo diễn chính'),
    ('P07', 'DL06', 'Đạo diễn chính'),
    ('P08', 'DL07', 'Đạo diễn chính'),
    ('P09', 'DL08', 'Đạo diễn chính'),
    ('P11', 'DL09', 'Đạo diễn chính');

INSERT INTO THAM_GIA (ma_phim, ma_dv, vai_tro, nhan_vat) VALUES
    ('P01', 'DL10', 'Vai chính', 'Hà'),
    ('P01', 'DL12', 'Vai chính', 'Thu'),
    ('P02', 'DL19', 'Vai chính', 'Bà Năm'),
    ('P02', 'DL14', 'Vai phụ',   'Tí'),
    ('P03', 'DL13', 'Vai chính', 'Kỹ sư Trí'),
    ('P04', 'DL19', 'Vai chính', 'Bà ngoại'),
    ('P04', 'DL04', 'Khách mời', 'Ông chủ chợ'),
    ('P05', 'DL11', 'Vai chính', 'Tâm'),
    ('P06', 'DL15', 'Vai chính', 'Thanh tra Kang'),
    ('P07', 'DL16', 'Lồng tiếng', 'Cáo nhỏ Fen'),
    ('P08', 'DL17', 'Vai chính', 'Ton'),
    ('P09', 'DL18', 'Vai chính', 'Cô giáo Mio'),
    ('P10', 'DL12', 'Vai chính', 'Xuân'),
    ('P10', 'DL14', 'Vai chính', 'Hạ'),
    ('P11', 'DL20', 'Vai chính', 'Ông Lucien');

-- ------------------------------------------------------------
-- NGƯỜI, KHÁCH HÀNG, THẺ THÀNH VIÊN, NHÂN VIÊN
-- ------------------------------------------------------------
INSERT INTO NGUOI (ma_nguoi, ho_ten, ngay_sinh, gioi_tinh, sdt, email) VALUES
    ('KH01', 'Nguyễn Hà An',      '1996-03-11', 'Nu',   '0901000001', 'an.nguyen@example.com'),
    ('KH02', 'Trần Minh Bình',    '1990-07-02', 'Nam',  '0901000002', 'binh.tran@example.com'),
    ('KH03', 'Lê Ngọc Chi',       '1998-12-25', 'Nu',   '0901000003', 'chi.le@example.com'),
    ('KH04', 'Phạm Hải Dương',    '1985-05-19', 'Nam',  '0901000004', 'duong.pham@example.com'),
    ('KH05', 'Đỗ Thu Giang',      '2001-09-09', 'Nu',   '0901000005', 'giang.do@example.com'),
    ('KH06', 'Hoàng Văn Hải',     '1993-01-30', 'Nam',  '0901000006', 'hai.hoang@example.com'),
    ('KH07', 'Vương Gia Hân',     '1999-04-14', 'Nu',   '0901000007', 'han.vuong@example.com'),
    ('KH08', 'Mai Quốc Khánh',    '1988-08-08', 'Nam',  '0901000008', 'khanh.mai@example.com'),
    ('KH09', 'Châu Bảo Long',     '1995-11-21', 'Nam',  '0901000009', 'long.chau@example.com'),
    ('KH10', 'Tạ Thanh Mai',      '1992-02-17', 'Nu',   '0901000010', 'mai.ta@example.com'),
    ('KH11', 'Quách Tuấn Nghĩa',  '1997-06-06', 'Nam',  '0901000011', 'nghia.quach@example.com'),
    ('KH12', 'Lâm Kiều Oanh',     '2000-10-10', 'Nu',   '0901000012', 'oanh.lam@example.com'),
    ('KH13', 'Đinh Gia Phúc',     '2012-03-15', 'Nam',  '0901000013', 'phuc.dinh@example.com'),
    ('KH14', 'Huỳnh Ngọc Quỳnh',  '2009-08-20', 'Nu',   '0901000014', 'quynh.huynh@example.com'),
    ('KH15', 'Trịnh Nhật Sang',   '1994-12-01', 'Khac', '0901000015', 'sang.trinh@example.com'),
    ('NV01', 'Vũ Thanh Hà',       '1985-05-12', 'Nu',   '0902000001', 'ha.vu@cinema.vn'),
    ('NV02', 'Đặng Quốc Huy',     '1987-03-03', 'Nam',  '0902000002', 'huy.dang@cinema.vn'),
    ('NV03', 'Bùi Thảo Linh',     '1989-09-27', 'Nu',   '0902000003', 'linh.bui@cinema.vn'),
    ('NV04', 'Lý Đức Minh',       '1986-12-12', 'Nam',  '0902000004', 'minh.ly@cinema.vn'),
    ('NV05', 'Trương Mai Phương', '1990-06-18', 'Nu',   '0902000005', 'phuong.truong@cinema.vn'),
    ('NV06', 'Phan Gia Bảo',      '2002-01-08', 'Nam',  '0902000006', 'bao.phan@cinema.vn'),
    ('NV07', 'Cao Thùy Dung',     '2000-11-11', 'Nu',   '0902000007', 'dung.cao@cinema.vn'),
    ('NV08', 'Kiều Văn Đạt',      '2003-04-04', 'Nam',  '0902000008', 'dat.kieu@cinema.vn'),
    ('NV09', 'Tôn Nữ Hạnh',       '2001-07-21', 'Nu',   '0902000009', 'hanh.ton@cinema.vn'),
    ('NV10', 'La Minh Tiến',      '1999-02-28', 'Nam',  '0902000010', 'tien.la@cinema.vn');

-- diem_tich_luy bỏ trống: mặc định 1 điểm chào mừng, sau đó trigger
-- cộng điểm từ các hóa đơn bên dưới.
INSERT INTO KHACH_HANG (ma_kh, ngay_dang_ky) VALUES
    ('KH01', '2025-01-15'), ('KH02', '2025-03-02'), ('KH03', '2025-06-20'),
    ('KH04', '2025-08-08'), ('KH05', '2025-09-01'), ('KH06', '2025-11-11'),
    ('KH07', '2026-01-05'), ('KH08', '2026-02-14'), ('KH09', '2026-04-30'),
    ('KH10', '2026-06-01'), ('KH11', '2026-07-15'), ('KH12', '2026-08-19'),
    ('KH13', '2026-09-05'), ('KH14', '2026-10-01'), ('KH15', '2026-11-20');

INSERT INTO THE_THANH_VIEN (so_the, ma_kh, loai_the, ngay_phat_hanh, ngay_het_han) VALUES
    ('TV000001', 'KH01', 'VVIP',       '2025-01-15', '2027-01-15'),
    ('TV000002', 'KH02', 'VIP',        '2025-03-02', '2027-03-02'),
    ('TV000003', 'KH03', 'VIP',        '2025-06-20', '2027-06-20'),
    ('TV000004', 'KH04', 'Thành viên', '2025-08-10', '2026-08-10'),
    ('TV000005', 'KH05', 'Thành viên', '2025-09-01', '2027-09-01'),
    ('TV000006', 'KH06', 'VIP',        '2025-11-11', '2027-11-11'),
    ('TV000007', 'KH07', 'Thành viên', '2026-01-05', '2027-01-05'),
    ('TV000009', 'KH09', 'Thành viên', '2026-05-02', '2027-05-02'),
    ('TV000010', 'KH10', 'Thành viên', '2026-06-01', '2027-06-01'),
    ('TV000011', 'KH11', 'Thành viên', '2026-07-15', '2027-07-15'),
    ('TV000013', 'KH13', 'U22',        '2026-09-05', '2027-09-05'),
    ('TV000014', 'KH14', 'U22',        '2026-10-01', '2027-10-01');

-- Quản lý rạp được thêm trước, nhân viên cấp dưới thêm sau
-- (ràng buộc (12): quản lý phải làm cùng rạp).
INSERT INTO NHAN_VIEN (ma_nv, chuc_vu, ngay_vao_lam, muc_luong, ma_nvql, ma_rap_lam_viec) VALUES
    ('NV01', 'Quản lý rạp', '2019-03-01', 25000000, NULL, 'R01'),
    ('NV02', 'Quản lý rạp', '2020-07-15', 22000000, NULL, 'R02'),
    ('NV03', 'Quản lý rạp', '2018-10-01', 24000000, NULL, 'R03'),
    ('NV04', 'Quản lý rạp', '2021-01-04', 20000000, NULL, 'R04'),
    ('NV05', 'Quản lý rạp', '2022-05-20', 19000000, NULL, 'R05');

INSERT INTO NHAN_VIEN (ma_nv, chuc_vu, ngay_vao_lam, muc_luong, ma_nvql, ma_rap_lam_viec) VALUES
    ('NV06', 'Thu ngân',       '2024-06-01',  8500000, 'NV01', 'R01'),
    ('NV07', 'Kỹ thuật viên',  '2023-02-10', 11000000, 'NV01', 'R01'),
    ('NV08', 'Soát vé',        '2025-01-02',  7500000, 'NV02', 'R02'),
    ('NV09', 'Thu ngân',       '2024-09-09',  8500000, 'NV03', 'R03'),
    ('NV10', 'Kỹ thuật viên',  '2022-12-01', 10500000, 'NV04', 'R04');

-- ------------------------------------------------------------
-- KHUYẾN MÃI, BẮP NƯỚC
-- ------------------------------------------------------------
INSERT INTO CHUONG_TRINH_KHUYEN_MAI (ma_km, ten_km, phan_tram, giam_toi_da, ngay_bat_dau, ngay_ket_thuc) VALUES
    ('KM01', 'Ưu đãi thành viên cuối năm', 10, 20000, '2026-11-01', '2026-12-31'),
    ('KM02', 'Thứ Ba vui vẻ tháng 11',     20, 30000, '2026-11-01', '2026-11-30'),
    ('KM03', 'Tuần lễ phim Việt',          15, 25000, '2026-10-01', '2026-10-31'),
    ('KM04', 'Black Friday',               30, 50000, '2026-11-27', '2026-11-30'),
    ('KM05', 'Giáng sinh an lành',         25, 40000, '2026-12-20', '2026-12-31'),
    ('KM06', 'Học sinh – sinh viên',        5, 10000, '2026-09-01', '2027-06-30');

INSERT INTO BAP_NUOC (ma_mon, ten_mon, kich_co, gia) VALUES
    ('M01', 'Bắp rang bơ',              'M',  45000),
    ('M02', 'Trà đào',                  'M',  35000),
    ('M03', 'Nước suối',                'S',  20000),
    ('M04', 'Bắp rang caramel',         'L',  60000),
    ('M05', 'Nước cam ép',              'M',  40000),
    ('M06', 'Nước ngọt có ga',          'L',  32000),
    ('M07', 'Bắp phô mai',              'L',  65000),
    ('M08', 'Combo đôi (2 bắp + 2 nước)', 'L', 129000);

-- ------------------------------------------------------------
-- SUẤT CHIẾU
-- gio_ket_thuc không nhập: trigger rb_suat_bi tính bằng
-- gio_bat_dau + thoi_luong + 15 phút dọn phòng, và kiểm tra trùng lịch.
-- ------------------------------------------------------------
INSERT INTO SUAT_CHIEU (ma_suat, ngay_chieu, gio_bat_dau, ma_phim, ma_rap, ma_phong) VALUES
    ('SC01', '2026-10-18', '18:00:00', 'P01', 'R01', 'PC01'),
    ('SC02', '2026-10-18', '20:30:00', 'P03', 'R01', 'PC01'),
    ('SC03', '2026-10-25', '09:00:00', 'P02', 'R02', 'PC01'),
    ('SC04', '2026-10-25', '14:00:00', 'P04', 'R02', 'PC01'),
    ('SC05', '2026-10-31', '19:00:00', 'P05', 'R03', 'PC01'),
    ('SC06', '2026-11-08', '19:30:00', 'P06', 'R01', 'PC02'),
    ('SC07', '2026-11-08', '10:00:00', 'P07', 'R01', 'PC02'),
    ('SC08', '2026-11-15', '20:00:00', 'P08', 'R03', 'PC02'),
    ('SC09', '2026-11-22', '18:30:00', 'P09', 'R04', 'PC01'),
    ('SC10', '2026-11-28', '19:00:00', 'P06', 'R02', 'PC02'),
    ('SC11', '2026-11-29', '09:30:00', 'P07', 'R05', 'PC01'),
    ('SC12', '2026-11-29', '15:00:00', 'P01', 'R05', 'PC01'),
    ('SC13', '2026-11-29', '20:00:00', 'P08', 'R01', 'PC03'),
    ('SC14', '2026-12-06', '18:00:00', 'P06', 'R01', 'PC02'),
    ('SC15', '2026-12-06', '20:45:00', 'P09', 'R01', 'PC02'),
    ('SC16', '2026-12-07', '10:00:00', 'P07', 'R03', 'PC01'),
    ('SC17', '2026-12-07', '19:00:00', 'P03', 'R04', 'PC02'),
    ('SC18', '2026-12-12', '19:00:00', 'P11', 'R02', 'PC01'),
    ('SC19', '2026-12-08', '14:00:00', 'P02', 'R05', 'PC02'),
    ('SC20', '2026-11-20', '19:00:00', 'P05', 'R04', 'PC02');

-- ------------------------------------------------------------
-- HÓA ĐƠN ĐẶT VÉ + VÉ
-- Tiền trước giảm / số tiền giảm / tổng tiền do trigger tính
-- sau khi thêm vé. Giá vé theo loại phòng:
-- 2D 75.000 | 3D 95.000 | IMAX 120.000 | Gold Class 180.000.
-- ------------------------------------------------------------
INSERT INTO HOA_DON_DAT_VE (ma_hddv, ma_kh, hinh_thuc_thanh_toan, ngay_thanh_toan, ma_km) VALUES
    ('HDV01', 'KH01', 'Thẻ',        '2026-10-15 10:00:00', 'KM03'),
    ('HDV02', 'KH02', 'Tiền mặt',   '2026-10-18 17:00:00', NULL),
    ('HDV03', 'KH03', 'Ví điện tử', '2026-10-17 20:00:00', 'KM03'),
    ('HDV04', 'KH04', 'Thẻ',        '2026-10-24 09:00:00', 'KM03'),
    ('HDV05', 'KH13', 'Tiền mặt',   '2026-10-25 12:00:00', NULL),
    ('HDV06', 'KH05', 'Ví điện tử', '2026-10-30 08:00:00', 'KM06'),
    ('HDV07', 'KH06', 'Thẻ',        '2026-11-05 19:00:00', 'KM01'),
    ('HDV08', 'KH07', 'Ví điện tử', '2026-11-07 21:00:00', 'KM01'),
    ('HDV09', 'KH08', 'Tiền mặt',   '2026-11-14 10:00:00', NULL),
    ('HDV10', 'KH01', 'Thẻ',        '2026-11-21 15:00:00', 'KM01'),
    ('HDV11', 'KH09', 'Thẻ',        '2026-11-28 10:00:00', 'KM04'),
    ('HDV12', 'KH10', 'Ví điện tử', '2026-11-28 20:00:00', 'KM04'),
    ('HDV13', 'KH11', 'Thẻ',        '2026-11-29 12:00:00', 'KM04'),
    ('HDV14', 'KH02', 'Thẻ',        '2026-11-19 09:00:00', 'KM02'),
    ('HDV15', 'KH14', 'Ví điện tử', '2026-12-04 18:00:00', 'KM06'),
    ('HDV16', 'KH01', 'Thẻ',        '2026-12-05 09:00:00', 'KM01'),
    ('HDV17', 'KH12', 'Ví điện tử', '2026-12-03 14:00:00', 'KM01'),
    ('HDV18', 'KH05', 'Tiền mặt',   '2026-12-04 20:00:00', NULL),
    ('HDV19', 'KH06', 'Thẻ',        '2026-11-29 10:00:00', 'KM04'),
    ('HDV20', 'KH03', 'Ví điện tử', '2026-11-20 13:00:00', 'KM02'),
    ('HDV21', 'KH15', 'Thẻ',        '2026-12-02 11:00:00', 'KM01');

INSERT INTO VE_XEM_PHIM (ma_ve, ma_hddv, ma_suat, ma_rap, ma_phong, ma_ghe, gia_ve) VALUES
    -- HDV01: 2 vé P01
    ('VE001', 'HDV01', 'SC01', 'R01', 'PC01', 'A01',  75000),
    ('VE002', 'HDV01', 'SC01', 'R01', 'PC01', 'A02',  75000),
    -- HDV02: 1 vé P01 + 1 vé P03, không khuyến mãi
    ('VE003', 'HDV02', 'SC01', 'R01', 'PC01', 'B01',  75000),
    ('VE004', 'HDV02', 'SC02', 'R01', 'PC01', 'B01',  75000),
    -- HDV03: P01 + P03 có khuyến mãi -> giảm giá phải phân bổ cho 2 phim
    ('VE005', 'HDV03', 'SC01', 'R01', 'PC01', 'C01',  75000),
    ('VE006', 'HDV03', 'SC02', 'R01', 'PC01', 'C02',  75000),
    -- HDV04: gia đình 3 vé P02
    ('VE007', 'HDV04', 'SC03', 'R02', 'PC01', 'A01',  75000),
    ('VE008', 'HDV04', 'SC03', 'R02', 'PC01', 'A02',  75000),
    ('VE009', 'HDV04', 'SC03', 'R02', 'PC01', 'A03',  75000),
    -- HDV05: khách 14 tuổi xem phim P (hợp lệ)
    ('VE010', 'HDV05', 'SC04', 'R02', 'PC01', 'B01',  75000),
    ('VE011', 'HDV06', 'SC05', 'R03', 'PC01', 'A01',  75000),
    ('VE012', 'HDV06', 'SC05', 'R03', 'PC01', 'A02',  75000),
    -- HDV07: 4 vé IMAX, giảm 10% nhưng bị chặn bởi mức tối đa 20.000
    ('VE013', 'HDV07', 'SC06', 'R01', 'PC02', 'A01', 120000),
    ('VE014', 'HDV07', 'SC06', 'R01', 'PC02', 'A02', 120000),
    ('VE015', 'HDV07', 'SC06', 'R01', 'PC02', 'A03', 120000),
    ('VE016', 'HDV07', 'SC06', 'R01', 'PC02', 'A04', 120000),
    ('VE017', 'HDV08', 'SC07', 'R01', 'PC02', 'B01', 120000),
    ('VE018', 'HDV08', 'SC07', 'R01', 'PC02', 'B02', 120000),
    ('VE019', 'HDV09', 'SC08', 'R03', 'PC02', 'A01',  95000),
    ('VE020', 'HDV10', 'SC09', 'R04', 'PC01', 'A01',  75000),
    ('VE021', 'HDV10', 'SC09', 'R04', 'PC01', 'A02',  75000),
    ('VE022', 'HDV11', 'SC10', 'R02', 'PC02', 'B01',  95000),
    ('VE023', 'HDV11', 'SC10', 'R02', 'PC02', 'B02',  95000),
    ('VE024', 'HDV11', 'SC10', 'R02', 'PC02', 'B03',  95000),
    -- HDV12: P07 + P01 cùng ngày ở R05, có Black Friday
    ('VE025', 'HDV12', 'SC11', 'R05', 'PC01', 'A01',  75000),
    ('VE026', 'HDV12', 'SC11', 'R05', 'PC01', 'A02',  75000),
    ('VE027', 'HDV12', 'SC12', 'R05', 'PC01', 'A01',  75000),
    ('VE028', 'HDV13', 'SC13', 'R01', 'PC03', 'A01', 180000),
    ('VE029', 'HDV13', 'SC13', 'R01', 'PC03', 'A02', 180000),
    ('VE030', 'HDV14', 'SC20', 'R04', 'PC02', 'A01',  95000),
    ('VE031', 'HDV14', 'SC20', 'R04', 'PC02', 'A02',  95000),
    -- HDV15: khách 17 tuổi xem phim T16 (hợp lệ)
    ('VE032', 'HDV15', 'SC17', 'R04', 'PC02', 'C01',  95000),
    ('VE033', 'HDV16', 'SC14', 'R01', 'PC02', 'C01', 120000),
    ('VE034', 'HDV16', 'SC14', 'R01', 'PC02', 'C02', 120000),
    ('VE035', 'HDV17', 'SC15', 'R01', 'PC02', 'A01', 120000),
    ('VE036', 'HDV17', 'SC15', 'R01', 'PC02', 'A02', 120000),
    ('VE037', 'HDV17', 'SC15', 'R01', 'PC02', 'A03', 120000),
    ('VE038', 'HDV18', 'SC16', 'R03', 'PC01', 'A01',  75000),
    ('VE039', 'HDV18', 'SC16', 'R03', 'PC01', 'A02',  75000),
    ('VE040', 'HDV19', 'SC13', 'R01', 'PC03', 'B01', 180000),
    ('VE041', 'HDV20', 'SC09', 'R04', 'PC01', 'B01',  75000),
    ('VE042', 'HDV20', 'SC09', 'R04', 'PC01', 'B02',  75000),
    ('VE043', 'HDV21', 'SC14', 'R01', 'PC02', 'A01', 120000);

-- ------------------------------------------------------------
-- HÓA ĐƠN BẮP NƯỚC + CHI TIẾT (tong_tien do trigger tính)
-- ------------------------------------------------------------
INSERT INTO HOA_DON_BAP_NUOC (ma_hdbn, ma_kh, hinh_thuc_thanh_toan, ngay_thanh_toan) VALUES
    ('HDB01', 'KH01', 'Tiền mặt',   '2026-10-18 17:40:00'),
    ('HDB02', 'KH03', 'Thẻ',        '2026-10-18 17:45:00'),
    ('HDB03', 'KH04', 'Tiền mặt',   '2026-10-25 08:45:00'),
    ('HDB04', 'KH05', 'Ví điện tử', '2026-10-31 18:40:00'),
    ('HDB05', 'KH06', 'Ví điện tử', '2026-11-08 19:10:00'),
    ('HDB06', 'KH07', 'Tiền mặt',   '2026-11-08 09:45:00'),
    ('HDB07', 'KH09', 'Thẻ',        '2026-11-28 18:40:00'),
    ('HDB08', 'KH11', 'Thẻ',        '2026-11-29 19:40:00'),
    ('HDB09', 'KH01', 'Thẻ',        '2026-11-22 18:10:00'),
    ('HDB10', 'KH10', 'Ví điện tử', '2026-11-29 09:10:00'),
    ('HDB11', 'KH02', 'Tiền mặt',   '2026-11-20 18:30:00'),
    ('HDB12', 'KH13', 'Tiền mặt',   '2026-10-25 13:40:00');

INSERT INTO CHI_TIET_HDBN (ma_hdbn, ma_mon, so_luong) VALUES
    ('HDB01', 'M01', 1), ('HDB01', 'M02', 2),
    ('HDB02', 'M04', 1), ('HDB02', 'M05', 1),
    ('HDB03', 'M01', 2), ('HDB03', 'M03', 3),
    ('HDB04', 'M06', 1),
    ('HDB05', 'M07', 2), ('HDB05', 'M02', 2),
    ('HDB06', 'M01', 1), ('HDB06', 'M05', 2),
    ('HDB07', 'M04', 2), ('HDB07', 'M08', 1),
    ('HDB08', 'M08', 2),
    ('HDB09', 'M08', 1),
    ('HDB10', 'M01', 1), ('HDB10', 'M03', 2),
    ('HDB11', 'M02', 1),
    ('HDB12', 'M03', 1), ('HDB12', 'M01', 1);

COMMIT;
