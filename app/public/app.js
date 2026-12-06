'use strict';

// ============================================================
// Tiện ích
// ============================================================
const $ = (sel, root = document) => root.querySelector(sel);
const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];

const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => (
  { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

const fmtMoney = (n) => (n === null || n === undefined ? '—'
  : `${new Intl.NumberFormat('vi-VN', { maximumFractionDigits: 2 }).format(n)} đ`);
const fmtInt = (n) => new Intl.NumberFormat('vi-VN').format(n ?? 0);
const fmtDate = (s) => (s ? s.split('-').reverse().join('/') : '');

async function api(method, url, body) {
  const opts = { method, headers: {} };
  if (body !== undefined) {
    opts.headers['Content-Type'] = 'application/json';
    opts.body = JSON.stringify(body);
  }
  let res;
  try {
    res = await fetch(url, opts);
  } catch {
    throw new Error('Không kết nối được tới máy chủ ứng dụng');
  }
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error || `Lỗi ${res.status}`);
  return data;
}

function toast(msg, type = 'ok') {
  const el = document.createElement('div');
  el.className = `toast ${type}`;
  el.textContent = msg;
  $('#toasts').append(el);
  setTimeout(() => el.remove(), type === 'err' ? 7000 : 3500);
}

function formData(form) {
  return Object.fromEntries(new FormData(form).entries());
}

function query(obj) {
  const p = new URLSearchParams();
  for (const [k, v] of Object.entries(obj)) if (v !== '' && v !== null && v !== undefined) p.set(k, v);
  return p.toString();
}

// ============================================================
// Tabs
// ============================================================
let thongKeLoaded = false;
$$('.tab').forEach((btn) => btn.addEventListener('click', () => {
  $$('.tab').forEach((b) => b.classList.toggle('active', b === btn));
  $$('.tab-panel').forEach((p) => p.classList.toggle('active', p.id === `tab-${btn.dataset.tab}`));
  if (btn.dataset.tab === 'thong-ke' && !thongKeLoaded) {
    thongKeLoaded = true;
    loadDoanhThu();
    loadHang();
  }
}));

// ============================================================
// Danh mục cho combo box
// ============================================================
async function loadDanhMuc() {
  try {
    const dm = await api('GET', '/api/danh-muc');
    const selTL = $('#filter-form select[name=the_loai]');
    dm.the_loai.forEach((t) => selTL.add(new Option(t, t)));
    $('#dl-quoc-gia').innerHTML = dm.quoc_gia.map((q) => `<option value="${esc(q)}">`).join('');
    const selRap = $('#dt-form select[name=ma_rap]');
    dm.rap.forEach((r) => selRap.add(new Option(`${r.ma_rap} – ${r.ten_rap} (${r.tinh_tp})`, r.ma_rap)));
  } catch (e) {
    toast(e.message, 'err');
  }
}

// ============================================================
// 3.2 DANH SÁCH PHIM (sp_tim_kiem_phim)
// ============================================================
const filterForm = $('#filter-form');

function validateRange(form, errEl) {
  const tu = form.tu_ngay.value;
  const den = form.den_ngay.value;
  const bad = tu && den && tu > den;
  form.tu_ngay.classList.toggle('invalid', bad);
  form.den_ngay.classList.toggle('invalid', bad);
  errEl.textContent = bad ? '"Từ ngày" phải trước hoặc bằng "Đến ngày".' : '';
  return !bad;
}

async function loadPhim() {
  if (!validateRange(filterForm, $('#filter-error'))) return;
  const body = $('#phim-body');
  try {
    const rows = await api('GET', `/api/phim?${query(formData(filterForm))}`);
    $('#phim-count').textContent = `${rows.length} phim`;
    if (rows.length === 0) {
      body.innerHTML = '<tr><td colspan="9" class="empty">Không có phim nào khớp điều kiện tìm kiếm.</td></tr>';
      return;
    }
    body.innerHTML = rows.map((p) => `
      <tr>
        <td><code>${esc(p.ma_phim)}</code></td>
        <td class="title-cell">
          <b>${esc(p.ten_phim)}</b>
          <div class="tags">${(p.the_loai || '').split(', ').filter(Boolean)
            .map((t) => `<span class="tag">${esc(t)}</span>`).join('')}</div>
        </td>
        <td>${esc(p.quoc_gia || '—')}</td>
        <td>${fmtDate(p.ngay_khoi_chieu)}</td>
        <td><span class="badge r-${p.do_tuoi}">${esc(p.phan_loai)}</span></td>
        <td class="num">${p.thoi_luong} phút</td>
        <td>${esc(p.dao_dien || '—')}</td>
        <td><span class="status ${p.trang_thai === 'Sắp chiếu' ? 'sap' : ''}">${esc(p.trang_thai)}</span></td>
        <td class="actions">
          <button class="btn ghost sm" data-edit="${esc(p.ma_phim)}">Sửa</button>
          <button class="btn danger sm" data-del="${esc(p.ma_phim)}" data-name="${esc(p.ten_phim)}">Xóa</button>
        </td>
      </tr>`).join('');
  } catch (e) {
    body.innerHTML = `<tr><td colspan="9" class="empty">${esc(e.message)}</td></tr>`;
    $('#phim-count').textContent = '';
    toast(e.message, 'err');
  }
}

function syncSortHeaders() {
  const [key, dir] = filterForm.sap_xep.value.split(/_(?=asc|desc)/);
  $$('th.sortable').forEach((th) => {
    th.classList.remove('asc', 'desc');
    if (th.dataset.sort === key) th.classList.add(dir);
  });
}

filterForm.addEventListener('submit', (e) => { e.preventDefault(); syncSortHeaders(); loadPhim(); });
filterForm.sap_xep.addEventListener('change', () => { syncSortHeaders(); loadPhim(); });
['the_loai', 'do_tuoi'].forEach((n) => filterForm[n].addEventListener('change', loadPhim));
$('#btn-reset').addEventListener('click', () => {
  filterForm.reset();
  $('#filter-error').textContent = '';
  $$('input', filterForm).forEach((i) => i.classList.remove('invalid'));
  syncSortHeaders();
  loadPhim();
});

$$('th.sortable').forEach((th) => th.addEventListener('click', () => {
  const [key, dir] = filterForm.sap_xep.value.split(/_(?=asc|desc)/);
  const next = key === th.dataset.sort && dir === 'asc' ? 'desc' : 'asc';
  filterForm.sap_xep.value = `${th.dataset.sort}_${next}`;
  syncSortHeaders();
  loadPhim();
}));

$('#phim-body').addEventListener('click', (e) => {
  const edit = e.target.closest('[data-edit]');
  const del = e.target.closest('[data-del]');
  if (edit) openEdit(edit.dataset.edit);
  if (del) confirmDelete(del.dataset.del, del.dataset.name);
});

// ============================================================
// 3.1 FORM THÊM / SỬA / XÓA PHIM (sp_them_phim, sp_sua_phim, sp_xoa_phim)
// ============================================================
const dlg = $('#phim-dialog');
const form = $('#phim-form');
const alertBox = $('#phim-form-alert');
let editingMa = null;

function setFieldError(name, msg) {
  const el = form.elements[name];
  el.classList.toggle('invalid', Boolean(msg));
  $(`.field-error[data-for="${name}"]`, form).textContent = msg || '';
}

function clearErrors() {
  ['ma_phim', 'ten_phim', 'quoc_gia', 'ngay_khoi_chieu', 'do_tuoi', 'thoi_luong', 'tom_tat']
    .forEach((n) => setFieldError(n, ''));
  alertBox.hidden = true;
  alertBox.textContent = '';
}

function showFormError(msg) {
  alertBox.textContent = msg;
  alertBox.hidden = false;
}

// Kiểm tra phía giao diện, cùng quy tắc với sp_kiem_tra_du_lieu_phim.
// Thủ tục vẫn kiểm tra lại; lỗi nghiệp vụ (trùng tên, đã bán vé...) do CSDL báo.
function validatePhim(d) {
  const err = {};
  if (!editingMa && d.ma_phim && !/^P\d{2,9}$/i.test(d.ma_phim.trim())) {
    err.ma_phim = 'Mã phải có dạng P và 2–9 chữ số, ví dụ P12 (hoặc để trống).';
  }
  const ten = d.ten_phim.trim();
  if (!ten) err.ten_phim = 'Tên phim không được để trống.';
  else if (ten.length < 2) err.ten_phim = 'Tên phim phải có ít nhất 2 ký tự.';
  else if (ten.length > 255) err.ten_phim = 'Tên phim tối đa 255 ký tự.';

  const qg = d.quoc_gia.trim();
  if (qg && !/^\p{L}[\p{L} .'-]*$/u.test(qg)) {
    err.quoc_gia = 'Chỉ được chứa chữ cái, khoảng trắng, dấu chấm hoặc gạch nối.';
  }

  if (!d.ngay_khoi_chieu) err.ngay_khoi_chieu = 'Chọn ngày khởi chiếu.';
  else {
    const max = new Date();
    max.setFullYear(max.getFullYear() + 2);
    if (d.ngay_khoi_chieu < '1895-12-28') err.ngay_khoi_chieu = 'Ngày khởi chiếu không thể trước 28/12/1895.';
    else if (new Date(d.ngay_khoi_chieu) > max) err.ngay_khoi_chieu = 'Chỉ nhận phim khởi chiếu trong vòng 2 năm tới.';
  }

  if (d.do_tuoi === '') err.do_tuoi = 'Chọn phân loại độ tuổi.';

  if (d.thoi_luong === '') err.thoi_luong = 'Nhập thời lượng.';
  else if (!/^\d+$/.test(d.thoi_luong)) err.thoi_luong = 'Thời lượng phải là số nguyên phút.';
  else if (+d.thoi_luong < 30 || +d.thoi_luong > 300) err.thoi_luong = 'Phim chiếu rạp phải dài 30–300 phút.';

  if (d.tom_tat.length > 2000) err.tom_tat = 'Tóm tắt tối đa 2000 ký tự.';
  return err;
}

function updateCounter() {
  $('#tom-tat-count').textContent = `${form.tom_tat.value.length}/2000`;
}
form.tom_tat.addEventListener('input', updateCounter);

// Kiểm tra từng ô khi rời khỏi ô
form.addEventListener('focusout', (e) => {
  const name = e.target.name;
  if (!name) return;
  const err = validatePhim(formData(form));
  setFieldError(name, err[name]);
});

function openAdd() {
  editingMa = null;
  form.reset();
  clearErrors();
  $('#phim-dialog-title').textContent = 'Thêm phim mới';
  form.ma_phim.readOnly = false;
  $('#btn-delete-in-form').hidden = true;
  updateCounter();
  dlg.showModal();
  form.ten_phim.focus();
}

async function openEdit(ma) {
  try {
    const p = await api('GET', `/api/phim/${encodeURIComponent(ma)}`);
    editingMa = p.ma_phim;
    form.reset();
    clearErrors();
    $('#phim-dialog-title').textContent = `Sửa phim ${p.ma_phim}`;
    form.ma_phim.value = p.ma_phim;
    form.ma_phim.readOnly = true;
    form.ten_phim.value = p.ten_phim;
    form.quoc_gia.value = p.quoc_gia || '';
    form.ngay_khoi_chieu.value = p.ngay_khoi_chieu;
    form.do_tuoi.value = String(p.do_tuoi);
    form.thoi_luong.value = p.thoi_luong;
    form.tom_tat.value = p.tom_tat || '';
    $('#btn-delete-in-form').hidden = false;
    updateCounter();
    dlg.showModal();
  } catch (e) {
    toast(e.message, 'err');
    loadPhim();
  }
}

$('#btn-add').addEventListener('click', openAdd);
$$('[data-close]', dlg).forEach((b) => b.addEventListener('click', () => dlg.close()));

form.addEventListener('submit', async (e) => {
  e.preventDefault();
  clearErrors();
  const d = formData(form);
  const err = validatePhim(d);
  Object.entries(err).forEach(([k, v]) => setFieldError(k, v));
  if (Object.keys(err).length) {
    showFormError('Vui lòng sửa các ô được đánh dấu đỏ.');
    form.elements[Object.keys(err)[0]].focus();
    return;
  }

  const btn = $('#btn-save');
  btn.disabled = true;
  try {
    const r = editingMa
      ? await api('PUT', `/api/phim/${encodeURIComponent(editingMa)}`, d)
      : await api('POST', '/api/phim', d);
    dlg.close();
    toast(r.thong_bao);
    loadPhim();
  } catch (ex) {
    showFormError(ex.message);   // thông báo cụ thể từ thủ tục / trigger
  } finally {
    btn.disabled = false;
  }
});

// ---------- Xóa ----------
const confirmDlg = $('#confirm-dialog');
let pendingDelete = null;

function confirmDelete(ma, name) {
  pendingDelete = ma;
  $('#confirm-text').innerHTML = `Xóa phim <b>${esc(name)}</b> (<code>${esc(ma)}</code>)?`;
  confirmDlg.showModal();
}

$('#confirm-no').addEventListener('click', () => confirmDlg.close());
$('#confirm-yes').addEventListener('click', async () => {
  const ma = pendingDelete;
  confirmDlg.close();
  try {
    const r = await api('DELETE', `/api/phim/${encodeURIComponent(ma)}`);
    if (dlg.open) dlg.close();
    toast(r.thong_bao);
    loadPhim();
  } catch (ex) {
    if (dlg.open) showFormError(ex.message);
    else toast(ex.message, 'err');
  }
});

$('#btn-delete-in-form').addEventListener('click', () => {
  confirmDelete(editingMa, form.ten_phim.value);
});

// ============================================================
// 3.3 THỐNG KÊ
// ============================================================
const dtForm = $('#dt-form');

async function loadDoanhThu() {
  const errEl = $('#dt-error');
  if (!validateRange(dtForm, errEl)) return;
  const d = formData(dtForm);
  for (const [name, label] of [['doanh_thu_toi_thieu', 'Doanh thu tối thiểu'], ['so_ve_toi_thieu', 'Số vé tối thiểu']]) {
    const bad = d[name] !== '' && (Number.isNaN(+d[name]) || +d[name] < 0);
    dtForm[name].classList.toggle('invalid', bad);
    if (bad) { errEl.textContent = `${label} phải là số không âm.`; return; }
  }

  const body = $('#dt-body');
  const foot = $('#dt-foot');
  try {
    const rows = await api('GET', `/api/thong-ke/doanh-thu?${query(d)}`);
    const coThucThu = !d.ma_rap;
    $('#dt-note').style.display = coThucThu ? '' : 'none';
    if (rows.length === 0) {
      body.innerHTML = '<tr><td colspan="8" class="empty">Không có phim nào thỏa điều kiện.</td></tr>';
      foot.innerHTML = '';
      return;
    }
    body.innerHTML = rows.map((r) => `
      <tr>
        <td><b>${esc(r.ten_phim)}</b> <span class="muted small">${esc(r.ma_phim)}</span></td>
        <td class="num">${fmtInt(r.so_suat_co_ban_ve)}</td>
        <td class="num">${fmtInt(r.so_ve)}</td>
        <td class="num">${fmtInt(r.so_khach)}</td>
        <td class="num">${fmtMoney(r.gia_ve_trung_binh)}</td>
        <td class="num">${fmtMoney(r.doanh_thu_gop)}</td>
        <td class="num">${coThucThu ? fmtMoney(r.thuc_thu) : '<span class="muted">—</span>'}</td>
        <td class="num">${r.ty_le_lap_day ?? 0}%</td>
      </tr>`).join('');
    const sum = (k) => rows.reduce((s, r) => s + Number(r[k] || 0), 0);
    foot.innerHTML = `
      <tr>
        <td>Tổng (${rows.length} phim)</td>
        <td class="num">${fmtInt(sum('so_suat_co_ban_ve'))}</td>
        <td class="num">${fmtInt(sum('so_ve'))}</td>
        <td></td><td></td>
        <td class="num">${fmtMoney(sum('doanh_thu_gop'))}</td>
        <td class="num">${coThucThu ? fmtMoney(Math.round(sum('thuc_thu') * 100) / 100) : ''}</td>
        <td></td>
      </tr>`;
  } catch (e) {
    body.innerHTML = `<tr><td colspan="8" class="empty">${esc(e.message)}</td></tr>`;
    foot.innerHTML = '';
    toast(e.message, 'err');
  }
}

dtForm.addEventListener('submit', (e) => { e.preventDefault(); loadDoanhThu(); });
dtForm.ma_rap.addEventListener('change', loadDoanhThu);

const hangForm = $('#hang-form');
hangForm.nam.value = new Date().getFullYear();

const rankClass = (h) => ({ 'Kim cương': 'kim-cuong', 'Vàng': 'vang', 'Bạc': 'bac' }[h] || 'thanh-vien');

async function loadHang() {
  const errEl = $('#hang-error');
  const nam = hangForm.nam.value.trim();
  const bad = !/^\d{4}$/.test(nam) || +nam < 2000 || +nam > 2100;
  hangForm.nam.classList.toggle('invalid', bad);
  errEl.textContent = bad ? 'Năm phải là số có 4 chữ số trong khoảng 2000–2100.' : '';
  if (bad) return;

  const body = $('#hang-body');
  try {
    const rows = await api('GET', `/api/thong-ke/hang-thanh-vien?${query(formData(hangForm))}`);
    body.innerHTML = rows.length === 0
      ? `<tr><td colspan="6" class="empty">Không có khách hàng nào đăng ký trước hoặc trong năm ${esc(nam)}.</td></tr>`
      : rows.map((r) => `
        <tr>
          <td><code>${esc(r.ma_kh)}</code></td>
          <td>${esc(r.ho_ten)}</td>
          <td>${esc(r.loai_the || 'Chưa có thẻ')}</td>
          <td class="num">${fmtInt(r.so_hoa_don)}</td>
          <td class="num">${fmtMoney(r.tong_chi)}</td>
          <td><span class="rank ${rankClass(r.hang)}">${esc(r.hang)}</span></td>
        </tr>`).join('');
  } catch (e) {
    body.innerHTML = `<tr><td colspan="6" class="empty">${esc(e.message)}</td></tr>`;
    toast(e.message, 'err');
  }
}

hangForm.addEventListener('submit', (e) => { e.preventDefault(); loadHang(); });

// ============================================================
// Khởi động
// ============================================================
syncSortHeaders();
loadDanhMuc();
loadPhim();
