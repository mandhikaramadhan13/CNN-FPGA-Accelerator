"""Offline tests for preprocessing and UART serialization (no FPGA required)."""
from PIL import Image, ImageDraw
from cnn_fpga_demo import image_to_uart_payload, preprocess_to_mnist28


def main() -> None:
    # Already 28x28 dark background / bright digit: preserve geometry and bytes.
    mnist = Image.new("L", (28, 28), 0)
    draw = ImageDraw.Draw(mnist)
    draw.line((9, 5, 9, 22), fill=255, width=3)
    draw.line((9, 5, 17, 5), fill=255, width=3)
    preserved = preprocess_to_mnist28(mnist, preserve_28x28=True)
    assert preserved.size == (28, 28)
    assert preserved.getpixel((9, 5)) == 255
    assert len(image_to_uart_payload(preserved)) == 784

    # White canvas / dark stroke must invert into the MNIST polarity.
    light_bg = Image.new("L", (28, 28), 255)
    draw = ImageDraw.Draw(light_bg)
    draw.line((9, 5, 9, 22), fill=0, width=3)
    inverted = preprocess_to_mnist28(light_bg, preserve_28x28=True, force_polarity="auto")
    assert inverted.getpixel((9, 5)) == 255
    assert inverted.getpixel((0, 0)) == 0

    # Larger source: crop/scale/center and produce exactly 784 bytes.
    large = Image.new("L", (180, 120), 0)
    draw = ImageDraw.Draw(large)
    draw.line((86, 18, 86, 95), fill=255, width=13)
    draw.line((86, 18, 125, 18), fill=255, width=13)
    normalized = preprocess_to_mnist28(large, preserve_28x28=False)
    payload = image_to_uart_payload(normalized)
    assert normalized.size == (28, 28)
    assert len(payload) == 784
    assert max(payload) > 0
    assert min(payload) == 0

    print("PASS: 28x28 preservation, polarity auto-detection, crop/center, and 784-byte row-major payload")


if __name__ == "__main__":
    main()
