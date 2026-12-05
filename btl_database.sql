
-- =========================================================
-- BTL DATABASE 
-- =========================================================

-- CREATE DATABASE
-- Xóa và tạo lại để có thể chạy lại toàn bộ script (reset trước khi demo).
DROP DATABASE IF EXISTS CINEMA_DB;
CREATE DATABASE CINEMA_DB
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;
USE CINEMA_DB;
SET NAMES utf8mb4;


-- =========================================================
-- 1. NGUOI
-- =========================================================

CREATE TABLE NGUOI (
    ma_nguoi       VARCHAR(10) PRIMARY KEY,
    ho_ten         VARCHAR(100) NOT NULL,
    ngay_sinh      DATE NOT NULL,
    gioi_tinh      VARCHAR(10),
-- RANG BUOC (2)
    sdt            VARCHAR(15), 
    email          VARCHAR(255),

    CONSTRAINT uq_nguoi_sdt UNIQUE (sdt),
    CONSTRAINT uq_nguoi_email UNIQUE (email),

    -- SĐT Việt Nam: 10 chữ số, bắt đầu bằng 0
    CONSTRAINT chk_nguoi_sdt
        CHECK (sdt IS NULL OR REGEXP_LIKE(sdt, '^0[0-9]{9}$')),

    CONSTRAINT chk_nguoi_email
        CHECK (email IS NULL
               OR REGEXP_LIKE(email, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$')),

    CONSTRAINT chk_nguoi_gioi_tinh
        CHECK (
            gioi_tinh IS NULL
            OR gioi_tinh IN ('Nam', 'Nu', 'Khac')
        )
);


-- =========================================================
-- 2. RAP_CHIEU
-- =========================================================

CREATE TABLE RAP_CHIEU (
    ma_rap         VARCHAR(10) PRIMARY KEY,
    ten_rap        VARCHAR(100) NOT NULL,
    ten_duong      VARCHAR(150) NOT NULL,
    xa_phuong      VARCHAR(100) NOT NULL,
    tinh_tp        VARCHAR(100) NOT NULL
);


-- =========================================================
-- 3. PHIM
-- =========================================================

CREATE TABLE PHIM (
    ma_phim          VARCHAR(10) PRIMARY KEY,
    ten_phim         VARCHAR(255) NOT NULL,
    quoc_gia         VARCHAR(100),
    ngay_khoi_chieu  DATE NOT NULL,
    do_tuoi          INT NOT NULL,
    tom_tat          TEXT,
    thoi_luong       INT NOT NULL,

    -- Phân loại phim: P (0), T13, T16, T18
    CONSTRAINT chk_phim_do_tuoi
        CHECK (do_tuoi IN (0, 13, 16, 18)),
-- RANG BUOC (14.3)

    CONSTRAINT chk_phim_thoi_luong
        CHECK (thoi_luong > 0)
);


-- =========================================================
-- 4. DOAN_LAM_PHIM
-- =========================================================

CREATE TABLE DOAN_LAM_PHIM (
    ma_dlp       VARCHAR(10) PRIMARY KEY,
    ten_dlp      VARCHAR(150) NOT NULL
);


-- =========================================================
-- 5. BAP_NUOC
-- =========================================================

CREATE TABLE BAP_NUOC (
    ma_mon       VARCHAR(10) PRIMARY KEY,
    ten_mon      VARCHAR(100) NOT NULL,
    kich_co      VARCHAR(30),
    gia          DECIMAL(12,2) NOT NULL,
-- RANG BUOC (14.6)
    CONSTRAINT chk_bap_nuoc_gia
        CHECK (gia > 0)
);


-- =========================================================
-- 6. CHUONG_TRINH_KHUYEN_MAI
-- =========================================================

CREATE TABLE CHUONG_TRINH_KHUYEN_MAI (
    ma_km          VARCHAR(10) PRIMARY KEY,
    ten_km         VARCHAR(150) NOT NULL,
    phan_tram      DECIMAL(5,2) NOT NULL,
    giam_toi_da    DECIMAL(12,2) NOT NULL,
    ngay_bat_dau   DATE NOT NULL,
    ngay_ket_thuc  DATE NOT NULL,

    CONSTRAINT chk_km_phan_tram
        CHECK (phan_tram >= 0 AND phan_tram <= 100),

    CONSTRAINT chk_km_giam_toi_da
        CHECK (giam_toi_da >= 0),

    CONSTRAINT chk_km_thoi_gian
        CHECK (ngay_bat_dau <= ngay_ket_thuc)
);


-- =========================================================
-- 7. KHACH_HANG
-- =========================================================

CREATE TABLE KHACH_HANG (
    ma_kh           VARCHAR(10) PRIMARY KEY,
    ngay_dang_ky    DATE NOT NULL,
    diem_tich_luy   INT NOT NULL DEFAULT 0,

    CONSTRAINT fk_khach_hang_nguoi
        FOREIGN KEY (ma_kh)
        REFERENCES NGUOI(ma_nguoi)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT chk_khach_hang_diem
        CHECK (diem_tich_luy >= 0)

);


-- =========================================================
-- 8. NHAN_VIEN
-- =========================================================

CREATE TABLE NHAN_VIEN (
    ma_nv              VARCHAR(10) PRIMARY KEY,
    chuc_vu            VARCHAR(100) NOT NULL,
    ngay_vao_lam       DATE NOT NULL,
    muc_luong          DECIMAL(12,2) NOT NULL,
    ma_nvql            VARCHAR(10),
    ma_rap_lam_viec    VARCHAR(10) NOT NULL,

    CONSTRAINT fk_nhan_vien_nguoi
        FOREIGN KEY (ma_nv)
        REFERENCES NGUOI(ma_nguoi)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_nhan_vien_quan_ly
        FOREIGN KEY (ma_nvql)
        REFERENCES NHAN_VIEN(ma_nv)
        ON UPDATE CASCADE
        ON DELETE SET NULL,

    CONSTRAINT fk_nhan_vien_rap
        FOREIGN KEY (ma_rap_lam_viec)
        REFERENCES RAP_CHIEU(ma_rap)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

-- RANG BUOC (14.1)
    CONSTRAINT chk_nhan_vien_luong
        CHECK (muc_luong > 0)
);


-- =========================================================
-- 9. THE_THANH_VIEN
-- =========================================================

CREATE TABLE THE_THANH_VIEN (
    so_the            VARCHAR(20) PRIMARY KEY,
    ma_kh             VARCHAR(10) NOT NULL,
    loai_the          VARCHAR(50) NOT NULL,
    ngay_phat_hanh    DATE NOT NULL,
    ngay_het_han      DATE NOT NULL,

    CONSTRAINT uq_the_thanh_vien_khach_hang
        UNIQUE (ma_kh),

    CONSTRAINT fk_the_thanh_vien_khach_hang
        FOREIGN KEY (ma_kh)
        REFERENCES KHACH_HANG(ma_kh)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
-- RANG BUOC (7.1)
    CONSTRAINT chk_the_thanh_vien_ngay
        CHECK (ngay_phat_hanh < ngay_het_han)
);


-- =========================================================
-- 10. HOTLINE_RAP
-- =========================================================

CREATE TABLE HOTLINE_RAP (
    ma_rap          VARCHAR(10) NOT NULL,
    so_hotline      VARCHAR(15) NOT NULL,

    PRIMARY KEY (ma_rap, so_hotline),

    CONSTRAINT fk_hotline_rap
        FOREIGN KEY (ma_rap)
        REFERENCES RAP_CHIEU(ma_rap)
        ON UPDATE CASCADE
        ON DELETE CASCADE
);


-- =========================================================
-- 11. PHONG_CHIEU
-- =========================================================

CREATE TABLE PHONG_CHIEU (
    ma_rap          VARCHAR(10) NOT NULL,
    ma_phong        VARCHAR(10) NOT NULL,
    ten_phong       VARCHAR(100) NOT NULL,
    loai_man_hinh   VARCHAR(50) NOT NULL,
    tong_so_ghe     INT NOT NULL,

    PRIMARY KEY (ma_rap, ma_phong),

    CONSTRAINT fk_phong_chieu_rap
        FOREIGN KEY (ma_rap)
        REFERENCES RAP_CHIEU(ma_rap)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
-- RANG BUOC (14.2)
    CONSTRAINT chk_phong_chieu_so_ghe
        CHECK (tong_so_ghe > 0),

    CONSTRAINT uq_phong_chieu_ten
        UNIQUE (ma_rap, ten_phong)
);

-- =========================================================
-- 12. GHE
-- =========================================================

CREATE TABLE GHE (
    ma_rap       VARCHAR(10) NOT NULL,
    ma_phong     VARCHAR(10) NOT NULL,
    ma_ghe       VARCHAR(10) NOT NULL,

    PRIMARY KEY (ma_rap, ma_phong, ma_ghe),

    CONSTRAINT fk_ghe_phong_chieu
        FOREIGN KEY (ma_rap, ma_phong)
        REFERENCES PHONG_CHIEU(ma_rap, ma_phong)
        ON UPDATE CASCADE
        ON DELETE CASCADE
);

-- =========================================================
-- 13. DAO_DIEN
-- =========================================================

CREATE TABLE DAO_DIEN (
    ma_dd        VARCHAR(10) PRIMARY KEY,
    so_phim      INT NOT NULL DEFAULT 0,

    CONSTRAINT fk_dao_dien_dlp
        FOREIGN KEY (ma_dd)
        REFERENCES DOAN_LAM_PHIM(ma_dlp)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT chk_dao_dien_so_phim
        CHECK (so_phim >= 0)
);


-- =========================================================
-- 14. DIEN_VIEN
-- =========================================================

CREATE TABLE DIEN_VIEN (
    ma_dv        VARCHAR(10) PRIMARY KEY,
    danh_hieu    VARCHAR(150),

    CONSTRAINT fk_dien_vien_dlp
        FOREIGN KEY (ma_dv)
        REFERENCES DOAN_LAM_PHIM(ma_dlp)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);


-- =========================================================
-- 15. THE_LOAI_PHIM
-- =========================================================

CREATE TABLE THE_LOAI_PHIM (
    ma_phim       VARCHAR(10) NOT NULL,
    the_loai      VARCHAR(50) NOT NULL,

    PRIMARY KEY (ma_phim, the_loai),

    CONSTRAINT fk_the_loai_phim
        FOREIGN KEY (ma_phim)
        REFERENCES PHIM(ma_phim)
        ON UPDATE CASCADE
        ON DELETE CASCADE
);


-- =========================================================
-- 16. CHI_DAO
-- =========================================================

CREATE TABLE CHI_DAO (
    ma_phim       VARCHAR(10) NOT NULL,
    ma_dd         VARCHAR(10) NOT NULL,
    vai_tro       VARCHAR(100),

    PRIMARY KEY (ma_phim, ma_dd),

    CONSTRAINT fk_chi_dao_phim
        FOREIGN KEY (ma_phim)
        REFERENCES PHIM(ma_phim)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    CONSTRAINT fk_chi_dao_dao_dien
        FOREIGN KEY (ma_dd)
        REFERENCES DAO_DIEN(ma_dd)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);


-- =========================================================
-- 17. THAM_GIA
-- =========================================================

CREATE TABLE THAM_GIA (
    ma_phim       VARCHAR(10) NOT NULL,
    ma_dv         VARCHAR(10) NOT NULL,
    vai_tro       VARCHAR(100),
    nhan_vat      VARCHAR(100),

    PRIMARY KEY (ma_phim, ma_dv),

    CONSTRAINT fk_tham_gia_phim
        FOREIGN KEY (ma_phim)
        REFERENCES PHIM(ma_phim)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    CONSTRAINT fk_tham_gia_dien_vien
        FOREIGN KEY (ma_dv)
        REFERENCES DIEN_VIEN(ma_dv)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);


-- =========================================================
-- 18. SUAT_CHIEU
-- =========================================================

CREATE TABLE SUAT_CHIEU (
    ma_suat       VARCHAR(10) PRIMARY KEY,
    ngay_chieu    DATE NOT NULL,
    gio_bat_dau   TIME NOT NULL,
    gio_ket_thuc  TIME NOT NULL,
    ma_phim       VARCHAR(10) NOT NULL,
    ma_rap        VARCHAR(10) NOT NULL,
    ma_phong      VARCHAR(10) NOT NULL,

    CONSTRAINT uq_suat_chieu_rap_phong
        UNIQUE (ma_suat, ma_rap, ma_phong),

    CONSTRAINT fk_suat_chieu_phim
        FOREIGN KEY (ma_phim)
        REFERENCES PHIM(ma_phim)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_suat_chieu_phong
        FOREIGN KEY (ma_rap, ma_phong)
        REFERENCES PHONG_CHIEU(ma_rap, ma_phong)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT chk_suat_chieu_gio
        CHECK (gio_bat_dau < gio_ket_thuc)

);

-- =========================================================
-- 19. HOA_DON_BAP_NUOC
-- =========================================================

CREATE TABLE HOA_DON_BAP_NUOC (
    ma_hdbn                 VARCHAR(10) PRIMARY KEY,
    ma_kh                   VARCHAR(10) NOT NULL,
    hinh_thuc_thanh_toan    VARCHAR(50) NOT NULL,
    ngay_thanh_toan         DATETIME NOT NULL,
    tong_tien               DECIMAL(12,2) NOT NULL DEFAULT 0,

    CONSTRAINT fk_hdbn_khach_hang
        FOREIGN KEY (ma_kh)
        REFERENCES KHACH_HANG(ma_kh)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT chk_hdbn_tong_tien
        CHECK (tong_tien >= 0)
);


-- =========================================================
-- 20. CHI_TIET_HDBN
-- =========================================================

CREATE TABLE CHI_TIET_HDBN (
    ma_hdbn       VARCHAR(10) NOT NULL,
    ma_mon        VARCHAR(10) NOT NULL,
    so_luong      INT NOT NULL,

    PRIMARY KEY (ma_hdbn, ma_mon),

    CONSTRAINT fk_ct_hdbn_hoa_don
        FOREIGN KEY (ma_hdbn)
        REFERENCES HOA_DON_BAP_NUOC(ma_hdbn)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    CONSTRAINT fk_ct_hdbn_bap_nuoc
        FOREIGN KEY (ma_mon)
        REFERENCES BAP_NUOC(ma_mon)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
-- RANG BUOC (14.5)
    CONSTRAINT chk_ct_hdbn_so_luong
        CHECK (so_luong > 0)
);


-- =========================================================
-- 21. HOA_DON_DAT_VE
-- =========================================================

CREATE TABLE HOA_DON_DAT_VE (
    ma_hddv                    VARCHAR(10) PRIMARY KEY,
    ma_kh                      VARCHAR(10) NOT NULL,
    hinh_thuc_thanh_toan       VARCHAR(50) NOT NULL,
    ngay_thanh_toan            DATETIME NOT NULL,
    ma_km                      VARCHAR(10),

    thanh_tien_truoc_giam       DECIMAL(12,2) NOT NULL DEFAULT 0,
    so_tien_giam                DECIMAL(12,2) NOT NULL DEFAULT 0,
    tong_tien                   DECIMAL(12,2) NOT NULL DEFAULT 0,

    CONSTRAINT fk_hddv_khach_hang
        FOREIGN KEY (ma_kh)
        REFERENCES KHACH_HANG(ma_kh)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_hddv_khuyen_mai
        FOREIGN KEY (ma_km)
        REFERENCES CHUONG_TRINH_KHUYEN_MAI(ma_km)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT chk_hddv_tien_truoc_giam
        CHECK (thanh_tien_truoc_giam >= 0),

    CONSTRAINT chk_hddv_so_tien_giam
        CHECK (so_tien_giam >= 0),

    CONSTRAINT chk_hddv_tong_tien
        CHECK (tong_tien >= 0),

    CONSTRAINT chk_hddv_tien_hop_le
        CHECK (so_tien_giam <= thanh_tien_truoc_giam)
);


-- =========================================================
-- 22. VE_XEM_PHIM
-- =========================================================

CREATE TABLE VE_XEM_PHIM (
    ma_ve          VARCHAR(10) PRIMARY KEY,
    ma_hddv        VARCHAR(10) NOT NULL,
    ma_suat        VARCHAR(10) NOT NULL,
    ma_rap         VARCHAR(10) NOT NULL,
    ma_phong       VARCHAR(10) NOT NULL,
    ma_ghe         VARCHAR(10) NOT NULL,
    so_luong_ve    INT NOT NULL DEFAULT 1,
    gia_ve         DECIMAL(12,2) NOT NULL,

    CONSTRAINT fk_ve_xem_phim_hoa_don
        FOREIGN KEY (ma_hddv)
        REFERENCES HOA_DON_DAT_VE(ma_hddv)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
-- RANG BUOC (9)
    CONSTRAINT fk_ve_xem_phim_suat_chieu
        FOREIGN KEY (ma_suat, ma_rap, ma_phong)
        REFERENCES SUAT_CHIEU(ma_suat, ma_rap, ma_phong)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_ve_xem_phim_ghe
        FOREIGN KEY (ma_rap, ma_phong, ma_ghe)
        REFERENCES GHE(ma_rap, ma_phong, ma_ghe)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
-- RANG BUOC (10)
    CONSTRAINT uq_ve_suat_ghe
        UNIQUE (ma_suat, ma_rap, ma_phong, ma_ghe),

    CONSTRAINT chk_ve_so_luong
        CHECK (so_luong_ve > 0),
-- RANG BUOC (14.4)
    CONSTRAINT chk_ve_gia
        CHECK (gia_ve > 0)
);



