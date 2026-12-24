HMG-API iAP2 Map Fix 0.1.3 (시험판)

대상: 국내 내비 V040.261103 + HMG-API 1.1.0 + Korea Projection 1.8.2
      (Korea Projection 설정을 마쳐 이 차의 맵이 이미 있어야 합니다)

설치
1. 이 압축을 FAT32 USB 맨 위에 풉니다. packages 안의 zip은 풀지 않습니다.
2. 정차 상태에서 USB를 꽂고 NEMESIS Manager에서 설치합니다.
3. 2~5분(이름이 다른 차는 최대 10분쯤) 기다리면 결과 팝업이 뜹니다. 그동안 시동을 끄지 마세요.
4. "3/3개 등록 완료"가 나오면(길안내 등록 여부도 함께 나옵니다) OK를 누르고 재부팅합니다. 실패하면 원래 맵으로 자동 복원됩니다.
   팝업을 놓쳤으면 이 패키지의 Launch를 눌러 다시 볼 수 있습니다.

확인
- 아이폰과 내비의 기존 블루투스 등록을 서로 지우고 다시 연결합니다.
- Korea Projection 제보 파일 3-log.txt에서 아래 줄을 찾습니다.
    수정이 적용됨: bridge: Bluetooth iAP2 session requested, component ...
    아직 안 됨   : ... isn't mapped on this car, Bluetooth iAP2 session not requested

되돌리기: NEMESIS Manager에서 이 패키지를 삭제하고 재부팅합니다.

바꾸는 것: /data/hmgapi/state/local-map.json, map-check.json. /system은 건드리지 않습니다.
기록: /data/nemesis/backup/local.hmgapi.iap2.v040/ (fix.log, map-car.txt, verify-map.txt)
