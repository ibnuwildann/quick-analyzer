# Quick Analyzer (Gemini Screen Analyzer)

Tool analisis layar (*screen analyzer*) super ringan dan minimalis untuk Windows. Jalankan satu perintah PowerShell, tekan **`PrtSc`**, *drag* area layar, dan langsung dapatkan jawaban dari **Gemini Interactions API** (`gemini-4-hydrogen`).

## Jalankan Langsung via PowerShell (`irm`)

```powershell
irm https://raw.githubusercontent.com/ibnuwildann/quick-analyzer/main/run.ps1 | iex
```

## Fitur Utama

- **UI Minimalis & Kecil (`320 × 215` px)**: Mengambang di pojok kanan bawah (*Always-on-Top*) tanpa mengganggu layar kerja.
- **Hotkey `PrtSc` (Print Screen)**: Cukup tekan tombol `PrtSc` kapan saja untuk mulai *capture* (dilengkapi *keyboard hook fallback* agar tetap bekerja di Windows 11).
- **Gemini Interactions API Terbaru**: Menggunakan endpoint `/v1beta/interactions` (`Api-Revision: 2026-05-20`) dengan model **`gemini-4-hydrogen`**.
- **Tanpa Instalasi & Privasi RAM-Only**: API Key dan hasil *screenshot* hanya berada di RAM selama sesi berjalan, tidak pernah ditulis ke disk.
- **Tanya Ulang Cepat**: Ketik instruksi tambahan di baris input bawah lalu tekan `Enter` untuk menanyakan ulang tangkapan layar terakhir.

## Cara Pakai

1. Jalankan perintah `irm` di atas pada PowerShell.
2. Masukkan **Gemini API Key** (bisa dibuat gratis di [aistudio.google.com/apikey](https://aistudio.google.com/apikey)), lalu klik **Mulai**.
3. Tekan **`PrtSc`** atau klik **Capture (`PrtSc`)**, lalu *drag* area layar yang ingin dianalisis (`ESC` atau klik kanan untuk batal).
4. Jawaban langsung tampil di jendela kecil **Quick Analyzer**. Klik **Copy** untuk menyalin jawaban, atau ketik prompt lanjutan di kolom bawah lalu tekan `Enter`.
