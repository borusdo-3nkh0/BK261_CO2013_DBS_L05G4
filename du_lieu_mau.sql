USE CINEMA_DB;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS seed_btl2_cinema_demo;
DELIMITER $$

CREATE PROCEDURE seed_btl2_cinema_demo()
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE suffix_id CHAR(2);
    DECLARE movie_date DATE;
    DECLARE ticket_price DECIMAL(12,2);
    DECLARE snack_price DECIMAL(12,2);
    DECLARE discount_amount DECIMAL(12,2);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    -- Một cụm rạp có 5 chi nhánh. Mỗi chi nhánh có một phòng mẫu.
    INSERT INTO RAP_CHIEU (ma_rap, ten_rap, ten_duong, xa_phuong, tinh_tp)
    VALUES
        ('R01', 'Rạp Ánh Sao',    'Nguyễn Trãi',       'Phường 2',  'TP.HCM'),
        ('R02', 'Rạp Sông Hàn',   'Bạch Đằng',         'Hải Châu',  'Đà Nẵng'),
        ('R03', 'Rạp Hồ Gươm',    'Hàng Bài',          'Hàng Bài',  'Hà Nội'),
        ('R04', 'Rạp Tây Đô',     'Hai Bà Trưng',      'Ninh Kiều', 'Cần Thơ'),
        ('R05', 'Rạp Phố Biển',   'Trần Phú',          'Lộc Thọ',   'Khánh Hòa');

    INSERT INTO PHIM
        (ma_phim, ten_phim, quoc_gia, ngay_khoi_chieu, do_tuoi, tom_tat, thoi_luong)
    VALUES
        ('P01', 'Chuyến tàu cuối', 'Việt Nam', '2026-10-01', 13,
         'Hai chị em tìm lại nhau trên chuyến tàu về quê.', 100),
        ('P02', 'Mùa nước nổi', 'Việt Nam', '2026-10-05', 0,
         'Một gia đình miền Tây đón mùa lũ đầu tiên trên cù lao.', 95),
        ('P03', 'Tín hiệu đêm', 'Việt Nam', '2026-10-12', 16,
         'Một kỹ thuật viên lần theo tín hiệu vô tuyến bí ẩn.', 110),
        ('P04', 'Bếp nhà ngoại', 'Việt Nam', '2026-10-15', 0,
         'Ba thế hệ cùng mở lại quán ăn của gia đình.', 90),
        ('P05', 'Qua đèo sương', 'Việt Nam', '2026-10-20', 13,
         'Một người dẫn đường đưa đoàn leo núi trở về sau bão.', 105);

    INSERT INTO BAP_NUOC (ma_mon, ten_mon, kich_co, gia)
    VALUES
        ('M01', 'Bắp rang bơ',       'M', 45000),
        ('M02', 'Trà đào',           'M', 35000),
        ('M03', 'Nước suối',         'S', 20000),
        ('M04', 'Bắp rang caramel',  'L', 60000),
        ('M05', 'Nước cam',          'M', 40000);

    -- Mỗi vòng tạo một nhóm dữ liệu liên kết bằng cùng hậu tố 01–05.
    WHILE i <= 5 DO
        SET suffix_id = LPAD(i, 2, '0');
        SET movie_date = DATE_ADD('2026-12-01', INTERVAL i DAY);
        SET ticket_price = 70000 + i * 5000;

        SELECT gia INTO snack_price
        FROM BAP_NUOC
        WHERE ma_mon = CONCAT('M', suffix_id);

        -- NGUOI là bảng cha của khách hàng và nhân viên.
        INSERT INTO NGUOI (ma_nguoi, ho_ten, ngay_sinh, gioi_tinh, sdt, email)
        VALUES
            (CONCAT('KH', suffix_id),
             ELT(i, 'Nguyễn Hà An', 'Trần Minh Bình', 'Lê Ngọc Chi',
                    'Phạm Hải Dương', 'Đỗ Thu Giang'),
             DATE_ADD('1995-03-10', INTERVAL i YEAR), NULL,
             CONCAT('09010000', suffix_id), CONCAT('kh', suffix_id, '@example.com')),
            (CONCAT('NV', suffix_id),
             ELT(i, 'Vũ Thanh Hà', 'Đặng Quốc Huy', 'Bùi Thảo Linh',
                    'Lý Đức Minh', 'Trương Mai Phương'),
             DATE_ADD('1987-05-12', INTERVAL i YEAR), NULL,
             CONCAT('09020000', suffix_id), CONCAT('nv', suffix_id, '@example.com'));

        INSERT INTO KHACH_HANG (ma_kh, ngay_dang_ky, diem_tich_luy)
        VALUES (CONCAT('KH', suffix_id), '2026-09-01', 10 * i);

        INSERT INTO THE_THANH_VIEN
            (so_the, ma_kh, loai_the, ngay_phat_hanh, ngay_het_han)
        VALUES (CONCAT('TV', suffix_id), CONCAT('KH', suffix_id),
                'Tiêu chuẩn', '2026-09-02', '2027-09-02');

        INSERT INTO NHAN_VIEN
            (ma_nv, chuc_vu, ngay_vao_lam, muc_luong, ma_nvql, ma_rap_lam_viec)
        VALUES (CONCAT('NV', suffix_id), 'Quản lý rạp', '2025-06-01',
                12000000 + i * 500000, NULL, CONCAT('R', suffix_id));

        INSERT INTO HOTLINE_RAP (ma_rap, so_hotline)
        VALUES (CONCAT('R', suffix_id), CONCAT('028710000', suffix_id));

        INSERT INTO PHONG_CHIEU
            (ma_rap, ma_phong, ten_phong, loai_man_hinh, tong_so_ghe)
        VALUES (CONCAT('R', suffix_id), 'PC01', 'Phòng mini', '2D', 6);

        INSERT INTO GHE (ma_rap, ma_phong, ma_ghe)
        VALUES
            (CONCAT('R', suffix_id), 'PC01', 'A01'),
            (CONCAT('R', suffix_id), 'PC01', 'A02'),
            (CONCAT('R', suffix_id), 'PC01', 'A03'),
            (CONCAT('R', suffix_id), 'PC01', 'B01'),
            (CONCAT('R', suffix_id), 'PC01', 'B02'),
            (CONCAT('R', suffix_id), 'PC01', 'B03');

        INSERT INTO DOAN_LAM_PHIM (ma_dlp, ten_dlp)
        VALUES
            (CONCAT('DD', suffix_id),
             ELT(i, 'Lê Minh Sơn', 'Trần Bảo Anh', 'Phạm Khánh Vy',
                    'Đỗ Hoài Nam', 'Vũ Quốc Hưng')),
            (CONCAT('DV', suffix_id),
             ELT(i, 'Ngô Mai Anh', 'Lý Thanh Tâm', 'Bùi Hải Yến',
                    'Lê Đức Trí', 'Võ Minh Khang'));

        INSERT INTO DAO_DIEN (ma_dd, so_phim)
        VALUES (CONCAT('DD', suffix_id), 1);

        INSERT INTO DIEN_VIEN (ma_dv, danh_hieu)
        VALUES (CONCAT('DV', suffix_id), NULL);

        INSERT INTO THE_LOAI_PHIM (ma_phim, the_loai)
        VALUES (CONCAT('P', suffix_id),
                ELT(i, 'Tâm lý', 'Gia đình', 'Trinh thám', 'Hài', 'Phiêu lưu'));

        INSERT INTO CHI_DAO (ma_phim, ma_dd, vai_tro)
        VALUES (CONCAT('P', suffix_id), CONCAT('DD', suffix_id), 'Đạo diễn chính');

        INSERT INTO THAM_GIA (ma_phim, ma_dv, vai_tro, nhan_vat)
        VALUES (CONCAT('P', suffix_id), CONCAT('DV', suffix_id), 'Vai chính',
                ELT(i, 'Hà', 'Tâm', 'Yến', 'Trí', 'Khang'));

        -- Giờ kết thúc gồm cả thời lượng phim và 15 phút dọn phòng.
        INSERT INTO SUAT_CHIEU
            (ma_suat, ngay_chieu, gio_bat_dau, gio_ket_thuc, ma_phim, ma_rap, ma_phong)
        SELECT CONCAT('SC', suffix_id), movie_date, '18:00:00',
               ADDTIME('18:00:00', SEC_TO_TIME((thoi_luong + 15) * 60)),
               ma_phim, CONCAT('R', suffix_id), 'PC01'
        FROM PHIM
        WHERE ma_phim = CONCAT('P', suffix_id);

        INSERT INTO CHUONG_TRINH_KHUYEN_MAI
            (ma_km, ten_km, phan_tram, giam_toi_da, ngay_bat_dau, ngay_ket_thuc)
        VALUES (CONCAT('KM', suffix_id),
                ELT(i, 'Ưu đãi thành viên', 'Tuần phim Việt', 'Vé đầu tháng',
                       'Tri ân khán giả', 'Hẹn cuối tuần'),
                i * 5, 15000, '2026-12-01', '2026-12-31');

        -- Hóa đơn 01–04 có mã giảm. Hóa đơn 05 mua nguyên giá.
        SET discount_amount = IF(i = 5, 0, LEAST(ticket_price * i * 5 / 100, 15000));

        INSERT INTO HOA_DON_DAT_VE
            (ma_hddv, ma_kh, hinh_thuc_thanh_toan, ngay_thanh_toan, ma_km,
             thanh_tien_truoc_giam, so_tien_giam, tong_tien)
        VALUES (CONCAT('HDV', suffix_id), CONCAT('KH', suffix_id),
                ELT(i, 'Tiền mặt', 'Thẻ', 'Ví điện tử', 'Thẻ', 'Tiền mặt'),
                TIMESTAMP(movie_date, '16:30:00'),
                IF(i = 5, NULL, CONCAT('KM', suffix_id)),
                ticket_price, discount_amount, ticket_price - discount_amount);

        INSERT INTO VE_XEM_PHIM
            (ma_ve, ma_hddv, ma_suat, ma_rap, ma_phong, ma_ghe, so_luong_ve, gia_ve)
        VALUES (CONCAT('VE', suffix_id), CONCAT('HDV', suffix_id),
                CONCAT('SC', suffix_id), CONCAT('R', suffix_id),
                'PC01', 'A01', 1, ticket_price);

        INSERT INTO HOA_DON_BAP_NUOC
            (ma_hdbn, ma_kh, hinh_thuc_thanh_toan, ngay_thanh_toan, tong_tien)
        VALUES (CONCAT('HDB', suffix_id), CONCAT('KH', suffix_id),
                'Tiền mặt', TIMESTAMP(movie_date, '17:30:00'), 2 * snack_price);

        INSERT INTO CHI_TIET_HDBN (ma_hdbn, ma_mon, so_luong)
        VALUES (CONCAT('HDB', suffix_id), CONCAT('M', suffix_id), 2);

        SET i = i + 1;
    END WHILE;

    COMMIT;
END$$

DELIMITER ;

CALL seed_btl2_cinema_demo();
DROP PROCEDURE seed_btl2_cinema_demo;