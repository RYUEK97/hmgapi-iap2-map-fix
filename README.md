# HMG-API iAP2 Map Fix (V040.261103)

> **시험판 0.1.3입니다.** 카플레이 계기판 길안내(0.1.3에서 추가)는 쏘렌토(MQ4)에서 작동을 확인했습니다. 무선 카플레이 연결은 0.1.1·0.1.2로 V040.261103의 아반떼 N(CN7N, 0.1.1), 2020년식 K5(DL3, 0.1.2), 그랜저 하이브리드(IGPE21HEV), 2021년식 G70, 쏘렌토(MQ4)에서 작동을 확인했습니다. 다른 차종은 아직 확인하지 않았습니다. 비공식 커뮤니티 패키지이며, 사용에 따른 책임은 사용자에게 있습니다.

국내 현대·기아·제네시스 Gen5W 내비를 **V040.261103**으로 업데이트한 뒤, HMG-API 1.1.0과 Korea Projection 1.8.2에서 **아이폰에 무선 카플레이 연결 제안이 뜨지 않는 문제**를 고치려는 NEMESIS 패키지입니다.

HMG-API나 Korea Projection의 공식 패키지가 아닙니다. 문제가 생겨도 두 프로젝트에 문의하지 말고 이 저장소의 Issues를 이용해 주세요.

## 원인

HMG-API 1.1.0은 iAP2 앱(`com.tcc.iap2server`)의 함수를 이름으로 찾습니다. 261103에서는 이 앱의 이름이 난독화되어 iAP2 항목 10개를 찾지 못합니다. Korea Projection의 무선 모드는 연결에 필요한 함수가 없으면 연결을 요청하지 않고 아래 기록을 남깁니다.

```
bridge: iap2.service.set_device_serial isn't mapped on this car, Bluetooth iAP2 session not requested
```

관련 이슈: [Open-HMG/HMG-API #518](https://github.com/Open-HMG/HMG-API/issues/518)

## 하는 일

HMG-API의 차량 맵을 이 차에서 한 번 다시 만들어 함수 3개를 추가합니다.

| 항목 | 찾는 방법 |
|---|---|
| `iap2.service.set_device_serial` | 함수 안의 문자열 |
| `iap2.service.receive_connect` | 코드 서명 |
| `iap2.service.receive_disconnect` | 코드 서명 |

0.1.3부터는 **카플레이 계기판·HUD 길안내**에 필요한 항목 3개(`iap2.init_info`, `check_supports_features`, `route_guidance`)도 넣습니다. 길안내 스위치는 이름을 `u`로 지정하고, HMG-API가 찾은 나머지 이름(`c`, `j`, `f`, `B`, `C`)이 확인된 앱과 모두 같을 때만 씁니다. 하나라도 다르면 이 차의 iAP2 앱 코드를 읽어(`probe/RgProbe.java`, 읽기 전용) 속성 `persist.sys.iap2.route`와 로그 문구 `iAP2UsedRouteGuidance[`가 같은 필드를 가리킬 때 그 이름을 씁니다. 그래도 확실하지 않으면 연결 함수 3개만 넣고 결과 팝업에 알려 줍니다. K5 `DL3.KOR.0000.V040.001.261103`의 실제 앱 파일로 시험했고, 쏘렌토(MQ4) 실차에서 길안내 작동을 확인했습니다.

- 연결 함수를 하나라도 정확히 찾지 못하거나 HMG-API의 `verify-map`에 실패하면 원래 맵으로 되돌립니다.
- 바뀌는 파일은 `/data/hmgapi/state/`의 `local-map.json`과 `map-check.json`입니다. `/system`은 건드리지 않습니다.
- HMG-API의 정의 파일(`maps/catalogue/iap2.json`)은 맵을 만드는 동안만 바꾸고 되돌립니다.

## 조건

- 국내 내비 V040.261103
- HMG-API 1.1.0 (2.0에서는 설치를 거부합니다)
- Korea Projection 1.8.2로 설정을 마친 차 (이 차에서 만든 HMG-API 맵이 필요합니다)

## 작동을 확인한 차

| 차종 | 내비 버전 | 패키지 버전 |
|---|---|---|
| 아반떼 N (CN7N) | `CN7N.KOR.0000.V040.001.261103` | 0.1.1 |
| 그랜저 하이브리드 (IGPE21HEV) | `IGPE21HEV.KOR.S5W_M.V040.001.261103` | 확인 중 |

정확한 내비 버전까지 확인된 차만 적었습니다. 결과는 Issues로 알려 주세요.

## 설치

1. `HMG-API-iAP2-Map-Fix-<버전>-USB.zip`을 FAT32 USB 맨 위에 풉니다. `packages` 안의 zip은 풀지 않습니다.
2. 정차 상태에서 USB를 꽂고 NEMESIS Manager에서 설치합니다.
3. 2~5분(이름이 다른 차는 최대 10분쯤) 기다리면 결과 팝업이 뜹니다. 그동안 시동을 끄지 마세요. 팝업을 놓쳤으면 이 패키지의 **Launch**로 다시 볼 수 있습니다.
4. "3/3개 등록 완료"가 나오면 OK를 누르고 재부팅합니다. 그다음 아이폰과 내비의 블루투스 등록을 서로 지운 뒤 다시 연결합니다.

되돌리려면 NEMESIS Manager에서 패키지를 삭제하고 재부팅합니다.

## 확인

Korea Projection 제보 파일의 `3-log.txt`에 `Bluetooth iAP2 session requested, component …`가 있으면 수정이 적용된 것입니다.

패키지 기록은 `/data/nemesis/backup/local.hmgapi.iap2.v040/`의 `fix.log`, `map-car.txt`, `verify-map.txt`입니다.

## 한계

- 연결 요청이 나간 뒤 261103에서 다른 문제가 나올 수 있습니다.
- 계기판·HUD 길안내는 스위치를 확실히 알 수 있는 차에만 추가합니다.
- HMG-API 공식 무선 모드(2.2.0)는 이 패치만으로 켜지지 않습니다.

## 빌드와 시험

```
./build.sh
HMGAPI_DIR=<HMG-API v1.1.0 폴더> bash test/run.sh
```

시험은 HMG-API 1.1.0의 실제 엔진과 시험용 dex로 모의 환경에서 돌립니다. Java(JDK)와 Python 3이 필요합니다. 순정 앱 파일은 저장소에 넣지 않습니다. 가지고 있으면 `REAL_ODEX=<Iap2ServerApp.odex>`로 함께 시험할 수 있습니다.

## 라이선스

AGPL-3.0. 출처는 [NOTICE.md](NOTICE.md)에 있습니다.
