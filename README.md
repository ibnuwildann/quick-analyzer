# Quick Analyzer (Gemini Screen Analyzer)

Tool analisis layar (*screen analyzer*) super ringan untuk Windows. Cukup jalankan satu perintah PowerShell, *capture* area mana saja di layar, dan langsung dapatkan jawaban atau penjelasan dari **Gemini Vision API** — tanpa instalasi Python, Node.js, atau file tambahan.

## Jalankan Langsung via PowerShell (`irm`)

Buka **PowerShell** (Windows PowerShell 5.1 atau PowerShell 7+) lalu jalankan:

```powershell
irm https://raw.githubusercontent.com/ibnuwildann/quick-analyzer/main/run.ps1 | iex
```

## Fitur Utama

- **Tanpa Instalasi & Tanpa File Sampah**: Berjalan langsung di RAM menggunakan .NET WinForms bawaan Windows. Hasil *screenshot* tidak pernah disimpan ke disk.
- **Privasi API Key (RAM-Only)**: API Key Gemini diminta di awal sesi, disimpan hanya di memori (RAM) selama jendela terbuka, dan otomatis terhapus saat aplikasi ditutup.
- **DPI-Aware & Multi-Monitor**: Akurat pada layar laptop dengan scaling 125%–200% maupun setup banyak monitor.
- **Floating Window + Global Shortcut**: Jendela mengambang *Always-on-Top* (bisa di-*pin/unpin*) dengan shortcut **`Ctrl+Alt+Q`** untuk *capture* berkali-kali.
- **Tanya Ulang Tanpa Capture Ulang**: Bisa menambahkan instruksi/pertanyaan lanjutan pada hasil *capture* terakhir secara instan.
- **Pilih Model Gemini**: Mendukung `gemini-2.5-flash` (default), `gemini-2.5-flash-lite`, dan `gemini-2.5-pro`.

## Cara Mendapatkan Gemini API Key

1. Buka [Google AI Studio](https://aistudio.google.com/apikey).
2. Login dengan akun Google Anda dan klik **Create API key**.
3. Salin API key tersebut untuk ditempelkan saat Quick Analyzer dibuka.

## Cara Pakai

1. Jalankan perintah `irm` di atas pada PowerShell.
2. Tempelkan **Gemini API Key** Anda pada dialog awal, lalu klik **Mulai**.
3. Klik **Capture (`Ctrl+Alt+Q`)** — layar akan meredup seperti *Snipping Tool*.
4. Drag area layar yang berisi soal, kode error, teks, atau gambar yang ingin dianalisis (tekan `ESC` atau klik kanan untuk batal).
5. Jawaban dari Gemini akan langsung muncul di jendela **Quick Analyzer**. Gunakan **Copy Jawaban** untuk menyalin atau isi kolom prompt lalu klik **Tanya Ulang** untuk pertanyaan lanjutan.
