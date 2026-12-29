"""Confere arquivos, pontos de repetição e procedência do áudio local."""
import argparse
from pathlib import Path
import hashlib
import json
import wave
import re

ROOT=Path(__file__).resolve().parents[2]
GAME=ROOT/'projeto'

def read(p):
    return json.loads(p.read_text(encoding='utf8'))

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def verify(library=False):
    meta=read(GAME/'data/sound-assets.json')
    cat=read(ROOT/'tools/eleven/acervo.json')
    assert cat['provider']==meta['provider']=='ElevenLabs'
    assert cat['model']==meta['effectModel']=='eleven_text_to_sound_v3'
    assert meta['music']['model']=='elevenlabs_music_v2_5'
    assert meta['music']['jobId']=='87d2f0ba-a8e1-4076-9887-64f9f6211e87'
    assert meta['costs']['newRequests']==0 and meta['costs']['newCredits']==0
    assert len(meta['effects'])==27 and len(meta['sources'])==37
    assert set(cat['sources'])==set(meta['sources'])
    linked=set()
    for item in meta['effects'].values():
        assert item['sources']
        linked.update(item['sources'])
    assert linked==set(meta['sources'])
    for name,src in meta['sources'].items():
        entry=cat['sources'][name]
        assert src=={k:v for k,v in entry.items() if k!='library'}
        assert re.fullmatch('[a-f0-9]{64}',src['sha256']) and src['evidence']
        if library:
            base=ROOT
            p=base/entry['library']/entry['file']
            assert p.is_file() and sha(p)==entry['sha256'],name
    uploads={key:item for key,item in meta['effects'].items()}
    uploads['music']=meta['music']['runtime']
    expected={item['file'] for item in uploads.values()}
    assert len(expected)==28
    assert {p.relative_to(GAME).as_posix() for p in GAME.rglob('*.wav') if '.godot' not in p.parts}==expected
    for name in ['vento_seco','arrebentacao','arquibancada']:
        assert not (GAME/f'weather/{name}.res').exists()
    assert sha(GAME/meta['music']['file'])==meta['music']['game']['sha256']
    assert len({x['sha256'] for x in uploads.values()})==len(uploads)
    for key,d in uploads.items():
        path=GAME/d['file']
        assert sha(path)==d['sha256'],key
        with wave.open(str(path),'rb') as w:
            assert w.getsampwidth()==2 and w.getframerate()==d['rate']==48000
            assert w.getnchannels()==d['channels'] and w.getnframes()==d['frames']
            data=w.readframes(w.getnframes())
        assert hashlib.sha256(data).hexdigest()==d['pcmSha256'],key
        imp=Path(str(path)+'.import').read_text(encoding='utf8')
        assert 'compress/mode=0' in imp and 'edit/loop_mode='+('2' if d['loop'] else '1') in imp,key
        if d['loop'] and key!='music':
            frame=2*d['channels']
            seam=max(abs(int.from_bytes(data[i:i+2],'little',signed=True)-
                         int.from_bytes(data[len(data)-frame+i:len(data)-frame+i+2],'little',signed=True))
                     for i in range(0,frame,2))/32768
            assert seam<.035 and abs(d['seam']-seam)<1.e-6,key
    summary={'version':meta['version'],'effects':len(meta['effects']),'music':1,
             'sources':len(linked),'sourcesCompared':bool(library),'loops':sum(bool(x['loop']) for x in uploads.values()),
             'wavHashesChecked':len(uploads),'pcmHashesChecked':len(uploads),
             'generatedIds':sum(bool(x.get('generation_id')) for x in meta['sources'].values()),
             'checkedLicenseReferences':len(meta['sources']),'cost':meta['costs']['newCredits']}
    for target in ('fonte','exe'):
        p=ROOT/'relatorios/eleven'/f'{target}-eleven.json'
        if p.exists():
            check=read(p)
            assert not check['failures'] and check['players']==33
            assert {k:v['pcmSha256'] for k,v in check['samples'].items()}=={k:v['pcmSha256'] for k,v in uploads.items()}
            summary[target]=len(check['samples'])
    return summary

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--biblioteca',action='store_true',help='Confere também os 37 arquivos originais do titular')
    cli.add_argument('--saida',type=Path)
    args=cli.parse_args()
    result=verify(args.biblioteca)
    print(json.dumps(result,ensure_ascii=False))
    if args.saida:
        args.saida.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf8')

