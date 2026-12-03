# Basys 3 four-bit counter

An FPGA design for ASM 1 of Professional Engineering Management. The counter cycles from 0 through 15. Four LEDs show the binary value, and the two rightmost seven-segment digits show its decimal value.

| File | Purpose |
| --- | --- |
| [`basys3_counter_7seg.v`](rtl/basys3_counter_7seg.v) | Counter, input conditioning and display multiplexing |
| [`tb_basys3_counter_7seg.v`](sim/tb_basys3_counter_7seg.v) | Self-checking testbench used for the expanded design |
| [`basys3_counter_7seg.xdc`](constraints/basys3_counter_7seg.xdc) | Basys 3 pin assignments and timing constraints |
| [`basys3_counter_7seg.bit`](bitstream/basys3_counter_7seg.bit) | Vivado programming file for the Basys 3 FPGA |
| [Icarus simulation log](verification/icarus-pass.log) | Archived behavioural simulation output |

## Controls

With `SW15` low, the RTL is configured to count once per second with a 100 MHz clock. With `SW15` high, the counter holds its value until a fresh low-to-high transition on `SW0`. Use `BTNC` to reset the count to zero.

## Reproduce the behavioural simulation in Vivado

1. Create an RTL project for `xc7a35tcpg236-1`. Add the RTL under **Design Sources** and the XDC under **Constraints**. Set the design top to `basys3_counter_7seg`.
2. Add `sim/tb_basys3_counter_7seg.v` under **Simulation Sources**. The filename matches the Vivado project. Set its file type to **SystemVerilog** and set the simulation top to the module `tb_basys3_counter_7seg_extended`. [AMD Vivado Logic Simulation guide](https://docs.amd.com/r/en-US/ug900-vivado-logic-simulation/Targeting-SystemVerilog-for-a-Specific-File)
3. Select **Run Simulation → Run Behavioral Simulation** and run until completion. The testbench shortens the automatic counting interval and switch filtering for simulation. A passing run ends with `PASS: all extended Basys 3 counter checks`.

The archived Icarus run in this repository ended at 71.499990 ms. The Vivado waveform and console in the ASM 1 report document the project's Vivado simulation.

## Program the Basys 3

1. Power on the board and connect it to the computer over USB-JTAG.
2. In Vivado **Hardware Manager**, select **Open Target → Auto Connect**. [AMD guide to hardware target connections](https://docs.amd.com/r/2025.1-English/ug908-vivado-programming-debugging/Opening-Hardware-Target-Connections)
3. Right-click the detected FPGA and select **Program Device**. Select [`basys3_counter_7seg.bit`](bitstream/basys3_counter_7seg.bit) as the programming file and click **Program**. [AMD guide to programming a hardware device](https://docs.amd.com/r/2025.1-English/ug908-vivado-programming-debugging/Programming-the-Hardware-Device)

The bitstream is the file supplied with the project. Its header records design `basys3_counter_7seg`, target `7a35tcpg236` and Vivado `2025.1.1`. Verify the counter modes, reset and display on the physical board after programming.
