# 기존 구현 및 연결 장치 읽기 검증 (2026-11-30)

Vivado 2026.1로 기존 etch_endpoint_top_routed.dcp를 열어 확인했다.
threshold_switch[0..7] 모두 각각 U4/V4/W1/W4/T1/U2/W3/Y1 입력으로 존재하며,
각 입력의 조합 경로가 u_detector/baseline_seen_reg, low_count_reg, endpoint_latched_reg까지 연결된다.
따라서 기존 구현 결과에는 DIP 임계값 판정 회로가 포함되어 있다.
기존 비트 생성 로그는 성공이며, 원본 bit와 전달용 programming/bit의 SHA256은 동일하다:
433A01E5F07D9688EBFCE6CBB5310E10FCC57685389A1978A2C51D36F43A0D93

실제 JTAG 장치 xc7s75_0 (target 2224e500e76f81)에 읽기 연결 성공.
INIT_COMPLETE=1, DONE=1. PROGRAM.FILE은 새 세션에서 비어 있고,
USERCODE=ffffffff, USR_ACCESS=00000000이므로 현재 올라간 설계의 파일 정체를 고유하게 식별할 수 없다.
DONE은 구성이 완료됐음을 뜻하며 원하는 bit와 동일하다는 증거가 아니다.
재프로그램/리셋/RTL 변경은 하지 않았다. 보드의 DIP 실제 반응은 이 검사에서 확인하지 않았다.
상세 연결 경로 및 로그: build/bit_audit/dip_connectivity.txt, vivado.log.
