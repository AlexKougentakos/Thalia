# runs a command on the TV box as root: tv.sh '<command>'
. "$(dirname "$0")/../private/box.env"
exec ssh -o BatchMode=yes -o ConnectTimeout=4 -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$HOME/.ssh/known_hosts_tvbox -o LogLevel=ERROR -o IdentitiesOnly=yes -i "${BOX_KEY:-$HOME/.ssh/id_ed25519}" root@${TVIP:-$BOX} "$@"
