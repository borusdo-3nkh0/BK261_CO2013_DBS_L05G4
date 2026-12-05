-- ============================================================
-- truy_van.sql | CINEMA_DB | MySQL 8
-- Mục 2.3: Hai thủ tục chỉ chứa câu truy vấn hiển thị dữ liệu.
-- Tham số là giá trị trong WHERE / HAVING. Tham số NULL nghĩa là
-- "không lọc theo điều kiện này" (tương ứng ô tìm kiếm để trống).
--
--   sp_tim_kiem_phim           : >= 2 bảng, WHERE, ORDER BY.
--                                Lấy dữ liệu từ bảng PHIM (bảng mục 2.1),
--                                dùng cho màn hình danh sách phim (3.2).
--   sp_thong_ke_doanh_thu_phim : aggregate, GROUP BY, HAVING, WHERE,
--                                ORDER BY trên 5 bảng, dùng cho màn hình
--                                thống kê (3.3).
-- ============================================================

USE CINEMA_DB;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_tim_kiem_phim;
DROP PROCEDURE IF EXISTS sp_thong_ke_doanh_thu_phim;

DELIMITER $$

-- ------------------------------------------------------------
-- Tìm kiếm phim trong danh mục.
--   p_tu_khoa : khớp một phần mã phim, tên phim, quốc gia hoặc
--               tên đạo diễn (không phân biệt hoa thường, dấu).
--   p_the_loai: chỉ lấy phim có thể loại này.
--   p_do_tuoi : phân loại 0 / 13 / 16 / 18.
--   p_tu_ngay, p_den_ngay: khoảng ngày khởi chiếu.
--   p_sap_xep : ten_asc | ten_desc | ngay_asc | ngay_desc |
--               thoi_luong_asc | thoi_luong_desc | do_tuoi_asc | do_tuoi_desc
--               (mặc định: phim khởi chiếu mới nhất trước).
-- Bảng: PHIM, THE_LOAI_PHIM, CHI_DAO, DOAN_LAM_PHIM.
-- ------------------------------------------------------------
CREATE PROCEDURE sp_tim_kiem_phim(
    IN p_tu_khoa  VARCHAR(100),
    IN p_the_loai VARCHAR(50),
    IN p_do_tuoi  INT,
    IN p_tu_ngay  DATE,
    IN p_den_ngay DATE,
    IN p_sap_xep  VARCHAR(20)
)
BEGIN
    SELECT p.ma_phim,
           p.ten_phim,
           p.quoc_gia,
           p.ngay_khoi_chieu,
           p.do_tuoi,
           CASE p.do_tuoi WHEN 0 THEN 'P' ELSE CONCAT('T', p.do_tuoi) END AS phan_loai,
           p.thoi_luong,
           p.tom_tat,
           CASE WHEN p.ngay_khoi_chieu > CURDATE() THEN 'Sắp chiếu'
                ELSE 'Đang/đã chiếu' END                                 AS trang_thai,
           GROUP_CONCAT(DISTINCT t.the_loai ORDER BY t.the_loai SEPARATOR ', ') AS the_loai,
           GROUP_CONCAT(DISTINCT d.ten_dlp  ORDER BY d.ten_dlp  SEPARATOR ', ') AS dao_dien
    FROM PHIM p
    LEFT JOIN THE_LOAI_PHIM t ON t.ma_phim = p.ma_phim
    LEFT JOIN CHI_DAO c       ON c.ma_phim = p.ma_phim
    LEFT JOIN DOAN_LAM_PHIM d ON d.ma_dlp  = c.ma_dd
    WHERE (p_tu_khoa IS NULL OR TRIM(p_tu_khoa) = ''
           OR p.ma_phim  LIKE CONCAT('%', TRIM(p_tu_khoa), '%')
           OR p.ten_phim LIKE CONCAT('%', TRIM(p_tu_khoa), '%')
           OR p.quoc_gia LIKE CONCAT('%', TRIM(p_tu_khoa), '%')
           OR EXISTS (SELECT 1
                      FROM CHI_DAO c2
                      JOIN DOAN_LAM_PHIM d2 ON d2.ma_dlp = c2.ma_dd
                      WHERE c2.ma_phim = p.ma_phim
                        AND d2.ten_dlp LIKE CONCAT('%', TRIM(p_tu_khoa), '%')))
      AND (p_the_loai IS NULL OR p_the_loai = ''
           OR EXISTS (SELECT 1 FROM THE_LOAI_PHIM t2
                      WHERE t2.ma_phim = p.ma_phim AND t2.the_loai = p_the_loai))
      AND (p_do_tuoi IS NULL OR p.do_tuoi = p_do_tuoi)
      AND (p_tu_ngay IS NULL OR p.ngay_khoi_chieu >= p_tu_ngay)
      AND (p_den_ngay IS NULL OR p.ngay_khoi_chieu <= p_den_ngay)
    GROUP BY p.ma_phim, p.ten_phim, p.quoc_gia, p.ngay_khoi_chieu,
             p.do_tuoi, p.thoi_luong, p.tom_tat
    ORDER BY
        CASE WHEN p_sap_xep = 'ten_asc'         THEN p.ten_phim        END ASC,
        CASE WHEN p_sap_xep = 'ten_desc'        THEN p.ten_phim        END DESC,
        CASE WHEN p_sap_xep = 'ngay_asc'        THEN p.ngay_khoi_chieu END ASC,
        CASE WHEN p_sap_xep = 'thoi_luong_asc'  THEN p.thoi_luong      END ASC,
        CASE WHEN p_sap_xep = 'thoi_luong_desc' THEN p.thoi_luong      END DESC,
        CASE WHEN p_sap_xep = 'do_tuoi_asc'     THEN p.do_tuoi         END ASC,
        CASE WHEN p_sap_xep = 'do_tuoi_desc'    THEN p.do_tuoi         END DESC,
        p.ngay_khoi_chieu DESC,
        p.ma_phim ASC;
END$$

-- ------------------------------------------------------------
-- Thống kê doanh thu vé (trước khuyến mãi) theo phim.
--   p_tu_ngay, p_den_ngay  : khoảng ngày chiếu (WHERE).
--   p_ma_rap               : chỉ tính các suất ở rạp này (WHERE).
--   p_doanh_thu_toi_thieu  : chỉ hiện phim có doanh thu >= mức này (HAVING).
--   p_so_ve_toi_thieu      : chỉ hiện phim bán được >= số vé này (HAVING).
-- Tỉ lệ lấp đầy = số vé bán / tổng số ghế của mọi suất chiếu phim đó
-- (trong cùng phạm vi lọc), tính cả suất chưa bán được vé nào.
-- Bảng: PHIM, SUAT_CHIEU, VE_XEM_PHIM, HOA_DON_DAT_VE, PHONG_CHIEU.
-- ------------------------------------------------------------
CREATE PROCEDURE sp_thong_ke_doanh_thu_phim(
    IN p_tu_ngay              DATE,
    IN p_den_ngay             DATE,
    IN p_ma_rap               VARCHAR(10),
    IN p_doanh_thu_toi_thieu  DECIMAL(14,2),
    IN p_so_ve_toi_thieu      INT
)
BEGIN
    SELECT p.ma_phim,
           p.ten_phim,
           COUNT(DISTINCT s.ma_suat)                 AS so_suat_co_ban_ve,
           SUM(v.so_luong_ve)                        AS so_ve,
           COUNT(DISTINCT h.ma_kh)                   AS so_khach,
           SUM(v.gia_ve * v.so_luong_ve)             AS doanh_thu_gop,
           ROUND(AVG(v.gia_ve), 0)                   AS gia_ve_trung_binh,
           ROUND(100 * SUM(v.so_luong_ve) / (
               SELECT SUM(pc.tong_so_ghe)
               FROM SUAT_CHIEU s2
               JOIN PHONG_CHIEU pc
                 ON pc.ma_rap = s2.ma_rap AND pc.ma_phong = s2.ma_phong
               WHERE s2.ma_phim = p.ma_phim
                 AND (p_tu_ngay  IS NULL OR s2.ngay_chieu >= p_tu_ngay)
                 AND (p_den_ngay IS NULL OR s2.ngay_chieu <= p_den_ngay)
                 AND (p_ma_rap IS NULL OR p_ma_rap = '' OR s2.ma_rap = p_ma_rap)
           ), 1)                                     AS ty_le_lap_day
    FROM PHIM p
    JOIN SUAT_CHIEU s     ON s.ma_phim = p.ma_phim
    JOIN VE_XEM_PHIM v    ON v.ma_suat = s.ma_suat
    JOIN HOA_DON_DAT_VE h ON h.ma_hddv = v.ma_hddv
    WHERE (p_tu_ngay  IS NULL OR s.ngay_chieu >= p_tu_ngay)
      AND (p_den_ngay IS NULL OR s.ngay_chieu <= p_den_ngay)
      AND (p_ma_rap IS NULL OR p_ma_rap = '' OR s.ma_rap = p_ma_rap)
    GROUP BY p.ma_phim, p.ten_phim
    HAVING SUM(v.gia_ve * v.so_luong_ve) >= COALESCE(p_doanh_thu_toi_thieu, 0)
       AND SUM(v.so_luong_ve)            >= COALESCE(p_so_ve_toi_thieu, 0)
    ORDER BY doanh_thu_gop DESC, so_ve DESC, p.ten_phim ASC;
END$$

DELIMITER ;
