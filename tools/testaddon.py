# test only, on the box itself: a tiny Stremio add-on offering one freely licensed film (Big Buck Bunny) from the memory card
import http.server,json,os,re
F='/card/opt/test/bbb_h264.mp4'; L=os.path.getsize(F)
class H(http.server.BaseHTTPRequestHandler):
    protocol_version='HTTP/1.1'
    def do_HEAD(s): s.do_GET()
    def do_GET(s):
        if s.path=='/manifest.json': return s.j({'id':'test.bbb','version':'1.0.0','name':'Test add-on','description':'x','resources':['stream'],'types':['movie','series'],'catalogs':[],'idPrefixes':['tt']})
        if s.path.startswith('/stream/movie/tt1254207'): return s.j({'streams':[
          {'name':'Test 4K','title':'Big.Buck.Bunny.2008.2160p.WEB-DL.HEVC.mkv','url':'http://127.0.0.1:8098/film.mp4','behaviorHints':{'filename':'Big.Buck.Bunny.2008.2160p.WEB-DL.HEVC.mkv','videoSize':9000000000}},
          {'name':'Test 1080p','title':'Big.Buck.Bunny.2008.1080p.BluRay.x264.mp4','url':'http://127.0.0.1:8098/film.mp4','behaviorHints':{'filename':'Big.Buck.Bunny.2008.1080p.BluRay.x264.mp4','videoSize':L}}]})
        if s.path.startswith('/stream/'): return s.j({'streams':[]})
        r=re.match(r'bytes=(\d+)-(\d*)',s.headers.get('Range','')); a=int(r[1]) if r else 0; e=int(r[2]) if r and r[2] else L-1
        s.send_response(206 if r else 200); s.send_header('Accept-Ranges','bytes'); s.send_header('Content-Type','video/mp4'); s.send_header('Content-Length',str(e+1-a))
        if r: s.send_header('Content-Range',f'bytes {a}-{e}/{L}')
        s.end_headers()
        if s.command=='HEAD': return
        with open(F,'rb') as f:
            f.seek(a); n=e+1-a
            try:
                while n>0:
                    b=f.read(min(65536,n)); s.wfile.write(b); n-=len(b)
            except OSError: s.close_connection=True
    def j(s,o):
        b=json.dumps(o).encode(); s.send_response(200); s.send_header('Content-Type','application/json'); s.send_header('Content-Length',str(len(b))); s.end_headers(); s.wfile.write(b)
    def log_message(s,*a): pass
http.server.ThreadingHTTPServer(('127.0.0.1',8098),H).serve_forever()
