import time, sys, json, pathlib, wave, io, re, threading, http.client, os, logging
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from email.parser import BytesParser
from email.policy import default
here=pathlib.Path(__file__).resolve().parent
sys.path.insert(0,str(here/'deps'))
import numpy as np, sherpa_onnx as sh
logging.basicConfig(filename=here/'service.log',level=logging.INFO,format='%(asctime)s %(message)s')
base=str(here/('asr' if '--fast' in sys.argv else 'asr17'))+'/'
lock=threading.Lock()
model=sh.OfflineRecognizer.from_qwen3_asr(base+'conv_frontend.onnx',base+'encoder.int8.onnx',base+'decoder.int8.onnx',base,num_threads=4,max_total_len=2048,max_new_tokens=160)


def meaningful(text):
    return '' if re.fullmatch(r'[\s嗯唔呃额啊哦噢哼，。？！、…!?.,~～]+',text) else text.strip()

def split_at(a,low,high):
    # Minimum energy over a whole pause, not an isolated zero crossing.
    samples=a[low:high]; frames=samples[:len(samples)//320*320].reshape(-1,320)
    score=np.convolve((frames**2).mean(1),np.ones(8),mode='valid')
    return low+(int(score.argmin())+4)*320

def suspect(text,seconds):
    compact=re.sub(r'[\W_]+','',text).lower()
    if len(compact)>max(25,seconds*23+8):return True
    if len(re.findall(r'[\u4e00-\u9fff]',text))>seconds*12+10:return True
    return bool(re.search(r'(.{1,3})\1{9,}|(.{4,64})\2{4,}',compact))

def decode(a,retry=True):
    if len(a)<2400:return ''
    levels=np.sqrt((a[:len(a)//320*320].reshape(-1,320)**2).mean(1))
    voiced=np.count_nonzero(levels>.0018)
    if voiced<4:return ''
    with lock:
        stream=model.create_stream();stream.accept_waveform(16000,a);model.decode_stream(stream)
        text=meaningful(re.sub(r'^(?:language\s+[A-Za-z]+)?\s*<asr_text>\s*','',stream.result.text.strip(),flags=re.I))
    if suspect(text,len(a)/16000):
        logging.warning('abnormal segment seconds=%.1f chars=%d',len(a)/16000,len(text));text=''
    if retry and len(a)>32000 and (not text or (len(a)>64000 and len(text)<voiced/45)):
        cut=split_at(a,len(a)//3,2*len(a)//3)
        parts=decode(a[:cut],False)+decode(a[cut:],False)
        if len(parts)>len(text):text=parts
    return text

def recognize(data):
    with wave.open(io.BytesIO(data)) as w:
        if (w.getsampwidth(),w.getnchannels(),w.getframerate())!=(2,1,16000):raise ValueError('PCM')
        x=np.frombuffer(w.readframes(w.getnframes()),dtype='<i2').astype('f')/32768
    started=time.monotonic();duration=len(x)/16000;results=[]
    while len(x):
        cut=split_at(x,7*16000,10*16000) if len(x)>12*16000 else len(x)
        results.append(decode(x[:cut]));x=x[cut:]
    text=meaningful(''.join(results));logging.info('asr seconds=%.1f parts=%d chars=%d took=%.2f',duration,len(results),len(text),time.monotonic()-started)
    return text

def terms(text):
    if re.search('识别成|识别错|误识别|误听|错词|原词|错别字|引用|口误|听成|[“”「」\"]',text): return text
    def fix(m):
        ctx=text[max(0,m.start()-16):m.end()+16]
        if re.search('利率|概率|比例|费率|折扣|百分|税率|误差|错误率|千分比|‰|手续费|占比|增长|收益',ctx): return m[0]
        if not re.search(r'模型|参数|部署|大语言|显卡|量化|[0-9四八] *[Bb]|通义|推理|DeepSeek|Qwen|[Aa][Ii]',ctx,re.I): return m[0]
        return '千问'+{'三点五':'3.5','3点5':'3.5','三':'3'}.get(m[1],m[1] or '')
    text=re.sub(r'(?:千分之|千文|千问)\s*(三点五|3点5|三|3\.5|3)?(?![一二四五六七八九十百千万点\d.]|四(?![Bb]))',fix,text)
    return re.sub(r'(千问(?:3\.5|3)?)\s*(?:四|4)\s*[bB]',r'\1 4B',text)

def chat(data):
    body=json.loads(data);msgs=body['messages'];user=msgs[-1]['content'];system=msgs[0]['content']
    if system.startswith('[VoiceEdit:'):
        body.update(temperature=0.05,max_tokens=min(4096,max(384,len(user)*2+96)),chat_template_kwargs={'enable_thinking':False})
    # First try the request directly. Retry only during local cold start, before inference.
    started=time.monotonic();payload=json.dumps(body,ensure_ascii=False).encode()
    while True:
        conn=http.client.HTTPConnection('127.0.0.1',18767,timeout=90)
        try:
            conn.request('POST','/v1/chat/completions',payload,{'Content-Type':'application/json'})
            res=conn.getresponse()
            if res.status!=503 or time.monotonic()-started>12:
                reply=res.read();logging.info('local edit chars=%d took=%.2f',len(user),time.monotonic()-started)
                return res.status,res.getheader('Content-Type','application/json'),reply
        except ConnectionRefusedError:
            if time.monotonic()-started>12:raise
        finally:conn.close()
        time.sleep(.16)

class API(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def reply(self,code,obj,ctype='application/json'):
        data=obj if isinstance(obj,bytes) else json.dumps(obj,ensure_ascii=False).encode()
        self.send_response(code);self.send_header('Content-Type',ctype);self.send_header('Content-Length',str(len(data)));self.end_headers();self.wfile.write(data)
    def do_GET(self):
        if self.path=='/health': return self.reply(200,{'asr':'ready','pid':os.getpid(),'model':pathlib.Path(base).name})
        if self.path=='/v1/models':return self.reply(200,{'object':'list','data':[{'id':'qwen3-4b','object':'model','owned_by':'local'}]})
        self.reply(404,{})
    def do_POST(self):
        if self.headers.get('Origin') or self.headers.get('Host') not in ('127.0.0.1:18766','localhost:18766'):return self.reply(403,{})
        try:
            size=int(self.headers.get('Content-Length','0'))
            if not 0<size<26*1024**2:return self.reply(413,{})
            self.connection.settimeout(15);data=self.rfile.read(size)
            if self.path=='/v1/audio/transcriptions':
                msg=BytesParser(policy=default).parsebytes(b'Content-Type: '+self.headers['Content-Type'].encode()+b'\r\n\r\n'+data)
                wav=next(p.get_payload(decode=True) for p in msg.iter_parts() if p.get_param('name',header='content-disposition')=='file')
                text=recognize(wav);text=terms(text);return self.reply(200,{'text':text})
            if self.path=='/v1/chat/completions':
                code,ctype,answer=chat(data);return self.reply(code,answer,ctype)
            self.reply(404,{})
        except Exception as e:
            logging.warning('request failed %s',type(e).__name__);self.reply(500,{'error':'local processing failed'})

if __name__=='__main__':
    with ThreadingHTTPServer(('127.0.0.1',18766),API) as srv:
        logging.info('ready');srv.serve_forever()

