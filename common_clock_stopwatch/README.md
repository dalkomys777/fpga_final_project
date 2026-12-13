# FPGA 디지털 시계 + 스톱워치

대상 장비는 HBE-Combo II-DLD S75 (`xc7s75fgga484-1`)입니다. STM32 없이 FPGA만으로 동작합니다.

## 화면과 버튼

- SW1 (`K4`): 날짜 → 시각 → 스톱워치 화면 전환
- SW2 (`N8`): 스톱워치 시작/정지
- SW3 (`N4`): 스톱워치 00:00.00 초기화
- 날짜: `YYYY.MM.DD`
- 시각: 왼쪽 첫 숫자가 요일(1=월요일 … 7=일요일), 이어서 `HH.MM.SS`
- 스톱워치: `MM.SS.CC` (`CC`는 1/100초)

초기값은 2026-11-09 월요일 00:00:00입니다. FPGA 재프로그램 시 이 값부터 다시 시작합니다.

## Vivado 프로젝트 만들기

1. Vivado를 열고 **Tools → Run Tcl Script**를 누릅니다.
2. 이 폴더의 `create_project.tcl`을 선택합니다.
3. 생성된 `vivado/clock_stopwatch.xpr`에서 **Run Synthesis → Run Implementation → Generate Bitstream**을 실행합니다.
4. **Open Hardware Manager → Open Target → Auto Connect → Program Device**를 실행합니다.

## 핀 근거

7세그먼트와 클록은 기존에 비트스트림 생성 및 장비 구현이 완료된 `fpga_lab2/circuits/08_segment_scan` 및 `fpga_lab3/circuits/05_mmss_clock`의 XDC를 재사용했습니다. 버튼 K4/N8/N4는 제공된 교재 핀 표의 SW1/SW2/SW3 배치입니다.
