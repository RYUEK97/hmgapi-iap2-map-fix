#!/system/bin/sh
# 설치 직후와 부팅마다 시작된다. 작업 표시(pending)가 있을 때만 일하고, 없으면 바로 끝난다.
umask 077
P=${IAP2FIX_DIR:-/data/nemesis/apps/local.hmgapi.iap2.v040}
BK=${ROOT:-}/data/nemesis/backup/local.hmgapi.iap2.v040
[ -f "$BK/pending" ] || exit 0
if ! mkdir "$BK/lock" 2>/dev/null; then
    o=$(cat "$BK/lock/pid" 2>/dev/null)
    [ -n "$o" ] && [ -d "/proc/$o" ] && grep -q service.sh "/proc/$o/cmdline" 2>/dev/null && exit 0
fi
echo $$ > "$BK/lock/pid"
# 도중에 전원이 꺼지면 다음 부팅에 다시 하되, 세 번까지만
n=0; [ -f "$BK/tries" ] && read -r n < "$BK/tries"
n=$((n + 1)); echo $n > "$BK/tries"
if [ $n -gt 3 ]; then
    IAP2FIX_DIR=$P sh "$P/bin/fix.sh" revert
    echo "failed 작업이 세 번 중단되어 멈추고 되돌렸습니다." > "$BK/state"
else
    i=0
    while [ "$(getprop sys.boot_completed)" != 1 ] && [ $i -lt 60 ]; do sleep 3; i=$((i + 1)); done
    IAP2FIX_DIR=$P sh "$P/bin/fix.sh" apply
fi
rm -f "$BK/pending"; rm -r "$BK/lock"
am broadcast -a com.hkmc.intent.action.TOAST -e com.hkmc.intent.extra.TOAST_MESSAGE "$(IAP2FIX_DIR=$P sh "$P/bin/fix.sh" status)" --ez com.hkmc.intent.extra.TOAST_POPUPSHOWING true >/dev/null 2>&1
exit 0
