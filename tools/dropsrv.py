# test server on the box itself: serves a clip but cuts every connection after 12 MB, like a flaky streaming server
import http.server,os,re,sys
F=sys.argv[1]; L=os.path.getsize(F)
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        r=re.match(r'bytes=(\d+)-(\d*)',s.headers.get('Range','')); a=int(r[1]) if r else 0; e=int(r[2]) if r and r[2] else L-1
        s.send_response(206 if r else 200); s.send_header('Accept-Ranges','bytes'); s.send_header('Content-Length',str(e+1-a))
        if r: s.send_header('Content-Range',f'bytes {a}-{e}/{L}')
        s.end_headers(); f=open(F,'rb'); f.seek(a); n=min(e+1-a,12<<20); cut=n<e+1-a
        try:
            while n>0:
                b=f.read(min(65536,n)); s.wfile.write(b); n-=len(b)
        except OSError: return
        print('CUT' if cut else 'complete',a,flush=True); s.close_connection=True
    def log_message(s,*a): pass
http.server.ThreadingHTTPServer(('127.0.0.1',8099),H).serve_forever()
