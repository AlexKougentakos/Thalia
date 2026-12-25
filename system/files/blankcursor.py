# an invisible mouse pointer theme (the TV is steered from a phone): /usr/share/icons/blank
import struct,os
d='/usr/share/icons/blank/cursors'; os.makedirs(d,exist_ok=True)
img=struct.pack('<9I',36,0xfffd0002,24,1,1,1,0,0,0)+b'\0\0\0\0'
open(d+'/left_ptr','wb').write(b'Xcur'+struct.pack('<3I',16,0x10000,1)+struct.pack('<3I',0xfffd0002,24,28)+img)
for n in ('default','arrow','top_left_arrow','pointer','hand1','hand2','hand','text','xterm','ibeam','wait','watch','progress','left_ptr_watch','grab','grabbing','openhand','closedhand','crosshair','cross','move','fleur','all-scroll','not-allowed','forbidden','help','question_arrow','context-menu','cell','alias','copy','col-resize','row-resize','ew-resize','ns-resize','nesw-resize','nwse-resize'):
    p=f'{d}/{n}'
    if not os.path.lexists(p): os.symlink('left_ptr',p)
open('/usr/share/icons/blank/index.theme','w').write('[Icon Theme]\nName=blank\n')
