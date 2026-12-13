# 실제 광센서 펌웨어 — 2026-11-23

센서 없는 시나리오는 사용자가 성공 확인. 영상 검토는 대기 상태.
실제 센서 펌웨어는 구현/빌드 완료이며 보드 다운로드 및 센서 측정은 아직 미검증.

## 현재 적용

- STM 프로젝트: C:/Users/young/Documents/ece2_474
- Core/Src/ece2_474_routine.c = 이 저장소 stm32/sensor_live.c
- 백업: C:/Users/young/Documents/ece2_474/backup_sensor_20261123_115540
- ST 공식 HAL v1.2.7 ADC/ADC_EX와 LL ADC 헤더를 추가. HAL_ADC_MODULE_ENABLED 활성화.
- 최상위 CMakeLists.txt에서 ADC 소스 추가. CubeMX 생성 main.c는 그대로.
- PA0를 초기화 함수에서 EXTI 입력에서 analog/no-pull로 전환. ADC1_IN1, 12bit,
  동기 AHB/4(현재 25MHz), sampling 247.5 cycles, 단일 변환 및 calibration.
- PB0 active-high LED 구동 회로 제어. 20ms마다 OFF 2ms 대기 후 ADC,
  ON 2ms 대기 후 ADC, 다시 OFF. 차이=max(ON-OFF,0).
- SPI 기존 A5/sequence/high/low/XOR 패킷 유지. FPGA bit 변경 불필요.
- ADC 실패나 값>=4090이면 SPI 전송 생략. 기존 FPGA에는 통신 중단 표시가 없어
  마지막 결과가 유지됨. CSV 상태를 함께 확인해야 한다.
- 배선 단선/센서 부재를 소프트웨어만으로 검출하지는 못한다.
- USART2=115200 8N1. SENSOR_LOG_V1 헤더, 전용 센서 기록 도구 사용.
- .ioc는 이전 설정이므로 CubeMX 재생성 시 HAL ADC 활성화와 빌드를 다시 확인.

## 실행

1. MCP6002 출력이 GND~3.3V 내인지 계측 후 CN8 A0(PA0)에 연결.
2. LED 트랜지스터 제어 입력은 CN8 A3(PB0), active-high 회로. 실제 부품 핀은 별도 확인.
3. 기존 SPI와 공통 GND 유지. FPGA 50MHz.
4. VS Code 정지 → F5 다운로드 → main에서 Continue.
5. tools/Start_Sensor_Recording.cmd 실행, 현재 STM COM 포트 선택.
6. READY 후 STM RESET, FPGA SW1. 반사면 고정→반사 감소→복구를 각 수 초씩 시험.
7. 55초 CSV/HTML/raw는 evidence/sensor에 저장.

CSV: record,elapsed_ms,ambient,illuminated,difference,adc_ok,spi_status,clipped,adc_errors,spi_errors.
adc_ok=1, clipped=0, spi_status=0가 유효한 송신. 255는 전송 생략.
ambient/illuminated는 ADC raw count, 전압 환산값 아님. FPGA 감지 시각은 기록하지 않음.
차이가 0이면 raw ON/OFF 값, LED 동작/극성을 먼저 확인.
BRIGHT_RAISES_ADC=0은 회로가 빛에 따라 출력이 감소하는 것으로 실측 확인된 경우에만 변경.

## 임계값

DIP=0이면 기존 1600 기준/1440 하강 판정. 실제 차이가 1600 미만이면 baseline이
생기지 않는다. 이는 반드시 통신 불량을 뜻하지 않음. 밝음/어두움의 실제 차이값으로
threshold=DIP 정수*16, low=threshold-160을 선택한다. 차이가 작아 hysteresis 160이
부적합하면 회로 이득 또는 FPGA 파라미터를 조정해야 한다. 미측정 상태에서 확정하지 않는다.

## 검증

실제 STM 전체 빌드 성공(FLASH 37128B, RAM 2784B). 배포 소스와 저장소 사본 SHA256 일치.
기록 스크립트는 정상/ADC오류 fixture CSV의 HTML 생성 확인.
전기 연결, ADC 정확도, 2ms 광회로 정착시간, 실제 감지 임계값은 현장 측정 필요.
