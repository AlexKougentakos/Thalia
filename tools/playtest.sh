#!/bin/sh
# usage: playtest.sh <clip> [extra mpv opts]  - plays muted for ~35 s in Noonix and reports smoothness
C=$1; X=$2; S=/tmp/mpvt/s; mkdir -p /tmp/mpvt /run/systemd/system/tvbox.service.d; chmod 777 /tmp/mpvt; rm -f $S
. /etc/default/tvbox 2>/dev/null
B=$(grep ^NOONIX_MPV_OPTS= /etc/default/tvbox | cut -d= -f2-)
printf '[Service]\nPrivateTmp=no\nEnvironment="NOONIX_MPV_OPTS=%s"\nEnvironmentFile=\nEnvironmentFile=/run/tvtest.env\nExecStart=\nExecStart=/usr/bin/cage -s -m last -- /usr/bin/noonix-tv %s\n' x "$C" > /run/systemd/system/tvbox.service.d/test.conf
grep -v ^NOONIX_MPV_OPTS= /etc/default/tvbox > /run/tvtest.env; echo "NOONIX_MPV_OPTS=$B,mute=yes,loop-file=inf,input-ipc-server=$S${X:+,$X}" >> /run/tvtest.env
H=/tmp/mpvt/home; [ -d $H ] || { install -d -o tv -g tv $H; NEW=1; }
for v in CONFIG:config DATA:data CACHE:cache STATE:state; do echo "XDG_${v%%:*}_HOME=$H/${v##*:}" >> /run/tvtest.env; done
if [ -n "$NEW" ]; then (set -a; . /run/tvtest.env; cd /tmp; export HOME=/home/tv; for kv in setup_done:true match_tip_off:true terms_agreed:1 menu_entry:false keepalive_timer:false auto_login:true bench_on_open:false; do setpriv --reuid tv --regid tv --init-groups noonix-tv-cli settings.setApp "{\"key\":\"${kv%%:*}\",\"value\":${kv##*:}}"; done; setpriv --reuid tv --regid tv --init-groups noonix-tv-cli profiles.add '{"name":"Test","color":"#4477cc"}' ) >/dev/null 2>&1; fi
systemctl daemon-reload; systemctl restart tvbox
q(){ echo "{\"command\":[\"get_property\",\"$1\"]}" | timeout 2 socat - UNIX-CONNECT:$S 2>/dev/null | grep -m1 '"error"' | sed 's/,"request_id.*//; s/{"data"://'; }
i=0; while [ $i -lt 20 ]; do [ -S $S ] && break; sleep 1; i=$((i+1)); done; sleep 8
for p in video-codec hwdec-current width height container-fps estimated-vf-fps display-fps mute; do echo "$p = $(q $p)"; done
d0=$(q frame-drop-count); v0=$(q decoder-frame-drop-count); m0=$(q mistimed-frame-count); l0=$(q vo-delayed-frame-count); t0=$(q playback-time); echo "paused=$(q pause)"
A=$(grep '^cpu ' /proc/stat); sleep 7; echo "position $t0 -> $(q playback-time) after 7 s"; sleep 5; Z=$(grep '^cpu ' /proc/stat)
echo "dropped by output: $d0 -> $(q frame-drop-count) | by decoder: $v0 -> $(q decoder-frame-drop-count) | delayed: $l0 -> $(q vo-delayed-frame-count) | mistimed: $m0 -> $(q mistimed-frame-count)"
echo "$A $Z" | awk '{i=$5+$6; j=$16+$17; for(k=2;k<=9;k++)a+=$k; for(k=13;k<=20;k++)b+=$k; printf "CPU use over 12 s: %.0f%%\n",100*(1-(j-i)/(b-a))}'
grep -H . /sys/class/drm/card0/gt_cur_freq_mhz /sys/class/drm/card0/gt_max_freq_mhz /sys/class/thermal/thermal_zone*/temp 2>/dev/null | tail -6
timeout 4 intel_gpu_top -c -s 1000 2>/dev/null | tail -1 | cut -c1-120; free -m | sed -n 2p
journalctl -u tvbox -b --since "-45s" --no-pager -o cat | tail -3; journalctl -b --since "-45s" --no-pager -o cat _UID=1000 | grep -E "noonix-tv.video|mpv" | cut -c1-160 | sort | uniq -c | head -12
