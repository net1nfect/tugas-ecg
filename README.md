# ECG DSP Analyzer (Delphi / Lazarus)

Aplikasi GUI untuk pengolahan sinyal ECG dari file CSV: spektrum (DFT/FFT),
MAV, filter FIR (LPF/HPF/BPF/BSF), deteksi kompleks QRS, dan perhitungan
heart rate (HR = 60 / interval RR).

Satu set source, dua compiler:

| Target | File project | Compiler |
|---|---|---|
| Windows (Delphi) | `src/ECG.dpr` | Delphi 10/11/12/13 (VCL) |
| Windows (Lazarus) | `src/ecg.lpi` | Lazarus/FPC (Win32/64) |
| Linux (Kali) | `src/ecg.lpi` | Lazarus/FPC (gtk3) |

Semua kontrol GUI dibuat dari kode (`uMainForm.BuildUI`), jadi form desain
cukup kosong dan tidak ada dependensi komponen pihak ketiga (tanpa TeeChart).

## Struktur

```
src/uDSP.pas       logika DSP murni: DFT, FFT radix-2, MAV, squaring,
                   perancangan FIR + window, konvolusi, filtfilt, deteksi puncak
src/uECGData.pas   pembacaan CSV alat ECG + pipeline deteksi QRS/HR
src/uPlot.pas      komponen grafik berbasis TCanvas (portable VCL/LCL)
src/uMainForm.pas  seluruh GUI (6 tab)
src/ecg.lpr        project Lazarus
src/ECG.dpr        project Delphi
tests/selftest.lpr uji DSP tanpa GUI (opsional)
```

## Build

### Windows - Delphi
1. Buka `src/ECG.dpr` di Delphi (File > Open Project).
2. Build (Ctrl+F9) / Run (F9). Delphi akan membuat `.dproj` otomatis.

### Windows - Lazarus
1. Install Lazarus (https://www.lazarus-ide.org) 64-bit.
2. Open Project `src/ecg.lpi`, tekan F9.

### Kali Linux
```bash
sudo apt install -y lazarus lazbuild lcl-gtk3 fpc
cd src && lazbuild ecg.lpi && ./ECGAnalyzer
```

## Format CSV

```
time_s;adc_raw;adc_centered
0.0000;2051;3
0.0067;2051;3
...
```
Kolom 1 waktu, kolom 2 ADC mentah, kolom 3 sinyal ECG terpusat. Pemisah `;`
atau `,`. Kalau kolom waktu tidak konsisten (mis. ada lompatan), Fs diisi
manual di tab **Input CSV** (default 150 Hz).

## Alur pengolahan (sesuai slide kuliah)

```
Raw ECG -> DFT -> MAV (pre-filter) -> BPF (fc1, fc2) -> Squaring
        -> MAV -> Threshold -> puncak QRS -> interval RR -> HR = 60/RR
```

Cabang analisis: potongan gelombang P, QRS, dan T diambil dari rata-rata
semua beat (bukan indeks tetap 0..11 seperti versi awal), lalu DFT masing-masing.

## Hasil uji pada data contoh

Data `data/ecg_90bpm_30s.csv` (4500 sampel, Fs 150 Hz, 30 s, rekaman alat ECG 90 bpm):

- 45 beat terdeteksi
- HR = 90.1 bpm (sesuai label 90 bpm alat)
- RR median 0.666 s


## Laporan (PDF)

`docs/Laporan-ECG-Delphi.pdf` — 26 halaman A4: dasar teori + pemetaan rumus ke kode,
penjelasan tiap tab dengan tangkapan layar, hasil pengolahan, verifikasi Windows,
catatan masalah teknis, dan bank soal simulasi tiga tingkat (rendah/sedang/tinggi)
beserta jawaban, plus bab perbandingan dengan proyek awal dan panduan Windows.
Seluruh tangkapan layar diambil dari eksekusi `.exe` di Windows 11 (VM), bukan dari Linux.
Sumber HTML: `docs/laporan_sumber.html`. Panduan Windows ringkas: `docs/CARA-PAKAI-WINDOWS.md`.

## Verifikasi di Windows 11 (VM)

Build dan eksekusi sudah diuji di **Windows 11 x64** (VM QEMU, KVM) memakai
Lazarus 4.0 / FPC 3.2.2 (win64), bukan cuma di Linux:

- `lazbuild ecg.lpi` -> `ECGAnalyzer.exe` (build sukses)
- `ECGAnalyzer.exe data\ecg_90bpm_30s.csv demo`
- Hasil: **Heart Rate 90.0 bpm**, RR median 667 ms, mean 660 ms, SDNN 44 ms,
  46 beat, plus tabel RR per beat dan dua grafik (sinyal BPF + penanda R,
  envelope + threshold).

Bukti screenshot: `docs/windows/win11_hr_tab.png`.

Catatan build Windows: file `ecg.lpi` mendeklarasikan paket wajib `LCL` dan
`FCL` (bagian `<RequiredPackages>`). Tanpa itu lazbuild gagal dengan
`Fatal: Can't find unit Interfaces`.

## Catatan kolom waktu

File contoh punya kolom waktu yang tidak konsisten (149 sampel pertama
0.0067 s/sampel, sisanya 0.0667 s/sampel + satu lompatan 9 s), sehingga
jumlah sampel / durasi tidak memberi 150 Hz. Aplikasi mendeteksi ini dan
memakai Fs manual (default 150 Hz). Nilai 150 Hz terbukti benar: 4500
sampel = 30 s dan puncak R berjarak ~100 sampel = 0.667 s = 90 bpm.
