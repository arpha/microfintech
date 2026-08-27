# Plan: Informasi Poin Loyalti

Untuk menginformasikan kepada user mengenai cara mendapatkan poin loyalti, kita akan memodifikasi tampilan Dashboard agar kartu "Poin Saya" dapat diklik dan menampilkan dialog informasi yang menarik.

## 1. Modifikasi `DashboardPage`
Lokasi: `lib/presentation/pages/dashboard/dashboard_page.dart`

### A. Update `_buildStatItem`
Tambahkan parameter `VoidCallback? onTap` pada widget `_buildStatItem` agar kartu statistik bisa interaktif.
- Jika `onTap` diberikan, bungkus konten dengan `InkWell` untuk memberikan efek visual saat ditekan.

### B. Update `_buildMemberPersonalStatsCard`
Pada pemanggilan `_buildStatItem` untuk **'Poin Saya'**:
- Tambahkan aksi `onTap` yang memanggil method baru `_showLoyaltyInfoDialog(context)`.

### C. Implementasi `_showLoyaltyInfoDialog`
Buat method private baru `_showLoyaltyInfoDialog` yang menampilkan `showModalBottomSheet` atau `Dialog` dengan desain premium (sesuai standar UI aplikasi).

**Konten Dialog:**
1.  **Header**: "Program Loyalti" dengan ikon piala/bintang.
2.  **Penjelasan Singkat**: "Kumpulkan poin dan menjadi yang terbaik di lingkungan Anda!"
3.  **Daftar Cara Mendapatkan Poin**:
    *   💰 **Bayar Iuran Tepat Waktu**: 20 Poin (Terlambat: 10 Poin)
    *   🗳️ **Partisipasi Polling**: 10 Poin
    *   📅 **Hadir di Acara**: 10 Poin (Respon Absen: 5 Poin)
    *   � **Membaca Pengumuman**: 10 Poin
4.  **Footer**: Tombol "Tutup" atau "Lihat Riwayat Poin" (jika ada).

## 2. Implementasi Desain
- Gunakan `AppTheme` colors (Primary/Secondary) untuk styling.
- Gunakan ikon yang relevan untuk setiap poin aktivitas.
- Pastikan tampilan responsif dan rapi.

## Langkah Pengerjaan
1.  [ ] Edit `dashboard_page.dart` untuk update `_buildStatItem`.
2.  [ ] Buat method `_showLoyaltyInfoDialog` dengan konten statis.
3.  [ ] Pasang event handler pada kartu Poin.
