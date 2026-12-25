# on the box: a throwaway copy of the user's data with setup marked done, for tests (/run/ptest is memory only)
set -e; T=/run/ptest; rm -rf $T; install -d -m700 -o tv -g tv $T $T/data $T/config $T/cache $T/state
systemctl stop tvbox; cp -a /home/tv/.local/share/noonix-tv $T/data/; [ -d /home/tv/.config/noonix-tv ] && cp -a /home/tv/.config/noonix-tv $T/config/ || true
grep -v ^XDG_[CSD].*_HOME /etc/default/tvbox > /run/ptest.env; for v in DATA:data CONFIG:config CACHE:cache STATE:state; do echo "XDG_${v%%:*}_HOME=$T/${v##*:}" >> /run/ptest.env; done
cat > /tmp/pcli <<'E'
#!/bin/sh
set -a; . /run/ptest.env; HOME=/home/tv; NOONIX_LOG=error; cd /run/ptest; exec setpriv --reuid tv --regid tv --init-groups noonix-tv-cli "$@"
E
chmod 755 /tmp/pcli
/tmp/pcli profiles.add '{"name":"Test","color":"#4477cc"}' >/dev/null 2>&1
for kv in setup_done:true match_tip_off:true terms_agreed:1 menu_entry:false keepalive_timer:false auto_login:true bench_on_open:false; do /tmp/pcli settings.setApp "{\"key\":\"${kv%%:*}\",\"value\":${kv##*:}}" >/dev/null 2>&1; done
