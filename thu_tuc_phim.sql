-- ============================================================
-- thu_tuc_phim.sql | CINEMA_DB | MySQL 8
-- Mục 2.1: Thủ tục thêm / sửa / xóa dữ liệu bảng PHIM.
--
--   sp_them_phim  : thêm phim mới (mã để trống -> tự sinh P##).
--   sp_sua_phim   : sửa thông tin phim, chặn các thay đổi làm
--                   sai lệch suất chiếu / vé đã bán.
--   sp_xoa_phim   : xóa phim chưa từng được xếp suất chiếu.
--
-- Mọi lỗi được báo bằng SIGNAL SQLSTATE '45000' với thông báo
-- cụ thể (giá trị nào sai, sai vì sao, đối tượng nào gây xung đột).
-- Ứng dụng web hiển thị nguyên văn thông báo này.
-- ============================================================

USE CINEMA_DB;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_bao_loi;
DROP PROCEDURE IF EXISTS sp_kiem_tra_du_lieu_phim;
DROP PROCEDURE IF EXISTS sp_them_phim;
DROP PROCEDURE IF EXISTS sp_sua_phim;
DROP PROCEDURE IF EXISTS sp_xoa_phim;

DELIMITER $$

-- MESSAGE_TEXT của SIGNAL tối đa 128 ký tự.
CREATE PROCEDURE sp_bao_loi(IN p_thong_bao VARCHAR(500))
BEGIN
    DECLARE v_msg VARCHAR(128) DEFAULT LEFT(p_thong_bao, 128);
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
END$$

-- ------------------------------------------------------------
-- Kiểm tra các trường của một phim, dùng chung cho thêm và sửa.
-- p_ma_bo_qua: mã phim đang sửa (để không tự so trùng với chính nó).
-- ------------------------------------------------------------
CREATE PROCEDURE sp_kiem_tra_du_lieu_phim(
    IN p_ma_bo_qua       VARCHAR(10),
    IN p_ten_phim        VARCHAR(255),
    IN p_quoc_gia        VARCHAR(100),
    IN p_ngay_khoi_chieu DATE,
    IN p_do_tuoi         INT,
    IN p_tom_tat         TEXT,
    IN p_thoi_luong      INT
)
BEGIN
    DECLARE v_ma_trung VARCHAR(10);

    -- Tên phim
    IF p_ten_phim IS NULL OR p_ten_phim = '' THEN
        CALL sp_bao_loi('Tên phim không được để trống');
    END IF;

    IF CHAR_LENGTH(p_ten_phim) < 2 THEN
        CALL sp_bao_loi('Tên phim phải có ít nhất 2 ký tự');
    END IF;

    -- Quốc gia (không bắt buộc): chỉ gồm chữ cái, khoảng trắng, dấu gạch
    IF p_quoc_gia IS NOT NULL
       AND NOT REGEXP_LIKE(p_quoc_gia, '^[[:alpha:]][[:alpha:] .\'-]*$') THEN
        CALL sp_bao_loi(CONCAT('Quốc gia "', p_quoc_gia,
            '" không hợp lệ: chỉ được chứa chữ cái, khoảng trắng, dấu chấm hoặc gạch nối'));
    END IF;

    -- Ngày khởi chiếu
    IF p_ngay_khoi_chieu IS NULL THEN
        CALL sp_bao_loi('Ngày khởi chiếu không được để trống');
    END IF;

    IF p_ngay_khoi_chieu < '1895-12-28' THEN
        CALL sp_bao_loi(CONCAT('Ngày khởi chiếu ',
            DATE_FORMAT(p_ngay_khoi_chieu, '%d/%m/%Y'),
            ' không hợp lệ: trước buổi chiếu phim đầu tiên trên thế giới (28/12/1895)'));
    END IF;

    IF p_ngay_khoi_chieu > DATE_ADD(CURDATE(), INTERVAL 2 YEAR) THEN
        CALL sp_bao_loi(CONCAT('Ngày khởi chiếu ',
            DATE_FORMAT(p_ngay_khoi_chieu, '%d/%m/%Y'),
            ' quá xa: chỉ nhận phim khởi chiếu trong vòng 2 năm tới (đến ',
            DATE_FORMAT(DATE_ADD(CURDATE(), INTERVAL 2 YEAR), '%d/%m/%Y'), ')'));
    END IF;

    -- Độ tuổi theo phân loại phim của Việt Nam
    IF p_do_tuoi IS NULL THEN
        CALL sp_bao_loi('Độ tuổi (phân loại phim) không được để trống');
    END IF;

    IF p_do_tuoi NOT IN (0, 13, 16, 18) THEN
        CALL sp_bao_loi(CONCAT('Độ tuổi ', p_do_tuoi,
            ' không hợp lệ: chỉ nhận 0 (P), 13 (T13), 16 (T16) hoặc 18 (T18)'));
    END IF;

    -- Thời lượng
    IF p_thoi_luong IS NULL THEN
        CALL sp_bao_loi('Thời lượng phim không được để trống');
    END IF;

    IF p_thoi_luong < 30 OR p_thoi_luong > 300 THEN
        CALL sp_bao_loi(CONCAT('Thời lượng ', p_thoi_luong,
            ' phút không hợp lệ: phim chiếu rạp phải dài từ 30 đến 300 phút'));
    END IF;

    -- Tóm tắt
    IF p_tom_tat IS NOT NULL AND CHAR_LENGTH(p_tom_tat) > 2000 THEN
        CALL sp_bao_loi(CONCAT('Tóm tắt dài ', CHAR_LENGTH(p_tom_tat),
            ' ký tự, vượt giới hạn 2000 ký tự'));
    END IF;

    -- Không có hai phim cùng tên khởi chiếu trong cùng một năm
    -- (cho phép phim làm lại trùng tên ở năm khác).
    SELECT ma_phim INTO v_ma_trung
    FROM PHIM
    WHERE ten_phim = p_ten_phim
      AND YEAR(ngay_khoi_chieu) = YEAR(p_ngay_khoi_chieu)
      AND (p_ma_bo_qua IS NULL OR ma_phim <> p_ma_bo_qua)
    LIMIT 1;

    IF v_ma_trung IS NOT NULL THEN
        CALL sp_bao_loi(CONCAT('Đã có phim "', p_ten_phim, '" khởi chiếu năm ',
            YEAR(p_ngay_khoi_chieu), ' (mã ', v_ma_trung, ')'));
    END IF;
END$$

-- ------------------------------------------------------------
-- THÊM PHIM
-- ------------------------------------------------------------
CREATE PROCEDURE sp_them_phim(
    IN p_ma_phim         VARCHAR(20),
    IN p_ten_phim        VARCHAR(300),
    IN p_quoc_gia        VARCHAR(150),
    IN p_ngay_khoi_chieu DATE,
    IN p_do_tuoi         INT,
    IN p_tom_tat         TEXT,
    IN p_thoi_luong      INT
)
BEGIN
    DECLARE v_ma   VARCHAR(20)  DEFAULT NULLIF(UPPER(TRIM(p_ma_phim)), '');
    DECLARE v_ten  VARCHAR(300) DEFAULT TRIM(p_ten_phim);
    DECLARE v_qg   VARCHAR(150) DEFAULT NULLIF(TRIM(p_quoc_gia), '');
    DECLARE v_tt   TEXT         DEFAULT NULLIF(TRIM(p_tom_tat), '');

    IF CHAR_LENGTH(v_ten) > 255 THEN
        CALL sp_bao_loi(CONCAT('Tên phim dài ', CHAR_LENGTH(v_ten),
            ' ký tự, vượt giới hạn 255 ký tự'));
    END IF;

    IF CHAR_LENGTH(v_qg) > 100 THEN
        CALL sp_bao_loi('Tên quốc gia vượt giới hạn 100 ký tự');
    END IF;

    IF v_ma IS NULL THEN
        -- Tự sinh mã kế tiếp: P01, P02, ... (tối thiểu 2 chữ số)
        SELECT CONCAT('P', LPAD(COALESCE(MAX(CAST(SUBSTRING(ma_phim, 2) AS UNSIGNED)), 0) + 1, 2, '0'))
          INTO v_ma
        FROM PHIM
        WHERE REGEXP_LIKE(ma_phim, '^P[0-9]+$');
    ELSE
        IF NOT REGEXP_LIKE(v_ma, '^P[0-9]{2,9}$') THEN
            CALL sp_bao_loi(CONCAT('Mã phim "', v_ma,
                '" không hợp lệ: phải có dạng P và 2–9 chữ số, ví dụ P12'));
        END IF;

        IF EXISTS (SELECT 1 FROM PHIM WHERE ma_phim = v_ma) THEN
            CALL sp_bao_loi(CONCAT('Mã phim ', v_ma, ' đã tồn tại, hãy chọn mã khác hoặc để trống để tự sinh'));
        END IF;
    END IF;

    CALL sp_kiem_tra_du_lieu_phim(
        NULL, v_ten, v_qg, p_ngay_khoi_chieu, p_do_tuoi, v_tt, p_thoi_luong
    );

    INSERT INTO PHIM (ma_phim, ten_phim, quoc_gia, ngay_khoi_chieu, do_tuoi, tom_tat, thoi_luong)
    VALUES (v_ma, v_ten, v_qg, p_ngay_khoi_chieu, p_do_tuoi, v_tt, p_thoi_luong);

    SELECT v_ma AS ma_phim,
           CONCAT('Đã thêm phim "', v_ten, '" với mã ', v_ma) AS thong_bao;
END$$

-- ------------------------------------------------------------
-- SỬA PHIM
-- Ngoài các kiểm tra như khi thêm, còn chặn các thay đổi phá vỡ
-- dữ liệu đã phát sinh:
--   * Dời ngày khởi chiếu sau một suất chiếu đã xếp  -> RB (5).
--   * Đổi thời lượng khi đã bán vé (giờ kết thúc của vé đã bán
--     sẽ sai), hoặc làm suất chiếu bị trùng lịch       -> RB (3), (4).
--   * Nâng độ tuổi khi đã bán vé cho khách chưa đủ tuổi mới -> RB (1).
-- ------------------------------------------------------------
CREATE PROCEDURE sp_sua_phim(
    IN p_ma_phim         VARCHAR(20),
    IN p_ten_phim        VARCHAR(300),
    IN p_quoc_gia        VARCHAR(150),
    IN p_ngay_khoi_chieu DATE,
    IN p_do_tuoi         INT,
    IN p_tom_tat         TEXT,
    IN p_thoi_luong      INT
)
BEGIN
    DECLARE v_ma   VARCHAR(20)  DEFAULT UPPER(TRIM(p_ma_phim));
    DECLARE v_ten  VARCHAR(300) DEFAULT TRIM(p_ten_phim);
    DECLARE v_qg   VARCHAR(150) DEFAULT NULLIF(TRIM(p_quoc_gia), '');
    DECLARE v_tt   TEXT         DEFAULT NULLIF(TRIM(p_tom_tat), '');

    DECLARE v_thoi_luong_cu INT;
    DECLARE v_do_tuoi_cu    INT;
    DECLARE v_so_ve         INT;
    DECLARE v_suat          VARCHAR(10);
    DECLARE v_suat_khac     VARCHAR(10);
    DECLARE v_ngay_suat     DATE;
    DECLARE v_hoa_don       VARCHAR(10);

    IF v_ma IS NULL OR v_ma = '' THEN
        CALL sp_bao_loi('Cần chọn mã phim cần sửa');
    END IF;

    SELECT thoi_luong, do_tuoi
      INTO v_thoi_luong_cu, v_do_tuoi_cu
    FROM PHIM
    WHERE ma_phim = v_ma;

    IF v_thoi_luong_cu IS NULL THEN
        CALL sp_bao_loi(CONCAT('Không tìm thấy phim có mã ', v_ma));
    END IF;

    IF CHAR_LENGTH(v_ten) > 255 THEN
        CALL sp_bao_loi(CONCAT('Tên phim dài ', CHAR_LENGTH(v_ten),
            ' ký tự, vượt giới hạn 255 ký tự'));
    END IF;

    IF CHAR_LENGTH(v_qg) > 100 THEN
        CALL sp_bao_loi('Tên quốc gia vượt giới hạn 100 ký tự');
    END IF;

    CALL sp_kiem_tra_du_lieu_phim(
        v_ma, v_ten, v_qg, p_ngay_khoi_chieu, p_do_tuoi, v_tt, p_thoi_luong
    );

    -- (5) Ngày khởi chiếu mới không được sau suất chiếu sớm nhất
    SELECT ma_suat, ngay_chieu INTO v_suat, v_ngay_suat
    FROM SUAT_CHIEU
    WHERE ma_phim = v_ma AND ngay_chieu < p_ngay_khoi_chieu
    ORDER BY ngay_chieu, gio_bat_dau
    LIMIT 1;

    IF v_suat IS NOT NULL THEN
        CALL sp_bao_loi(CONCAT('Không thể dời ngày khởi chiếu sang ',
            DATE_FORMAT(p_ngay_khoi_chieu, '%d/%m/%Y'), ': phim đã có suất ', v_suat,
            ' chiếu ngày ', DATE_FORMAT(v_ngay_suat, '%d/%m/%Y')));
    END IF;

    -- (3), (4) Thay đổi thời lượng
    IF p_thoi_luong <> v_thoi_luong_cu THEN
        SELECT COUNT(*) INTO v_so_ve
        FROM VE_XEM_PHIM v
        JOIN SUAT_CHIEU s ON s.ma_suat = v.ma_suat
        WHERE s.ma_phim = v_ma;

        IF v_so_ve > 0 THEN
            CALL sp_bao_loi(CONCAT('Không thể đổi thời lượng: phim đã bán ', v_so_ve,
                ' vé, giờ kết thúc của các suất đã bán sẽ bị sai lệch'));
        END IF;

        -- Suất của phim này, sau khi đổi giờ kết thúc, có đè lên suất
        -- khác trong cùng phòng, cùng ngày hay không.
        SET v_suat = NULL;
        SELECT s.ma_suat, o.ma_suat INTO v_suat, v_suat_khac
        FROM SUAT_CHIEU s
        JOIN SUAT_CHIEU o
          ON o.ma_rap = s.ma_rap AND o.ma_phong = s.ma_phong
         AND o.ngay_chieu = s.ngay_chieu AND o.ma_suat <> s.ma_suat
        WHERE s.ma_phim = v_ma
          AND o.gio_bat_dau <= ADDTIME(s.gio_bat_dau, SEC_TO_TIME((p_thoi_luong + 15) * 60))
          AND s.gio_bat_dau <= IF(o.ma_phim = v_ma,
                                  ADDTIME(o.gio_bat_dau, SEC_TO_TIME((p_thoi_luong + 15) * 60)),
                                  o.gio_ket_thuc)
        LIMIT 1;

        IF v_suat IS NOT NULL THEN
            CALL sp_bao_loi(CONCAT('Thời lượng ', p_thoi_luong, ' phút làm suất ', v_suat,
                ' bị trùng giờ với suất ', v_suat_khac, ' trong cùng phòng chiếu'));
        END IF;
    END IF;

    -- (1) Nâng độ tuổi
    IF p_do_tuoi > v_do_tuoi_cu THEN
        SELECT COUNT(*), MIN(h.ma_hddv) INTO v_so_ve, v_hoa_don
        FROM VE_XEM_PHIM v
        JOIN SUAT_CHIEU s     ON s.ma_suat = v.ma_suat
        JOIN HOA_DON_DAT_VE h ON h.ma_hddv = v.ma_hddv
        JOIN NGUOI n          ON n.ma_nguoi = h.ma_kh
        WHERE s.ma_phim = v_ma
          AND YEAR(h.ngay_thanh_toan) - YEAR(n.ngay_sinh) < p_do_tuoi;

        IF v_so_ve > 0 THEN
            CALL sp_bao_loi(CONCAT('Không thể nâng độ tuổi lên ', p_do_tuoi, ': đã bán ', v_so_ve,
                ' vé cho khách chưa đủ ', p_do_tuoi, ' tuổi (ví dụ hóa đơn ', v_hoa_don, ')'));
        END IF;
    END IF;

    UPDATE PHIM
    SET ten_phim        = v_ten,
        quoc_gia        = v_qg,
        ngay_khoi_chieu = p_ngay_khoi_chieu,
        do_tuoi         = p_do_tuoi,
        tom_tat         = v_tt,
        thoi_luong      = p_thoi_luong
    WHERE ma_phim = v_ma;

    SELECT v_ma AS ma_phim,
           CONCAT('Đã cập nhật phim ', v_ma) AS thong_bao;
END$$

-- ------------------------------------------------------------
-- XÓA PHIM
-- Mục đích: gỡ khỏi danh mục những phim bị nhập sai hoặc bị hủy /
-- rút bản quyền phát hành TRƯỚC KHI đưa vào kinh doanh, để khách
-- không còn thấy và nhân viên không xếp lịch nhầm.
--
-- Được xóa : phim chưa từng có suất chiếu nào. Thể loại, đạo diễn,
--            diễn viên của phim bị xóa theo (ON DELETE CASCADE),
--            số phim của đạo diễn được trigger tính lại.
-- Không xóa: + phim đã bán vé -> phải giữ để đối soát hóa đơn,
--              doanh thu, điểm tích lũy của khách;
--            + phim đã xếp suất nhưng chưa bán vé -> phải hủy các
--              suất đó trước (tránh xóa lịch chiếu ngoài ý muốn).
-- ------------------------------------------------------------
CREATE PROCEDURE sp_xoa_phim(IN p_ma_phim VARCHAR(20))
BEGIN
    DECLARE v_ma      VARCHAR(20) DEFAULT UPPER(TRIM(p_ma_phim));
    DECLARE v_ten     VARCHAR(255);
    DECLARE v_so_ve   INT;
    DECLARE v_so_hd   INT;
    DECLARE v_so_suat INT;
    DECLARE v_suat    VARCHAR(10);

    IF v_ma IS NULL OR v_ma = '' THEN
        CALL sp_bao_loi('Cần chọn mã phim cần xóa');
    END IF;

    SELECT ten_phim INTO v_ten FROM PHIM WHERE ma_phim = v_ma;

    IF v_ten IS NULL THEN
        CALL sp_bao_loi(CONCAT('Không tìm thấy phim có mã ', v_ma, ' (có thể đã bị xóa trước đó)'));
    END IF;

    SELECT COUNT(*), COUNT(DISTINCT v.ma_hddv) INTO v_so_ve, v_so_hd
    FROM VE_XEM_PHIM v
    JOIN SUAT_CHIEU s ON s.ma_suat = v.ma_suat
    WHERE s.ma_phim = v_ma;

    IF v_so_ve > 0 THEN
        CALL sp_bao_loi(CONCAT('Không thể xóa phim ', v_ma, ': đã bán ', v_so_ve, ' vé trong ',
            v_so_hd, ' hóa đơn, cần giữ lại để đối soát doanh thu'));
    END IF;

    SELECT COUNT(*), MIN(ma_suat) INTO v_so_suat, v_suat
    FROM SUAT_CHIEU
    WHERE ma_phim = v_ma;

    IF v_so_suat > 0 THEN
        CALL sp_bao_loi(CONCAT('Không thể xóa phim ', v_ma, ': còn ', v_so_suat,
            ' suất chiếu đã xếp lịch (ví dụ ', v_suat, '). Hãy hủy các suất chiếu trước'));
    END IF;

    DELETE FROM PHIM WHERE ma_phim = v_ma;

    SELECT v_ma AS ma_phim,
           CONCAT('Đã xóa phim "', v_ten, '"') AS thong_bao;
END$$

DELIMITER ;
