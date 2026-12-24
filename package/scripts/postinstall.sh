#!/system/bin/sh
# 조건만 확인하고 작업 표시를 남긴다. 맵 만들기(2~5분)는 NEMESIS가 이어서 시작하는 서비스가 한다.
umask 077
BK=${ROOT:-}/data/nemesis/backup/local.hmgapi.iap2.v040
IAP2FIX_DIR=$PWD sh ./bin/fix.sh check || exit 1
mkdir -p "$BK" || exit 1
rm -f "$BK/tries" "$BK/state"
: > "$BK/pending"
echo "2~10분 뒤 결과 팝업이 뜹니다. 그때까지 시동을 끄지 마세요."
