
# CNN Convolutional Accelerator - Hardware Handoff

## 1. Project
Target FPGA: DE10-Lite (MAX 10)
Dataset: MNIST
Input: Grayscale 28x28
Output: Classification 0-9

## 2. CNN Architecture

Input: 1 x 28 x 28
Conv: 4 filters, kernel 3x3, stride 1, padding 0
Conv output: 4 x 26 x 26
Activation: ReLU
Max Pooling: 2x2, stride 2
Pooling output: 4 x 13 x 13
Flatten: 676
FC: 676 inputs, 10 outputs
Final classification: Argmax

## 3. Accelerator Architecture

Convolution:
- 4 parallel MAC Processing Elements.
- PE0 processes Filter 0.
- PE1 processes Filter 1.
- PE2 processes Filter 2.
- PE3 processes Filter 3.
- Each PE performs 9 MAC operations per output position.
- The four PEs process the same input window in parallel.

Fully Connected:
- 1 MAC PE reused sequentially.
- 10 output neurons.
- 676 MAC operations per neuron.

Buffering:
- Full intermediate convolution buffer.
- Four independent convolution accumulator banks.
- Four independent feature map banks.

## 4. Memory Specification

input_ram:
- Width: 8 bits
- Depth: 784
- Format: unsigned
- Address = row * 28 + column

conv_weight_rom:
- Width: 32 bits
- Depth: 9
- Four signed int8 weights packed into one word.
- Bits [7:0]   = Filter 0
- Bits [15:8]  = Filter 1
- Bits [23:16] = Filter 2
- Bits [31:24] = Filter 3
- Address = kernel_row * 3 + kernel_column

conv_bias_rom:
- Width: 32 bits
- Depth: 4
- Signed int32

conv_acc_buffer:
- Four banks
- Each bank: 32 bits x 676
- Bank number corresponds to filter number.
- Address = row * 26 + column

feature_map_ram:
- Four banks
- Each bank: 8 bits x 169
- Bank number corresponds to feature map channel.
- Address = row * 13 + column
- FC flatten order: CHW

Catatan: FMAP_RAM dan POOL_RAM menggunakan global logical address yang diakses oleh FSM. Untuk implementasinya, masing-masing memori dapat direalisasikan menggunakan 4 bank BRAM terpisah yang dilengkapi address decoder. Decoder bertugas menerjemahkan alamat global menjadi pemilihan bank (bank select) dan alamat lokal (local address) sesuai channel yang diakses

fc_weight_rom:
- Width: 8 bits
- Depth: 6760
- Signed int8
- Address = output_neuron * 676 + input_index

fc_bias_rom:
- Width: 32 bits
- Depth: 10
- Signed int32

## 5. Numeric Format

Input image: uint8
Convolution weight: int8
Convolution bias: int32
Convolution accumulator: int32
Feature map: uint8
FC weight: int8
FC bias: int32
FC accumulator: int32

Signed numbers use two's complement.

## 6. Convolution Operation Schedule

For each output coordinate:
1. Initialize four accumulators with the corresponding four convolution biases.
2. Iterate kernel index k from 0 to 8.
3. kernel_row = k // 3.
4. kernel_column = k % 3.
5. input_address = (output_row + kernel_row) * 28
                  + (output_column + kernel_column).
6. Read one input pixel and one packed 32-bit weight word.
7. Each of the four PEs performs one MAC operation.
8. Repeat for all nine kernel positions.
9. Write four results to four accumulator banks.

Weight ROM and input RAM read latency must be accounted for in the FSM.
If synchronous memory is used, align the input pixel and weight word before performing MAC.

## 7. Pooling and Requantization

ReLU:
- Negative accumulator values are replaced by zero.

Max Pooling:
- Window size 2x2.
- Stride 2.

Requantization:
- Use multiplier and right shift from quantization_config.json.
- Add rounding offset before right shift.
- Clamp to unsigned 8-bit range [0,255].

## 8. Fully Connected

For output neuron j:
1. Initialize accumulator using fc_bias_rom[j].
2. Read 676 feature values in CHW order.
3. Read corresponding FC weight.
4. Perform MAC.
5. Store the 32-bit result.

FC weight address:
j * 676 + input_index

## 9. Verification

Use TEST_VECTORS/sample_00_label_0 through sample_09_label_9.

Each sample includes:
- Input image
- Convolution accumulator
- ReLU output
- Pooled accumulator
- Quantized feature map
- FC accumulator
- Sample information

Compare the VHDL output with the corresponding Python reference.

The expected FC prediction is obtained using Argmax on the FC accumulator.

## 10. Software Reference Results

Floating-point testing accuracy: 94.17%
Integer testing accuracy: 94.20%
Prediction agreement: 99.87%
Activation clipping: 0%

The 10 exported images are functional test vectors, not a substitute for the full 10,000-image accuracy evaluation.

## 11. Ideal Performance Estimate

Convolution baseline, one MAC:
24,336 MAC cycles.

Convolution accelerator, four MAC:
6,084 MAC cycles.

Ideal convolution speedup: 4x.

FC baseline and accelerator:
6,760 MAC cycles using one MAC.

Total ideal baseline:
31,096 MAC cycles.

Total ideal accelerator:
12,844 MAC cycles.

These estimates exclude memory latency, FSM overhead, pooling, requantization, and pipeline latency.

## 12. Important Implementation Notes

- Preserve the specified memory address order.
- Preserve two's complement representation.
- Check signed multiplication widths.
- Check accumulator overflow.
- Check ROM and RAM read latency.
- Keep the four PE outputs mapped to the correct filter banks.
- Use the same input and weights for Python and FPGA verification.
- Measure actual performance using clock cycles on FPGA.

This handoff is a validated software export package.
Actual hardware correctness must still be established through VHDL simulation and FPGA implementation.
