# Quick Analyzer (Gemini Screen Analyzer)

Tool analisis layar (*screen analyzer*) super ringan dan minimalis untuk Windows. Jalankan satu perintah PowerShell, tekan **`PrtSc`**, *drag* area layar, dan langsung dapatkan jawaban dari model **Free Tier Google AI Studio**.

## Jalankan Langsung via PowerShell (`irm`)

```powershell
irm https://raw.githubusercontent.com/ibnuwildann/quick-analyzer/main/run.ps1 | iex
```

## Pengaturan API Key (Opsional agar Langsung Jalan)

Secara default, jika `GEMINI_API_KEY` belum ada di Environment Windows, Quick Analyzer akan menampilkan popup input **RAM-only**.

Jika ingin langsung terbuka tanpa mengetik API Key lagi di PC Anda, simpan API Key ke User Environment Windows:

```powershell
[Environment]::SetEnvironmentVariable('GEMINI_API_KEY', 'API_KEY_ANDA', 'User')
```

*(Anda dapat membuat API Key gratis di [aistudio.google.com/apikey](https://aistudio.google.com/apikey)).*

## Fitur Utama

- **Model Ready Checker Otomatis (`↻`)**: Saat aplikasi dibuka (atau saat tombol `↻` diklik), seluruh model Free Tier dicek secara paralel dan diberi label `[READY]`, `[SIBUK]`, `[LIMIT]`, atau `[OFF]`. Model yang siap langsung diurutkan ke atas dan dipilih otomatis.
- **UI Minimalis & Kecil (`320 × 215` px)**: Mengambang di pojok kanan bawah (*Always-on-Top*) tanpa mengganggu layar kerja.
- **Hotkey `PrtSc` (Print Screen)**: Cukup tekan tombol `PrtSc` kapan saja untuk mulai *capture* (dilengkapi *keyboard hook fallback* agar tetap bekerja di Windows 11).
- **Dukungan Dual Endpoint Otomatis**: Menggunakan **Gemini Interactions API** (`/v1beta/interactions`) untuk model Gemini 3/4 dan `:generateContent` untuk model `gemma-4-*` & `gemini-2.5-*`.
- **Tanya Ulang Cepat**: Ketik instruksi tambahan di baris input bawah lalu tekan `Enter` untuk menanyakan ulang tangkapan layar terakhir, atau pilih model `[READY]` lain di dropdown untuk langsung menganalisis ulang.

## Daftar Model Free Tier yang Dicek

1. `gemini-4-hydrogen`
2. `gemini-3.8-flash`
3. `gemini-3.7-flash`
4. `gemini-3.6-flash`
5. `gemini-3.5-flash`
6. `gemini-3.5-flash-lite`
7. `gemini-3.1-flash-lite`
8. `gemini-3-flash-preview`
9. `gemini-flash-lite-latest`
10. `gemini-robotics-er-2-preview`
11. `gemma-4-26b-a4b-it`
12. `gemma-4-31b-it`
13. `gemini-2.5-flash` *(khusus akun lama yang masih mendapat akses 2.5)*
14. `gemini-2.5-flash-lite` *(khusus akun lama yang masih mendapat akses 2.5)*

> **Catatan**: Model yang berstatus `503 High Demand` sementara atau `404` pada akun baru otomatis terdeteksi oleh *Ready Checker* sebagai `[SIBUK]` / `[OFF]` dan dilewati agar capture Anda langsung menggunakan model `[READY]`.
