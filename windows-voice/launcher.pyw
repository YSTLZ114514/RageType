import os,sys,json,time,pathlib,subprocess as sp,ctypes,logging,http.client,threading
from pathlib import Path
home=Path(__file__).resolve().parent
cfg=home/'data/settings.json'
app=home/'client/opentypeless.exe'
os.environ['OT_VOICE_HOME']=str(home)
status=home/'voice.status'
def report(value):
    if not status.exists() or status.read_text('utf8')!=value:
        tmp=status.with_suffix('.tmp');tmp.write_text(value,'utf8');tmp.replace(status);logging.info('voice %s',value)

engine=home.parent/'Engine/llama-server.exe'

logging.basicConfig(filename=home/'launcher.log',format='%(asctime)s %(message)s',level=logging.INFO)
mode=sys.argv[1] if len(sys.argv)>1 else 'start'
local='http://127.0.0.1:18766/v1'
CREATE_NO_WINDOW=0x08000000
children={}
def read():return json.loads(cfg.read_text('utf-8-sig'))
def write(p,d):
    tmp=p.with_suffix('.new');tmp.write_text(json.dumps(d,ensure_ascii=False,indent=2),'utf8');tmp.replace(p)
def islocal(c):return c.get('llm_provider')=='ollama' and c.get('llm_base_url','').rstrip('/')==local

def healthy(port,pid=None):
    h=http.client.HTTPConnection('127.0.0.1',port,timeout=.35)
    try:
        h.request('GET','/health');r=h.getresponse();body=json.loads(r.read());return r.status==200 and (pid is None or body.get('pid')==pid)
    except Exception:return False
    finally:h.close()

def kill(key):
    p=children.pop(key,None)
    if p and p.poll() is None:
        p.terminate();p.wait(4)

def spawn(key,args,cwd):
    with (home/(key+'.err')).open('wb') as log:
        children[key]=sp.Popen([str(a) for a in args],cwd=cwd,creationflags=CREATE_NO_WINDOW,stdin=sp.DEVNULL,stdout=sp.DEVNULL,stderr=log)

def services(c):
    if c.get('local_voice_paused'):
        kill('llm');kill('asr');report('off');return
    fast=c['stt_custom_model'].endswith('0.6b')
    if 'asr' in children and ('--fast' in children['asr'].args)!=fast:kill('asr')
    if 'asr' not in children:spawn('asr',[sys.executable,'-I',home/'bridge.py']+(['--fast'] if fast else []),home)
    if not islocal(c):kill('llm')
    elif 'llm' not in children:spawn('llm',[engine,'-m','qwen.gguf','--alias','qwen3-4b','--host','127.0.0.1','--port','18767','--ctx-size','8192','--batch-size','512','--ubatch-size','256','--parallel','1','--gpu-layers','all','--no-webui'],engine.parent)

# Use the actual client process handle, not a PID polling loop. All model
# processes belong to this watchdog's kill-on-close job even after a crash.
def watch(pid):
    k=ctypes.WinDLL('kernel32',use_last_error=True);H=ctypes.c_void_p
    for name in ('OpenProcess','CreateMutexW','CreateJobObjectW'):getattr(k,name).restype=H
    parent=H(k.OpenProcess(0x100000,False,pid))
    if not parent.value:return
    mutex=H(k.CreateMutexW(None,False,'Local\\OpenTypelessVoice18766'))
    if not mutex.value:raise ctypes.WinError(ctypes.get_last_error())
    while k.WaitForSingleObject(mutex,200)==258:
        if k.WaitForSingleObject(parent,0)!=258:return
    job=H(k.CreateJobObjectW(None,None));info=(ctypes.c_uint32*36)();info[4]=0x2000
    if not (job.value and k.SetInformationJobObject(job,9,ctypes.byref(info),144) and k.AssignProcessToJobObject(job,H(-1))):
        logging.warning('job not available: %s',ctypes.get_last_error())
    logging.info('supervising client %d',pid);report('loading');stamp=None;probe=0;before=None;bad=0;retry=0
    try:
        while k.WaitForSingleObject(parent,180)==258:
            now=time.monotonic()
            try:
                m=cfg.stat().st_mtime_ns
                if stamp!=m:
                    data=read();c=data['app_config'];want=(c.get('local_voice_paused'),islocal(c),c['stt_custom_model'])
                    if 'hotkey' in c and c.get('custom_scenes'):write(cfg.with_suffix('.last-good'),data)
                    stamp=m
                    if before!=want:retry=probe=bad=0;before=want;report('loading')
            except (OSError,ValueError,KeyError,TypeError):continue
            if now<retry:continue
            try:
                for key,p in list(children.items()):
                    if p.poll() is not None:
                        kill(key);raise RuntimeError(key+' exited')
                services(c)
                if c.get('local_voice_paused') or now<probe:continue
                a=healthy(18766,children['asr'].pid);l=not islocal(c) or healthy(18767)
                if a and l:
                    bad=0;probe=now+8;report('local' if islocal(c) else 'cloud')
                else:
                    bad+=1;probe=now+(.4 if bad<15 else 1.5);report('loading')
                    if bad>=42:
                        if not a:kill('asr')
                        if not l:kill('llm')
                        raise RuntimeError('health check timeout')
            except Exception:
                logging.exception('service error');report('error');retry=now+4;probe=bad=0
    finally:
        for key in ('llm','asr'):kill(key)
        report('off');logging.info('stopped');k.ReleaseMutex(mutex)

if __name__=='__main__':
    try:
        if mode=='watch':watch(int(sys.argv[2]))
        elif mode=='start':sp.Popen([str(app)],cwd=app.parent,creationflags=CREATE_NO_WINDOW)
    except Exception:logging.exception('voice manager failed');sys.exit(1)
