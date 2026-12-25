import json,subprocess,re,sys
clean=lambda s:re.sub(r"https?://\S+","<link>",s)
r=subprocess.run(["/tmp/pcli","streams.list",json.dumps(json.loads(sys.argv[1]))],capture_output=True,text=True)
try:
    d=json.loads(r.stdout); print([(a["name"],a["state"],a["count"],a["ms"],clean(a["error"] or "")) for a in d["addons"]],"total",d["total"],"hidden",d["hidden"],"torrents",d["torrents"])
    for s in d["streams"][:6]: print({k:s.get(k) for k in ("resolution","codec","size","cached","service")},"address",bool(s["url"]),clean(s["filename"] or s["title"])[:70])
except Exception as e: print("ERR",e,clean(r.stdout)[:200],clean(r.stderr)[-400:])
