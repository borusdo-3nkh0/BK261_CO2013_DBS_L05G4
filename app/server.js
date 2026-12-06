// ============================================================
// Ứng dụng web minh họa BTL2 - Hệ thống rạp chiếu phim
//   3.1  Thêm / sửa / xóa PHIM          -> sp_them_phim, sp_sua_phim, sp_xoa_phim
//   3.2  Danh sách phim (tìm, lọc, sắp) -> sp_tim_kiem_phim
//   3.3  Thống kê                       -> sp_thong_ke_doanh_thu_phim,
//                                          fn_doanh_thu_thuc_phim, fn_hang_thanh_vien
// Mọi thao tác ghi dữ liệu đều gọi thủ tục của mục 2.1.
// ============================================================

const path = require('node:path');
const express = require('express');
const mysql = require('mysql2/promise');

const DB_HOST = process.env.DB_HOST || '127.0.0.1';
const IS_LOCAL_DB = ['127.0.0.1', 'localhost', '::1'].includes(DB_HOST);

const pool = mysql.createPool({
  host: DB_HOST,
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASSWORD || '',
  database: process.env.DB_NAME || 'CINEMA_DB',
  charset: 'utf8mb4',
  dateStrings: true,      // DATE trả về 'YYYY-MM-DD', không bị lệch múi giờ
  decimalNumbers: true,   // DECIMAL trả về number
  connectionLimit: 10,
  // MySQL 8 mặc định dùng caching_sha2_password; khi không có TLS, driver
  // cần lấy RSA public key từ server. Chỉ tự cho phép khi CSDL ở chính máy
  // này (không qua mạng); máy khác phải bật rõ ràng trong .env.
  allowPublicKeyRetrieval: IS_LOCAL_DB || process.env.DB_ALLOW_PUBLIC_KEY_RETRIEVAL === 'true',
});

// Gọi thủ tục, trả về result set đầu tiên.
async function callProc(sql, params) {
  const [results] = await pool.query(sql, params);
  return Array.isArray(results[0]) ? results[0] : [];
}

// ------------------------------------------------------------
// Kiểm tra dữ liệu đầu vào phía server (trước khi gọi CSDL)
// ------------------------------------------------------------
class InputError extends Error {}

const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

function optText(v) {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s === '' ? null : s;
}

function optDate(v, label) {
  const s = optText(v);
  if (s === null) return null;
  const d = new Date(`${s}T00:00:00Z`);
  if (!DATE_RE.test(s) || Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== s) {
    throw new InputError(`${label} "${s}" không phải ngày hợp lệ (định dạng YYYY-MM-DD)`);
  }
  return s;
}

function optInt(v, label, { min, max } = {}) {
  const s = optText(v);
  if (s === null) return null;
  if (!/^-?\d+$/.test(s)) throw new InputError(`${label} phải là số nguyên, nhận được "${s}"`);
  const n = Number(s);
  if (min !== undefined && n < min) throw new InputError(`${label} phải lớn hơn hoặc bằng ${min}`);
  if (max !== undefined && n > max) throw new InputError(`${label} phải nhỏ hơn hoặc bằng ${max}`);
  return n;
}

function optMoney(v, label) {
  const s = optText(v);
  if (s === null) return null;
  if (!/^\d+(\.\d{1,2})?$/.test(s)) throw new InputError(`${label} phải là số tiền không âm, nhận được "${s}"`);
  return Number(s);
}

function dateRange(tu, den) {
  if (tu && den && tu > den) throw new InputError('"Từ ngày" phải trước hoặc bằng "Đến ngày"');
}

const SAP_XEP = new Set([
  'ten_asc', 'ten_desc', 'ngay_asc', 'ngay_desc',
  'thoi_luong_asc', 'thoi_luong_desc', 'do_tuoi_asc', 'do_tuoi_desc',
]);

// Dữ liệu phim từ form. Ràng buộc nghiệp vụ chi tiết do thủ tục kiểm tra;
// ở đây chỉ chặn sai kiểu dữ liệu để không gửi rác xuống CSDL.
function phimFromBody(body) {
  return [
    optText(body.ten_phim),
    optText(body.quoc_gia),
    optDate(body.ngay_khoi_chieu, 'Ngày khởi chiếu'),
    optInt(body.do_tuoi, 'Độ tuổi'),
    optText(body.tom_tat),
    optInt(body.thoi_luong, 'Thời lượng'),
  ];
}

// ------------------------------------------------------------
// Ứng dụng
// ------------------------------------------------------------
const app = express();
app.use(express.json({ limit: '100kb' }));
app.use(express.static(path.join(__dirname, 'public')));

// Danh mục cho các combo box
app.get('/api/danh-muc', async (req, res) => {
  const [theLoai] = await pool.query(
    'SELECT DISTINCT the_loai FROM THE_LOAI_PHIM ORDER BY the_loai');
  const [quocGia] = await pool.query(
    'SELECT DISTINCT quoc_gia FROM PHIM WHERE quoc_gia IS NOT NULL ORDER BY quoc_gia');
  const [rap] = await pool.query(
    'SELECT ma_rap, ten_rap, tinh_tp FROM RAP_CHIEU ORDER BY ma_rap');
  res.json({
    the_loai: theLoai.map((r) => r.the_loai),
    quoc_gia: quocGia.map((r) => r.quoc_gia),
    rap,
  });
});

// 3.2 - Danh sách phim: gọi thủ tục 2.3 với tham số người dùng nhập
app.get('/api/phim', async (req, res) => {
  const q = req.query;
  const tuNgay = optDate(q.tu_ngay, 'Từ ngày');
  const denNgay = optDate(q.den_ngay, 'Đến ngày');
  dateRange(tuNgay, denNgay);
  const doTuoi = optInt(q.do_tuoi, 'Độ tuổi');
  if (doTuoi !== null && ![0, 13, 16, 18].includes(doTuoi)) {
    throw new InputError('Phân loại độ tuổi chỉ nhận 0, 13, 16 hoặc 18');
  }
  const sapXep = optText(q.sap_xep);
  if (sapXep !== null && !SAP_XEP.has(sapXep)) {
    throw new InputError(`Kiểu sắp xếp "${sapXep}" không được hỗ trợ`);
  }
  const tuKhoa = optText(q.tu_khoa);
  if (tuKhoa && tuKhoa.length > 100) throw new InputError('Từ khóa tối đa 100 ký tự');

  const rows = await callProc('CALL sp_tim_kiem_phim(?, ?, ?, ?, ?, ?)', [
    tuKhoa, optText(q.the_loai), doTuoi, tuNgay, denNgay, sapXep,
  ]);
  res.json(rows);
});

// Lấy một phim để điền vào form sửa
app.get('/api/phim/:ma', async (req, res) => {
  const [rows] = await pool.query(
    `SELECT ma_phim, ten_phim, quoc_gia, ngay_khoi_chieu, do_tuoi, tom_tat, thoi_luong
     FROM PHIM WHERE ma_phim = ?`, [req.params.ma]);
  if (rows.length === 0) {
    return res.status(404).json({ error: `Không tìm thấy phim có mã ${req.params.ma}` });
  }
  res.json(rows[0]);
});

// 3.1 - Thêm / sửa / xóa: gọi thủ tục 2.1
app.post('/api/phim', async (req, res) => {
  const rows = await callProc('CALL sp_them_phim(?, ?, ?, ?, ?, ?, ?)', [
    optText(req.body.ma_phim), ...phimFromBody(req.body),
  ]);
  res.status(201).json(rows[0]);
});

app.put('/api/phim/:ma', async (req, res) => {
  const rows = await callProc('CALL sp_sua_phim(?, ?, ?, ?, ?, ?, ?)', [
    req.params.ma, ...phimFromBody(req.body),
  ]);
  res.json(rows[0]);
});

app.delete('/api/phim/:ma', async (req, res) => {
  const rows = await callProc('CALL sp_xoa_phim(?)', [req.params.ma]);
  res.json(rows[0]);
});

// 3.3 - Thống kê doanh thu: thủ tục 2.3 + hàm 2.4 cho từng phim
app.get('/api/thong-ke/doanh-thu', async (req, res) => {
  const q = req.query;
  const tuNgay = optDate(q.tu_ngay, 'Từ ngày');
  const denNgay = optDate(q.den_ngay, 'Đến ngày');
  dateRange(tuNgay, denNgay);
  const maRap = optText(q.ma_rap);
  const dtMin = optMoney(q.doanh_thu_toi_thieu, 'Doanh thu tối thiểu');
  const veMin = optInt(q.so_ve_toi_thieu, 'Số vé tối thiểu', { min: 0 });

  const rows = await callProc('CALL sp_thong_ke_doanh_thu_phim(?, ?, ?, ?, ?)', [
    tuNgay, denNgay, maRap, dtMin, veMin,
  ]);

  // Hàm cần khoảng ngày cụ thể; ô để trống nghĩa là không giới hạn.
  // fn_doanh_thu_thuc_phim không lọc theo rạp, nên chỉ hiển thị khi không chọn rạp.
  if (!maRap) {
    for (const r of rows) {
      const [[fn]] = await pool.query(
        'SELECT fn_doanh_thu_thuc_phim(?, ?, ?) AS thuc_thu',
        [r.ma_phim, tuNgay || '1900-01-01', denNgay || '2999-12-31']);
      r.thuc_thu = fn.thuc_thu;
    }
  }
  res.json(rows);
});

// 3.3 - Gọi trực tiếp hàm doanh thu thực thu cho một phim
app.get('/api/thong-ke/thuc-thu', async (req, res) => {
  const q = req.query;
  const tuNgay = optDate(q.tu_ngay, 'Từ ngày');
  const denNgay = optDate(q.den_ngay, 'Đến ngày');
  // Không chặn ở đây để thông báo kiểm tra tham số của hàm hiện ra.
  const [[r]] = await pool.query(
    'SELECT fn_doanh_thu_thuc_phim(?, ?, ?) AS thuc_thu',
    [optText(q.ma_phim), tuNgay, denNgay]);
  res.json(r);
});

// 3.3 - Hạng thành viên: hàm 2.4
app.get('/api/thong-ke/hang-thanh-vien', async (req, res) => {
  const nam = optInt(req.query.nam, 'Năm', { min: 2000, max: 2100 });
  if (nam === null) throw new InputError('Vui lòng nhập năm cần xét hạng');
  const tuKhoa = optText(req.query.tu_khoa);

  // Chỉ xét khách đã đăng ký trước hoặc trong năm đó
  // (hàm sẽ báo lỗi nếu năm trước năm đăng ký).
  const [rows] = await pool.query(
    `SELECT k.ma_kh, n.ho_ten, n.sdt, t.loai_the,
            YEAR(k.ngay_dang_ky) AS nam_dang_ky,
            (SELECT COUNT(*) FROM HOA_DON_DAT_VE h
              WHERE h.ma_kh = k.ma_kh AND YEAR(h.ngay_thanh_toan) = ?) +
            (SELECT COUNT(*) FROM HOA_DON_BAP_NUOC b
              WHERE b.ma_kh = k.ma_kh AND YEAR(b.ngay_thanh_toan) = ?) AS so_hoa_don,
            COALESCE((SELECT SUM(h.tong_tien) FROM HOA_DON_DAT_VE h
              WHERE h.ma_kh = k.ma_kh AND YEAR(h.ngay_thanh_toan) = ?), 0) +
            COALESCE((SELECT SUM(b.tong_tien) FROM HOA_DON_BAP_NUOC b
              WHERE b.ma_kh = k.ma_kh AND YEAR(b.ngay_thanh_toan) = ?), 0) AS tong_chi,
            fn_hang_thanh_vien(k.ma_kh, ?) AS hang
     FROM KHACH_HANG k
     JOIN NGUOI n ON n.ma_nguoi = k.ma_kh
     LEFT JOIN THE_THANH_VIEN t ON t.ma_kh = k.ma_kh
     WHERE YEAR(k.ngay_dang_ky) <= ?
       AND (? IS NULL OR n.ho_ten LIKE CONCAT('%', ?, '%') OR k.ma_kh LIKE CONCAT('%', ?, '%'))
     ORDER BY tong_chi DESC, k.ma_kh`,
    [nam, nam, nam, nam, nam, nam, tuKhoa, tuKhoa, tuKhoa]);
  res.json(rows);
});

app.use('/api', (req, res) => {
  res.status(404).json({ error: `Không có API ${req.method} ${req.originalUrl}` });
});

// ------------------------------------------------------------
// Chuyển lỗi CSDL thành thông báo cụ thể cho người dùng
// ------------------------------------------------------------
const CHECK_MSG = {
  chk_phim_do_tuoi: 'Độ tuổi chỉ nhận 0, 13, 16 hoặc 18',
  chk_phim_thoi_luong: 'Thời lượng phim phải lớn hơn 0',
};

// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  if (err instanceof InputError) {
    return res.status(400).json({ error: err.message });
  }
  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: 'Dữ liệu gửi lên không phải JSON hợp lệ' });
  }
  switch (err.errno) {
    case 1644: // SIGNAL SQLSTATE '45000' từ thủ tục / hàm / trigger
      return res.status(400).json({ error: err.sqlMessage });
    case 3819: { // CHECK constraint
      const name = (err.sqlMessage.match(/'([^']+)'/) || [])[1];
      return res.status(400).json({
        error: CHECK_MSG[name] || `Dữ liệu vi phạm ràng buộc ${name}`,
      });
    }
    case 1062:
      return res.status(409).json({ error: `Dữ liệu bị trùng: ${err.sqlMessage}` });
    case 1451:
      return res.status(409).json({ error: 'Không thể xóa / sửa vì đang có dữ liệu khác tham chiếu tới' });
    case 1406:
      return res.status(400).json({ error: `Dữ liệu quá dài: ${err.sqlMessage}` });
    case 1292:
    case 1366:
      return res.status(400).json({ error: `Giá trị không hợp lệ: ${err.sqlMessage}` });
    default:
      break;
  }
  if (['ECONNREFUSED', 'ER_ACCESS_DENIED_ERROR', 'ER_BAD_DB_ERROR', 'ETIMEDOUT',
    'PUBLIC_KEY_RETRIEVAL_NOT_ALLOWED'].includes(err.code)) {
    return res.status(503).json({
      error: `Không kết nối được CSDL (${err.code}). Kiểm tra MySQL đã chạy và file app/.env`,
    });
  }
  console.error(err);
  res.status(500).json({ error: `Lỗi hệ thống: ${err.message}` });
});

const PORT = Number(process.env.PORT || 3000);
app.listen(PORT, async () => {
  console.log(`Ứng dụng chạy tại http://localhost:${PORT}`);
  try {
    await pool.query('SELECT 1 FROM PHIM LIMIT 1');
    console.log(`Đã kết nối CSDL ${process.env.DB_NAME || 'CINEMA_DB'} tại ` +
      `${DB_HOST}:${process.env.DB_PORT || 3306}`);
  } catch (e) {
    console.error(`Chưa kết nối được CSDL: ${e.code || e.message}. Kiểm tra app/.env`);
  }
});
