-- ============================================================
-- ham.sql | CINEMA_DB | MySQL 8
-- Mục 2.4: Hai hàm dùng con trỏ, IF, LOOP, truy vấn dữ liệu
-- và kiểm tra tham số đầu vào.
--
--   fn_doanh_thu_thuc_phim : doanh thu THỰC THU của một phim sau khi
--       phân bổ tiền khuyến mãi của từng hóa đơn theo tỉ lệ.
--   fn_hang_thanh_vien     : xếp hạng khách hàng trong một năm dựa
--       trên tổng chi tiêu (vé + bắp nước) và số ngày đến rạp.
-- ============================================================

USE CINEMA_DB;
SET NAMES utf8mb4;

DROP FUNCTION IF EXISTS fn_doanh_thu_thuc_phim;
DROP FUNCTION IF EXISTS fn_hang_thanh_vien;

DELIMITER $$

-- ------------------------------------------------------------
-- fn_doanh_thu_thuc_phim(ma_phim, từ ngày, đến ngày)
--
-- Vấn đề: khuyến mãi áp dụng trên cả hóa đơn, mà một hóa đơn có thể
-- gồm vé của nhiều phim. Nên doanh thu thật của một phim không phải
-- là SUM(gia_ve), cũng không phải SUM(tong_tien hóa đơn).
--
-- Cách tính: con trỏ duyệt từng hóa đơn có vé của phim (trong khoảng
-- ngày chiếu). Với mỗi hóa đơn:
--     phần của phim = tổng giá vé của phim trong hóa đơn
--     giảm phân bổ  = so_tien_giam * phần của phim / thanh_tien_truoc_giam
--     thực thu     += phần của phim - giảm phân bổ
-- ------------------------------------------------------------
CREATE FUNCTION fn_doanh_thu_thuc_phim(
    p_ma_phim  VARCHAR(10),
    p_tu_ngay  DATE,
    p_den_ngay DATE
)
RETURNS DECIMAL(14,2)
READS SQL DATA
BEGIN
    DECLARE v_xong        BOOLEAN DEFAULT FALSE;
    DECLARE v_ma_hddv     VARCHAR(10);
    DECLARE v_truoc_giam  DECIMAL(12,2);
    DECLARE v_giam        DECIMAL(12,2);
    DECLARE v_phan_phim   DECIMAL(14,2);
    DECLARE v_giam_phan_bo DECIMAL(14,2);
    DECLARE v_thuc_thu    DECIMAL(14,2) DEFAULT 0;

    DECLARE cur_hoa_don CURSOR FOR
        SELECT h.ma_hddv,
               h.thanh_tien_truoc_giam,
               h.so_tien_giam,
               SUM(v.gia_ve * v.so_luong_ve)
        FROM HOA_DON_DAT_VE h
        JOIN VE_XEM_PHIM v ON v.ma_hddv = h.ma_hddv
        JOIN SUAT_CHIEU s  ON s.ma_suat = v.ma_suat
        WHERE s.ma_phim = p_ma_phim
          AND s.ngay_chieu BETWEEN p_tu_ngay AND p_den_ngay
        GROUP BY h.ma_hddv, h.thanh_tien_truoc_giam, h.so_tien_giam;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_xong = TRUE;

    -- Kiểm tra tham số
    IF p_ma_phim IS NULL OR TRIM(p_ma_phim) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mã phim không được để trống';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM PHIM WHERE ma_phim = p_ma_phim) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mã phim không tồn tại trong danh mục';
    END IF;

    IF p_tu_ngay IS NULL OR p_den_ngay IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cần nhập đủ ngày bắt đầu và ngày kết thúc';
    END IF;

    IF p_tu_ngay > p_den_ngay THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ngày bắt đầu phải trước hoặc bằng ngày kết thúc';
    END IF;

    OPEN cur_hoa_don;

    duyet_hoa_don: LOOP
        FETCH cur_hoa_don INTO v_ma_hddv, v_truoc_giam, v_giam, v_phan_phim;
        IF v_xong THEN
            LEAVE duyet_hoa_don;
        END IF;

        IF v_giam > 0 AND v_truoc_giam > 0 THEN
            SET v_giam_phan_bo = ROUND(v_giam * v_phan_phim / v_truoc_giam, 2);
        ELSE
            SET v_giam_phan_bo = 0;
        END IF;

        SET v_thuc_thu = v_thuc_thu + v_phan_phim - v_giam_phan_bo;
    END LOOP duyet_hoa_don;

    CLOSE cur_hoa_don;

    RETURN v_thuc_thu;
END$$

-- ------------------------------------------------------------
-- fn_hang_thanh_vien(ma_kh, năm)
--
-- Con trỏ duyệt mọi hóa đơn (đặt vé và bắp nước) của khách trong
-- năm, theo thứ tự thời gian, để tính:
--     tổng chi tiêu = SUM(tong_tien)
--     số lần đến rạp = số NGÀY KHÁC NHAU có hóa đơn
--                      (mua vé và bắp nước cùng ngày tính là 1 lần)
-- Xếp hạng:
--     Kim cương : chi >= 700.000 và đến rạp >= 4 lần
--     Vàng      : chi >= 400.000
--     Bạc       : chi >= 200.000 hoặc đến rạp >= 2 lần
--     Thành viên: còn lại (kể cả chưa phát sinh giao dịch)
-- ------------------------------------------------------------
CREATE FUNCTION fn_hang_thanh_vien(
    p_ma_kh VARCHAR(10),
    p_nam   INT
)
RETURNS VARCHAR(20)
READS SQL DATA
BEGIN
    DECLARE v_xong        BOOLEAN DEFAULT FALSE;
    DECLARE v_ngay        DATETIME;
    DECLARE v_tien        DECIMAL(12,2);
    DECLARE v_ngay_truoc  DATE DEFAULT NULL;
    DECLARE v_tong_chi    DECIMAL(14,2) DEFAULT 0;
    DECLARE v_so_lan_den  INT DEFAULT 0;
    DECLARE v_nam_dang_ky INT;

    DECLARE cur_giao_dich CURSOR FOR
        SELECT ngay_thanh_toan, tong_tien
        FROM (
            SELECT ngay_thanh_toan, tong_tien
            FROM HOA_DON_DAT_VE
            WHERE ma_kh = p_ma_kh AND YEAR(ngay_thanh_toan) = p_nam
            UNION ALL
            SELECT ngay_thanh_toan, tong_tien
            FROM HOA_DON_BAP_NUOC
            WHERE ma_kh = p_ma_kh AND YEAR(ngay_thanh_toan) = p_nam
        ) gd
        ORDER BY ngay_thanh_toan;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_xong = TRUE;

    -- Kiểm tra tham số
    IF p_ma_kh IS NULL OR TRIM(p_ma_kh) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mã khách hàng không được để trống';
    END IF;

    IF p_nam IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Năm xét hạng không được để trống';
    END IF;

    SELECT YEAR(ngay_dang_ky) INTO v_nam_dang_ky
    FROM KHACH_HANG
    WHERE ma_kh = p_ma_kh;

    IF v_nam_dang_ky IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mã khách hàng không tồn tại';
    END IF;

    IF p_nam < v_nam_dang_ky OR p_nam > YEAR(CURDATE()) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Năm xét hạng phải từ năm đăng ký của khách đến năm hiện tại';
    END IF;

    OPEN cur_giao_dich;

    duyet_giao_dich: LOOP
        FETCH cur_giao_dich INTO v_ngay, v_tien;
        IF v_xong THEN
            LEAVE duyet_giao_dich;
        END IF;

        SET v_tong_chi = v_tong_chi + v_tien;

        -- Hóa đơn đầu tiên của một ngày mới -> thêm một lần đến rạp
        IF v_ngay_truoc IS NULL OR DATE(v_ngay) <> v_ngay_truoc THEN
            SET v_so_lan_den = v_so_lan_den + 1;
            SET v_ngay_truoc = DATE(v_ngay);
        END IF;
    END LOOP duyet_giao_dich;

    CLOSE cur_giao_dich;

    IF v_tong_chi >= 700000 AND v_so_lan_den >= 4 THEN
        RETURN 'Kim cương';
    ELSEIF v_tong_chi >= 400000 THEN
        RETURN 'Vàng';
    ELSEIF v_tong_chi >= 200000 OR v_so_lan_den >= 2 THEN
        RETURN 'Bạc';
    END IF;

    RETURN 'Thành viên';
END$$

DELIMITER ;
