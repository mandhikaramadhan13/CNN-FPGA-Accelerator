# CNN FPGA Accelerator — Handwritten Digit Recognition

**Mata Kuliah:** EL2102 Sistem Digital  
**Kelompok:** 6  
**Deskripsi:** Implementasi akselerator Convolutional Neural Network (CNN) untuk klasifikasi digit tulisan tangan 0–9 menggunakan VHDL pada FPGA. Input gambar dikirim dari laptop melalui UART, kemudian hasil klasifikasi ditampilkan pada seven-segment display FPGA.

---

## 1. Gambaran Umum

Project ini mengimplementasikan proses inferensi CNN secara hardware. Model dilatih dan dikuantisasi secara offline menggunakan Python; parameter hasil kuantisasi disimpan pada ROM FPGA. Saat sistem berjalan, laptop mengirim satu citra grayscale berukuran 28 × 28 piksel ke FPGA melalui UART. FPGA menjalankan rangkaian komputasi CNN dan menampilkan kelas digit hasil prediksi pada HEX0.

Aplikasi demonstrasi pada laptop menyediakan dua metode input:

1. **Unggah gambar:** memilih file JPG, PNG, BMP, WEBP, atau TIFF.
2. **Gambar dengan mouse:** menggambar digit langsung pada canvas aplikasi.

Kedua metode dikonversi menjadi payload yang sama: 784 byte grayscale `uint8`, kemudian dikirim melalui UART.


## 2. Target Hardware dan Toolchain

### Board implementasi

- **Board pengujian fisik:** Terasic DE1.
- **FPGA:** Intel/Altera Cyclone II, device `EP2C20F484C7`.
- **Clock utama:** `CLOCK_50`, 50 MHz.
- **Pemrograman FPGA:** USB-Blaster melalui JTAG.
- **Pengiriman citra:** USB-to-TTL 3.3 V melalui UART.

### Software

| Kebutuhan | Versi / keterangan |
|---|---|
| Quartus | Quartus II 13.0sp1 Web Edition |
| FPGA simulator | ModelSim-Altera 10.1d |
| Python | Python 3.10+; project diuji menggunakan Python 3.11 |
| Pillow | `Pillow>=10.0.0` |
| PySerial | `pyserial>=3.5` |
| Tkinter | Termasuk dalam instalasi Python Windows |


## 3. Arsitektur CNN

Input berupa citra grayscale satu channel dengan dimensi 28 × 28. Arsitektur inference terdiri dari:

1. **Input image:** 28 × 28 × 1, total 784 piksel.
2. **Convolution:** empat filter, masing-masing kernel 3 × 3, stride 1, tanpa padding (*valid convolution*). Hasilnya empat feature map berukuran 26 × 26.
3. **ReLU:** menerapkan `max(0, x)` pada hasil konvolusi.
4. **Max Pooling:** jendela 2 × 2 dengan stride 2, menghasilkan empat feature map berukuran 13 × 13.
5. **Requantization:** mengubah feature map ke format aktivasi `uint8`.
6. **Fully Connected:** 676 fitur masuk ke 10 kelas digit. PE0 digunakan kembali secara sekuensial untuk perhitungan FC.
7. **Argmax:** memilih indeks kelas dengan logit terbesar, yaitu 0–9.
8. **Display:** hasil kelas ditampilkan pada HEX0.

### Paralelisme datapath

- CONV1 menggunakan **empat MAC Processing Elements (PE0–PE3)** secara paralel.
- Satu word `CONV_WEIGHT_ROM` berukuran 32 bit memuat empat bobot `int8`, masing-masing untuk satu PE.
- Pada FC, PE0 digunakan kembali untuk menghitung dot product fitur terhadap bobot kelas secara sekuensial.
- Unit Argmax membandingkan logit kelas 0 sampai 9. Jika terdapat logit yang sama, kelas dengan indeks lebih kecil dipertahankan.

### Dimensi feature map

| Tahap | Dimensi | Jumlah elemen |
|---|---:|---:|
| Input | 1 × 28 × 28 | 784 |
| Conv + ReLU | 4 × 26 × 26 | 2.704 |
| MaxPool + Requantization | 4 × 13 × 13 | 676 |
| FC output / logits | 10 kelas | 10 |

## 4. Format Numerik dan Kuantisasi

Format numerik yang digunakan pada datapath:

| Data | Format | Rentang |
|---|---|---|
| Input pixel / IMG_RAM | `uint8` | 0–255 |
| Conv weight | `int8` | -128–127 |
| Conv bias | `int32` | signed 32-bit |
| MAC accumulator | `int32` | signed 32-bit |
| Feature map / POOL_RAM | `uint8` | 0–255 |
| FC weight | `int8` | -128–127 |
| FC bias | `int32` | signed 32-bit |
| FC logits | `int32` | signed 32-bit |


| Parameter | Nilai |
|---|---:|
| Input scale | `0.00392156862745098` (1/255) |
| Conv weight scale | `0.010066498070955276` |
| Conv bias scale | `0.00003947646473534055` |
| Activation scale | `0.013246948719024659` |
| FC weight scale | `0.006277270149439573` |
| FC bias scale | `0.00008315467857755722` |
| Requant multiplier | `6399592` |
| Requant shift | `31` |


## 5. Organisasi Memori

Organisasi memori logis yang dirancang untuk accelerator:

| Blok | Jenis | Width | Depth | Fungsi |
|---|---|---:|---:|---|
| IMG_RAM | RAM | 8 bit | 784 | Menyimpan input gambar 28 × 28, row-major |
| CONV_WEIGHT_ROM | ROM | 32 bit | 9 | Empat bobot kernel 3 × 3 dipaketkan per alamat |
| CONV_BIAS_ROM | ROM | 32 bit | 4 | Bias untuk empat filter konvolusi |
| FMAP_RAM | RAM | 32 bit | 2.704 | Hasil CONV + ReLU; alamat global 0–2703 |
| POOL_RAM | RAM | 8 bit | 676 | Hasil MaxPool + requantization, urutan CHW |
| FC_WEIGHT_ROM | ROM | 8 bit | 6.760 | Bobot FC 10 × 676 |
| FC_BIAS_ROM | ROM | 32 bit | 10 | Bias sepuluh kelas |

FMAP_RAM dan POOL_RAM menggunakan konsep alamat global. Implementasi fisik dapat memetakan ruang alamat tersebut ke beberapa bank memori dengan address decoder, sesuai implementasi wrapper/subsystem yang digunakan.

## 6. Struktur Repository

Struktur yang digunakan untuk repository GitHub:

```text
CNN-FPGA-Accelerator/
├── README.md
├── .gitignore
├── cnn_top.qpf
├── cnn_top.qsf
├── cnn_top.sdc
│
├── RTL/
│   ├── common/
│   │   └── cnn_pkg.vhd
│   ├── input/
│   │   ├── uart_rx.vhd
│   │   └── image_loader.vhd
│   ├── controller/
│   │   └── cnn_controller.vhd
│   ├── memory/
│   │   ├── img_ram.vhd
│   │   ├── fmap_ram.vhd
│   │   ├── pool_ram.vhd
│   │   ├── conv_weight_rom.vhd
│   │   ├── conv_bias_rom.vhd
│   │   ├── fc_weight_rom.vhd
│   │   ├── fc_bias_rom.vhd
│   │   └── memory_subsystem.vhd
│   ├── datapath/
│   │   ├── mac_pe.vhd
│   │   ├── conv_pe_array.vhd
│   │   ├── relu_unit.vhd
│   │   ├── maxpool_2x2.vhd
│   │   ├── requantizer.vhd
│   │   ├── argmax.vhd
│   │   ├── sevenseg_decoder.vhd
│   │   └── cnn_datapath.vhd
│   └── top/
│       └── cnn_top.vhd
│
├── QUARTUS_MEMORY_CHECKPOINT/
│   ├── img_ram_ip.vhd
│   ├── fmap_ram_ip.vhd
│   ├── pool_ram_ip.vhd
│   ├── fc_weight_rom_ip.vhd
│   └── fc_bias_rom_ip.vhd
│
├── MEM_INIT/
│   ├── fc_weight_rom.mif
│   └── fc_bias_rom.mif
│
├── SIM/
│   ├── tb_*.vhd
│   └── run_tb_*.do
│
├── DEMO_APP/
│   ├── cnn_fpga_demo.py
│   ├── requirements.txt
│   └── test_preprocessing.py
│
├── MODEL/
│   └── quantization_config.json
│
├── ASSETS/
│   └── MNIST_30_PNG/
│       ├── 0/ ... 9/
│       ├── manifest.csv
│       └── README.md
│
└── DOCUMENTATION/
    ├── architecture/
    ├── milestone/
    ├── hardware/
    └── test_results/
```


## 7. Isi Folder Penting

### RTL/

Seluruh source code VHDL untuk top-level, input UART, Image Loader, controller FSM, memory wrapper/subsystem, datapath aritmetika, dan decoder seven-segment.

### QUARTUS_MEMORY_CHECKPOINT/

Berisi lima file VHDL IP memory hasil MegaWizard yang digunakan oleh wrapper memori. File IP harus sesuai dengan target device dan nama entity yang diinstansiasi oleh source RTL.

### MEM_INIT/

Berisi file `.mif` untuk inisialisasi FC weight ROM dan FC bias ROM. Pastikan path file MIF pada project Quartus menunjuk ke file yang ada di folder ini.

### SIM/

Berisi testbench VHDL dan script ModelSim `.do`. Script top-level memerlukan source RTL, VHDL IP memory, dan MIF yang benar. Library simulasi Intel/Altera seperti `altera_mf` dan `lpm` juga harus tersedia dan terpetakan pada ModelSim-Altera.

### DEMO_APP/

Aplikasi desktop Python untuk memilih gambar, menggambar digit dengan mouse, melakukan preprocessing 28 × 28, dan mengirim payload 784 byte melalui UART.

### MODEL/

Berisi metadata arsitektur dan kuantisasi yang menjadi referensi preprocessing/model. `quantization_config.json` bukan pengganti file ROM yang diperlukan hardware.

### ASSETS/

Berisi 30 sampel PNG dari MNIST test set (tiga sampel per digit 0–9) dan `manifest.csv` yang memuat label serta indeks sampel.

### DOCUMENTATION/

Berisi dokumen Milestone 2 Revisi Final, diagram blok dan FSM final, dokumentasi wiring, ringkasan hasil Quartus, serta hasil pengujian.

## 8. Konfigurasi Board dan Pin

| Sinyal | Pin DE1 / FPGA | Fungsi |
|---|---|---|
| `CLOCK_50` | `PIN_L1` | Clock 50 MHz |
| `KEY[3]` | `PIN_T21` | RESET, active-low |
| `KEY[1]` | `PIN_R21` | START, active-low |
| `UART_RXD` | `PIN_A13` | UART input dari GPIO_0[0] |
| `LEDR[0]` | `PIN_R20` | Izin menerima gambar |
| `LEDR[1]` | `PIN_R19` | READY: gambar selesai dimuat |
| `LEDR[2]` | `PIN_U19` | BUSY: inference berlangsung |
| `LEDR[3]` | `PIN_Y19` | DONE pulse |

HEX0 menggunakan seven-segment active-low dengan pemetaan pin sesuai QSF. Output HEX0 blank sebelum hasil inference tersedia dan menampilkan digit setelah hasil dikunci.

**Tombol:** pada setup demonstrasi yang digunakan, KEY3 dipakai sebagai RESET dan KEY1 sebagai START. KEY0 dan KEY2 tidak digunakan pada konfigurasi tersebut. 

### Wiring USB-to-TTL

| Adapter USB-to-TTL | DE1 |
|---|---|
| TXD | GPIO_0[0] / `UART_RXD` / `PIN_A13` |
| GND | GND |
| RXD | Tidak digunakan pada komunikasi satu arah ini |
| VCC | Tidak dihubungkan untuk wiring ini |

- Gunakan adapter dengan level logika **TTL 3.3 V**.
- Ground adapter dan FPGA harus tersambung bersama.
- Jangan menghubungkan VCC adapter ke board untuk koneksi ini.
- USB-Blaster tetap digunakan secara terpisah untuk pemrograman FPGA.

## 9. Format dan Protokol UART

Aplikasi host mengirim tepat satu citra per transaksi:

| Parameter | Nilai |
|---|---|
| Resolusi | 28 × 28 |
| Channel | 1, grayscale |
| Pixel type | Unsigned 8-bit (`uint8`) |
| Rentang pixel | 0–255 |
| Payload | Tepat 784 byte |
| Urutan byte | Row-major: baris atas ke bawah, kiri ke kanan |
| Baud rate | 115200 |
| Frame | 8 data bits, no parity, 1 stop bit (8N1) |
| Flow control | None |
| Header/delimiter | Tidak ada |
| Encoding ASCII | Tidak digunakan |

Urutan payload:

```text
pixel[0,0], pixel[0,1], ..., pixel[0,27],
pixel[1,0], pixel[1,1], ..., pixel[1,27],
...
pixel[27,0], ..., pixel[27,27]
```

### Alur status board

- **LEDR[0] ON:** FPGA mengizinkan penerimaan gambar. Kirim hanya saat indikator ini ON.
- **LEDR[1] ON:** seluruh 784 byte telah diterima dan controller siap memulai inference.
- **LEDR[2] ON:** inference sedang berjalan.
- **LEDR[3]:** pulsa penanda proses selesai.
- **HEX0:** menampilkan hasil klasifikasi setelah inference selesai.

Aplikasi host saat ini **tidak membaca LED FPGA secara otomatis**. Pengguna memeriksa LEDR secara visual dan menekan KEY1 secara manual. Pesan sukses di aplikasi berarti 784 byte berhasil ditulis ke port serial dari sisi laptop; konfirmasi bahwa FPGA selesai memuat gambar tetap dilakukan melalui LEDR[1].

## 10. Menjalankan Aplikasi Demonstrasi

### Instalasi

Buka PowerShell atau Command Prompt pada direktori repository:

```powershell
python -m pip install -r HOST_APP/requirements.txt
```

Jika perintah `python` tidak dikenali, gunakan path interpreter Python yang terpasang. Contoh untuk Python 3.11:

```powershell
C:\Python311\python.exe -m pip install -r HOST_APP/requirements.txt
```

### Menjalankan GUI

```powershell
python HOST_APP/cnn_fpga_demo.py
```

Atau dengan Python 3.11 pada contoh di atas:

```powershell
C:\Python311\python.exe HOST_APP/cnn_fpga_demo.py
```

### Metode input 1 — Unggah gambar

1. Buka tab **Unggah JPG/PNG**.
2. Pilih gambar digit.
3. Untuk file MNIST asli 28 × 28, aktifkan opsi **Jika file sudah 28×28, pertahankan seluruh raster**.
4. Gunakan polaritas Auto atau pilih secara manual.
5. Periksa preview 28 × 28. Konvensi input yang diharapkan adalah digit terang pada background gelap.
6. Pastikan COM port USB-to-TTL telah dipilih. Klik Refresh jika daftar port belum diperbarui.

### Metode input 2 — Gambar dengan mouse

1. Buka tab **Gambar dengan Mouse**.
2. Gambar satu digit menggunakan mouse pada canvas hitam dengan tinta putih.
3. Atur ukuran kuas agar bentuk digit tidak terlalu tipis atau terlalu tebal.
4. Periksa preview 28 × 28 sebelum pengiriman.
5. Pilih COM port yang sesuai.

### Preprocessing gambar

- Input yang telah berukuran 28 × 28 dapat dipertahankan tanpa crop/resize ketika opsi pertahankan raster aktif.
- Polaritas Auto memperkirakan warna background dari median piksel tepi; gambar dengan background terang akan dibalik ke konvensi digit terang/background gelap.
- Untuk gambar berukuran lebih besar, aplikasi mencari area foreground, memuat digit ke area target sekitar 20 × 20, kemudian menempatkannya di tengah kanvas 28 × 28.
- Canvas menggambar menggunakan area 280 × 280 dan diproses menjadi citra grayscale 28 × 28.
- Selalu periksa preview karena deteksi polaritas/crop otomatis dapat kurang tepat untuk gambar dengan background tidak seragam, noise, atau digit yang menyentuh tepi.

## 11. Prosedur Demonstrasi Hardware

1. Hubungkan USB-Blaster dan USB-to-TTL sesuai wiring.
2. Program FPGA menggunakan file `.sof` hasil full compilation yang sesuai dengan board DE1.
3. Tekan KEY3 untuk reset, kemudian lepaskan.
4. Pastikan HEX0 blank, LEDR[0] ON, LEDR[1] OFF, dan LEDR[2] OFF.
5. Jalankan aplikasi host dan pilih COM port USB-to-TTL (contoh pengujian sebelumnya menggunakan COM12; nomor COM dapat berbeda pada komputer lain).
6. Pilih gambar atau gambar digit menggunakan mouse.
7. Pastikan preview menunjukkan gambar 28 × 28 dengan format yang sesuai.
8. Pastikan LEDR[0] ON, lalu klik **Kirim 784 byte ke FPGA**.
9. Tunggu pengiriman selesai dan pastikan LEDR[1] menyala.
10. Tekan KEY1 pada board untuk memulai inference. Tahan tombol dengan stabil sekitar 100 ms lalu lepaskan.
11. Amati LEDR[2] selama proses komputasi dan tunggu proses selesai.
12. Baca digit hasil klasifikasi pada HEX0.
13. Untuk gambar berikutnya, tunggu controller kembali READY/IDLE, lalu kirim satu payload baru.

Jangan mengirim gambar baru ketika LEDR[2] menunjukkan inference sedang berlangsung. Gambar baru membatalkan status valid gambar sebelumnya dan harus dimuat lengkap sebelum inference berikutnya.

## 12. Membuka dan Mengompilasi Project Quartus

1. Jalankan Quartus II 13.0sp1.
2. Buka project `cnn_top.qpf` dari direktori repository.
3. Pastikan top-level entity adalah `cnn_top`.
4. Pastikan target device adalah `EP2C20F484C7` untuk board DE1 Cyclone II.
5. Pastikan seluruh source VHDL di folder `RTL/` masuk ke project.
6. Pastikan lima file IP memory dari `QUARTUS_MEMORY_CHECKPOINT/` masuk dan nama entity sesuai dengan instansiasi pada wrapper memory.
7. Pastikan file MIF pada `MEM_INIT/` terhubung ke ROM FC melalui pengaturan memory initialization file.
8. Pastikan QSF menggunakan pin final (terutama `KEY[3]` sebagai reset dan `UART_RXD` di `PIN_A13`).
9. Pastikan SDC sesuai dengan nama register synchronizer final dan seluruh constraint clock/I/O yang digunakan.
10. Jalankan **Processing → Start Compilation**.
11. Setelah compilation sukses, file SOF biasanya dihasilkan di `output_files/`.
12. Buka **Tools → Programmer**, pilih USB-Blaster, pilih file `.sof`, centang Program/Configure, lalu klik Start.

Jangan mengganti device target ke DE10-Lite/MAX 10 ketika membangun untuk board DE1. IP memory dan file pin assignment harus cocok dengan target Cyclone II yang digunakan.

## 13. Menjalankan Simulasi ModelSim

Script simulasi `.do` berada di folder `SIM/`. Contoh untuk top-level integration test, jalankan dari ModelSim dengan working directory project root atau gunakan path script sesuai lokasinya:

```tcl
do SIM/run_tb_cnn_top.do
```

Script top-level memerlukan:

- Source VHDL dari folder `RTL/`.
- Lima file VHDL memory IP dari `QUARTUS_MEMORY_CHECKPOINT/`.
- File MIF FC pada `MEM_INIT/`.
- Library simulasi Intel/Altera yang sesuai, termasuk `altera_mf` dan `lpm` bila digunakan oleh IP memory.

Jalankan juga testbench controller, datapath, dan seven-segment decoder sesuai script `.do` yang tersedia. Pastikan stimulus reset pada `tb_cnn_top.vhd` konsisten dengan implementasi final, yaitu KEY3 pada setup hardware ini.

> ModelSim/Quartus tidak disertakan di repository. Pengguna perlu memasang toolchain yang sesuai dan mengonfigurasi library simulasi vendor di komputer masing-masing.

## 14. Beberapa Hasil Pengujian Modelsim dan Quartus

### Stage 6.3 — Controller testbench

Hasil testbench controller:

- CONV MAC operations: 6.084.
- FC MAC operations: 6.760.
- Total MAC operations: 12.844.
- FMAP writes/reads: 2.704.
- POOL writes: 676.
- FC reads: 6.760.
- Argmax evaluations: 10.
- DONE pulse: satu kali.

### Stage 6.4 — Top-level integration

Testbench integrasi top-level berhasil menerima 784 byte UART, menyelesaikan inference, dan kembali ke kondisi READY. Pengujian ini memvalidasi alur integrasi/control; testbench dengan payload nol tidak dimaksudkan untuk mengukur akurasi klasifikasi.

### Stage 6.5 — Quartus synthesis dan timing

Ringkasan hasil compilation/Fitter/TimeQuest pada target Cyclone II:

| Resource / timing | Hasil |
|---|---:|
| Logic Elements | 2.200 / 18.752 |
| M4K blocks | 41 / 52 (78,85%) |
| Embedded multiplier 9-bit elements | 12 / 52 |
| Registers | 434 |
| Fmax | 55,36 MHz |
| Setup slack | +1,936 ns |
| Unconstrained clocks / inputs / outputs | 0 / 0 / 0 pada laporan final yang disampaikan |

Angka tersebut merupakan hasil dari build dan constraint yang diuji saat pengerjaan. Hasil pada komputer atau revisi source berbeda dapat berubah.

### Stage 6.6 — Hardware demonstration

Pengujian fisik telah dilakukan dengan:

- Gambar dataset MNIST yang telah diproses menjadi PNG grayscale 28 × 28.
- Digit yang digambar langsung pada canvas aplikasi menggunakan mouse.

Kedua metode input berhasil mengirim gambar dan menjalankan inference pada FPGA. Akurasi statistik seluruh dataset tidak dinyatakan di sini karena belum ada hasil evaluasi menyeluruh yang dicatat.

## 15. Hal yang Tidak Perlu Diunggah ke Git

Hindari mengunggah file sementara dan hasil build yang dapat dibuat ulang:

- Folder Quartus `db/`, `incremental_db/`, dan file sementara lain.
- Folder ModelSim `work/`, waveform, dan transcript hasil lokal.
- Python `__pycache__/` dan virtual environment.
- Token GitHub, credential, password, atau file konfigurasi pribadi.

File `.sof` final dapat dibagikan melalui GitHub Releases jika diperlukan. Pastikan bitstream diberi nama/release yang jelas dan cocok dengan board serta revisi source.

## 16. Dataset dan Atribusi

Gambar contoh dalam `ASSETS/MNIST_30_PNG/` merupakan 30 sampel dari MNIST test set yang disediakan sebagai aset demonstrasi: tiga sampel untuk setiap digit 0–9. `manifest.csv` memuat label dan indeks sampel. Dataset MNIST digunakan sebagai basis pengenalan digit pada project ini; pertahankan atribusi dataset saat membagikan repository.

Raw dataset IDX/GZIP penuh tidak wajib disertakan untuk menjalankan demonstrasi dengan 30 PNG tersebut.

## 19. Lisensi dan Kontribusi

Tambahkan file `LICENSE` setelah kelompok menentukan lisensi distribusi source code. Jika repository dibuat public tanpa file lisensi, pengguna lain dapat melihat source tetapi tidak otomatis memperoleh izin untuk menggunakan, memodifikasi, atau mendistribusikannya kembali.

Untuk kontribusi:

1. Buat branch terpisah untuk perubahan.
2. Jangan mengubah pin assignment, memory organization, atau fixed-point format tanpa memperbarui dokumentasi dan testbench.
3. Jalankan testbench yang relevan setelah mengubah RTL.
4. Catat hasil compilation Quartus dan pengujian hardware pada `DOCS/test_results/`.

---

**Project:** CNN Accelerator FPGA — EL2102 Sistem Digital, Kelompok 6  
**Core implementation:** VHDL RTL + integer-quantized CNN + UART image input + 7-segment output.
