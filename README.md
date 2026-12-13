# B조 최종 프로젝트

전자전기컴퓨터설계실험Ⅱ — 김영서 · 유민상

FPGA 공통과제인 디지털 시계·스톱워치와, STM32·FPGA를 연동한 광반사 신호 기반 식각 종료점 검출 모사 실험 자료입니다. 이전 LAB 제출처럼 코드, 제약, 시뮬레이션, 실측 증빙과 발표자료를 함께 정리했습니다.

## 자료 바로가기

- [최종 발표 PPT v4](presentation/B조_프로젝트_최종시연_발표자료.pptx) · [최종 발표 PDF](presentation/B조_프로젝트_최종시연_발표자료.pdf) · [기획 발표](presentation/B조_기획발표.pptx)
- [공통과제 소스·조작 방법](common_clock_stopwatch/README.md) · [시연 영상](common_clock_stopwatch/evidence/clock_stopwatch_demo.mp4)
- [자유과제 전체 안내](free_project/README_먼저읽기.md)
- [STM32 전체 프로젝트](free_project/01_STM32) · [최신 FPGA 버튼 선택형](free_project/02_FPGA/current_button_modes)
- [다운로드 파일](free_project/03_programming) · [사진·영상·원본 측정 기록](free_project/04_evidence)
- [검증 자료](free_project/05_validation) · [PC 측정 도구](free_project/06_tools)
- [이번 업로드의 재검증 결과](UPLOAD_VALIDATION.md) · [파일 해시 목록](SHA256SUMS.csv)

## 최종 구성

공통과제는 HBE-Combo II-DLD S75 FPGA에서 날짜·요일·시각과 스톱워치를 표시합니다. SW1은 표시 모드, SW2는 스톱워치 시작/정지, SW3은 초기화입니다.

자유과제는 LED → 시료 반사광 → BPW34·MCP6002 수광 회로 → STM32 ADC·ON/OFF 차분 → SPI → FPGA 판정 → STM32·PC 기록 순서로 동작합니다. STM32는 NUCLEO-G474RE, FPGA는 xc7s75fgga484-1, 기준 클록은 50MHz입니다.

**실제 수광 피드백 소자값은 Rf=100kΩ, Cf=1nF입니다.** 기준전압은 약 0.1V, 피드백 RC의 시정수는 100µs, 차단주파수는 약 1.6kHz입니다. LED 전환 후 2ms 대기하고 측정하며, 데이터 주기는 약 20ms입니다. [최종 발표의 회로도](free_project/04_evidence/sensor_circuit_final.png)를 기준으로 합니다. 과거 기록의 100pF는 최종 실장값과 구분합니다.

최신 FPGA는 SW3으로 16샘플 이동평균, SW4로 히스테리시스·4회 연속 확인을 전환합니다. SW1은 두 기능 ON으로 초기화, SW2는 현재 모드를 유지하며 재시작합니다. LED1은 검출, LED2는 기준 확보, LED3·4는 기능 상태입니다. 실험 임계값은 상한 288, 하한 128입니다. baseline 폴더와 FPGA_baseline.bit는 비교용 과거 버전입니다.

## 재현 방법

1. STM32: `free_project/01_STM32/ece2_474.code-workspace`를 STM32Cube VS Code 환경에서 열고 Debug 빌드합니다. `.ioc`와 런타임 ADC 설정이 완전히 동기화되지 않았으므로 CubeMX 재생성 전 C 소스를 확인하세요.
2. 자유과제 FPGA: Vivado에서 `free_project/02_FPGA/current_button_modes/create_project.tcl`을 실행한 뒤 `build_bitstream.tcl`로 구현합니다.
3. 공통과제 FPGA: 작업 디렉터리를 `common_clock_stopwatch`로 이동한 뒤 `create_project.tcl`을 실행합니다. 원본 스크립트는 현재 디렉터리를 기준으로 소스를 찾습니다.
4. 다운로드: 각 `programming` 폴더와 `free_project/03_programming`의 bit·ELF를 사용합니다. 핀 연결은 각 XDC와 자유과제 안내를 따릅니다.
5. 기록: `free_project/06_tools/requirements.txt`의 Python 의존성을 설치하고 해당 폴더 안내에 따라 CSV를 저장합니다.

## 결과와 해석 범위

| 조건 | 원본 CSV | 샘플 수 | 기록 시작 후 검출 관찰 |
|---|---|---:|---:|
| 이동평균 조건과 일치 | 20261207_171609_359724.csv | 388 | 2.369s |
| 안정 판정 조건과 일치 | 20261207_171525_285811.csv | 490 | 6.063s |
| 결합 조건과 일치 | 20261207_171635_030365.csv | 385 | 4.036s |

원본은 `free_project/04_evidence/sensor_live`에 있습니다. 총 1,263개 샘플에서 검출 전환을 확인했으며 해당 기록의 ADC 오류·포화·STM 송신 오류·순번 누락은 0건입니다. 최신 FPGA 타이밍 보고서는 Setup 여유 9.268ns, Hold 여유 0.121ns입니다.

이 실험은 실제 식각 공정이 아니라 반사 경계 모사 환경의 통합 동작 검증입니다. CSV에 모드 번호가 직접 저장되지 않아 모드는 재계산 결과와 대조해 해석했습니다. 기록 시작 후 검출 시각을 실제 응답 지연이나 방식별 속도 순위로 비교하지 않습니다. 방식별 1회 측정이며 성공률·오검출률·지연에 대한 반복 통계는 수행하지 않았습니다.

## 보존 기준

최종 v4 발표자료와 PDF를 포함했습니다. 사용자 요청에 따라 별도 대본 파일과 PPT 발표자 노트는 제외했습니다. 슬라이드 내용과 배치는 원본을 유지했습니다. 최종 보고서 문서는 제공된 자료에 없어 포함하지 않았습니다. 개발 중 원본 CSV와 검증 기록은 보존하되, 캐시·자동 생성 Vivado 프로젝트·디버그 파형·도구 설치 파일은 제외했습니다. STM32 드라이버의 원래 라이선스 문서는 해당 디렉터리에 보존했습니다.
