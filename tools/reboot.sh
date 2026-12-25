cd "$(dirname "$0")"
bash tv.sh 'cat /proc/sys/kernel/random/boot_id > /tmp/x; sync; cat /tmp/x; systemd-run -q --on-active=1 systemctl reboot' > .boot; T0=$(date +%s); sleep 12
for i in $(seq 1 90); do N=$(bash tv.sh 'cat /proc/sys/kernel/random/boot_id' 2>/dev/null); [ -n "$N" ] && [ "$N" != "$(head -1 .boot)" ] && break; sleep 1; done; echo "reachable after $(( $(date +%s)-T0 )) s"
