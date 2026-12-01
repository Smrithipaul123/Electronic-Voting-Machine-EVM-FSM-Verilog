# Electronic Voting Machine (EVM) FSM — Verilog

RTL design and self-checking testbench for a **6-candidate Electronic Voting Machine (EVM)** implemented as a Finite State Machine (FSM) in Verilog and simulated in Xilinx Vivado.

## Key Features
- **Gray-Coded FSM States:** `IDLE` (`000`), `VOTING` (`001`), `PROCESSING` (`011`), `RESULTS` (`010`), and `LOCKOUT` (`110`) to minimize switching glitches.
- **Admin Interlock & Lockout Security:** Unauthorized vote button presses before `admin_activate` transition the system to `LOCKOUT` until hardware reset (`rst_n`).
- **Rising-Edge Detection & Anti-Double-Vote:** Captures rising edges on `vote_btn[5:0]` and enforces a strict priority chain so only one candidate vote is counted per clock cycle.
- **Hardware Winner & Tie Detection:** Computes the highest vote count across all 6 candidates (`count_c1`–`count_c6`) and flags ties (`winner = 0`) in the `RESULTS` state.
- **Self-Checking Testbench:** Automated verification covering reset, lockout recovery, normal voting, simultaneous double-press prevention, tie detection, and session reset.

## Files Included
- `evm_fsm.v` — Top-level synthesizable FSM RTL module
- `evm_fsm_tb.v` — Self-checking Verilog testbench

## Simulation Waveform
*(Paste or drag-and-drop your Vivado waveform screenshot right here)*
<img width="1247" height="581" alt="Screenshot 2026-08-30 195332" src="https://github.com/user-attachments/assets/34dec726-4b17-4026-a3c6-ece25c09d6e0" />

## Schematic
<img width="1257" height="550" alt="Screenshot 2026-08-30 194840" src="https://github.com/user-attachments/assets/40c1d4b8-8450-4ec6-913e-302472eb79e7" />
