# Sasis Invitation · Platform Undangan Digital

Sasis Invitation adalah aplikasi pembuatan undangan digital dengan template 2D/3D, editor personalisasi, daftar tamu, tautan undangan, RSVP, dan buku tamu.

## Fitur utama

- Undangan website untuk pernikahan, ulang tahun, aqiqah, dan wisuda.
- Template responsif dengan sampul dan efek visual interaktif.
- Personalisasi nama tamu melalui parameter tautan `?to=Nama+Tamu`.
- Form RSVP, konfirmasi melalui WhatsApp, dan buku tamu.
- Pengelolaan daftar tamu dan ekspor/cadangan data editor.

## Penyimpanan data

Aplikasi memakai dua jenis penyimpanan:

1. **Data editor undangan** (desain, nama acara, foto, galeri, daftar tamu, dan pengaturan) tetap disimpan di browser perangkat pembuat undangan menggunakan IndexedDB/localStorage. Gunakan fitur **Data → Unduh cadangan** sebelum pindah perangkat atau membersihkan data browser.
2. **Data RSVP dan buku tamu** dikirim ke Supabase pada tabel `public.sasis_rsvp_greetings`. Data dibatasi per undangan melalui `invitation_slug`.

Aplikasi tidak mengirim isi editor lengkap atau file foto ke Supabase. Tabel `sasis_invitation_meta` disediakan untuk metadata publik opsional dan belum menjadi penyimpanan editor.

## Konfigurasi Supabase

Proyek Supabase yang dipakai aplikasi:

- Project ref: `hfczljtnmxfgqyixqzxl`
- Dashboard: https://supabase.com/dashboard/project/hfczljtnmxfgqyixqzxl
- Project URL: `https://hfczljtnmxfgqyixqzxl.supabase.co`

### 1. Jalankan skema database

Setelah proyek Supabase berstatus **ACTIVE_HEALTHY**:

1. Buka **SQL Editor** di dashboard Supabase.
2. Buka file [supabase-schema.sql](./supabase-schema.sql) di repositori ini.
3. Salin seluruh SQL, tempel ke SQL Editor, lalu jalankan.
4. Buka **Table Editor** dan pastikan tabel `sasis_rsvp_greetings` dan `sasis_invitation_meta` muncul.

Skema menggunakan PostgreSQL Row Level Security (RLS). Pengunjung anonim hanya dapat mengirim RSVP. Akses buku tamu menggunakan fungsi RPC `sasis_get_guestbook(slug)` yang mengembalikan maksimal 60 ucapan publik untuk satu slug undangan; tabel RSVP tidak dapat dibaca langsung melalui REST. Pengunjung tidak diberi akses untuk mengubah atau menghapus RSVP, membaca kolom moderasi, atau membaca jumlah tamu yang disimpan. Kebijakan, grant, dan fungsi RPC dibuat eksplisit di SQL.

### 2. Kunci API

Frontend menggunakan **Supabase publishable key** (`sb_publishable_...`) bersama RLS. Publishable key memang ditujukan untuk aplikasi browser; jangan pernah menaruh `service_role`, secret key, atau password database di HTML/JavaScript publik.

Konfigurasi aplikasi berada di `index.html` pada `window.SASIS_CONFIG.supabase`:

```javascript
supabase: {
  url: 'https://hfczljtnmxfgqyixqzxl.supabase.co',
  anonKey: 'YOUR_SUPABASE_PUBLISHABLE_KEY',
  enabled: true
}
```

Gunakan publishable key dari **Project Settings → API Keys** bila perlu mengganti atau merotasi key. Jangan menonaktifkan RLS pada tabel RSVP.

### 3. Cara kerja RSVP

- Setiap undangan mempunyai slug yang dibuat dari judul dan ID undangan, sehingga data buku tamu tidak tercampur dengan undangan lain.
- Status kehadiran dipetakan ke nilai database: `hadir`, `tidak_hadir`, atau `ragu`.
- Jumlah tamu disimpan maksimal 5; untuk status tidak hadir/ragu nilainya 0.
- Ucapan kosong disimpan sebagai penanda dan tidak ditampilkan sebagai ucapan publik.
- Kegagalan penyimpanan Supabase dicatat di console dan ditampilkan sebagai pemberitahuan pada halaman undangan.
- Halaman undangan hasil ekspor membawa konfigurasi koneksi publik Supabase yang sama.

## Menjalankan dan menerbitkan

Aplikasi merupakan halaman HTML statis. Untuk preview lokal, buka `index.html` melalui browser. Untuk menerbitkan perubahan, push ke branch `main`; GitHub Pages akan membangun ulang situs dari repositori sesuai pengaturan Pages.

Website: https://gaserp.github.io/sasis-invitation/

## Cadangan dan privasi

Simpan cadangan JSON dari menu **Data** secara berkala. Data editor bersifat lokal pada browser pembuat; menghapus data browser dapat menghapus salinan lokal tersebut. RSVP dan ucapan yang dikirim ke formulir diproses di proyek Supabase sesuai kebijakan akses tabel dan kebijakan privasi layanan.
