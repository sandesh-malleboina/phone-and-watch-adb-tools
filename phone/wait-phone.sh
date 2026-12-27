#!/bin/bash
# Waits until the POCO X8 (192.168.0.10) is reachable over wireless debugging, connects, prints its adb serial.
ADB=~/Desktop/vr/SideQuest-1.4.2/resources/platform-tools/adb
IP=192.168.0.10
end=$((SECONDS + ${1:-2700}))
try() { timeout 15 $ADB connect "$IP:$1" >/dev/null 2>&1; sleep 2
        if [ "$($ADB devices | awk -v d="$IP:$1" '$1==d{print $2}')" = device ]; then echo "CONNECTED $IP:$1"; exit 0; fi
        $ADB disconnect "$IP:$1" >/dev/null 2>&1; }
while [ $SECONDS -lt $end ]; do
  already=$($ADB devices | awk -v ip="$IP" 'index($1,ip)==1 && $2=="device"{print $1}' | head -1)
  [ -n "$already" ] && { echo "CONNECTED $already"; exit 0; }
  for p in $(timeout 8 avahi-browse -rpt _adb-tls-connect._tcp 2>/dev/null | awk -F';' -v ip="$IP" '$1=="=" && $8==ip{print $9}' | sort -u); do try "$p"; done
  for p in $(python3 - "$IP" <<'PY'
import socket,sys,concurrent.futures as cf
ip=sys.argv[1]
def chk(p):
    s=socket.socket(); s.settimeout(0.5)
    try: s.connect((ip,p)); return p
    except Exception: return None
    finally: s.close()
with cf.ThreadPoolExecutor(300) as ex:
    print(*[p for p in ex.map(chk,range(30000,50000)) if p])
PY
  ); do try "$p"; done
  sleep 20
done
echo "TIMEOUT: phone not reachable over wireless debugging"; exit 1
