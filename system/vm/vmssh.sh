. "$(dirname "$0")/../../private/box.env"
exec ssh -p 2222 -o BatchMode=yes -o ConnectTimeout=3 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o IdentitiesOnly=yes -i "${BOX_KEY:-$HOME/.ssh/id_ed25519}" root@127.0.0.1 "$@"
