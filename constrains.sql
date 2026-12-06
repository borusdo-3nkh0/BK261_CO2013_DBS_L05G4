-- ============================================================
-- constrains.sql | CINEMA_DB | MySQL 8
--
-- RÀNG BUỘC ĐÃ CÓ TRONG btl_database.sql
--
-- (2)  NGUOI: sdt và email có hai ràng buộc UNIQUE riêng.
-- (9)  VE_XEM_PHIM: hai khóa ngoại ghép bảo đảm ghế thuộc
--      đúng phòng, đúng rạp của suất chiếu.
-- (10) VE_XEM_PHIM: UNIQUE theo suất, rạp, phòng và ghế
--      ngăn hai dòng vé bán cùng ghế trong cùng suất.
--
-- ĐÃ CÓ MỘT PHẦN
--
-- (7)  Thẻ đã có CHECK ngày hết hạn > ngày phát hành.
--      Cần thêm ngày phát hành >= ngày đăng ký của khách.
-- (14) Đã kiểm tra > 0 cho lương, sức chứa, thời lượng phim,
--      giá vé, số lượng món và giá món. Điểm khách hàng trong
--      file ban đầu cho phép 0. Script này sửa theo BTL1.
--
-- Bản btl_database.sql hiện tại đã bỏ CHECK tự quản lý.
-- Mục (12) bên dưới xử lý cả tự quản lý và quản lý cùng rạp.
--
-- BỔ SUNG CHO BTL2
--
-- (EERD) Disjoint NGUOI -> KHACH_HANG / NHAN_VIEN.
-- Thuộc tính dẫn xuất DAO_DIEN.so_phim (cuối file).
--
-- DÙNG ĐỂ TRÌNH BÀY MỤC 2.2 (xem kiem_thu.sql, phần 2.2):
--   2.2.1 Ràng buộc nghiệp vụ: (4) chống trùng lịch phòng chiếu
--         -> rb_lap_lich, rb_suat_bi, rb_suat_bu, rb_phim_au.
--   2.2.2 Thuộc tính dẫn xuất: HOA_DON_DAT_VE.tong_tien (B)
--         -> KHACH_HANG.diem_tich_luy (A). B được tính trước
--         (rb_hddv_bu), rồi A cập nhật từ B (rb_hddv_au).
--
-- Cài một lần, sau khi tạo đủ 22 bảng và trước khi nạp mẫu.
-- Các bảng cần dùng InnoDB.
-- ============================================================

USE CINEMA_DB;
SET NAMES utf8mb4;

-- (14) Hoàn tất điều kiện điểm tích lũy là số nguyên dương.
ALTER TABLE KHACH_HANG
    DROP CHECK chk_khach_hang_diem,
    ALTER COLUMN diem_tich_luy SET DEFAULT 1,
    ADD CONSTRAINT chk_khach_hang_diem_duong
        CHECK (diem_tich_luy > 0);

DELIMITER $$

-- ============================================================
-- (7) Ngày phát hành thẻ so với ngày đăng ký của khách.
-- Kiểm tra cả khi sửa ngày đăng ký sau khi khách đã có thẻ.
-- ============================================================

CREATE PROCEDURE rb_kiem_tra_ngay_the(
    IN p_ma_kh VARCHAR(10),
    IN p_ngay_phat_hanh DATE
)
BEGIN
    IF EXISTS (
        SELECT 1
        FROM KHACH_HANG
        WHERE ma_kh = p_ma_kh
          AND ngay_dang_ky > p_ngay_phat_hanh
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Ngày phát hành thẻ phải từ ngày đăng ký của khách trở đi';
    END IF;
END$$

CREATE TRIGGER rb_the_bi
BEFORE INSERT ON THE_THANH_VIEN
FOR EACH ROW
    CALL rb_kiem_tra_ngay_the(NEW.ma_kh, NEW.ngay_phat_hanh)$$

CREATE TRIGGER rb_the_bu
BEFORE UPDATE ON THE_THANH_VIEN
FOR EACH ROW
    CALL rb_kiem_tra_ngay_the(NEW.ma_kh, NEW.ngay_phat_hanh)$$

-- ============================================================
-- (EERD) Chuyên biệt hóa NGUOI là disjoint (d):
-- một người không thể vừa là KHACH_HANG vừa là NHAN_VIEN.
-- Thao tác vi phạm: INSERT vào một bảng con với mã đã có ở
-- bảng con kia, hoặc UPDATE mã của bảng con thành mã đó.
-- ============================================================

CREATE PROCEDURE rb_kiem_tra_disjoint(
    IN p_ma VARCHAR(10),
    IN p_vai_tro_moi VARCHAR(10)   -- 'KHACH' hoặc 'NHANVIEN'
)
BEGIN
    IF p_vai_tro_moi = 'KHACH'
       AND EXISTS (SELECT 1 FROM NHAN_VIEN WHERE ma_nv = p_ma) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Người này đã là nhân viên, không thể đồng thời là khách hàng';
    END IF;

    IF p_vai_tro_moi = 'NHANVIEN'
       AND EXISTS (SELECT 1 FROM KHACH_HANG WHERE ma_kh = p_ma) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Người này đã là khách hàng, không thể đồng thời là nhân viên';
    END IF;
END$$

CREATE TRIGGER rb_khach_bi
BEFORE INSERT ON KHACH_HANG
FOR EACH ROW
    CALL rb_kiem_tra_disjoint(NEW.ma_kh, 'KHACH')$$

CREATE TRIGGER rb_khach_bu
BEFORE UPDATE ON KHACH_HANG
FOR EACH ROW
BEGIN
    IF NEW.ma_kh <> OLD.ma_kh THEN
        CALL rb_kiem_tra_disjoint(NEW.ma_kh, 'KHACH');
    END IF;

    IF NEW.ngay_dang_ky <> OLD.ngay_dang_ky AND EXISTS (
        SELECT 1
        FROM THE_THANH_VIEN
        WHERE ma_kh = OLD.ma_kh
          AND ngay_phat_hanh < NEW.ngay_dang_ky
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Ngày đăng ký mới muộn hơn ngày phát hành thẻ hiện có';
    END IF;
END$$

-- ============================================================
-- (12) Quản lý nhân sự.
-- Khi chuyển rạp của một quản lý, phải xét cả cấp dưới hiện có.
-- ============================================================

CREATE PROCEDURE rb_kiem_tra_quan_ly(
    IN p_ma_nv VARCHAR(10),
    IN p_ma_nvql VARCHAR(10),
    IN p_ma_rap VARCHAR(10)
)
BEGIN
    IF p_ma_nvql = p_ma_nv THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Nhân viên không thể tự quản lý chính mình';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM NHAN_VIEN
        WHERE ma_nv = p_ma_nvql
          AND ma_rap_lam_viec <> p_ma_rap
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Người quản lý và nhân viên phải làm cùng rạp';
    END IF;
END$$

CREATE TRIGGER rb_nhan_vien_bi
BEFORE INSERT ON NHAN_VIEN
FOR EACH ROW
BEGIN
    CALL rb_kiem_tra_disjoint(NEW.ma_nv, 'NHANVIEN');
    CALL rb_kiem_tra_quan_ly(
        NEW.ma_nv, NEW.ma_nvql, NEW.ma_rap_lam_viec
    );
END$$

CREATE TRIGGER rb_nhan_vien_bu
BEFORE UPDATE ON NHAN_VIEN
FOR EACH ROW
BEGIN
    IF NEW.ma_nv <> OLD.ma_nv THEN
        CALL rb_kiem_tra_disjoint(NEW.ma_nv, 'NHANVIEN');
    END IF;

    CALL rb_kiem_tra_quan_ly(
        NEW.ma_nv, NEW.ma_nvql, NEW.ma_rap_lam_viec
    );

    IF NEW.ma_rap_lam_viec <> OLD.ma_rap_lam_viec AND EXISTS (
        SELECT 1
        FROM NHAN_VIEN
        WHERE ma_nvql = OLD.ma_nv
          AND ma_rap_lam_viec <> NEW.ma_rap_lam_viec
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cần chuyển cấp dưới sang quản lý phù hợp trước khi đổi rạp';
    END IF;
END$$

-- ============================================================
-- (3, 4, 5) Lịch chiếu.
-- Tự tính giờ kết thúc và kiểm tra ngày khởi chiếu, trùng lịch.
-- p_ma_suat_cu dùng để bỏ qua chính suất đang cập nhật.
-- ============================================================

CREATE PROCEDURE rb_lap_lich(
    IN p_ma_suat_cu VARCHAR(10),
    IN p_ma_phim VARCHAR(10),
    IN p_ma_rap VARCHAR(10),
    IN p_ma_phong VARCHAR(10),
    IN p_ngay DATE,
    IN p_bat_dau TIME,
    OUT p_ket_thuc TIME
)
BEGIN
    DECLARE v_khoi_chieu DATE;
    DECLARE v_thoi_luong INT;
    DECLARE v_phong VARCHAR(10);
    DECLARE v_trung VARCHAR(128);

    -- Tuần tự hóa các thao tác lập lịch cho cùng một phòng.
    SELECT ma_phong INTO v_phong
    FROM PHONG_CHIEU
    WHERE ma_rap = p_ma_rap AND ma_phong = p_ma_phong
    FOR UPDATE;

    SELECT ngay_khoi_chieu, thoi_luong
      INTO v_khoi_chieu, v_thoi_luong
    FROM PHIM
    WHERE ma_phim = p_ma_phim
    FOR SHARE;

    IF p_ngay < v_khoi_chieu THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Ngày chiếu không thể trước ngày khởi chiếu của phim';
    END IF;

    SET p_ket_thuc = ADDTIME(
        p_bat_dau, SEC_TO_TIME((v_thoi_luong + 15) * 60)
    );

    SELECT CONCAT('Suất ', TIME_FORMAT(p_bat_dau, '%H:%i'), '–',
                  TIME_FORMAT(p_ket_thuc, '%H:%i'), ' bị trùng với suất ', s.ma_suat,
                  ' (', TIME_FORMAT(s.gio_bat_dau, '%H:%i'), '–',
                  TIME_FORMAT(s.gio_ket_thuc, '%H:%i'), ') cùng phòng ',
                  p_ma_rap, '/', p_ma_phong, ' ngày ', DATE_FORMAT(p_ngay, '%d/%m/%Y'))
      INTO v_trung
    FROM SUAT_CHIEU s
    WHERE s.ma_rap = p_ma_rap
      AND s.ma_phong = p_ma_phong
      AND s.ngay_chieu = p_ngay
      AND (p_ma_suat_cu IS NULL OR s.ma_suat <> p_ma_suat_cu)
      AND s.gio_bat_dau <= p_ket_thuc
      AND p_bat_dau <= s.gio_ket_thuc
    ORDER BY s.gio_bat_dau
    LIMIT 1;

    IF v_trung IS NOT NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_trung;
    END IF;
END$$

CREATE TRIGGER rb_suat_bi
BEFORE INSERT ON SUAT_CHIEU
FOR EACH ROW
BEGIN
    DECLARE v_ket_thuc TIME;

    CALL rb_lap_lich(
        NULL, NEW.ma_phim, NEW.ma_rap, NEW.ma_phong,
        NEW.ngay_chieu, NEW.gio_bat_dau, v_ket_thuc
    );
    SET NEW.gio_ket_thuc = v_ket_thuc;
END$$

CREATE TRIGGER rb_suat_bu
BEFORE UPDATE ON SUAT_CHIEU
FOR EACH ROW
BEGIN
    DECLARE v_ket_thuc TIME;

    CALL rb_lap_lich(
        OLD.ma_suat, NEW.ma_phim, NEW.ma_rap, NEW.ma_phong,
        NEW.ngay_chieu, NEW.gio_bat_dau, v_ket_thuc
    );
    SET NEW.gio_ket_thuc = v_ket_thuc;
END$$

-- ============================================================
-- (1, 11, 16) Kiểm tra vé hiện có.
-- Tuổi tính bằng hiệu hai năm theo đúng công thức trong BTL1.
-- Sức chứa tính bằng SUM(so_luong_ve), vì lược đồ cho phép
-- so_luong_ve lớn hơn 1 trên một dòng.
-- ============================================================

CREATE PROCEDURE rb_kiem_tra_ve()
BEGIN
    IF EXISTS (
        SELECT 1
        FROM VE_XEM_PHIM v
        JOIN HOA_DON_DAT_VE h ON h.ma_hddv = v.ma_hddv
        JOIN NGUOI n ON n.ma_nguoi = h.ma_kh
        JOIN SUAT_CHIEU s ON s.ma_suat = v.ma_suat
        JOIN PHIM p ON p.ma_phim = s.ma_phim
        WHERE YEAR(h.ngay_thanh_toan) - YEAR(n.ngay_sinh) < p.do_tuoi
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Khách hàng chưa đủ tuổi xem phim tại thời điểm thanh toán';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM VE_XEM_PHIM v
        JOIN HOA_DON_DAT_VE h ON h.ma_hddv = v.ma_hddv
        JOIN SUAT_CHIEU s ON s.ma_suat = v.ma_suat
        WHERE h.ngay_thanh_toan >= TIMESTAMP(s.ngay_chieu, s.gio_bat_dau)
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Vé phải được thanh toán trước giờ bắt đầu suất chiếu';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM VE_XEM_PHIM v
        JOIN PHONG_CHIEU p
          ON p.ma_rap = v.ma_rap AND p.ma_phong = v.ma_phong
        GROUP BY v.ma_suat, p.tong_so_ghe
        HAVING SUM(v.so_luong_ve) > p.tong_so_ghe
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Số vé bán của suất chiếu vượt sức chứa của phòng';
    END IF;
END$$

CREATE TRIGGER rb_nguoi_au
AFTER UPDATE ON NGUOI
FOR EACH ROW
BEGIN
    IF OLD.ngay_sinh <> NEW.ngay_sinh THEN
        CALL rb_kiem_tra_ve();
    END IF;
END$$

CREATE TRIGGER rb_phong_au
AFTER UPDATE ON PHONG_CHIEU
FOR EACH ROW
BEGIN
    IF NEW.tong_so_ghe < OLD.tong_so_ghe THEN
        CALL rb_kiem_tra_ve();
    END IF;
END$$

CREATE TRIGGER rb_suat_au
AFTER UPDATE ON SUAT_CHIEU
FOR EACH ROW
    CALL rb_kiem_tra_ve()$$

CREATE TRIGGER rb_phim_au
AFTER UPDATE ON PHIM
FOR EACH ROW
BEGIN
    IF NEW.thoi_luong <> OLD.thoi_luong
       OR NEW.ngay_khoi_chieu <> OLD.ngay_khoi_chieu THEN
        -- Kích hoạt lại rb_suat_bu để tính giờ và kiểm tra lịch.
        UPDATE SUAT_CHIEU
        SET gio_ket_thuc = gio_ket_thuc
        WHERE ma_phim = NEW.ma_phim;
    END IF;

    IF NEW.do_tuoi <> OLD.do_tuoi THEN
        CALL rb_kiem_tra_ve();
    END IF;
END$$

-- ============================================================
-- (6, 8, 15) Tiền vé, hiệu lực và mức giảm khuyến mãi.
-- Tiền trước giảm lấy từ các dòng vé. Giá trị phần trăm
-- trong CSDL thuộc thang 0..100.
-- ============================================================

CREATE PROCEDURE rb_tinh_giam(
    IN p_ma_km VARCHAR(10),
    IN p_ngay_tt DATETIME,
    IN p_truoc_giam DECIMAL(12,2),
    OUT p_so_tien_giam DECIMAL(12,2)
)
BEGIN
    DECLARE v_tu DATE;
    DECLARE v_den DATE;
    DECLARE v_phan_tram DECIMAL(5,2);
    DECLARE v_muc_tran DECIMAL(12,2);

    SET p_so_tien_giam = 0;

    IF p_ma_km IS NOT NULL THEN
        SELECT ngay_bat_dau, ngay_ket_thuc, phan_tram, giam_toi_da
          INTO v_tu, v_den, v_phan_tram, v_muc_tran
        FROM CHUONG_TRINH_KHUYEN_MAI
        WHERE ma_km = p_ma_km;

        IF v_tu IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Mã khuyến mãi không tồn tại';
        END IF;

        IF DATE(p_ngay_tt) NOT BETWEEN v_tu AND v_den THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Khuyến mãi không có hiệu lực vào ngày thanh toán';
        END IF;

        SET p_so_tien_giam = LEAST(
            ROUND(p_truoc_giam * v_phan_tram / 100, 2),
            v_muc_tran
        );
    END IF;
END$$

CREATE TRIGGER rb_hddv_bi
BEFORE INSERT ON HOA_DON_DAT_VE
FOR EACH ROW
BEGIN
    DECLARE v_giam DECIMAL(12,2);

    -- Lúc tạo hóa đơn chưa có vé vì vé cần FK đến hóa đơn.
    CALL rb_tinh_giam(NEW.ma_km, NEW.ngay_thanh_toan, 0, v_giam);
    SET NEW.thanh_tien_truoc_giam = 0;
    SET NEW.so_tien_giam = v_giam;
    SET NEW.tong_tien = 0;
END$$

CREATE TRIGGER rb_hddv_bu
BEFORE UPDATE ON HOA_DON_DAT_VE
FOR EACH ROW
BEGIN
    DECLARE v_truoc_giam DECIMAL(12,2);
    DECLARE v_giam DECIMAL(12,2);

    SELECT COALESCE(SUM(gia_ve * so_luong_ve), 0)
      INTO v_truoc_giam
    FROM VE_XEM_PHIM
    WHERE ma_hddv = OLD.ma_hddv;

    CALL rb_tinh_giam(
        NEW.ma_km, NEW.ngay_thanh_toan, v_truoc_giam, v_giam
    );

    SET NEW.thanh_tien_truoc_giam = v_truoc_giam;
    SET NEW.so_tien_giam = v_giam;
    SET NEW.tong_tien = v_truoc_giam - v_giam;
END$$

CREATE TRIGGER rb_km_au
AFTER UPDATE ON CHUONG_TRINH_KHUYEN_MAI
FOR EACH ROW
BEGIN
    IF NEW.phan_tram <> OLD.phan_tram
       OR NEW.giam_toi_da <> OLD.giam_toi_da
       OR NEW.ngay_bat_dau <> OLD.ngay_bat_dau
       OR NEW.ngay_ket_thuc <> OLD.ngay_ket_thuc THEN
        UPDATE HOA_DON_DAT_VE
        SET tong_tien = tong_tien
        WHERE ma_km = NEW.ma_km;
    END IF;
END$$

-- Gán lại tong_tien để trigger BEFORE UPDATE của hóa đơn
-- tính từ toàn bộ chi tiết. Cách này tránh cộng hai lần.
CREATE TRIGGER rb_ve_ai
AFTER INSERT ON VE_XEM_PHIM
FOR EACH ROW
BEGIN
    CALL rb_kiem_tra_ve();
    UPDATE HOA_DON_DAT_VE
    SET tong_tien = tong_tien
    WHERE ma_hddv = NEW.ma_hddv;
END$$

CREATE TRIGGER rb_ve_au
AFTER UPDATE ON VE_XEM_PHIM
FOR EACH ROW
BEGIN
    CALL rb_kiem_tra_ve();
    UPDATE HOA_DON_DAT_VE
    SET tong_tien = tong_tien
    WHERE ma_hddv IN (OLD.ma_hddv, NEW.ma_hddv);
END$$

CREATE TRIGGER rb_ve_ad
AFTER DELETE ON VE_XEM_PHIM
FOR EACH ROW
    UPDATE HOA_DON_DAT_VE
    SET tong_tien = tong_tien
    WHERE ma_hddv = OLD.ma_hddv$$

-- ============================================================
-- (17) Tổng hóa đơn bắp nước.
-- Theo lược đồ BTL1, đơn giá lấy từ BAP_NUOC.gia.
-- Do đó sửa giá món cũng làm thay đổi hóa đơn đang dùng món đó.
-- ============================================================

CREATE TRIGGER rb_hdbn_bi
BEFORE INSERT ON HOA_DON_BAP_NUOC
FOR EACH ROW
    SET NEW.tong_tien = 0$$

CREATE TRIGGER rb_hdbn_bu
BEFORE UPDATE ON HOA_DON_BAP_NUOC
FOR EACH ROW
BEGIN
    DECLARE v_tong DECIMAL(12,2);

    SELECT COALESCE(SUM(ct.so_luong * m.gia), 0)
      INTO v_tong
    FROM CHI_TIET_HDBN ct
    JOIN BAP_NUOC m ON m.ma_mon = ct.ma_mon
    WHERE ct.ma_hdbn = OLD.ma_hdbn;

    SET NEW.tong_tien = v_tong;
END$$

CREATE TRIGGER rb_ct_ai
AFTER INSERT ON CHI_TIET_HDBN
FOR EACH ROW
    UPDATE HOA_DON_BAP_NUOC
    SET tong_tien = tong_tien
    WHERE ma_hdbn = NEW.ma_hdbn$$

CREATE TRIGGER rb_ct_au
AFTER UPDATE ON CHI_TIET_HDBN
FOR EACH ROW
    UPDATE HOA_DON_BAP_NUOC
    SET tong_tien = tong_tien
    WHERE ma_hdbn IN (OLD.ma_hdbn, NEW.ma_hdbn)$$

CREATE TRIGGER rb_ct_ad
AFTER DELETE ON CHI_TIET_HDBN
FOR EACH ROW
    UPDATE HOA_DON_BAP_NUOC
    SET tong_tien = tong_tien
    WHERE ma_hdbn = OLD.ma_hdbn$$

CREATE TRIGGER rb_mon_au
AFTER UPDATE ON BAP_NUOC
FOR EACH ROW
BEGIN
    IF NEW.gia <> OLD.gia THEN
        UPDATE HOA_DON_BAP_NUOC h
        SET h.tong_tien = h.tong_tien
        WHERE EXISTS (
            SELECT 1
            FROM CHI_TIET_HDBN ct
            WHERE ct.ma_hdbn = h.ma_hdbn
              AND ct.ma_mon = NEW.ma_mon
        );
    END IF;
END$$

-- ============================================================
-- (13) Điểm tích lũy.
-- Mỗi hóa đơn đóng góp FLOOR(tong_tien / 10000) điểm.
-- Hóa đơn mới có tổng 0. Khi thêm dòng chi tiết, trigger
-- tính tổng trước, rồi mới điều chỉnh điểm từ tổng đó.
-- ============================================================

CREATE PROCEDURE rb_dieu_chinh_diem(
    IN p_khach_cu VARCHAR(10),
    IN p_tien_cu DECIMAL(12,2),
    IN p_khach_moi VARCHAR(10),
    IN p_tien_moi DECIMAL(12,2)
)
BEGIN
    DECLARE v_diem_cu INT;
    DECLARE v_diem_moi INT;

    SET v_diem_cu = FLOOR(p_tien_cu / 10000);
    SET v_diem_moi = FLOOR(p_tien_moi / 10000);

    IF p_khach_cu <=> p_khach_moi THEN
        IF v_diem_moi <> v_diem_cu THEN
            UPDATE KHACH_HANG
            SET diem_tich_luy = diem_tich_luy + v_diem_moi - v_diem_cu
            WHERE ma_kh = p_khach_moi;
        END IF;
    ELSE
        IF p_khach_cu IS NOT NULL AND v_diem_cu > 0 THEN
            UPDATE KHACH_HANG
            SET diem_tich_luy = diem_tich_luy - v_diem_cu
            WHERE ma_kh = p_khach_cu;
        END IF;

        IF p_khach_moi IS NOT NULL AND v_diem_moi > 0 THEN
            UPDATE KHACH_HANG
            SET diem_tich_luy = diem_tich_luy + v_diem_moi
            WHERE ma_kh = p_khach_moi;
        END IF;
    END IF;
END$$

CREATE TRIGGER rb_hddv_au
AFTER UPDATE ON HOA_DON_DAT_VE
FOR EACH ROW
BEGIN
    -- Đổi chủ hóa đơn hoặc ngày thanh toán có thể làm vé
    -- đã bán vi phạm tuổi tối thiểu hoặc thời điểm đặt vé.
    IF OLD.ma_kh <> NEW.ma_kh
       OR OLD.ngay_thanh_toan <> NEW.ngay_thanh_toan THEN
        CALL rb_kiem_tra_ve();
    END IF;

    CALL rb_dieu_chinh_diem(
        OLD.ma_kh, OLD.tong_tien, NEW.ma_kh, NEW.tong_tien
    );
END$$

CREATE TRIGGER rb_hddv_ad
AFTER DELETE ON HOA_DON_DAT_VE
FOR EACH ROW
    CALL rb_dieu_chinh_diem(OLD.ma_kh, OLD.tong_tien, NULL, 0)$$

CREATE TRIGGER rb_hdbn_au
AFTER UPDATE ON HOA_DON_BAP_NUOC
FOR EACH ROW
    CALL rb_dieu_chinh_diem(
        OLD.ma_kh, OLD.tong_tien, NEW.ma_kh, NEW.tong_tien
    )$$

CREATE TRIGGER rb_hdbn_ad
AFTER DELETE ON HOA_DON_BAP_NUOC
FOR EACH ROW
    CALL rb_dieu_chinh_diem(OLD.ma_kh, OLD.tong_tien, NULL, 0)$$

-- ============================================================
-- Thuộc tính dẫn xuất DAO_DIEN.so_phim = số phim trong CHI_DAO.
-- DML làm thay đổi: INSERT/DELETE/UPDATE trên CHI_DAO,
-- DELETE PHIM (CHI_DAO bị xóa theo ON DELETE CASCADE, mà
-- thao tác cascade trong MySQL không kích hoạt trigger),
-- và sửa trực tiếp cột so_phim (bị tính lại, không cho nhập tay).
-- ============================================================

CREATE TRIGGER rb_dd_bi
BEFORE INSERT ON DAO_DIEN
FOR EACH ROW
    SET NEW.so_phim = (
        SELECT COUNT(*) FROM CHI_DAO WHERE ma_dd = NEW.ma_dd
    )$$

CREATE TRIGGER rb_dd_bu
BEFORE UPDATE ON DAO_DIEN
FOR EACH ROW
    SET NEW.so_phim = (
        SELECT COUNT(*) FROM CHI_DAO WHERE ma_dd = NEW.ma_dd
    )$$

CREATE TRIGGER rb_chi_dao_ai
AFTER INSERT ON CHI_DAO
FOR EACH ROW
    UPDATE DAO_DIEN
    SET so_phim = so_phim
    WHERE ma_dd = NEW.ma_dd$$

CREATE TRIGGER rb_chi_dao_au
AFTER UPDATE ON CHI_DAO
FOR EACH ROW
    UPDATE DAO_DIEN
    SET so_phim = so_phim
    WHERE ma_dd IN (OLD.ma_dd, NEW.ma_dd)$$

CREATE TRIGGER rb_chi_dao_ad
AFTER DELETE ON CHI_DAO
FOR EACH ROW
    UPDATE DAO_DIEN
    SET so_phim = so_phim
    WHERE ma_dd = OLD.ma_dd$$

CREATE TRIGGER rb_phim_ad
AFTER DELETE ON PHIM
FOR EACH ROW
    -- Không biết trước đạo diễn nào bị ảnh hưởng (CHI_DAO đã bị
    -- cascade), nên chỉ tính lại những đạo diễn đang lệch số liệu.
    UPDATE DAO_DIEN d
    SET d.so_phim = d.so_phim
    WHERE d.so_phim <> (
        SELECT COUNT(*) FROM CHI_DAO c WHERE c.ma_dd = d.ma_dd
    )$$

DELIMITER ;