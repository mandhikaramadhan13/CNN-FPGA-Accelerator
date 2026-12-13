#!/usr/bin/env python3
"""CNN FPGA Demo GUI: load an image or draw a digit, preprocess to 28x28 uint8,
then transmit exactly 784 raw bytes over UART (115200 8N1).

Target input format:
    - 28 rows x 28 columns
    - grayscale unsigned 8-bit pixels (0..255)
    - row-major, top row first, left-to-right within each row
    - no header, delimiter, normalization division, or ASCII encoding
"""

from __future__ import annotations

import os
import statistics
import tkinter as tk
from tkinter import filedialog, messagebox, ttk
from typing import Optional

from PIL import Image, ImageDraw, ImageOps, ImageTk

try:
    import serial
    from serial.tools import list_ports
except ImportError:  # GUI/preprocessing can still be used without pyserial.
    serial = None
    list_ports = None

APP_TITLE = "CNN Accelerator — FPGA Demonstration"
IMAGE_SIZE = 28
PIXEL_COUNT = IMAGE_SIZE * IMAGE_SIZE
BAUD_RATE = 115200
CANVAS_SIZE = 280
DISPLAY_SCALE = CANVAS_SIZE // IMAGE_SIZE


def _flatten_border_pixels(image: Image.Image) -> list[int]:
    """Return pixels around the outer border to estimate background polarity."""
    w, h = image.size
    px = image.load()
    values: list[int] = []
    for x in range(w):
        values.append(int(px[x, 0]))
        if h > 1:
            values.append(int(px[x, h - 1]))
    for y in range(1, max(1, h - 1)):
        values.append(int(px[0, y]))
        if w > 1:
            values.append(int(px[w - 1, y]))
    return values or [0]


def _to_grayscale_on_white_background(source: Image.Image) -> Image.Image:
    """Apply EXIF orientation and flatten transparency against white."""
    image = ImageOps.exif_transpose(source)
    if "A" in image.getbands() or image.mode in ("RGBA", "LA"):
        rgba = image.convert("RGBA")
        background = Image.new("RGBA", rgba.size, (255, 255, 255, 255))
        background.alpha_composite(rgba)
        image = background.convert("RGB")
    return image.convert("L")


def preprocess_to_mnist28(
    source: Image.Image,
    preserve_28x28: bool = True,
    force_polarity: str = "auto",
) -> Image.Image:
    """Convert an image to a 28x28 L image with bright strokes on dark background.

    If the source is already 28x28 and preserve_28x28 is True, preserve its
    pixel geometry (only convert polarity where necessary). Otherwise estimate
    the background from the border, crop foreground, fit it inside 20x20, and
    center it in a 28x28 black canvas.

    force_polarity choices:
        auto            : infer background from border median
        light_on_dark   : bright digit on dark background (MNIST convention)
        dark_on_light   : dark digit on light background (invert it)
    """
    if force_polarity not in {"auto", "light_on_dark", "dark_on_light"}:
        raise ValueError(f"Unknown polarity option: {force_polarity}")

    gray = _to_grayscale_on_white_background(source)
    border_median = statistics.median(_flatten_border_pixels(gray))

    invert = force_polarity == "dark_on_light"
    if force_polarity == "auto":
        invert = border_median >= 127

    if invert:
        gray = ImageOps.invert(gray)

    # If an already 28x28 MNIST raster was supplied, do not recrop or rescale it.
    if preserve_28x28 and gray.size == (IMAGE_SIZE, IMAGE_SIZE):
        return gray.copy()

    # Remove empty margins and normalize the digit into a MNIST-like 20x20 area.
    # A small threshold suppresses JPEG artefacts/background noise.
    max_value = gray.getextrema()[1]
    if max_value <= 0:
        return Image.new("L", (IMAGE_SIZE, IMAGE_SIZE), 0)

    threshold = max(18, int(max_value * 0.10))
    foreground_mask = gray.point(lambda value: 255 if value > threshold else 0)
    bbox = foreground_mask.getbbox()
    if bbox is None:
        return Image.new("L", (IMAGE_SIZE, IMAGE_SIZE), 0)

    digit = gray.crop(bbox)
    # Trim residual low-level JPEG noise while preserving antialiased strokes.
    digit = digit.point(lambda value: 0 if value <= threshold else value)

    target_w = 20
    target_h = 20
    scale = min(target_w / digit.width, target_h / digit.height)
    new_w = max(1, min(target_w, int(round(digit.width * scale))))
    new_h = max(1, min(target_h, int(round(digit.height * scale))))
    digit = digit.resize((new_w, new_h), Image.Resampling.LANCZOS)

    result = Image.new("L", (IMAGE_SIZE, IMAGE_SIZE), 0)
    x = (IMAGE_SIZE - new_w) // 2
    y = (IMAGE_SIZE - new_h) // 2
    result.paste(digit, (x, y))
    return result


def image_to_uart_payload(image_28: Image.Image) -> bytes:
    """Serialize a 28x28 grayscale image as exactly 784 row-major raw bytes."""
    if image_28.mode != "L" or image_28.size != (IMAGE_SIZE, IMAGE_SIZE):
        raise ValueError("Image must be grayscale mode 'L' and exactly 28x28 pixels.")
    payload = image_28.tobytes()  # PIL stores rows top-to-bottom, left-to-right.
    if len(payload) != PIXEL_COUNT:
        raise ValueError(f"Payload length is {len(payload)} bytes, expected {PIXEL_COUNT}.")
    return payload


class CnnFpgaDemoApp:
    def __init__(self, root: tk.Tk) -> None:
        self.root = root
        self.root.title(APP_TITLE)
        # Choose a useful initial size without exceeding the current display.
        screen_w = self.root.winfo_screenwidth()
        screen_h = self.root.winfo_screenheight()
        win_w = min(1180, max(760, int(screen_w * 0.90)))
        win_h = min(860, max(560, int(screen_h * 0.88)))
        pos_x = max(0, (screen_w - win_w) // 2)
        pos_y = max(0, (screen_h - win_h) // 2)
        self.root.geometry(f"{win_w}x{win_h}+{pos_x}+{pos_y}")
        self.root.minsize(720, 520)

        self.active_image: Optional[Image.Image] = None
        self.active_payload: Optional[bytes] = None
        self.active_source = "Belum ada citra"
        self.source_image: Optional[Image.Image] = None
        self.source_path: Optional[str] = None
        self.canvas_image = Image.new("L", (CANVAS_SIZE, CANVAS_SIZE), 0)
        self.canvas_draw = ImageDraw.Draw(self.canvas_image)
        self.last_point: Optional[tuple[int, int]] = None
        self.canvas_photo: Optional[ImageTk.PhotoImage] = None
        self.preview_photo: Optional[ImageTk.PhotoImage] = None

        self.preserve_28_var = tk.BooleanVar(value=True)
        self.polarity_var = tk.StringVar(value="auto")
        self.brush_size_var = tk.IntVar(value=24)
        self.port_var = tk.StringVar(value="COM12")
        self.status_var = tk.StringVar(value="Pilih gambar atau gambar digit untuk memulai.")
        self.image_info_var = tk.StringVar(value="Belum ada input — 784 byte belum disiapkan.")
        self.source_info_var = tk.StringVar(value="Sumber: —")

        self._build_ui()
        self.refresh_ports()
        self._update_preview(None)

    def _build_ui(self) -> None:
        style = ttk.Style(self.root)
        try:
            style.theme_use("clam")
        except tk.TclError:
            pass
        style.configure("Title.TLabel", font=("Segoe UI", 18, "bold"))
        style.configure("Section.TLabel", font=("Segoe UI", 11, "bold"))
        style.configure("Status.TLabel", font=("Segoe UI", 10))

        # Scrollable page: all controls and preview panels remain reachable on
        # screens with limited height or Windows display scaling above 100%.
        shell = ttk.Frame(self.root)
        shell.pack(fill="both", expand=True)

        self.page_canvas = tk.Canvas(shell, highlightthickness=0, borderwidth=0)
        self.page_scrollbar = ttk.Scrollbar(
            shell, orient="vertical", command=self.page_canvas.yview
        )
        self.page_canvas.configure(yscrollcommand=self.page_scrollbar.set)
        self.page_scrollbar.pack(side="right", fill="y")
        self.page_canvas.pack(side="left", fill="both", expand=True)

        outer = ttk.Frame(self.page_canvas, padding=16)
        self.page_window = self.page_canvas.create_window(
            (0, 0), window=outer, anchor="nw"
        )
        outer.bind("<Configure>", self._update_page_scrollregion)
        self.page_canvas.bind("<Configure>", self._resize_page_width)
        self.page_canvas.bind_all("<MouseWheel>", self._on_mousewheel)
        self.page_canvas.bind_all("<Button-4>", self._on_mousewheel_linux)
        self.page_canvas.bind_all("<Button-5>", self._on_mousewheel_linux)

        header = ttk.Frame(outer)
        header.pack(fill="x", pady=(0, 10))
        ttk.Label(header, text="CNN Accelerator Kelompok 6", style="Title.TLabel").pack(anchor="w")
        ttk.Label(
            header,
            text="Input gambar / handwriting → preprocessing MNIST 28×28 → UART → FPGA DE1",
        ).pack(anchor="w", pady=(3, 0))

        notebook = ttk.Notebook(outer)
        notebook.pack(fill="x", expand=False)
        self.image_tab = ttk.Frame(notebook, padding=14)
        self.draw_tab = ttk.Frame(notebook, padding=14)
        notebook.add(self.image_tab, text="1. Upload JPG / PNG")
        notebook.add(self.draw_tab, text="2. Gambar Manual")
        self._build_image_tab()
        self._build_draw_tab()

        lower = ttk.Frame(outer)
        lower.pack(fill="both", expand=True, pady=(12, 0))
        left = ttk.LabelFrame(lower, text="Preview input ke FPGA", padding=12)
        left.pack(side="left", fill="y")
        right = ttk.LabelFrame(lower, text="Format dan pengiriman", padding=12)
        right.pack(side="left", fill="both", expand=True, padx=(12, 0))

        self.preview_label = ttk.Label(left)
        self.preview_label.pack()
        ttk.Label(left, text="28 × 28 grayscale", anchor="center").pack(fill="x", pady=(6, 0))

        ttk.Label(right, textvariable=self.source_info_var, style="Section.TLabel").pack(anchor="w")
        ttk.Label(right, textvariable=self.image_info_var, justify="left", wraplength=500).pack(anchor="w", pady=(8, 12))

        ttk.Separator(right).pack(fill="x", pady=6)
        ttk.Label(right, text="Koneksi UART", style="Section.TLabel").pack(anchor="w", pady=(3, 8))
        port_row = ttk.Frame(right)
        port_row.pack(fill="x")
        ttk.Label(port_row, text="COM Port:").pack(side="left")
        self.port_combo = ttk.Combobox(port_row, textvariable=self.port_var, width=18)
        self.port_combo.pack(side="left", padx=(8, 8))
        ttk.Button(port_row, text="Refresh", command=self.refresh_ports).pack(side="left")
        ttk.Label(port_row, text=f"Baud: {BAUD_RATE} | 8N1 | No flow control").pack(side="left", padx=(18, 0))

        ttk.Button(
            right,
            text="Simpan preview 28×28 sebagai PNG",
            command=self.save_processed_image,
        ).pack(anchor="w", pady=(4, 4))
        ttk.Button(
            right,
            text="Kirim 784 byte ke FPGA",
            command=self.send_to_fpga,
        ).pack(anchor="w", pady=(16, 6))
        ttk.Label(
            right,
            text=(
                "Pastikan LEDR[0] menyala → klik Kirim → tunggu LEDR[1] "
                "menyala → tekan KEY1 pada board untuk memulai inference."
            ),
            wraplength=520,
            justify="left",
        ).pack(anchor="w", pady=(4, 10))
        ttk.Separator(right).pack(fill="x", pady=5)
        ttk.Label(right, text="Status:", style="Section.TLabel").pack(anchor="w")
        ttk.Label(right, textvariable=self.status_var, style="Status.TLabel", wraplength=520).pack(anchor="w", pady=(4, 0))

        footer = ttk.Label(
            outer,
            text="Protokol: 784 raw uint8 bytes, row-major (baris atas ke bawah), tanpa header dan tanpa ASCII.",
            foreground="#555555",
        )
        footer.pack(anchor="w", pady=(10, 0))

    def _update_page_scrollregion(self, _event: tk.Event) -> None:
        self.page_canvas.configure(scrollregion=self.page_canvas.bbox("all"))

    def _resize_page_width(self, event: tk.Event) -> None:
        self.page_canvas.itemconfigure(self.page_window, width=event.width)

    def _on_mousewheel(self, event: tk.Event) -> None:
        # Windows reports +/-120 per wheel notch. Keep the full page scrollable.
        if event.delta:
            self.page_canvas.yview_scroll(int(-event.delta / 120), "units")

    def _on_mousewheel_linux(self, event: tk.Event) -> None:
        if event.num == 4:
            self.page_canvas.yview_scroll(-1, "units")
        elif event.num == 5:
            self.page_canvas.yview_scroll(1, "units")

    def _build_image_tab(self) -> None:
        row = ttk.Frame(self.image_tab)
        row.pack(fill="x")
        ttk.Button(row, text="Pilih file JPG / PNG", command=self.load_image).pack(side="left")
        ttk.Checkbutton(
            row,
            text="Jika file sudah 28×28, pertahankan seluruh raster (tanpa crop/resize)",
            variable=self.preserve_28_var,
            command=self.reprocess_loaded_image,
        ).pack(side="left", padx=(14, 0))

        options = ttk.Frame(self.image_tab)
        options.pack(fill="x", pady=(12, 0))
        ttk.Label(options, text="Polaritas digit:").pack(side="left")
        polarity_combo = ttk.Combobox(
            options,
            textvariable=self.polarity_var,
            state="readonly",
            width=32,
            values=(
                "Auto (deteksi dari background)",
                "Digit terang / background gelap",
                "Digit gelap / background terang",
            ),
        )
        self.polarity_var.set("Auto (deteksi dari background)")
        polarity_combo.pack(side="left", padx=8)
        polarity_combo.bind("<<ComboboxSelected>>", lambda _event: self.reprocess_loaded_image())
        ttk.Label(
            self.image_tab,
            text=(
                "Auto: aplikasi memperkirakan warna background dari tepi gambar. "
                "Pengujian model menggunakan digit terang di atas background gelap. "
                "Untuk citra 28×28, raster dipertahankan agar posisi dan ukuran piksel tidak berubah."
            ),
            wraplength=880,
            justify="left",
        ).pack(anchor="w", pady=(10, 0))

    def _build_draw_tab(self) -> None:
        row = ttk.Frame(self.draw_tab)
        row.pack(fill="x", pady=(0, 8))
        ttk.Label(row, text="Kanvas: background hitam, tinta putih").pack(side="left")
        ttk.Label(row, text="Ukuran kuas:").pack(side="left", padx=(22, 5))
        tk.Scale(
            row,
            from_=12,
            to=40,
            orient="horizontal",
            variable=self.brush_size_var,
            length=160,
            showvalue=True,
        ).pack(side="left")
        ttk.Button(row, text="Hapus kanvas", command=self.clear_canvas).pack(side="right")

        canvas_area = ttk.Frame(self.draw_tab)
        canvas_area.pack(anchor="w")
        self.drawing_canvas = tk.Canvas(
            canvas_area,
            width=CANVAS_SIZE,
            height=CANVAS_SIZE,
            background="black",
            highlightthickness=1,
            highlightbackground="#888888",
            cursor="crosshair",
        )
        self.drawing_canvas.pack(side="left")
        self.canvas_photo = ImageTk.PhotoImage(self.canvas_image)
        self.canvas_image_item = self.drawing_canvas.create_image(
            0, 0, image=self.canvas_photo, anchor="nw"
        )
        instructions = ttk.Label(
            canvas_area,
            text=(
                "Cara menggambar:\n"
                "• Klik dan tahan tombol kiri mouse.\n"
                "• Gerakkan mouse untuk menulis digit.\n"
                "• Gunakan satu digit per kanvas.\n"
                "• Klik Hapus kanvas untuk mengulang."
            ),
            justify="left",
        )
        instructions.pack(side="left", padx=18, anchor="n")

        self.drawing_canvas.bind("<Button-1>", self._pen_down)
        self.drawing_canvas.bind("<B1-Motion>", self._pen_move)
        self.drawing_canvas.bind("<ButtonRelease-1>", self._pen_up)

    def refresh_ports(self) -> None:
        if list_ports is None:
            self.status_var.set("pyserial belum terpasang. Instal dependencies dari requirements.txt.")
            return
        try:
            ports = sorted(port.device for port in list_ports.comports())
            self.port_combo["values"] = ports
            if self.port_var.get() not in ports and ports:
                self.port_var.set("COM12" if "COM12" in ports else ports[0])
            elif not ports:
                self.status_var.set("Tidak ada COM port terdeteksi. Periksa USB-to-TTL dan driver.")
        except Exception as exc:  # noqa: BLE001
            self.status_var.set(f"Gagal membaca daftar COM port: {exc}")

    def load_image(self) -> None:
        path = filedialog.askopenfilename(
            title="Pilih gambar digit",
            filetypes=[
                ("Image files", "*.png *.jpg *.jpeg *.bmp *.webp *.tif *.tiff"),
                ("All files", "*.*"),
            ],
        )
        if not path:
            return
        try:
            with Image.open(path) as opened:
                self.source_image = opened.copy()
            self.source_path = path
            self.active_source = os.path.basename(path)
            self.reprocess_loaded_image()
        except Exception as exc:  # noqa: BLE001
            messagebox.showerror("Gagal membuka gambar", str(exc))

    def reprocess_loaded_image(self) -> None:
        if self.source_image is None:
            return
        try:
            polarity_map = {
                "Auto (deteksi dari background)": "auto",
                "Digit terang / background gelap": "light_on_dark",
                "Digit gelap / background terang": "dark_on_light",
            }
            normalized = preprocess_to_mnist28(
                self.source_image,
                preserve_28x28=self.preserve_28_var.get(),
                force_polarity=polarity_map.get(self.polarity_var.get(), "auto"),
            )
            self._set_active_image(normalized, self.active_source)
        except Exception as exc:  # noqa: BLE001
            messagebox.showerror("Preprocessing gagal", str(exc))

    def _pen_down(self, event: tk.Event) -> None:
        x = max(0, min(CANVAS_SIZE - 1, int(event.x)))
        y = max(0, min(CANVAS_SIZE - 1, int(event.y)))
        self.last_point = (x, y)
        self._draw_brush_dot(x, y)
        self._refresh_from_canvas()

    def _pen_move(self, event: tk.Event) -> None:
        x = max(0, min(CANVAS_SIZE - 1, int(event.x)))
        y = max(0, min(CANVAS_SIZE - 1, int(event.y)))
        if self.last_point is not None:
            width = int(self.brush_size_var.get())
            self.canvas_draw.line([self.last_point, (x, y)], fill=255, width=width)
            self.canvas_draw.ellipse(
                (x - width // 2, y - width // 2, x + width // 2, y + width // 2),
                fill=255,
            )
        self.last_point = (x, y)
        self._refresh_from_canvas()

    def _pen_up(self, _event: tk.Event) -> None:
        self.last_point = None

    def _draw_brush_dot(self, x: int, y: int) -> None:
        width = int(self.brush_size_var.get())
        radius = width // 2
        self.canvas_draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=255)

    def _refresh_from_canvas(self) -> None:
        self.canvas_photo = ImageTk.PhotoImage(self.canvas_image)
        self.drawing_canvas.itemconfigure(self.canvas_image_item, image=self.canvas_photo)
        normalized = preprocess_to_mnist28(
            self.canvas_image,
            preserve_28x28=False,
            force_polarity="light_on_dark",
        )
        self._set_active_image(normalized, "Gambar dari mouse/cursor")

    def clear_canvas(self) -> None:
        self.canvas_image = Image.new("L", (CANVAS_SIZE, CANVAS_SIZE), 0)
        self.canvas_draw = ImageDraw.Draw(self.canvas_image)
        self.canvas_photo = ImageTk.PhotoImage(self.canvas_image)
        self.drawing_canvas.itemconfigure(self.canvas_image_item, image=self.canvas_photo)
        self.last_point = None
        self.active_image = None
        self.active_payload = None
        self.active_source = "Kanvas kosong"
        self.source_info_var.set("Sumber: Kanvas kosong")
        self._update_preview(None)
        self.status_var.set("Kanvas dibersihkan. Gambar satu digit untuk menyiapkan input.")

    def _set_active_image(self, image_28: Image.Image, source: str) -> None:
        payload = image_to_uart_payload(image_28)
        self.active_image = image_28.copy()
        self.active_payload = payload
        self.active_source = source
        min_value, max_value = image_28.getextrema()
        nonzero = sum(1 for value in payload if value != 0)
        self.source_info_var.set(f"Sumber: {source}")
        self.image_info_var.set(
            f"Dimensi: 28×28 (1 channel)\n"
            f"Jumlah piksel: {len(payload)}\n"
            f"Format: uint8, nilai {min_value}–{max_value}\n"
            f"Piksel non-zero: {nonzero}/784\n"
            f"Urutan: row-major, dari kiri ke kanan lalu atas ke bawah\n"
            f"Payload UART: {len(payload)} byte (tanpa header)"
        )
        self._update_preview(image_28)
        self.status_var.set("Input siap. Pastikan LEDR[0] FPGA menyala sebelum mengirim.")

    def _update_preview(self, image_28: Optional[Image.Image]) -> None:
        if image_28 is None:
            display = Image.new("L", (IMAGE_SIZE, IMAGE_SIZE), 0)
        else:
            display = image_28
        enlarged = display.resize((CANVAS_SIZE, CANVAS_SIZE), Image.Resampling.NEAREST)
        self.preview_photo = ImageTk.PhotoImage(enlarged)
        self.preview_label.configure(image=self.preview_photo)

    def save_processed_image(self) -> None:
        if self.active_image is None:
            messagebox.showwarning("Belum ada input", "Pilih atau gambar digit terlebih dahulu.")
            return
        path = filedialog.asksaveasfilename(
            defaultextension=".png",
            filetypes=[("PNG image", "*.png")],
            initialfile="mnist_28x28.png",
        )
        if path:
            self.active_image.save(path)
            self.status_var.set(f"Preview 28×28 disimpan: {path}")

    def send_to_fpga(self) -> None:
        if self.active_payload is None:
            messagebox.showwarning("Belum ada input", "Pilih gambar atau gambar digit terlebih dahulu.")
            return
        if len(self.active_payload) != PIXEL_COUNT:
            messagebox.showerror("Format tidak valid", "Payload bukan tepat 784 byte.")
            return
        if serial is None:
            messagebox.showerror(
                "pyserial belum terpasang",
                "Jalankan: py -m pip install -r requirements.txt",
            )
            return

        port = self.port_var.get().strip()
        if not port:
            messagebox.showwarning("COM port kosong", "Pilih atau ketik COM port USB-to-TTL.")
            return

        try:
            self.status_var.set("Mengirim 784 byte ke FPGA…")
            self.root.update_idletasks()
            with serial.Serial(
                port=port,
                baudrate=BAUD_RATE,
                bytesize=serial.EIGHTBITS,
                parity=serial.PARITY_NONE,
                stopbits=serial.STOPBITS_ONE,
                timeout=2,
                write_timeout=5,
                xonxoff=False,
                rtscts=False,
                dsrdtr=False,
            ) as connection:
                connection.reset_output_buffer()
                sent = connection.write(self.active_payload)
                connection.flush()

            if sent != PIXEL_COUNT:
                raise IOError(f"Hanya {sent} dari {PIXEL_COUNT} byte yang berhasil ditulis.")

            self.status_var.set(
                f"Berhasil mengirim {sent} byte melalui {port} @ {BAUD_RATE} baud. "
                "Tunggu LEDR[1] READY menyala, lalu tekan KEY1 pada FPGA."
            )
            messagebox.showinfo(
                "Transmisi selesai",
                f"{sent} byte telah dikirim ke {port}.\n\n"
                "Selanjutnya tunggu LEDR[1] READY menyala, kemudian tekan KEY1 pada board.",
            )
        except Exception as exc:  # noqa: BLE001
            self.status_var.set(f"Pengiriman gagal: {exc}")
            messagebox.showerror(
                "Pengiriman UART gagal",
                f"Tidak dapat mengirim data melalui {port}.\n\n"
                f"Detail: {exc}\n\n"
                "Pastikan COM port benar, tidak dipakai aplikasi lain, dan USB-to-TTL terhubung.",
            )


def run() -> None:
    root = tk.Tk()
    CnnFpgaDemoApp(root)
    root.mainloop()


if __name__ == "__main__":
    run()
