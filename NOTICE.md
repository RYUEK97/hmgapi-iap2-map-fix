# 출처와 라이선스

이 저장소는 AGPL-3.0입니다(`LICENSE`).

- `package/files/iap2.stock.json`: [Open-HMG/HMG-API](https://github.com/Open-HMG/HMG-API) v1.1.0의 `core/hookpoints/iap2.json` 그대로 (AGPL-3.0).
- `package/files/iap2.patched.json`: 위 파일에서 연결 함수 3개를 찾는 방법만 바꾼 것. 바꾼 방식은 HMG-API `release/2.0`의 정의를 따릅니다.
- `package/files/iap2.tbt.json`: 위 파일에 길안내 항목 3개를 더한 것. 항목을 찾는 방법은 HMG-API `release/2.0`의 정의를 따르고, 필드 이름은 이 저장소에서 확인했습니다.
- `package/files/iap2.dexsig`: 확인한 iAP2 앱의 SHA-1 값 20바이트(비교용).
- `package/files/iap2.ref.json`: 코드 서명 2개는 HMG-API `release/2.0`의 맵에서 가져왔습니다.

제조사의 코드나 파일은 들어 있지 않습니다.
