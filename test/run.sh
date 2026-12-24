#!/bin/bash
# 실제 HMG-API 1.1.0 엔진(java)과 시험용 dex로 패키지 스크립트를 돌린다. verify-map은 엔진의 시험용 대역을 쓴다
X=$(cd "$(dirname "$0")/.." && pwd); H=$(cd "${HMGAPI_DIR:?HMG-API v1.1.0 폴더를 HMGAPI_DIR로 지정}" && pwd) || exit 1; T=$(mktemp -d); trap 'rm -rf $T' EXIT; unset JAVA_TOOL_OPTIONS _JAVA_OPTIONS
mkdir $T/cp $T/bin; (cd $H && sh tools/engine-classes.sh $T/cp 2>/dev/null)
for c in sh dd cat grep cmp chmod mv rm mkdir sleep sync ls; do ln -s $(type -P $c) $T/bin/$c; done; mkdir $T/bin2; ln -s /usr/bin/rm $T/bin2/rm; J=$(command -v java)
printf '#!/bin/sh\ncase $1 in ro.build.product) cat '$T'/product;; sys.boot_completed) echo 1;; esac\n' > $T/bin/getprop
printf '#!/bin/sh\necho "$*" >> '$T'/am\n[ "$1" = start ] && [ -f '$T'/nopopup ] && echo "Error: Activity class does not exist."\nexit 0\n' > $T/bin/am
cat > $T/bin/hmgapid <<S
#!/bin/sh
shift
[ -f $T/slow ] && [ "\$1" = map-car ] && { /bin/kill -9 \$PPID; exit 1; }
[ -f $T/slow3 ] && [ "\$1" = map-car ] && { if [ -f $T/once ]; then /bin/kill -9 \$PPID; exit 1; else : > $T/once; fi; }
[ -f $T/slow2 ] && [ "\$1" = verify-map ] && { /bin/kill -9 \$PPID; exit 1; }
[ "\$1" = verify-map ] && [ -f $T/vfail ] && export HMGAPI_TEST_MAPCHECK=fail:iap2.service.receive_connect || export HMGAPI_TEST_MAPCHECK=pass
HMGAPI_ROOT=$T/r HMGAPI_HOST=1 exec $J -cp $T/cp hmgapi.engine.Engine "\$@"
S
mkdir $T/rp; javac --release 8 -Xlint:-options -d $T/rp $X/probe/RgProbe.java 2>/dev/null
printf '#!/bin/sh\n[ -f "$CLASSPATH" ] || exit 1\nunset CLASSPATH; shift; exec '$J' -cp '$T'/rp "$@"\n' > $T/bin/app_process
chmod +x $T/bin/*; ok=0; bad=0
t() { if [ "$2" = "$3" ]; then ok=$((ok+1)); echo "ok   $1"; else bad=$((bad+1)); echo "FAIL $1: [$2] / [$3]"; fi; }
has() { case "$3" in *"$2"*) t "$1" y y;; *) t "$1" "$2" "$3";; esac; }
r() { (cd $A && env -i PATH=$T/bin:$T/bin2 ROOT=$T/r APP_PROCESS=app_process IAP2FIX_DIR=$A sh "$@" 2>&1); }
eng() { $T/bin/hmgapid engine "$@"; }
D=$T/r/data/hmgapi; A=$T/r/data/nemesis/apps/local.hmgapi.iap2.v040; BK=$T/r/data/nemesis/backup/local.hmgapi.iap2.v040
setup() { # setup <dex variant> <real|test sig>
  rm -rf $T/r $T/vfail $T/slow $T/slow2 $T/slow3 $T/once $T/am $T/nopopup; mkdir -p $D/state $T/r/system/app $T/r/system/framework $T/r/data/nemesis/apps
  echo DL3.KOR.0000.V040.001.261103 > $T/product; printf 'ro.build.product=DL3.KOR.0000.V040.001.261103\nro.board.platform=tcc897x\n' > $T/r/props.txt
  (cd $H && python3 tools/maplib.py expand $D/maps >/dev/null); mkdir $D/maps/catalogue; cp $H/core/hookpoints/*.json $D/maps/catalogue/
  python3 -c 'import glob,json; [print(p["id"]) for f in sorted(glob.glob("'$H'/core/hookpoints/*.json")) for p in json.load(open(f))["points"]]' > $D/maps/points.txt
  printf 'version 1.1.0\nbuild 03e6f25 2026-11-28\n' > $D/installed.txt
  python3 $X/test/mkdex.py $1 $T/r/system/app/Iap2ServerApp.odex
  cp -r $X/package $A
  if [ $2 = test ]; then set -- $(python3 $X/test/mkdex.py sigs); python3 - $A/files/iap2.ref.json $1 $2 <<'P'
import sys; p=sys.argv[1]; s=open(p).read().replace('952871bb0d50b32c',sys.argv[2]).replace('cf5064196f995665',sys.argv[3]); open(p,'w').write(s)
P
  fi
  eng map-car --write > $T/first; eng verify-map >/dev/null; cp $D/state/local-map.json $T/lm0; cp $D/state/map-check.json $T/mc0; (cd $D/maps && find . -type f | sort | xargs md5sum) > $T/maps0; }
maps_same() { (cd $D/maps && find . -type f | sort | xargs md5sum) | cmp -s - $T/maps0 && [ ! -e $D/maps/zz-iap2fix ] && echo y; }
pts() { python3 -c 'import json;d=json.load(open("'$D'/state/local-map.json"));print(*[d["points"].get("iap2.service."+k,{}).get("method","-") for k in("set_device_serial","receive_connect","receive_disconnect")])'; }

echo "--- 정상"; setup good test
t "수정 전: 1.1.0은 난독화된 이름을 못 찾음(로그와 같은 이유)" "0 methods match in com.tcc.iap2server.Iap2Service" "$(python3 -c 'import json;print(json.load(open("'$T/lm0'"))["missing"]["iap2.service.set_device_serial"])')"
t "수정 전 상태" "- - -" "$(pts)"
r scripts/postinstall.sh >/dev/null; t "설치 스크립트 성공" 0 $?; has "작업 중 안내" "대기" "$(r bin/fix.sh status)"
r bin/service.sh; t "수정 후: 세 함수를 이름이 아닌 문자열·서명으로 찾음" "f B C" "$(pts)"
has "상태: 등록 완료" "3/3개 등록 완료" "$(r bin/fix.sh status)"; t "maps/는 원래대로" y "$(maps_same)"
t "다른 항목은 그대로, 3개만 늘어남" "True 3" "$(python3 -c 'import json;a=json.load(open("'$T/lm0'"));b=json.load(open("'$D'/state/local-map.json"));print(all(b["points"].get(k)==v for k,v in a["points"].items()) and a["files"]==b["files"], len(b["points"])-len(a["points"]))')"
has "엔진: 훅 켜짐" "hooks on" "$(eng map)"; cp $D/state/local-map.json $T/lm1
t "팝업 한 번, 토스트 없음" "1 0" "$(grep -c '^start -n com.nemesis.manager/.DialogActivity --es nemesis_mode invalid --es nemesis_message iAP2 3/3개 등록 완료' $T/am) $(grep -c '^broadcast' $T/am)"
r bin/service.sh; t "다음 부팅: 알림 없음" 1 "$(grep -c . $T/am)"; t "다음 부팅: 아무 일 없음" y "$(cmp -s $D/state/local-map.json $T/lm1 && echo y)"
r scripts/preuninstall.sh >/dev/null; t "삭제: 원래 맵과 확인 기록으로" yy "$(cmp -s $D/state/local-map.json $T/lm0 && echo -n y; cmp -s $D/state/map-check.json $T/mc0 && echo y)"
r scripts/postinstall.sh >/dev/null; r bin/service.sh; eng map-car --write >/dev/null; has "맵이 다시 만들어지면 알림" "다시 설치" "$(r bin/fix.sh status)"
cp $D/state/local-map.json $T/lm2; r scripts/preuninstall.sh >/dev/null; t "그 뒤 삭제: 새 맵은 건드리지 않음" y "$(cmp -s $D/state/local-map.json $T/lm2 && echo y)"
tb() { python3 -c 'import json;d=json.load(open("'$D'/state/local-map.json"))["points"];print(d.get("iap2.init_info",{}).get("class","-").split(".")[-1],*[d.get("iap2.init_info."+k,{}).get(m,"-") for k,m in(("check_supports_features","method"),("route_guidance","field"))])'; }
has "근거가 없는 앱: 길안내 제외를 알림" "길안내는 넣지 않았" "$(grep -h 등록 $T/am | head -1)"
echo "--- 이름이 모두 같은 앱: u를 그대로"; setup tbt test
r scripts/postinstall.sh >/dev/null; r bin/service.sh; t "연결 3개" "f B C" "$(pts)"; t "길안내 3개" "c j u" "$(tb)"; has "알림" "길안내도 등록" "$(cat $T/am)"; has "대조로 끝남" "모두 같아 u를 씀" "$(cat $BK/fix.log)"; t "탐색 도구는 쓰지 않음" 0 "$(grep -c "길안내 찾기" $BK/fix.log)"; t "maps/ 원래대로" y "$(maps_same)"
t "6개만 늘어남" 6 "$(python3 -c 'import json;a=json.load(open("'$T/lm0'"));b=json.load(open("'$D'/state/local-map.json"));print(len(b["points"])-len(a["points"]))')"; t "임시 파일 없음" "" "$(ls $BK | grep -E 'prev')"
r scripts/preuninstall.sh >/dev/null; t "삭제: 원래 맵" yy "$(cmp -s $D/state/local-map.json $T/lm0 && echo -n y; cmp -s $D/state/map-check.json $T/mc0 && echo y)"
echo "--- u는 있지만 다른 기능인 앱"; setup tbt3 test; r scripts/postinstall.sh >/dev/null; r bin/service.sh; t "u가 아니라 찾은 이름으로" "c k q" "$(tb)"; t "연결 3개" "f B C" "$(pts)"; t "maps/ 원래대로" y "$(maps_same)"
r scripts/preuninstall.sh >/dev/null; t "삭제: 원래 맵" yy "$(cmp -s $D/state/local-map.json $T/lm0 && echo -n y; cmp -s $D/state/map-check.json $T/mc0 && echo y)"
echo "--- 그 앱에서 u로 만든 직후 전원 꺼짐"; setup tbt3 test; r scripts/postinstall.sh >/dev/null; touch $T/slow3; r bin/fix.sh apply >/dev/null; t "잘못된 u가 든 채 멈춤" "c k u" "$(tb)"; rm $T/slow3; r bin/service.sh; t "다음 부팅에 대조부터 다시" "c k q" "$(tb)"; t "maps/ 원래대로" y "$(maps_same)"
echo "--- 이름이 다르고 u가 없는 앱"; setup tbt2 test; r scripts/postinstall.sh >/dev/null; r bin/service.sh; t "그 차의 이름으로" "c k aZ" "$(tb)"
echo "--- 두 근거가 다른 필드를 가리킴"; setup tbtbad test; r scripts/postinstall.sh >/dev/null; r bin/service.sh; t "연결 3개" "f B C" "$(pts)"; t "길안내는 넣지 않음" "- - -" "$(tb)"
echo "--- 0.1.2로 만든 맵에 길안내만 더하기"; cp $D/state/local-map.json $T/lm12; python3 $X/test/mkdex.py tbt $T/r/system/app/Iap2ServerApp.odex;
 r scripts/postinstall.sh >/dev/null; touch $T/vfail; r bin/service.sh
t "실패하면 0.1.2 맵으로(연결은 유지)" y "$(cmp -s $D/state/local-map.json $T/lm12 && echo y)"; rm $T/vfail; r scripts/postinstall.sh >/dev/null; r bin/service.sh; t "성공" "c j u" "$(tb)"
r scripts/preuninstall.sh >/dev/null; t "삭제하면 맨 처음 맵" yy "$(cmp -s $D/state/local-map.json $T/lm0 && echo -n y; cmp -s $D/state/map-check.json $T/mc0 && echo y)"
if [ -n "$REAL_ODEX" ]; then echo "--- 실제 앱 파일(저장소에 없음)"; setup good real; cp "$REAL_ODEX" $T/r/system/app/Iap2ServerApp.odex; eng map-car --write >/dev/null; r scripts/postinstall.sh >/dev/null; r bin/service.sh; t "연결 3개" "f B C" "$(pts)"; t "길안내 3개" "c j u" "$(tb)"; has "알림" "길안내도 등록" "$(cat $T/am)"; has "대조로 끝남" "모두 같아 u를 씀" "$(cat $BK/fix.log)"; fi
for c in "nosig test 코드가_다른_빌드 2/3개만" "twin test 같은_코드가_둘 2/3개만" "good real 실제_서명은_시험용_코드와_안_맞음 1/3개만"; do set -- $c; echo "--- 거부: $3"; setup $1 $2; r scripts/postinstall.sh >/dev/null; r bin/service.sh
  has "실패로 끝남, 찾은 개수" "$4" "$(r bin/fix.sh status)"; has "실패도 팝업" "$4" "$(cat $T/am)"; t "맵·정의 원래대로" yyy "$(cmp -s $D/state/local-map.json $T/lm0 && echo -n y; cmp -s $D/state/map-check.json $T/mc0 && echo -n y; maps_same)"; done
echo "--- verify 실패"; setup good test; r scripts/postinstall.sh >/dev/null; touch $T/vfail; r bin/service.sh; has "실패 안내" "맵 확인 실패" "$(r bin/fix.sh status)"; t "원래대로" yyy "$(cmp -s $D/state/local-map.json $T/lm0 && echo -n y; cmp -s $D/state/map-check.json $T/mc0 && echo -n y; maps_same)"
echo "--- 도중 전원 꺼짐"; setup good test; r scripts/postinstall.sh >/dev/null; touch $T/slow; r bin/fix.sh apply >/dev/null; t "정의 파일이 바뀐 채 멈춤" "" "$(maps_same)"; rm $T/slow; r bin/service.sh; t "다음 부팅에 이어서 성공" "f B C" "$(pts)"; t "maps/ 원래대로" y "$(maps_same)"
r scripts/preuninstall.sh >/dev/null; t "백업은 수정 전 것" y "$(cmp -s $D/state/local-map.json $T/lm0 && echo y)"
echo "--- 맵은 썼고 확인 전에 꺼짐"; setup good test; r scripts/postinstall.sh >/dev/null; touch $T/slow2 $T/vfail; r bin/fix.sh apply >/dev/null; rm $T/slow2; r bin/service.sh >/dev/null; has "다음 부팅에 확인을 건너뛰지 않음" "맵 확인 실패" "$(r bin/fix.sh status)"; t "원래대로" yy "$(cmp -s $D/state/local-map.json $T/lm0 && echo -n y; maps_same)"
echo "--- 팝업을 못 여는 NEMESIS"; setup good test; r scripts/postinstall.sh >/dev/null; touch $T/nopopup; r bin/service.sh >/dev/null; has "토스트로 대신" "TOAST_MESSAGE iAP2 3/3개 등록 완료" "$(grep ^broadcast $T/am)"
echo "--- 세 번 중단"; setup good test; r scripts/postinstall.sh >/dev/null; echo 3 > $BK/tries; r bin/service.sh; has "멈춤" "세 번" "$(r bin/fix.sh status)"; t "대기 표시 지움" n "$([ -f $BK/pending ] && echo y || echo n)"
echo "--- 설치 거부"; setup good test
echo DL3.KOR.0000.V039.001.260902 > $T/product; r scripts/postinstall.sh >/dev/null; t "260902 차" 1 $?; echo DL3.KOR.0000.V040.001.261103 > $T/product
echo 'version 2.0.0' > $D/installed.txt; r scripts/postinstall.sh >/dev/null; t "HMG-API 2.0" 1 $?; echo 'version 1.1.0' > $D/installed.txt
echo ' ' >> $D/maps/catalogue/iap2.json; r scripts/postinstall.sh >/dev/null; t "정의 파일이 다름" 1 $?
rm $D/state/local-map.json; r scripts/postinstall.sh >/dev/null; t "맵 없음" 1 $?; t "거부 때 남긴 것 없음" n "$([ -d $BK ] && echo y || echo n)"
echo "== ok $ok, FAIL $bad"
[ $bad = 0 ]
