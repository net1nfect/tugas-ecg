# Cara pakai di Windows

Aplikasi sudah diuji jalan di **Windows 11 x64** (VM, Lazarus 4.0 + FPC 3.2.2 win64).
Ada dua jalur build; pilih salah satu.

## A. Delphi (VCL) — kalau di kampus/laptop pakai Delphi 13

1. Buka `src\ECG.dpr` (File > Open Project). Delphi akan membuat `ECG.dproj` sendiri.
2. Pastikan target platform **Windows 32-bit** (atau 64-bit, keduanya bisa).
3. Build: `Ctrl+F9`, lalu Run: `F9`.
4. Jendela "ECG DSP Analyzer" muncul dengan 6 tab. Form desain sengaja kosong —
   semua kontrol dibuat di `TMainForm.BuildUI`. Jangan menambah komponen lewat designer,
   nanti bertumpuk dengan kontrol yang dibuat kode.
5. Klik **Buka File CSV**, pilih `data\ecg_90bpm_30s.csv`, isi Fs = 150 (sudah otomatis),
   klik **Plot Sinyal**, lanjut ke tab **Deteksi QRS + HR** lalu klik
   **PROSES PIPELINE DETEKSI QRS**. Hasil yang benar: 46 beat, HR 90,0 bpm.

Berkas yang harus ada di folder `src` saat membuka di Delphi:
`ECG.dpr`, `uMainForm.pas`, `uMainForm.dfm`, `uPlot.pas`, `uDSP.pas`, `uECGData.pas`.
`.dfm` wajib ada; tanpa itu Delphi melempar "Resource TMainForm not found".

## B. Lazarus — kalau tidak punya lisensi Delphi

1. Install Lazarus 4.x 64-bit (lazarus-4.0-fpc-3.2.2-win64.exe).
2. Open Project `src\ecg.lpi`, tekan `F9`.
3. `ecg.lpi` sudah menyatakan paket wajib LCL + FCL, jadi tidak perlu setting jalur unit.
   Kalau Anda membuat proyek baru dari nol, bagian `<RequiredPackages>` inilah yang wajib
   ada — tanpanya lazbuild gagal dengan `Fatal: Can't find unit Interfaces`.
4. Hasil build: `src\ECGAnalyzer.exe` (bisa dijalankan langsung, tanpa runtime tambahan).

## C. Cara pakai (sama untuk kedua jalur)

1. Tab **Input CSV**: Buka File CSV, periksa Fs (150 Hz), Plot Sinyal.
2. Tab **Analisis Frekuensi**: Hitung DFT / Spektrum. Centang "Tampilkan P, QRS, T sekaligus".
3. Tab **MAV filter**: M = 5, Proses MAV.
4. Tab **Filter BPF**: BPF, Hamming, M = 20, fc1 = 5, fc2 = 15, fase nol dicentang, Proses Filter.
5. Tab **Deteksi QRS + HR**: PROSES PIPELINE DETEKSI QRS → baca HR, RR, tabel beat;
   Export hasil ke CSV / Simpan grafik PNG.

Argumen baris perintah (opsional, untuk demo cepat tanpa klik):

```
ECGAnalyzer.exe "data\ecg_90bpm_30s.csv" demo tab=4
```

## D. Troubleshooting yang sudah pernah muncul

| Gejala | Sebab | Perbaikan |
|---|---|---|
| `Fatal: Can't find unit Interfaces` | `.lpi` tidak menyatakan paket LCL | tambahkan `<RequiredPackages><Item1><PackageName Value="LCL"/>` |
| `Resource TMainForm not found` | `.dfm` (Delphi) atau `.lfm` (Lazarus) tidak ada di folder unit | salin berkas form ke folder yang sama dengan `uMainForm.pas` |
| `Fatal: Can't find unit VclTee...` | masih ada sisa `uses` TeeChart dari proyek lama | hapus unit TeeChart; grafik di proyek ini memakai `uPlot` (TCanvas) |
| HR jadi 9 bpm, RR 6–7 detik | Fs terisi 15 Hz (ikut kolom waktu CSV yang rusak) | ganti Fs ke 150 di tab Input CSV, klik Set |
| Grafik kosong / garis lurus | build lama sebelum perbaikan `with AddSeries` | pakai source terbaru (commit `6214cbb` atau sesudahnya) |
| Tombol tidak bereaksi | program jalan tanpa data | buka CSV dulu; tab lain butuh data |

## E. Bukti verifikasi

`docs/windows/win11_hr_tab.png` — eksekusi `ECGAnalyzer.exe` di Windows 11 (VM) dengan
HR 90,0 bpm, RR median 667 ms, SDNN 44 ms, 46 beat. Laporan lengkap: `docs/Laporan-ECG-Delphi.pdf`.
