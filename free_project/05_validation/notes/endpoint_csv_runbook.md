# FPGA 검출 결과 CSV 기록 (2026-12-07)

실제 STM 프로젝트 Core/Src/ece2_474_routine.c와 프로젝트 사본을 업데이트했다.
기존 실제 routine은 .pre_endpoint_csv_20261207.bak으로 백업했다.
FPGA RTL/bit는 변경하지 않았다.

## 배선 및 실행
전원을 끈 상태에서 FPGA PORT A BDIO03(endpoint_out, XDC G8)을 STM PA1 / CN8 A1에 연결한다.
기존 공통 GND와 SPI 배선은 유지한다. 커넥터 번호 방향을 확인하고 BDIO03을 기준으로 연결한다.
PA0/CN8 A0 센서 ADC와 혼동하지 않는다. 이 신호는 FPGA의 3.3V 논리 출력이다.
STM은 PA1을 풀다운 일반 입력으로 재설정하고 기존 EXTI1 인터럽트를 비활성화한다.

STM 실제 프로젝트를 VS Code에서 열고 새 펌웨어 다운로드(F5), main에서 정지하면 Continue한다.
빌드 결과: C:/Users/young/Documents/ece2_474/build/Debug/ece2_474.elf
기존 실시간 그래프 창을 닫고 tools/Start_Live_Sensor.cmd를 다시 실행한다.
포트 선택 후 연결·기록 시작. 상단 FPGA endpoint=0/1이 표시된다.
중지·저장으로 CSV를 닫는다. 저장 폴더 evidence/sensor_live.
CMD Start_Sensor_Recording.cmd도 새 CSV 형식을 지원한다.

## 추가 필드
- endpoint: PA1에서 관찰한 FPGA 검출 출력(0=낮음, 1=높음).
- endpoint_ms: STM 초기화 기준, endpoint를 읽은 시각(ms).
- elapsed_ms: 기존 측정 루프 시작 시각. endpoint_ms와 기준 시작 시각은 같으나 읽기 시점은 다르다.
- 기존 10필드 펌웨어도 수신 가능하며 endpoint/endpoint_ms는 빈칸(미지원)으로 저장한다. 0으로 간주하지 않는다.
- 펌웨어 시작 표식은 #SENSOR_LOG_V2이다.

20ms 주기 polling이며 정확한 FPGA 에지 시각을 캡처하는 방식이 아니다.
UART/오류 처리 지연이 있으면 간격이 더 길어질 수 있다.
endpoint는 SPI 전송 후 관찰하나 해당 행의 센서값이 검출을 일으켰다고 단정할 수 없다.
배선이 없으면 풀다운 때문에 0이므로 0만으로 연결 성공을 판단하지 않는다.

검증 순서: 기록 시작 -> 하얀 영역에서 FPGA SW1 눌렀다 떼기 -> 높은 기준 확보 -> 검정 영역으로 이동.
현재 하강 검출 코드에서 LED1 켜질 때 endpoint=1인지 확인한다.
다시 SW1을 눌렀다 떼면 endpoint=0이 관찰되는지 확인한다. STM 리셋은 기록 중 피한다.
실제 보드 연결/0→1 전환 기록은 사용자 실험으로 아직 확인해야 한다.

소프트웨어 검증: 실제 STM 컴파일/링크 성공(FLASH 37336 bytes, RAM 2784 bytes).
Python parser/CSV writer: 이전 형식, 새 0/1, 잘못된 입력 거부, 열 정렬 확인 PASS.
PowerShell 저장/HTML 처리: 테스트 CSV로 실행 성공.
