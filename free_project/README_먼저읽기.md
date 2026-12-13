> 2026-12-13 최종 업로드: 아래는 12월 12일 자료 묶음 안내입니다. 최종 발표는 ../presentation/B조_프로젝트_최종시연_발표자료.pptx, 실제 피드백 값은 Rf=100kΩ, Cf=1nF입니다. 과거 문서와 그림의 100pF 표기는 최종 실장값이 아닙니다. 최종 회로 그림은 04_evidence/sensor_circuit_final.png입니다.

﻿# 발표 자료 공유 묶음 — 2026-12-12

## 먼저 읽기
최신 사용 대상은 01_STM32와 02_FPGA/current_button_modes이다.
03_programming/FPGA_button_modes.bit가 버튼 선택형 다운로드 파일이다.
FPGA_baseline.bit는 비교/복구용 기존 버전이며 최신 버튼 기능이 없다.
원본 프로젝트는 수정하지 않고 복사했다. 이 ZIP에는 실제 발표 PPT는 없고 PPT 제작용 자료가 들어 있다.

## 폴더
00_presentation: 발표 구성안, 결과 해석, PPT에 삽입 가능한 SVG 그래프3개, 수치 JSON.
01_STM32: 실제 STM 프로젝트. VS Code에서 ece2_474.code-workspace 열기.
02_FPGA: 최신 버튼형과 기존 기본형 소스/제약/테스트벤치/프로젝트 생성 스크립트.
03_programming: 최신 STM ELF, 최신/기존 FPGA bit.
04_evidence: 원본 센서 CSV/로그/HTML, 회로도, 존재하는 사진 및 영상.
05_validation: 타이밍 보고서, 날짜별 검증 기록, 과거 가상입력 테스트 코드.
06_tools: 실시간 관찰 및 CSV 기록 도구. Python3 + pyserial 필요.

## 다른 PC에서 재현
STM: STM32Cube VS Code 확장 및 빌드 도구 설치 -> workspace 열기 -> Debug 빌드.
주의: .ioc는 런타임 ADC 설정과 완전히 동기화되지 않았다. CubeMX 재생성 전 C 소스를 확인한다.
FPGA: Vivado Tcl Console에서 원하는 버전의 create_project.tcl을 source한다.
최신 프로젝트 이름 etch_endpoint_modes, 대상 xc7s75fgga484-1, 기존 환경 Vivado2026.1.
생성된 vivado/etch_endpoint_modes.xpr을 열고 구현한다. build_bitstream.tcl은 기존 run을 초기화한다.
보드 종류가 다르면 bit와 핀 제약을 그대로 쓰지 않는다.
기존 사용자 PC 경로가 과거 로그/문서에 남을 수 있으므로 현재 묶음의 상대 폴더를 기준으로 찾는다.

## 최신 버튼 기능
SW1 전체 reset(두 기능 ON), SW2 모드 유지 재실험, SW3 평균ON/OFF, SW4 안정판정ON/OFF.
물리 LED1=검출, LED2=기준확보, LED3=평균ON, LED4=안정판정ON.
LED5~8은 판정값 상위4비트이며 막대그래프가 아니다.
버튼을 누른 번호가 활성 모드가 아니다. 초기 모두ON에서 SW3을 누르면 평균OFF가 된다.
DIP=18(물리4,7ON)이면 상한288, 안정판정ON 시 하한128.
고반사 기준 확보 후 낮은 값으로 내려갈 때 검출한다. 상승 경계 검출 코드는 아니다.

## 핵심 배선
STM PB3/CN9 D3 -> FPGA PORT A BDIO00(SCK)
STM PA7/CN5 D11 -> BDIO01(MOSI)
STM PB6/CN5 D10 -> BDIO02(CS)
FPGA BDIO03(endpoint_out) -> STM PA1/CN8 A1
STM GND <-> FPGA GND <-> 센서/광원 GND
센서 회로 ADC 출력 -> STM PA0/CN8 A0
STM PB0/CN8 A3 -> 1kΩ -> LED 구동 트랜지스터 베이스
상세 광학 회로는 04_evidence/20261123_sensor_circuit.png 참고.

## 확인된 구현 성과
광학 측정 → STM 전송 → FPGA 판정 → STM·PC 기록의 전체 흐름을 구현했다.
버튼형 합성/구현 및 bit 생성 완료. WNS9.268ns, WHS0.121ns, setup/hold 위반0, DRC오류0.
4모드/버튼튐/길게누름/초기화/프로토콜 테스트 및 실제1162샘플 SPI재생 시뮬레이션을 통과했다.
최근 세 실측 기록 모두 FPGA endpoint의0→1 전환을 포함하며 ADC오류·포화·STM송신오류·순번누락은0건이다.
발표는00_presentation/발표구성_결과해석.md의 성과 중심 구성과 그래프를 사용한다.

## 측정 범위
반사 경계 모사 환경의 통합 기능 검증 결과이다. 모드 이름은 재계산으로 해석했으며 CSV에 직접 저장된 값은 아니다.
검출 시각은 STM의 약20ms 주기 관찰 및 PC수신 시각이다. 기록 시작 후 경과시간을 처리 지연이나 속도 순위로 해석하지 않는다.
과거 날짜별 검증 기록과 원본 데이터는 개발 근거로 보존했다.
SHA256SUMS.csv로 파일 무결성을 확인할 수 있다.
