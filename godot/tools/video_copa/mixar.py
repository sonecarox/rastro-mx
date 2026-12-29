"""Monta a trilha local e os efeitos estéreo capturados pelo Movie Maker."""
import json
import sys
from pathlib import Path
import numpy as np
import soundfile as sf
from cortes import ROOT, WORK, FPS, RATE, SPF, TRACKS, read, sequence, entire


def mix(cuts, tag):
    score, sr = sf.read(ROOT/'projeto/audio/serra-loop.wav',dtype='float32')
    assert sr == RATE and score.shape == (5440000, 2)
    total_frames = sum(n for _, _, n in cuts)
    size = total_frames * SPF
    master = np.zeros((size,2),dtype=np.float32)
    levels = np.zeros(total_frames,dtype=np.float32)
    previous = -1
    chapters = []
    cursor = 0
    for stage, start, length in cuts:
        if stage != previous:
            data = read(stage)
            fx, sr = sf.read(WORK/f'fx{stage}.wav',dtype='float32')
            assert sr == RATE and fx.shape[1] == 2
            assert fx.shape[0] % SPF == 0 and np.isfinite(fx).all()
            assert np.max(np.abs(fx)) < 1. and np.std(fx) > .015
            chapters.append([cursor, TRACKS[stage]])
            previous = stage
        end = start + length
        idx = cursor * SPF
        count = length * SPF
        clip = fx[start*SPF:end*SPF].copy()
        assert len(clip) == count
        ramp_n = min(count//8, int(RATE*(.075 if tag=='Previa' else .18)))
        fade = np.sin(np.linspace(0.,np.pi/2,ramp_n, dtype='float32'))[:,None]
        clip[:ramp_n] *= fade
        clip[-ramp_n:] *= fade[::-1]
        master[idx:idx+count] = clip
        # Compensa a entrada dos motores e devolve destaque à música no pódio.
        race = data['markers']['countdown/race']
        line = data['finish']
        levels[cursor:cursor+length] = np.interp(
            np.arange(start, end),
            [0,race-12,race+14,race+195,race+237,line-3,line+42,line+1120],
            [.61,.61,.35,.36,.44,.44,.61,.61])
        cursor += length
        if stage == 3 and start < line < end:
            chapters.append([cursor - (end-line), 'Pódio da Copa Rastro'])
    assert cursor == total_frames
    if len(cuts) == 4:
        assert len(chapters) == 5
        for k in range(3):
            assert read(k+1)['times'][:-1] == read(k)['times']
    # A trilha não reinicia a cada corte. Suaviza a automação de ganho.
    kernel = np.hanning(27).astype('float32')
    levels = np.convolve(np.pad(levels,13,mode='edge'),kernel/kernel.sum(),mode='valid')
    # Calcula por blocos para manter o consumo de memória estável.
    master *= 1.07
    for i in range(0,size,len(score)):
        n = min(size-i, len(score))
        a = np.arange(n, dtype=np.float32)/SPF + (i/SPF)
        gain = np.interp(a,np.arange(total_frames),levels).astype('float32')
        master[i:i+n] += score[:n]*gain[:,None]
    master[:9600] *= np.linspace(0.,1.,9600,dtype='float32')[:,None]
    fade_n = 72000 if tag == 'Previa' else 100800
    master[-fade_n:] *= np.cos(np.linspace(0.,np.pi/2,fade_n,dtype='float32'))[:,None]
    scale = min(1.55, .846/np.max(np.abs(master)))
    master *= scale
    rms = 20*np.log10(np.std(master))
    peak = 20*np.log10(np.max(np.abs(master)))
    assert -26 < rms < -12 and -8 < peak < -1
    sf.write(WORK/f'{tag}.wav',master,RATE,subtype='PCM_24')
    title = 'Rastro MX • Copa Rastro' if tag == 'Completa' else 'Rastro MX • As quatro pistas da Copa'
    meta = [';FFMETADATA1','title='+title,'artist=Rastro MX',
            'comment=Godot 4.7.2 | Piloto de teste | Nível intermediário | Trilha Serra da Neblina']
    for k,(frame, label) in enumerate(chapters):
        end = chapters[k+1][0] if k+1<len(chapters) else total_frames
        meta += ['[CHAPTER]', f'TIMEBASE=1/{FPS}',f'START={frame}',f'END={end}',f'title={label}']
    (WORK/f'{tag}.txt').write_text('\n'.join(meta)+'\n',encoding='utf8')
    summary = {'frames':total_frames, 'cuts':cuts,'chapters':chapters,
               'peak':round(float(peak),3),'rms':round(float(rms),3)}
    (WORK/f'{tag}.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print(tag, total_frames,'quadros',total_frames/FPS,'s',chapters,'rms',rms,'pico',peak)


if __name__ == '__main__':
    mode = sys.argv[1]
    if mode == 'Completa':
        takes = [entire(i) for i in range(4)]
        (WORK/'lista.ffconcat').write_text("ffconcat version 1.0\n"+''.join(
            f"file 'prova{i}.mp4'\nduration {n/FPS:.6f}\n" for i, _, n in takes),
            encoding='ascii')
    elif mode == 'Previa':
        takes = json.loads(Path(__file__).with_name('previa.json').read_text(encoding='utf8'))
        sequence(takes, WORK/'Previa.mjpeg')
    elif mode == 'Teste':
        takes = [(0,20,140),(0,180,160),(0,480,300),(0,1060,300),(0,2265,200),(1,540,400),(1,5080,250),(1,6380,100)]
    else:
        raise ValueError(mode)
    mix(takes, mode)