"""Transcodificação das tomadas e acabamento dos vídeos da Copa."""
import json
import subprocess
import sys
from pathlib import Path

from cortes import entire, WORK, OUT, FPS, RATE
from mixar import mix, sequence

SCALE = 'scale=in_range=pc:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv420p'
VIDEO = ('-c:v libx264 -threads 14 -preset medium -crf 18 -maxrate 32M -bufsize 64M -g 120 -pix_fmt yuv420p '
         '-profile:v high -colorspace bt709 -color_primaries bt709 -color_trc bt709').split()
AUDIO = ['-c:a','aac','-b:a','256k','-ar',str(RATE),'-metadata:s:a:0','language=por']


def encode(binary, options):
    wrapper = Path.home()/'.codex'/'sem_janela.py'
    cmd = [sys.executable,str(wrapper),'--limite','1500',binary,'-hide_banner','-y','-nostdin',
           '-loglevel','error','-threads','6','-filter_threads','4']
    subprocess.run(cmd+list(map(str,options)),check=True)


def stage(binary, i):
    src = WORK/f'etapa{i}.avi'
    _, start, count = entire(i)
    encode(binary,['-i',src,'-vn','-c:a','pcm_f32le',WORK/f'fx{i}.wav'])
    filters = (f'trim=start_frame={start}:end_frame={start+count},setpts=PTS-STARTPTS,{SCALE},'
               f'fade=t=in:s=0:n=12,fade=t=out:s={count-15}:n=15')
    encode(binary, ['-i',src,'-an','-vf',filters]+VIDEO+
           ['-video_track_timescale','60000','-frames:v',count,WORK/f'prova{i}.mp4'])


def finish(binary, name):
    meta = json.loads((WORK/f'{name}.json').read_text(encoding='utf8'))
    frames = meta['frames']
    output = OUT/f'Rastro-MX-Copa-{name}.mp4'
    if name == 'Completa':
        first = ['-f','concat','-safe','0','-i',WORK/'lista.ffconcat']
        codec = ['-c:v','copy']
    else:
        first = ['-f','mjpeg','-framerate',FPS,'-i',WORK/f'{name}.mjpeg']
        codec = ['-vf',f'{SCALE},fade=t=in:s=0:n=11,fade=t=out:s={frames-32}:n=32']+VIDEO
        if name == 'Teste':
            output = WORK/'Teste.mp4'
    OUT.mkdir(exist_ok=True,parents=True)
    other = ['-i',WORK/f'{name}.wav','-f','ffmetadata','-i',WORK/f'{name}.txt',
             '-map','0:v:0','-map','1:a:0','-map_metadata','2','-map_chapters','2']
    encode(binary,first+other+codec+AUDIO+['-movflags','+faststart','-video_track_timescale',60000,output])


if __name__ == '__main__':
    ff = sys.argv[1]
    for arg in sys.argv[2:]:
        if arg.isdigit():
            stage(ff, int(arg))
            continue
        if arg=='Teste':
            cuts = [(0,530,90),(0,1050,75),(1,600,135)]
            mix(cuts,arg)
            sequence(cuts, WORK/'Teste.mjpeg')
        else:
            assert arg in ['Previa','Completa']
            subprocess.run([sys.executable,'-X','utf8',str(Path(__file__).with_name('mixar.py')),arg], check=True)
        finish(ff,arg)