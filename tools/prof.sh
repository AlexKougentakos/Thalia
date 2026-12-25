P=$(pgrep -x noonix-tv); top -H -b -n2 -d4 -p $P | awk '/PID/{n++} n==2 && $9>1{print $9"%",$12,$13}' | head -14
which perf >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends linux-perf >/dev/null 2>&1
perf record -q -F 300 -g -p $P -o /tmp/p.data -- sleep 6 >/dev/null 2>&1; perf report -i /tmp/p.data --no-children -g none --percent-limit 1.5 --stdio 2>/dev/null | grep -v '^#' | grep -v '^$' | cut -c1-130 | head -22; rm -f /tmp/p.data
