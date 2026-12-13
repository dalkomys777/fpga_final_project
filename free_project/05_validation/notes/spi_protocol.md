# STM32 to FPGA sample protocol

SPI settings are Mode 0, MSB first, 8-bit, and 1 MHz or slower. Chip-select
stays low for all five bytes.

| Byte | Meaning |
|---:|---|
| 0 | 0xA5 synchronization byte |
| 1 | Sequence counter |
| 2 | sample[11:8] in the low nibble |
| 3 | sample[7:0] |
| 4 | XOR of bytes 0 through 3 |

The FPGA ignores a packet with an invalid checksum and searches for the next
0xA5 synchronization byte. The sequence counter is available internally for
debugging; endpoint detection uses every valid sample.

The default hardware parameters are a 16-sample moving average, a 160-count
hysteresis band, and four consecutive low decisions. DIP switches select the
high threshold as switch_value multiplied by 16. DIP value zero selects the
default threshold of 1600 ADC counts.
