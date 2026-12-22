#!/system/bin/sh
BK=${ROOT:-}/data/nemesis/backup/local.hmgapi.iap2.v040
[ -d "$BK/lock" ] && [ -d "/proc/$(cat "$BK/lock/pid" 2>/dev/null)" ] && [ -s "$BK/lock/pid" ] && { echo "맵을 만드는 중입니다. 끝난 뒤 삭제해 주세요."; exit 1; }
IAP2FIX_DIR=$PWD exec sh ./bin/fix.sh revert
