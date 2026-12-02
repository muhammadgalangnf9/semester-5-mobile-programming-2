# Spesifikasi Sistem Informasi Lingkungan RT (SIMKAT)

## 1. Identitas Proyek

**Nama sistem:** SIMKAT  
**Lingkup:** Sistem informasi untuk mendukung administrasi dan pelayanan lingkungan Rukun Tetangga (RT).  
**Platform:** Aplikasi web berbasis Laravel dan REST API untuk klien aplikasi.  
**Teknologi:**

- PHP 8.2 atau lebih baru
- Laravel 12
- Flutter 3.47.6
- Dart 3.13.5
- MySQL
- Blade sebagai template web
- Tailwind CSS dan Vite
- REST API berbasis token
- MySQL atau database relasional yang didukung Laravel
- Laravel Scheduler untuk pemrosesan denda ronda otomatis

## 2. Latar Belakang

Pengelolaan lingkungan RT meliputi banyak kegiatan administratif yang perlu tercatat secara teratur, seperti pengumuman, jadwal ronda, kegiatan warga, iuran, pembayaran, dan kehadiran ronda. SIMKAT dikembangkan untuk menyediakan pencatatan terpusat, pembatasan akses berdasarkan peran, serta pelaporan aktivitas dalam satu sistem.

## 3. Tujuan Sistem

1. Mempermudah pengelolaan data warga dan peran pengguna.
2. Menyediakan pengumuman lingkungan dengan proses persetujuan Ketua RT.
3. Mengelola jadwal ronda beserta daftar peserta.
4. Mencatat kehadiran ronda, termasuk melalui pemindaian QR.
5. Mengelola iuran, pembayaran, dan denda ronda.
6. Mendukung pengelolaan kegiatan warga dari perencanaan hingga dokumentasi.
7. Menyediakan dashboard dan API sesuai hak akses setiap pengguna.

## 4. Pengguna dan Peran

| Peran | Hak Akses Utama |
|---|---|
| Ketua RT | Melihat dashboard, mengelola data warga, mengelola peran, melihat pengumuman, jadwal ronda, kegiatan, iuran, dan denda, serta menyetujui atau menolak pengumuman dan kegiatan |
| Warga PJ Kegiatan dan Jadwal Ronda | Mengelola pengumuman, jadwal ronda, kegiatan, panitia, RAB, transaksi, peserta, dan dokumentasi |
| Warga Biasa | Melihat dashboard, pengumuman, jadwal ronda, kegiatan, iuran, dan denda |
| Warga PJ Iuran dan Denda Ronda | Mengelola iuran dan denda ronda serta melihat informasi umum yang dapat diakses warga |

Setiap akun memiliki status aktif atau nonaktif. Akun nonaktif tidak dapat menggunakan sistem.

## 5. Kebutuhan Fungsional

### 5.1 Autentikasi dan Sesi

- Pengguna dapat masuk menggunakan kredensial akun.
- Pengguna dapat keluar dari sistem.
- Sesi web dilindungi melalui middleware autentikasi.
- Pengguna API memperoleh token akses setelah login.
- API memerlukan token untuk endpoint yang dilindungi.
- Sistem mencatat percobaan login dan aktivitas yang relevan.

### 5.2 Dashboard

- Menampilkan ringkasan informasi yang sesuai dengan peran pengguna.
- Menyediakan akses ke pengumuman dan data operasional.
- Warga hanya melihat data yang diizinkan untuk perannya.

### 5.3 Pengelolaan Warga

Fitur khusus Ketua RT:

- Menambah, melihat, mengubah, dan mengaktifkan atau menonaktifkan warga.
- Memilih gang dan blok sesuai format lingkungan RT.
- Menyimpan nama, username, jenis kelamin, nomor telepon, email, password, dan role.
- Warga tidak dapat dihapus permanen jika masih memiliki data terkait.

### 5.4 Pengelolaan Role

Fitur khusus Ketua RT:

- Melihat daftar role.
- Melihat detail role beserta hak akses.
- Mengubah informasi role.

### 5.5 Pengumuman

- PJ kegiatan dan informasi dapat membuat dan mengubah pengumuman.
- Pengumuman memiliki judul, isi, status, dan waktu penerbitan.
- Status pengumuman mencakup draft, diajukan, disetujui atau ditolak, serta diterbitkan.
- Pengumuman diajukan untuk persetujuan Ketua RT.
- Ketua RT dapat menyetujui atau menolak pengumuman beserta catatan.
- Warga biasa dapat membaca pengumuman yang diterbitkan.

### 5.6 Jadwal Ronda

- PJ kegiatan dan ronda dapat membuat, mengubah, melihat, dan menonaktifkan jadwal ronda.
- Jadwal mencakup hari, waktu mulai, waktu selesai, gang, keterangan, status, dan daftar peserta.
- Jadwal dapat diterbitkan atau dinonaktifkan.
- Warga dapat melihat jadwal ronda yang tersedia.
- Ketua RT dapat melihat jadwal ronda.

### 5.7 Kehadiran Ronda

- Setiap jadwal ronda menghasilkan token atau QR untuk pencatatan kehadiran.
- Pengguna melakukan pemindaian QR untuk mencatat kehadiran.
- Sistem mencatat jadwal, peserta, tanggal, dan waktu pemindaian.
- Satu peserta tidak dapat tercatat hadir dua kali pada jadwal dan tanggal yang sama.
- Pengguna dapat melihat riwayat kehadiran pribadi atau peserta sesuai hak akses.

### 5.8 Denda Ronda

- PJ iuran dapat mengatur nominal denda ronda.
- Sistem dapat menghasilkan denda otomatis bagi peserta aktif yang tidak tercatat hadir setelah jadwal ronda selesai.
- Denda mengacu pada jadwal, peserta, tanggal denda, nominal, dan status pembayaran.
- Status denda mencakup belum bayar dan status pembayaran lainnya yang ditentukan sistem.
- Pemrosesan denda otomatis dijalankan melalui Laravel Scheduler.
- Ketua RT dan warga dapat melihat denda sesuai hak akses.

### 5.9 Iuran

- PJ iuran dapat membuat, melihat, dan mengubah iuran.
- Iuran dapat berupa iuran berkala atau iuran khusus kegiatan.
- Iuran menyimpan jenis iuran, nama, deskripsi, tujuan, tahun, gang, nominal per bulan, serta total iuran.
- Iuran sampah dapat memiliki pembayaran per pengguna berdasarkan periode bulanan.
- Warga dapat melihat iuran dan pembayaran yang relevan.
- Dapat dilakukan pembaruan status atau jumlah aktual iuran.

### 5.10 Kegiatan

- PJ kegiatan dapat membuat, mengubah, mengajukan, dan mengelola kegiatan.
- Kegiatan memuat nama, deskripsi, jenis, tanggal mulai dan selesai, lokasi, poster, status, dan pembuat data.
- Kegiatan diajukan kepada Ketua RT untuk persetujuan.
- Ketua RT dapat menyetujui atau menolak kegiatan beserta catatan.
- Status kegiatan mencakup draft, diajukan, disetujui, ditolak, terbit, selesai, dan nonaktif sesuai alur sistem.

#### Komponen kegiatan

Sistem mengelola komponen berikut:

1. **Panitia:** nama atau pengguna panitia dan peran dalam kegiatan.
2. **Rencana Anggaran Biaya (RAB):** item kebutuhan, satuan, harga, jumlah, dan sumber dana.
3. **Transaksi:** pencatatan pemasukan dan pengeluaran kegiatan.
4. **Peserta:** daftar peserta beserta status kehadiran.
5. **Dokumentasi:** informasi dokumentasi kegiatan seperti tautan atau berkas.

Warga dapat melihat detail kegiatan beserta komponen yang diizinkan.

### 5.11 REST API

API menyediakan layanan untuk:

- Login, profil, dan logout.
- Dashboard berdasarkan role.
- Kelola warga untuk Ketua RT.
- Pengumuman berdasarkan hak role.
- Jadwal ronda dan pemindaian QR.
- Riwayat kehadiran.
- Kegiatan beserta panitia, RAB, transaksi, peserta, dan dokumentasi.
- Iuran dan denda ronda.

Semua endpoint operasional dilindungi autentikasi token. Endpoint administratif atau pengelolaan tambahan dilindungi middleware peran.

## 6. Kebutuhan Non-Fungsional

### 6.1 Keamanan

- Password harus disimpan dalam bentuk terenkripsi atau hash.
- Autentikasi dipisahkan untuk web dan API.
- Hak akses harus divalidasi pada server, bukan hanya disembunyikan pada antarmuka.
- Nilai enumerasi gang, blok, jenis kelamin, role, dan status perlu tervalidasi.
- Data sensitif tidak boleh dikirim sebagai respons API yang tidak diperlukan.

### 6.2 Performa

- Data daftar dan detail dapat dimuat secara efisien.
- Riwayat kehadiran dan denda dapat diproses dengan pengindeksan dan relasi database.
- Pembuatan denda otomatis tidak boleh membuat duplikasi data.

### 6.3 Keandalan

- Operasi database kritis menggunakan transaksi ketika melibatkan beberapa tabel.
- Jadwal pembuatan denda harus dapat dijalankan berulang tanpa menghasilkan duplikasi.
- Penghapusan data dibatasi jika masih memiliki relasi penting.

### 6.4 Kemudahan Penggunaan

- Antarmuka menggunakan navigasi dan formulir konsisten.
- Pesan kesalahan ditampilkan secara jelas.
- Status proses ditampilkan agar pengguna memahami tahapan draft, pengajuan, persetujuan, dan penerbitan.

### 6.5 Pemeliharaan

- Struktur kode mengikuti pola MVC Laravel.
- Migrasi digunakan untuk perubahan skema database.
- API dipisahkan berdasarkan controller dan role.
- Penggunaan scheduler dan konfigurasi denda disimpan dalam pengaturan sistem.

## 7. Aturan Bisnis

1. Ketelusuran data menggunakan relasi pembuat, pengubah, dan pengaju.
2. Ketua RT adalah satu-satunya peran yang menyetujui pengumuman dan kegiatan pada alur utama.
3. Pengumuman dan kegiatan tidak dapat dipublikasikan tanpa melewati status persetujuan sesuai aturannya.
4. Blok warga harus sesuai dengan gang yang dipilih.
5. Kehadiran ronda bersifat unik untuk pasangan jadwal, pengguna, dan tanggal.
6. Denda ronda bersifat unik untuk pasangan jadwal, pengguna, dan tanggal denda.
7. Satu kegiatan dapat memiliki satu iuran khusus yang terkait.
8. Nominal denda global hanya berlaku jika telah ditetapkan oleh PJ iuran.
9. Akun nonaktif tidak boleh mendapatkan hak akses operasional.

## 8. Alur Utama

### 8.1 Pengajuan dan Persetujuan Pengumuman

1. PJ membuat pengumuman sebagai draft.
2. PJ mengubah status menjadi diajukan.
3. Ketua RT meninjau pengumuman.
4. Ketua RT menyetujui atau menolak pengumuman.
5. Pengumuman yang disetujui diterbitkan dan dapat dilihat warga.

### 8.2 Pengajuan dan Persetujuan Kegiatan

1. PJ membuat data kegiatan.
2. PJ menambah panitia, RAB, peserta, atau komponen lain.
3. PJ mengajukan kegiatan kepada Ketua RT.
4. Ketua RT menyetujui atau menolak kegiatan.
5. Kegiatan yang disetujui dapat diterbitkan dan dilaksanakan.
6. Setelah selesai, status kegiatan diperbarui dan dokumentasi disimpan.

### 8.3 Kehadiran dan Denda Ronda

1. PJ membuat jadwal ronda beserta peserta.
2. PJ menerbitkan jadwal dan membagikan token atau QR.
3. Peserta memindai QR pada periode yang ditentukan.
4. Sistem mencatat kehadiran.
5. Setelah jadwal selesai, scheduler memeriksa peserta yang belum hadir.
6. Sistem membuat denda berdasarkan nominal yang telah ditetapkan.

### 8.4 Pengelolaan Iuran

1. PJ iuran membuat atau memperbarui iuran.
2. PJ menentukan jenis iuran dan nominal.
3. Pembayaran dicatat pada periode yang sesuai.
4. Sistem menyimpan status dan data penerimaan aktual.
5. Warga dan peran terkait dapat melihat informasi iuran sesuai hak akses.

## 9. Struktur Data Utama

- `pengguna`
- `role`
- `token_akses`
- `percobaan_login`
- `pengumuman`
- `jadwal_ronda`
- `detail_jadwal_ronda`
- `kehadiran_ronda`
- `denda_ronda`
- `pengaturan_denda_ronda`
- `kegiatan`
- `kegiatan_panitia`
- `rab_kegiatan`
- `transaksi_kegiatan`
- `peserta_kegiatan`
- `dokumentasi_kegiatan`
- `iuran`
- `iuran_sampah_pembayaran`
- `log_aktivitas`

## 10. Lingkup Pengembangan

### Termasuk dalam sistem

- Autentikasi web dan API.
- Manajemen role dan warga.
- Pengumuman dan persetujuan.
- Jadwal serta kehadiran ronda.
- Iuran, pembayaran, dan denda ronda.
- Kegiatan beserta komponen pendukung.
- Dashboard berdasarkan role.

### Tidak dinyatakan sebagai fitur utama pada implementasi saat ini

- Pembayaran iuran melalui gerbang pembayaran pihak ketiga.
- Pemberitahuan push atau pengiriman pesan otomatis.
- Rekapitulasi berbasis laporan visual lanjutan.
- Integrasi eksternal selain mekanisme API yang disediakan aplikasi.

## 11. Kriteria Penerimaan

Sistem dinyatakan siap digunakan bila:

1. Pengguna dapat login sesuai peran dan hak akses.
2. Ketua RT dapat mengelola warga dan menyetujui pengumuman atau kegiatan.
3. PJ dapat membuat dan memperbarui pengumuman, jadwal, kegiatan, dan iuran.
4. Kehadiran ronda dapat dicatat melalui QR dan tidak menghasilkan duplikasi.
5. Denda otomatis dapat dihasilkan setelah jadwal selesai tanpa duplikasi.
6. Warga hanya dapat mengakses data sesuai perannya.
7. Komponen kegiatan dapat ditambah, diubah, dan dihapus.
8. API membutuhkan token pada endpoint yang dilindungi.
