#!/system/bin/sh
# 조건만 확인하고 작업 표시를 남긴다. 맵 만들기(2~5분)는 NEMESIS가 이어서 시작하는 서비스가 한다.
umask 077
BK=${ROOT:-}/data/nemesis/backup/local.hmgapi.iap2.v040
IAP2FIX_DIR=$PWD sh ./bin/fix.sh check || exit 1
mkdir -p "$BK" || exit 1
rm -f "$BK/tries" "$BK/state"
: > "$BK/pending"
echo "2~5분 뒤 Launch를 눌러 결과를 확인하세요."
