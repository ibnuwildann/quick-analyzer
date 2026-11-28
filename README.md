# Quick Analyzer (Gemini Screen Analyzer)

Tool analisis layar (*screen analyzer*) super ringan dan minimalis untuk **Windows** (PowerShell `irm`) dan **Android** (PWA via GitHub Pages), ditenagai model **Free Tier Google AI Studio**.

---

## 1. Jalankan di HP Android (PWA / GitHub Pages)

Buka melalui Chrome di Android:
**https://ibnuwildann.github.io/quick-analyzer/**

### Cara Install & Pakai di Android
1. Pastikan **GitHub Pages** sudah aktif di `Settings → Pages` (Branch `main` / `/root`).
2. Buka link di atas lewat **Chrome Android**, masukkan **Gemini API Key** Anda 1 kali (disimpan lokal di `localStorage` browser HP saja).
3. Tap menu titik tiga Chrome → **Install app / Tambahkan ke layar utama**.
4. **Alur tercepat (`Screenshot → Share → Jawab`)**:
   - Ambil *screenshot* di aplikasi apa saja → tap **Share** pada preview *screenshot* → pilih **Quick Analyzer**.
   - Aplikasi otomatis membuka gambar, memilih model `[READY]`, dan menampilkan jawabannya.
   - Tersedia juga tombol **Kamera**, **Galeri / SS**, **Paste**, serta **Crop** sentuh untuk memotong area tertentu.

---

## 2. Jalankan di Windows via PowerShell (`irm`)

```powershell
irm https://raw.githubusercontent.com/ibnuwildann/quick-analyzer/main/run.ps1 | iex
```

### Pengaturan API Key Windows (Opsional agar Langsung Jalan)

Jika `GEMINI_API_KEY` belum ada di Environment Windows, Quick Analyzer akan menampilkan popup input **RAM-only**. Untuk menyimpannya di User Environment Windows:

```powershell
[Environment]::SetEnvironmentVariable('GEMINI_API_KEY', 'API_KEY_ANDA', 'User')
```

*(Buat API Key gratis di [aistudio.google.com/apikey](https://aistudio.google.com/apikey)).*

### Fitur Windows
- **UI Minimalis (`320 × 215` px)**: Mengambang di pojok kanan bawah (*Always-on-Top*).
- **Hotkey `PrtSc` (Print Screen)**: Tekan `PrtSc` kapan saja untuk *drag* area layar dan langsung analisis (dengan *keyboard hook fallback* untuk Windows 11).

---

## Daftar Model Free Tier + Ready Checker

Aplikasi (baik versi Windows maupun Android PWA) otomatis mengecek seluruh model berikut secara paralel dan memberi label `[READY]`, `[SIBUK]`, `[LIMIT]`, atau `[OFF]`, lalu memilih model `[READY]` teratas:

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
13. `gemini-2.5-flash` *(khusus akun lama)*
14. `gemini-2.5-flash-lite` *(khusus akun lama)*
