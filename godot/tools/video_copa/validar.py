"""Confere os dois filmes publicados, decodificação completa, capítulos e áudio."""
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys

import numpy as np
import soundfile as sf

from cortes import FPS, OUT, RATE, ROOT, WORK


def command(tool, args):
    wrapper = Path.home()/'.codex'/'sem_janela.py'
    params = [sys.executable, str(wrapper), '--limite','900',tool,'-hide_banner','-loglevel','error']
    result = subprocess.run(params + list(map(str,args)),capture_output=True,check=True)
    if result.stderr:
        raise ValueError(result.stderr[:650])
    return result.stdout


def inspect(name, ffmpeg, ffprobe):
    source = WORK/'Teste.mp4' if name == 'Teste' else OUT/f'Rastro-MX-Copa-{name}.mp4'
    timeline = json.loads((WORK/f'{name}.json').read_text(encoding='utf8'))
    frames = timeline['frames']
    meta = json.loads(command(ffprobe,[
        '-show_entries','format=size,duration:stream=codec_type,codec_name,width,height,channels,sample_rate,nb_frames,r_frame_rate,duration,pix_fmt,color_space,start_time:chapter=start_time,end_time:chapter_tags=title',
        '-of','json',source]))
    video, = [s for s in meta['streams'] if s['codec_type']=='video']
    audio, = [s for s in meta['streams'] if s['codec_type']=='audio']
    assert video['codec_name']=='h264' and video['r_frame_rate']==f'{FPS}/1'
    assert video['width']==1920 and video['height']==1080
    assert int(video['nb_frames'])==frames and video['color_space']=='bt709' and video['pix_fmt']=='yuv420p'
    assert audio['codec_name']=='aac' and audio['channels']==2 and int(audio['sample_rate'])==RATE
    assert abs(float(video['duration'])-float(audio['duration']))<.0021
    assert abs(float(video['start_time'])-float(audio['start_time']))<.0021
    assert abs(float(video['duration'])-frames/FPS)<.0021
    assert len(meta['chapters'])==len(timeline['chapters'])
    for (timestamp,label), chapter in zip(timeline['chapters'],meta['chapters']):
        assert abs(timestamp/FPS-float(chapter['start_time']))<.0021
        assert label == chapter['tags']['title']
    assert abs(float(meta['chapters'][-1]['end_time'])-frames/FPS)<.0021
    # Detecta PTS descontínuos inclusive nos cortes das quatro gravações.
    pts = command(ffprobe, ['-select_streams','v:0','-show_entries','packet=pts_time','-of','csv=p=0',source])
    times = np.fromstring(pts.decode('ascii'),sep='\n')
    assert len(times)==frames
    timeline_error = float(np.max(np.abs(np.sort(times)-np.arange(frames)/FPS)))
    assert timeline_error<.0001, timeline_error
    wav = WORK/f'decodificado-{name}.wav'
    command(ffmpeg, ['-xerror','-nostdin','-y','-threads','7','-i',source,
                     '-map','0:v:0','-f','null','-','-map','0:a:0','-c:a','pcm_f32le',wav])
    pcm,sr = sf.read(wav,dtype='float32')
    assert sr==RATE and pcm.shape[1]==2
    duration=len(pcm)/sr
    assert abs(duration-frames/FPS)<.025
    rms = 20*math.log10(float(np.std(pcm)))
    peak = 20*math.log10(float(np.max(np.abs(pcm))))
    short = pcm[sr//4:-sr//4]
    short = short[:len(short)//4800*4800].reshape(-1,4800,2)
    dropout = int(np.sum(np.max(np.abs(short),axis=(1,2))<.0002))
    assert -27<rms<-11 and -12<peak<-.35 and dropout==0
    assert np.abs(pcm[:,0]-pcm[:,1]).max()>.01
    # Compara janelas do master com o áudio AAC já decodificado.
    sim = []
    with sf.SoundFile(WORK/f'{name}.wav') as ref:
        for n in range(1, int(duration)-2, 7):
            ref.seek(n*sr)
            x = ref.read(sr,dtype='float32').flatten()
            y = pcm[n*sr:n*sr+sr].flatten()
            sim.append(float(np.dot(x,y)/(np.linalg.norm(x)*np.linalg.norm(y))))
    assert min(sim)>.93,min(sim)
    digest=hashlib.sha256()
    with source.open('rb') as f:
        for block in iter(lambda:f.read(1024**2),b''):
            digest.update(block)
    print(source.name,frames,'quadros',duration,'s RMS',round(rms,3),'pico',round(peak,3),
          'silêncios',dropout,'correlação mínima',round(min(sim),4),flush=True)
    return source.name,{'video':video,'audio':audio,'bytes':source.stat().st_size,'sha256':digest.hexdigest(),
                        'rmsDbfs':round(rms,3),'peakDbfs':round(peak,3),'silent100ms':dropout,
                        'maxVideoPtsErrorS':timeline_error,'minAudioCorrelation':min(sim),
                        'fullDecode':True,'chapters':meta['chapters'],'cuts':timeline['cuts']}


if __name__=='__main__':
    ff, probe = sys.argv[1:3]
    names = sys.argv[3:] or ['Previa','Completa']
    for name in names:
        key, summary = inspect(name,ff,probe)
        (WORK/f'{name}-audit.json').write_text(json.dumps({key:summary},ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    summary = {}
    (ROOT/'relatorios/eleven').mkdir(parents=True,exist_ok=True)
    for name in ['Previa','Completa']:
        part = WORK/f'{name}-audit.json'
        if part.exists():
            summary.update(json.loads(part.read_text(encoding='utf8')))
    if len(summary) == 2:
        (ROOT/'relatorios/eleven/videos-copa.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n',encoding='utf8')