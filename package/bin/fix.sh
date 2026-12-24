#!/system/bin/sh
# HMG-API 1.1.0의 차량 맵(state/local-map.json)에 261103의 iAP2 연결 함수 3개를 넣는다.
# 카플레이 계기판 길안내 항목 3개도 넣는다(스위치 이름은 u로 지정하고 대조, 안 맞으면 이 차의 앱에서 찾음).
#   fix.sh check | apply | revert | status
# 바꾸는 것: state/local-map.json, state/map-check.json (둘 다 HMG-API 엔진이 다시 씀).
# maps/catalogue/iap2.json과 maps/zz-iap2fix는 맵을 만드는 동안만 바꾸고 끝나면 되돌린다.
# /system은 건드리지 않는다. 내비에는 sed·awk·head·tail·wc가 없어 쓰지 않는다. ROOT는 시험용.
ROOT=${ROOT:-}
PATH=$PATH:/sbin:/vendor/bin:/system/sbin:/system/bin:/system/xbin
P=${IAP2FIX_DIR:-/data/nemesis/apps/local.hmgapi.iap2.v040}
D=$ROOT/data/hmgapi
BK=$ROOT/data/nemesis/backup/local.hmgapi.iap2.v040
LM=$D/state/local-map.json
MC=$D/state/map-check.json
CAT=$D/maps/catalogue/iap2.json
REF=$D/maps/zz-iap2fix
IDS="iap2.service.set_device_serial iap2.service.receive_connect iap2.service.receive_disconnect"
TBT="iap2.init_info iap2.init_info.check_supports_features iap2.init_info.route_guidance"
umask 077

say() { echo "$1"; [ -d "$BK" ] && echo "$1" >> "$BK/fix.log"; }
state() { echo "$1" > "$BK/state"; }
same() { [ -f "$1" ] && [ -f "$2" ] && cmp "$1" "$2" >/dev/null 2>&1; }
# 임시 파일에 쓰고 내용을 확인한 뒤 바꾼다(중간에 전원이 나가도 반쪽 파일이 남지 않게)
put() { cat "$1" > "$2.iap2fix" && same "$1" "$2.iap2fix" && chmod "${3:-600}" "$2.iap2fix" && mv "$2.iap2fix" "$2"; }
product() { getprop ro.build.product 2>/dev/null; }
hmg_version() { while read -r k v rest; do [ "$k" = version ] && { echo "$v"; return; }; done < "$D/installed.txt" 2>/dev/null; }

# 맵에 함수 3개가 "찾은 항목"으로 있는가: missing의 값은 글자("...")이고 points의 값은 묶음({)이다
count() { n=0; f=$1; shift; for id in "$@"; do grep -q "\"$id\": {" "$f" 2>/dev/null && n=$((n + 1)); done; echo $n; }
found() { count "$1" $IDS; }
mapped() { [ "$(found "$1")" = 3 ]; }
tbt_mapped() { [ "$(count "$1" $TBT)" = 3 ]; }
# 길안내 스위치(route_guidance)는 HMG-API 1.1.0이 내용으로 찾지 못해 이름을 적어 줘야 한다. 먼저 확인된 이름 u를 적고,
# HMG-API가 문자열·서명으로 찾은 나머지 이름이 확인된 앱(K5 261103)과 모두 같은지 대조한다. 하나라도 다르면 u를 믿지 않고
# files/rgprobe.jar(원본 probe/RgProbe.java)로 이 차의 앱 코드에서 찾는다. 거기서도 확실하지 않으면 길안내는 넣지 않는다.
make_tbt() { # make_tbt <필드 이름>: 그 이름을 넣은 정의 파일을 만든다
    { cat "$P/files/iap2.tbt.1" && echo "\"$1\"" && cat "$P/files/iap2.tbt.2"; } > "$BK/iap2.tbt.json"
}
# 맵에서 iAP2 이름 여섯 개를 읽어 NAMES에 넣는다: 클래스 함수 필드 | 연결 함수 셋 (없으면 -)
names() {
    n1=-; n2=-; n3=-; n4=-; n5=-; n6=-; id=
    while read -r k v rest; do
        case "$v" in "{") id=$k; continue ;; esac
        v=${v%,}; v=${v#\"}; v=${v%\"}
        case "$id$k" in
            '"iap2.init_info":"class":') n1=$v ;;
            '"iap2.init_info.check_supports_features":"method":') n2=$v ;;
            '"iap2.init_info.route_guidance":"field":') n3=$v ;;
            '"iap2.service.set_device_serial":"method":') n4=$v ;;
            '"iap2.service.receive_connect":"method":') n5=$v ;;
            '"iap2.service.receive_disconnect":"method":') n6=$v ;;
        esac
    done < "$LM"
    NAMES="$n1 $n2 $n3 | $n4 $n5 $n6"
}
known() { names; [ "$NAMES" = "com.tcc.iap2server.c j u | f B C" ]; }
tbt_is() { names; [ "${NAMES%% |*}" = "$1 $2 $3" ]; }
probe() {
    a=$(CLASSPATH="$P/files/rgprobe.jar" ${APP_PROCESS:-/system/bin/app_process} /system/bin RgProbe "$ROOT/system/app/Iap2ServerApp.odex" 2>/dev/null)
    rm -f "$ROOT/data/dalvik-cache/data@nemesis@apps@local.hmgapi.iap2.v040@files@rgprobe.jar@classes.dex"
    say "길안내 찾기: ${a:-답 없음}"
    set -- $a
    [ $# = 4 ] && [ "$1" = OK ] || return 1
    case "$4" in *[!A-Za-z0-9_]*) return 1 ;; esac
    RGC=$2; RGM=$3; RGF=$4
}
is_ours() { same "$CAT" "$P/files/iap2.patched.json" || same "$CAT" "$BK/iap2.tbt.json"; }

check() {
    pr=$(product)
    case "$pr" in *.KOR.*.V040.*.261103) ;; *) echo "대상이 아닌 내비 버전: ${pr:-읽지 못함} (V040 / 261103 국내용만)"; return 1 ;; esac
    v=$(hmg_version)
    [ "$v" = 1.1.0 ] || { echo "HMG-API 1.1.0에서만 씁니다 (지금: ${v:-없음})"; return 1; }
    [ -f "$LM" ] && grep -q '"whole": true' "$LM" || { echo "이 차에서 만든 HMG-API 맵이 없습니다. Korea Projection 설정을 먼저 마쳐 주세요"; return 1; }
    grep -q "\"product\": \"$pr\"" "$LM" || { echo "HMG-API 맵이 지금 내비 버전의 것이 아닙니다"; return 1; }
    same "$CAT" "$P/files/iap2.stock.json" || is_ours || { echo "HMG-API의 iAP2 정의 파일이 1.1.0 순정과 달라 멈춥니다"; return 1; }
    return 0
}

# 맵 만들기용으로 잠깐 바꾼 것을 되돌린다
clean() {
    r=0
    if is_ours; then put "$P/files/iap2.stock.json" "$CAT" 644 || r=1; fi
    rm -f "$CAT.iap2fix" "$LM.iap2fix" "$MC.iap2fix"
    if [ -d "$REF" ]; then rm -r "$REF" || r=1; fi
    return $r
}
restore_map() { # restore_map before|prev
    put "$BK/local-map.$1" "$LM" || return 1
    if [ -f "$BK/map-check.$1" ]; then put "$BK/map-check.$1" "$MC"; else rm -f "$MC"; fi
}
backup_map() {
    put "$LM" "$BK/local-map.$1" || return 1
    rm -f "$BK/map-check.$1"
    if [ -f "$MC" ]; then put "$MC" "$BK/map-check.$1" || return 1; fi
}
give_up() {
    say "실패: $1"
    b=before; [ -f "$BK/local-map.prev" ] && b=prev
    if clean && restore_map $b; then
        rm -f "$BK/local-map.prev" "$BK/map-check.prev"; sync
        state "failed iAP2 맵 등록 실패: $1. 작업 전 맵으로 되돌렸습니다."
    else
        state "failed iAP2 맵 등록 실패: $1. 되돌리기도 실패했습니다. $BK/fix.log 를 확인해 주세요."
    fi
    return 1
}

tbt_note() { if tbt_mapped "$LM"; then echo " 카플레이 계기판 길안내도 등록했습니다."; else echo " 이 차에서는 길안내 항목을 확실히 찾지 못해 계기판 길안내는 넣지 않았습니다."; fi; }

# 이 정의 파일로 맵을 만든다. 연결 함수 3개가 없으면 실패
build() {
    # car.json이 없는 폴더라 HMG-API는 차량 맵으로 고르지 않고, 매퍼가 코드 서명만 참고한다
    mkdir -p "$REF/ref/any/0" && put "$P/files/iap2.ref.json" "$REF/ref/any/0/iap2.json" 644 \
        && put "$1" "$CAT" 644 || { give_up "정의 파일을 넣지 못함"; return 1; }
    hmgapid engine map-car --write > "$BK/map-car.txt" 2>&1 || { give_up "맵 만들기 오류(map-car.txt)"; return 1; }
    clean || { give_up "정의 파일을 되돌리지 못함"; return 1; }
    mapped "$LM" || { give_up "$(found "$LM")/3개만 찾음"; return 1; }
}

apply() {
    mkdir -p "$BK" || return 1
    w=$(check) || { say "$w"; state "failed iAP2 맵 등록 실패: $w"; return 1; }
    clean
    if mapped "$LM" && [ -f "$BK/local-map.before" ] && ! same "$LM" "$BK/local-map.after"; then
        say "맵은 이미 만들어짐(지난번에 확인 전에 끊김): 확인부터 이어서 함"
    elif mapped "$LM" && tbt_mapped "$LM"; then
        say "이미 들어 있음"; state "done iAP2 3/3개가 이미 등록되어 있습니다.$(tbt_note)"; return 0
    else
        # 앞 버전이 만든 맵에 길안내만 더할 때: 처음 백업(before)은 두고, 실패하면 지금 맵(prev)으로 돌아간다
        if mapped "$LM" && [ -f "$BK/local-map.before" ]; then b=prev; else b=before; rm -f "$BK/local-map.after" "$BK/local-map.prev" "$BK/map-check.prev"; fi
        backup_map $b || { state "failed iAP2 맵 등록 실패: 백업을 만들지 못했습니다."; return 1; }
        state "running iAP2 맵을 만드는 중입니다(2~10분)."
        make_tbt u || { give_up "정의 파일을 만들지 못함"; return 1; }
        build "$BK/iap2.tbt.json" || return 1
    fi
    if known; then say "길안내: 이름이 확인된 앱과 모두 같아 u를 씀"
    else
        say "길안내: 이름($NAMES)이 확인된 앱과 달라 이 차의 앱에서 찾음"
        if probe; then
            tbt_is "$RGC" "$RGM" "$RGF" || { make_tbt "$RGF" && build "$BK/iap2.tbt.json" || return 1; }
            tbt_is "$RGC" "$RGM" "$RGF" || build "$P/files/iap2.patched.json" || return 1
        elif [ "$(count "$LM" $TBT)" != 0 ]; then build "$P/files/iap2.patched.json" || return 1; fi
    fi
    hmgapid engine verify-map > "$BK/verify-map.txt" 2>&1 || { give_up "차에서 맵 확인 실패(verify-map.txt)"; return 1; }
    put "$LM" "$BK/local-map.after" || { give_up "결과를 기록하지 못함"; return 1; }
    rm -f "$BK/local-map.prev" "$BK/map-check.prev"; sync
    say "성공: iAP2 함수 3개를 맵에 넣음.$(tbt_note)"
    state "done iAP2 3/3개 등록 완료. 재부팅하면 적용됩니다.$(tbt_note)"
}

revert() {
    [ -d "$BK" ] || { echo "되돌릴 것이 없음"; return 0; }
    rm -f "$BK/pending"
    clean || { say "정의 파일을 되돌리지 못함"; return 1; }
    if [ ! -f "$BK/local-map.before" ]; then say "맵은 바꾼 적 없음"
    elif ! grep -q "\"product\": \"$(product)\"" "$BK/local-map.before"; then say "내비 버전이 바뀌어 예전 맵을 넣지 않음"
    elif [ -f "$BK/local-map.after" ] && ! same "$LM" "$BK/local-map.after"; then say "그 뒤에 맵이 새로 만들어져 그대로 둠"
    else restore_map before || { say "맵을 되돌리지 못함"; return 1; }; say "설치 전 맵으로 되돌림(재부팅 뒤 적용)"; fi
    rm -f "$BK/local-map.before" "$BK/local-map.after" "$BK/map-check.before" "$BK/local-map.prev" "$BK/map-check.prev" "$BK/iap2.tbt.json" "$BK/state" "$BK/tries"
    return 0
}

status() {
    s=; [ -f "$BK/state" ] && read -r s < "$BK/state"
    if [ -f "$BK/pending" ]; then echo "iAP2 맵: 작업 대기 또는 진행 중입니다. 잠시 뒤 다시 눌러 주세요."
    elif [ -n "$s" ]; then
        case "$s" in done*) mapped "$LM" || s="failed iAP2 맵이 다시 만들어져 수정이 빠졌습니다. 이 패키지를 다시 설치해 주세요." ;; esac
        echo "${s#* }"
    else echo "iAP2 맵: 아직 실행하지 않았습니다."; fi
}

case "$1" in check) check ;; apply) apply ;; revert) revert ;; status) status ;; *) echo "usage: fix.sh check|apply|revert|status"; exit 2 ;; esac
