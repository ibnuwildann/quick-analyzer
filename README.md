# Quick Analyzer (Gemini Screen Analyzer)

Tool analisis layar (*screen analyzer*) super ringan dan minimalis untuk Windows. Jalankan satu perintah PowerShell, tekan **`PrtSc`**, *drag* area layar, dan langsung dapatkan jawaban dari model **Free Tier Google AI Studio** (`gemini-4-hydrogen`, `gemini-3.8-flash`, `gemma-4`, dll).

## Jalankan Langsung via PowerShell (`irm`)

```powershell
irm https://raw.githubusercontent.com/ibnuwildann/quick-analyzer/main/run.ps1 | iex
```

## Fitur Utama

- **UI Minimalis & Kecil (`320 × 215` px)**: Mengambang di pojok kanan bawah (*Always-on-Top*) tanpa mengganggu layar kerja.
- **Hotkey `PrtSc` (Print Screen)**: Cukup tekan tombol `PrtSc` kapan saja untuk mulai *capture* (dilengkapi *keyboard hook fallback* agar tetap bekerja di Windows 11).
- **Semua Model Free Tier Siap Pilih**: Dropdown model di bar atas memudahkan ganti model secara instan (dan otomatis menganalisis ulang gambar terakhir) jika kuota salah satu model sedang mencapai limit.
- **Dukungan Dual Endpoint Otomatis**: Menggunakan **Gemini Interactions API** (`/v1beta/interactions`) untuk model `gemini-*` dan `:generateContent` untuk model `gemma-4-*`.
- **Tanpa Instalasi & Privasi RAM-Only**: API Key dan hasil *screenshot* hanya berada di RAM selama sesi berjalan, tidak pernah ditulis ke disk.
- **Tanya Ulang Cepat**: Ketik instruksi tambahan di baris input bawah lalu tekan `Enter` untuk menanyakan ulang tangkapan layar terakhir.

## Daftar Model Free Tier

### Model Vision/Multimodal di Dropdown Aplikasi
1. `gemini-4-hydrogen` *(Default — Gemini 4 terbaru)*
2. `gemini-3.8-flash` *(Stable)*
3. `gemini-3.6-flash` *(Stable)*
4. `gemini-3.5-flash-lite` *(Stable — tercepat & irit kuota)*
5. `gemini-3.1-flash-lite` *(Stable)*
6. `gemini-3-flash-preview` *(Preview)*
7. `gemini-robotics-er-2-preview` *(Preview — visual/spatial reasoning)*
8. `gemma-4-31b-it` *(Open Multimodal Gemma 4 Dense)*
9. `gemma-4-26b-a4b-it` *(Open Multimodal Gemma 4 MoE)*
10. `gemini-2.5-pro` *(Legacy Free Tier — akun lama)*
11. `gemini-2.5-flash` *(Legacy Free Tier — akun lama)*
12. `gemini-2.5-flash-lite` *(Legacy Free Tier — akun lama)*

> **Referensi Model Free Tier Non-Vision di AI Studio** *(tidak ditampilkan di dropdown screenshot)*:
> - **Audio / TTS**: `gemini-3.8-flash-tts`, `gemini-3.8-flash-lite-tts`, `gemini-3.1-flash-tts-preview`, `gemini-2.5-flash-preview-tts`
> - **Live / Transcribe**: `gemini-3.8-live`, `gemini-3.8-live-extended-thinking`, `gemini-3.1-flash-live-preview`, `gemini-3.5-live-translate-preview`, `gemini-3.5-transcribe`, `gemini-3.5-transcribe-live`, `gemini-2.5-flash-native-audio-preview-12-2025`
> - **Embeddings & Decisions**: `gemini-embedding-2`, `gemini-embedding-001`, `gemini-decision-1`

## Cara Pakai

1. Jalankan perintah `irm` di atas pada PowerShell.
2. Masukkan **Gemini API Key** (bisa dibuat gratis di [aistudio.google.com/apikey](https://aistudio.google.com/apikey)), lalu klik **Mulai**.
3. Tekan **`PrtSc`** atau klik **Capture (`PrtSc`)**, lalu *drag* area layar yang ingin dianalisis (`ESC` atau klik kanan untuk batal).
4. Jawaban langsung tampil di jendela kecil **Quick Analyzer**. Klik **Copy** untuk menyalin jawaban, pilih model lain di dropdown untuk analisis ulang otomatis, atau ketik prompt lanjutan di kolom bawah lalu tekan `Enter`.
