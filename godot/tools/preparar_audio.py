"""Edição offline de efeitos ElevenLabs SFX v3 para Rastro MX 2.1.

O projeto já contém todos os WAV. Para remontá-los, informe um diretório
com os originais do titular via --acervo ou use a organização do acervo local.
Não baixa arquivos, não gera sons por síntese nem faz requisições de API.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
import re
import tempfile
from functools import lru_cache
from pathlib import Path
import numpy as np
import soundfile as sf
from scipy import signal, ndimage

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT/'projeto'
HZ = 48000
CAT = json.loads((ROOT/'tools/eleven/acervo.json').read_text(encoding='utf8'))
assert CAT['provider'] == 'ElevenLabs' and CAT['model'] == 'eleven_text_to_sound_v3'
SOURCES = CAT['sources']
SCORE = '8f871abd8d268e2d3886774326da93ee3e8cfc5b710d3893ee72bbea604cb397'
sha = lambda path: hashlib.sha256(path.read_bytes()).hexdigest()
read_json = lambda path: json.loads(path.read_text(encoding='utf8'))
frames = lambda sec: round(HZ * sec)
rms = lambda x: float(np.sqrt(np.mean(np.square(x))))
db = lambda x: float(20*np.log10(max(1e-9,x)))
rng = np.random.default_rng(272027)
assets = {}
pins = set()
sources = {}
acervo = None
scratch = None

@lru_cache(maxsize=48)
def load(name):
    row = SOURCES[name]
    base = ROOT
    folder = acervo if acervo else base/row['library']
    path = folder/row['file']
    if not path.is_file() or sha(path)!=row['sha256']:
        raise ValueError(f'Arquivo ausente ou diferente da fonte catalogada: {name} ({row["file"]})')
    x, sr = sf.read(path,dtype='float64',always_2d=True)
    assert x.shape[1] in (1,2) and np.isfinite(x).all()
    sources[name] = {k:v for k,v in row.items() if k!='library'}
    return signal.resample_poly(x,HZ,sr,axis=0)

def gain(x,level):
    v = rms(x)
    assert v>1e-7 and np.isfinite(v)
    return x * (10**(level/20)/v)

def band(x,lo,hi,order=2):
    b = signal.butter(order,(lo,hi),btype='bandpass',fs=HZ,output='sos')
    return signal.sosfiltfilt(b,x,axis=0)

def cut(name,start,duration,speed=1.,limits=None,stereo=False):
    """Recorte estéreo ou central com mudança de velocidade e equalização."""
    pins.add(name)
    s = load(name)
    a, n = frames(start), frames(duration)
    b = a + round(n*speed)
    assert a>=0 and b<=len(s), (name,start,duration,speed,b/HZ,len(s)/HZ)
    x = s[a:b]
    if not stereo:
        x=x.mean(axis=1)
    elif x.shape[1] == 1:
        x=np.repeat(x,2,axis=1)
    if len(x)!=n:
        # Uma margem espelhada evita o degrau na borda de um corte curto.
        pad=min(512,len(x)//4)
        xp = np.pad(x,[(pad,pad)]+[(0,0)]*(x.ndim-1),mode='reflect')
        margin=max(1,round(pad/speed))
        x = signal.resample(xp,n+margin*2,axis=0)[margin:margin+n]
    if limits:
        x = band(x,*limits)
    return x

def taper(x,attack=.002,release=.015):
    x = x.copy()
    for y,t in ((x,attack),(x[::-1],release)):
        n=min(len(x),frames(t))
        a=np.linspace(0.,1.,n)
        y[:n]*=(a*a*(3.-2.*a)).reshape((-1,)+(1,)*(x.ndim-1))
    return x

def bed(name,at,sec,overlap,speed,limits,level,stereo=False):
    x = cut(name,at,sec+overlap,speed,limits,stereo)
    n = frames(sec)
    m = len(x)-n
    w = np.linspace(0,1,m).reshape((-1,)+(1,)*(x.ndim-1))
    x[:m] = np.sqrt(w)*x[:m]+np.sqrt(1-w)*x[n:]
    return gain(x[:n],level)

def put(dst,t,x,level,pan=0.,loop=True):
    """Superpõe um recorte. Varia apenas sua posição, panorama e ganho."""
    n=frames(t)
    ids = n+np.arange(len(x))
    if dst.ndim==2 and x.ndim==1:
        x = x[:,None]*np.sqrt([1.-pan,1.+pan])
    v=gain(x,level)
    if loop:
        assert len(x)<=len(dst)
        dst[ids%len(dst)]+=v
    else:
        count=min(len(x),len(dst)-n)
        assert n>=0 and count>0
        dst[n:n+count]+=v[:count]

def dynamics(x,amount=.25,loop=True):
    y = np.abs(x)
    if y.ndim==2:
        y=y.max(axis=1)
    # Um único envelope para o par estéreo, inclusive na emenda.
    mode = 'wrap' if loop else 'nearest'
    peaks=ndimage.maximum_filter1d(y,size=frames(.024),mode=mode)
    env=ndimage.uniform_filter1d(peaks,size=frames(.012),mode=mode)
    env=np.maximum(env,np.quantile(env,.30)+1e-8)
    return x/(env.reshape((-1,)+(1,)*(x.ndim-1))**amount)

def save(key,x,level,description,loop=False,group='',compression=.25,base_hz=None):
    assert pins and np.isfinite(x).all()
    x=x-x.mean(axis=0)
    if compression:
        x=dynamics(x,compression,loop)
    if loop:
        # O arquivo é circular. Escolhe para a emenda um trecho de baixa inclinação.
        dif=np.abs(x-np.roll(x,1,axis=0))
        if dif.ndim==2:
            dif=dif.max(axis=1)
        k=np.argmin(dif[:frames(.015)])
        x=np.roll(x,-k,axis=0)
    else:
        x=taper(x,.00065,min(.024,len(x)/HZ*.1))
    x=gain(x,level)
    if np.max(abs(x))>.87:
        # Limita picos isolados sem achatar o corpo dos sons.
        peaks=np.abs(x)
        if x.ndim==2:
            peaks=peaks.max(axis=1)
        mode='wrap' if loop else 'nearest'
        peaks=ndimage.maximum_filter1d(peaks,frames(.009),mode=mode)
        g=ndimage.uniform_filter1d(np.minimum(1.,.87/(peaks+1e-10)),frames(.004),mode=mode)
        x=x*g.reshape((-1,)+(1,)*(x.ndim-1))
    assert abs(x).max()<.89 and rms(x)>.02, (key,rms(x))
    relative = Path('audio')/group/(key+'.wav')
    p=scratch/relative
    p.parent.mkdir(exist_ok=True,parents=True)
    sf.write(p,x,HZ,subtype='PCM_16')
    pcm,s=sf.read(p,dtype='int16',always_2d=True)
    samples=pcm.astype(float)/32768.
    info={'file':relative.as_posix(),'label':description,'sources':sorted(pins),
          'loop':loop,'channels':pcm.shape[1],'rate':s,'frames':len(pcm),
          'sha256':sha(p),'pcmSha256':hashlib.sha256(pcm.astype('<i2').tobytes()).hexdigest(),
          'rmsDbfs':round(db(rms(samples)),3),'peakDbfs':round(db(abs(samples).max()),3)}
    if base_hz:
        info['pulsesPerSecond']=base_hz
    if loop:
        info['seam']=round(float(np.max(abs(samples[0]-samples[-1]))),7)
        assert info['seam']<.035,(key,info['seam'])
    assets[key]=info
    pins.clear()
    print(f"{key:14} {len(x)/HZ:7.3f}s {info['channels']}ch {info['rmsDbfs']:6.2f} dBFS {info['peakDbfs']:6.2f} peak",flush=True)


def cylinder(mode, hz, sec):
    """Um ataque de escapamento a cada duas voltas do virabrequim.
    Todos os ataques são recortes, inclusive as microvariações de combustão.
    """
    samples=round(hz*sec)
    assert samples*HZ==frames(sec)*hz
    # Tomadas sustentadas de tração e fluxo na admissão, em bandas distintas.
    drive=[.82,1.03,1.19][mode]
    period=1./hz
    x=bed('engine_hover_loop',.33+.26*mode,sec,.29,drive,(61,570+mode*260),-14+mode)
    x+=bed('nitro_loop',.21,sec,.21,[.85,1.10,1.24][mode],(64,1600),-15+mode)
    x+=bed('engine_turbine_high_loop',1.28,sec,.26,.68+.15*mode,(1380,5600),-26+mode*2.1)
    impacts=[]
    # Corpo do pulso, válvula de escape, estalo metálico e passagem de ar.
    for j in range(8):
        speed=[.82,.98,1.22][mode]*(1+(j-3.5)*.008)
        body=cut('landing',.0210+.00011*j,min(.052,period*1.40),speed,(44,365))
        pressure=cut('shunt_impact',.028+.00013*j,min(.029,period*.84),.78+.13*mode,(89,662))
        bark=cut('thunder_a',.124+.00045*j,min(.018,period*.73),.68+.096*mode,(280,1950))
        click=cut('nitro_boost',.019+.0021*j,min(.011,period*.42),.96+.039*j,(940,4580))
        air=cut('nitro_loop',.37+j*.435,min(.044,period*.85),.91+.01*j,(190,4100))
        impacts.append([taper(body,.002,.032),taper(pressure,.0012,.024),
                        taper(bark,.0009,.018),taper(click,.0005,.009),taper(air,.002,.035)])
    for i in range(samples):
        j=rng.integers(len(impacts))
        body,bump,bark,click,air=impacts[j]
        late=(.046,.023,.013)[mode]*rng.uniform(-1.,1.)
        t=(i+late)*period
        dbvar=rng.uniform(-1.7,1.1)+(0.48 if i%2==0 else -.48)
        put(x,t,body,-2.0+dbvar)
        put(x,t+.0016,bump,-4.8+dbvar)
        put(x,t+.0012,bark,-10.6+dbvar+mode*1.24)
        put(x,t+period*.51,click,-17+dbvar)
        put(x,t+.0006,air,-12.8+dbvar+.78*mode)
    return x

def bike():
    for mode,(key,hz,sec,level,description) in enumerate((
            ('idle',16,4.25,-16.5,'Motor em marcha lenta'),
            ('mid',32,2.875,-16.,'Motor em carga média e cinco pilotos em 3D'),
            ('high',80,2.4,-16.,'Motor em alta rotação'))):
        x=cylinder(mode,hz,sec)
        save(key,x,level,description,loop=True,compression=.16,base_hz=hz)
    # O abafador conserva o impacto grave mesmo quando o piloto fecha o gás.
    exhaust=bed('nitro_loop',.27,3.,.41,.89,(60,384),-15.)
    for j in range(96):
        at=j/32+rng.uniform(-.0003,.0003)
        pulse=cut('shunt_impact',.045+rng.uniform(-.00029,.0004),.025,.713+rng.uniform(-.015,.015),(39,361))
        blast=cut('thunder_a',.119+rng.uniform(-.0005,.0005),.018,.72,(140,854))
        put(exhaust,at,taper(pulse,.0011,.024),rng.uniform(-2.,.3))
        put(exhaust,at+.0014,taper(blast,.0008,.017),-8.+rng.uniform(-1.5,.9))
    save('exhaust',exhaust,-16.,'Pulsos do escapamento',True,'sinais',.22,32)
    # Linguetas, elos e ruído fino da transmissão.
    chain=bed('engine_hover_loop',.7,2.5,.17,.86,(310,1560),-12.)
    for i in range(160):
        at=i/64+rng.uniform(-.0005,.0005)
        part=cut('ui_upgrade_purchase',.095+.0012*(i%4),.012,.81+.033*(i%3),(450,3870))
        clank=cut('snap',.124+.00056*(i%7),.009,.52,(364,1850))
        put(chain,at,taper(part,.0009,.010),-3.+rng.uniform(-1.6,.5))
        put(chain,at+.004,taper(clank,.0006,.009),-7. if i%2 else -5.)
    save('chain',chain,-22.,'Corrente e transmissão',True,'sinais',.28,64)
    shift=np.zeros(frames(.226))
    for at,k,start,sec,speed,limits,level in [
        (0.,'ui_upgrade_purchase',.079,.089,1.01,(220,8200),-5.),
        (.014,'snap',.098,.119,.94,(137,7200),-6.),
        (.004,'shunt_impact',.015,.140,1.07,(51,278),-4.),
        (.055,'steel',.0,.108,1.49,(1700,7120),-14.),
        (.076,'ui_upgrade_purchase',.117,.068,.72,(260,7220),-9.)]:
        put(shift,at,taper(cut(k,start,sec,speed,limits),.001,.056),level,loop=False)
    save('gear',shift,-20.9,'Engate de marcha',compression=.09)


def stones(track, names, amount, speed, bandpass, level, dur=.080, start=.009, stereo=False):
    # Cortes de areia, lascas e lama em posições irregulares. A sequência é fixa.
    blocks=[]
    for n in range(19):
        key=names[n%len(names)]
        at=start+rng.uniform(0,.028)
        v=speed*rng.uniform(.80,1.22)
        size=dur*rng.uniform(.57,1.06)
        blocks.append(taper(cut(key,at,size,v,bandpass),.0013,.58*size))
    for j in range(amount):
        x=blocks[rng.integers(len(blocks))]
        strength=level+rng.uniform(-6,4)
        put(track,rng.uniform(0.,len(track)/HZ),x,strength,rng.uniform(-.83,.83) if stereo else 0.)

def terrain():
    sand=['areia1','areia2','areia3']
    rock=['pedra1','pedra2','pedra3']
    dirt=bed('sandstorm_loop',2.2,3.82,.31,.86,(89,1987),-9.)
    dirt+=bed('rain_loop',3.,3.82,.22,1.21,(1650,5690),-13.)
    stones(dirt,sand,127,.94,(121,2900),-10.)
    stones(dirt,sand,156,1.33,(1450,7060),-14.,.046)
    save('dirt',dirt,-19.3,'Pneu na terra batida e areia',True)
    gravel=bed('sandstorm_loop',.33,3.28,.23,1.43,(670,4410),-11.)
    stones(gravel,rock,90,1.69,(540,5890),-9.,.066)
    stones(gravel,sand+rock,203,2.03,(1580,9480),-10.,.038)
    save('gravel',gravel,-19.7,'Cascalho solto',True)
    grit=bed('drift_sparks_loop',.18,4.08,.14,.91,(3640,12100),-19.,True)
    stones(grit,rock,282,2.39,(2570,12700),-8.,.02,.015,True)
    stones(grit,sand,188,1.77,(3870,11800),-11.,.036,.026,True)
    save('grit',grit,-25.2,'Grãos e pedras contra a carenagem',True,'sinais',.14)
    mud=bed('mergulho',.29,3.32,.43,.93,(278,6190),-8.)
    mud+=bed('ondas',4.03,3.32,.4,.93,(560,3740),-16.)
    stones(mud,sand,109,.87,(129,2060),-15.,.095)
    stones(mud,['mergulho'],143,1.16,(865,7130),-12.,.071,.473)
    save('mud',mud,-22.9,'Lama e sulcos encharcados',True,compression=.38)
    skid=bed('sandstorm_loop',2.51,2.37,.24,1.25,(770,5610),-9.)
    skid+=bed('wall_scrape_loop',.14,2.37,.24,.71,(894,3710),-14.)
    skid+=bed('slipstream_loop',.14,2.37,.31,1.04,(1240,6610),-9.)
    stones(skid,sand,113,1.46,(621,5150),-13.,.046)
    save('skid',skid,-19.3,'Arrasto lateral do pneu traseiro',True,compression=.4)
    splash=np.zeros(frames(1.04))
    put(splash,0.,taper(cut('mergulho',.264,1.04,1.35,(136,9960)),.009,.51),-2.,loop=False)
    put(splash,.002,taper(cut('mergulho',.483,.53,1.57,(465,11960)),.004,.41),-4.,loop=False)
    put(splash,.007,taper(cut('water',22.04,.614,1.29,(160,6140)),.003,.39),-8.,loop=False)
    save('splash',splash,-21.25,'Passagem pelas poças da Serra',compression=.1)
    impact=np.zeros(frames(.515))
    put(impact,0.,taper(cut('landing',.009,.463,.84,(44,730)),.002,.215),-1.,loop=False)
    put(impact,.005,taper(cut('areia1',.004,.264,.84,(231,6390)),.002,.179),-6.,loop=False)
    put(impact,.018,taper(cut('snap',.109,.124,.83,(578,7870)),.001,.082),-7.,loop=False)
    put(impact,.086,taper(cut('pedra2',.001,.174,1.2,(175,3920)),.002,.122),-9.,loop=False)
    save('landing',impact,-21.3,'Suspensão na aterrissagem',compression=.06)
    fall=np.zeros(frames(.94))
    for at,k,a,n,spd,filt,level in [
        (0.,'shunt_impact',.012,.71,.897,(63,7440),-2.),
        (.075,'takedown',.123,.68,.94,(170,5860),-6.),
        (.016,'areia1',.003,.309,.65,(206,8130),-3.),
        (.221,'snap',.09,.29,.81,(295,8460),-5.),
        (.381,'pedra3',.006,.26,.77,(121,4270),-7.),
        (.497,'areia3',.0,.362,.84,(150,7280),-9.)]:
        put(fall,at,taper(cut(k,a,n,spd,filt),.001,.162),level,loop=False)
    save('crash',fall,-20.7,'Queda, impacto e raspagem no chão',compression=.13)
    low=taper(cut('landing',.012,.257,.8,(40,210)),.002,.203)
    low+=gain(taper(cut('shunt_impact',.052,.257,.92,(32,170)),.003,.218),db(rms(low))-6.)
    save('thump',low,-16.5,'Peso dos impactos e engates',False,'sinais',.07)


def air():
    rain=bed('rain_loop',.05,11.29,.45,1.,(565,12100),-7.,True)
    rain+=bed('rain_loop',1.35,11.29,.49,.851,(1650,11400),-5.,True)
    save('rain',rain,-20.5,'Chuva contínua na Serra',True,compression=.31)
    visor=bed('rain_loop',1.05,7.32,.37,1.23,(3130,13350),-14.,True)
    stones(visor,['rain_loop'],207,1.22,(1840,9850),-6.,.025,4.139,True)
    stones(visor,['mergulho'],69,1.45,(670,9600),-9.,.023,.522,True)
    save('drops',visor,-26.6,'Gotas contra a viseira',True,'sinais',.24)
    wind=bed('wind_loop',1.12,6.67,.49,.77,(60,710),-5.,True)
    wind+=bed('slipstream_loop',.16,6.67,.43,.451,(86,1630),-7.,True)
    wind+=bed('wind_loop',.14,6.67,.43,1.02,(925,4300),-18.,True)
    save('wind',wind,-19.3,'Vento relativo no capacete',True,compression=.36)
    valley=bed('sandstorm_loop',.12,16.58,.83,.658,(76,1590),-5.,True)
    valley+=bed('wind_loop',.23,16.58,.61,.401,(61,790),-10.,True)
    for i,(pos,side,level) in enumerate(((1.24,-.64,-15.),(6.71,.61,-18.),(12.32,-.31,-16.))):
        birds=cut('passaro'+str(1+i),.09,1.86,.88+.051*i,(1330,7250))
        put(valley,pos,taper(birds,.124,.28),level,side)
    save('valley',valley,-19.8,'Vale do Barro · vento seco e pássaros',True,'ambientes',.2)
    surf=bed('ondas',.34,24.84,1.03,1.055,(66,9300),-3.,True)
    surf+=bed('water',2.84,24.84,1.12,.943,(87,4620),-12.,True)
    surf+=bed('ondas',6.35,24.84,1.42,.795,(625,10400),-9.,True)[:,::-1]
    save('surf',surf,-19.05,'Dunas do Farol · arrebentação',True,'ambientes',.17)
    stands=bed('crowd_loop',.05,10.17,.53,.886,(152,9850),-3.,True)
    stands+=bed('crowd_loop',2.81,10.17,.47,.619,(81,1270),-10.,True)[:,::-1]
    put(stands,2.18,taper(cut('crowd_cheer',.49,4.52,1.078,(508,6880),True),.64,1.29),-12.)
    save('stands',stands,-19.45,'Arena da Pedreira · público na arquibancada',True,'ambientes',.19)

def cues():
    for name,title,k,a,n,spd,limits,rel,vol in [
        ('count','Contagem regressiva','countdown_beep',.027,.188,.832,(313,4410),.122,-16.2),
        ('go','Sinal de largada','countdown_go',.007,.512,1.082,(144,7010),.289,-17.3),
        ('gate','Passagem de setor','lap_chime',.045,.156,.846,(700,5890),.119,-15.7),
        ('finish','Bandeirada','lap_chime',.008,.827,1.084,(451,6310),.292,-17.6),
        ('hover','Navegação nos menus','ui_hover',.0,.078,.859,(600,9990),.049,-22.7),
        ('select','Confirmação nos menus','ui_click',.001,.181,1.068,(84,8990),.105,-17.8)]:
        x=taper(cut(k,a,n,spd,limits),.002,rel)
        if name=='select':
            put(x,.005,taper(cut('credits_tick',.0,.044,.91,(847,8880)),.0006,.026),db(rms(x))-7,loop=False)
        save(name,x,vol,title,False,'sinais',.11)


def publish():
    reference=GAME/'data/sound-assets.json'
    music=read_json(reference)['music']
    assert music['model']=='elevenlabs_music_v2_5' and music['jobId']=='87d2f0ba-a8e1-4076-9887-64f9f6211e87'
    assert sha(GAME/'audio/serra-da-neblina.mp3')==music['game']['sha256']
    wav=GAME/'audio/serra-loop.wav'
    assert sha(wav)==SCORE and sf.info(wav).frames==5440000
    pcm,s=sf.read(wav,dtype='int16',always_2d=True)
    assert s==HZ and pcm.shape==(5440000,2)
    music.update({'file':'audio/serra-da-neblina.mp3','service':'Higgsfield',
        'runtime':{'file':'audio/serra-loop.wav','sha256':SCORE,
        'pcmSha256':hashlib.sha256(pcm.astype('<i2').tobytes()).hexdigest(),
        'channels':2,'rate':HZ,'frames':len(pcm),'loop':True}})
    music.pop('source',None)
    assert len(assets)==27 and not pins and len(set(x['sha256'] for x in assets.values()))==27
    assert set(sources)==set().union(*(x['sources'] for x in assets.values()))
    manifest={'version':'2.1.0','provider':'ElevenLabs',
        'costs':{'newCredits':0,'newRequests':0,'historicalHiggsfieldMusic':17.44,
                 'historicalHiggsfieldRetiredEffects':29.40,'historicalHiggsfieldTotal':46.84},
        'music':music,'effectModel':CAT['model'],
        'method':'Edição de efeitos do acervo do titular. Cortes, velocidade, equalização, dinâmica, justaposição, panorâmica e mixagem. Os três regimes do motor usam pulsos montados com recortes de efeitos. Sem síntese de áudio, gerador externo ou som de reserva em tempo de execução.',
        'credits':'licenses/creditos.txt','sources':dict(sorted(sources.items())),
        'effects':dict(sorted(assets.items()))}
    # Somente depois de validar o conjunto inteiro, publicar os PCM e o manifesto.
    for d in assets.values():
        target=GAME/d['file']
        target.parent.mkdir(exist_ok=True,parents=True)
        if not target.exists() or sha(target)!=d['sha256']:
            os.replace(scratch/d['file'],target)
        importer=Path(str(target)+'.import')
        if importer.is_file():
            content=importer.read_text(encoding='utf8')
            content=re.sub(r'compress/mode=\d+','compress/mode=0',content)
            content=re.sub(r'edit/loop_mode=\d+','edit/loop_mode='+('2' if d['loop'] else '1'),content)
        else:
            content='[remap]\nimporter="wav"\ntype="AudioStreamWAV"\n[deps]\n'
            content+='source_file="res://'+d['file']+'"\n[params]\ncompress/mode=0\n'
            content+='edit/loop_mode='+('2' if d['loop'] else '1')+'\nedit/loop_begin=0\nedit/loop_end=-1\n'
        if not importer.exists() or content!=importer.read_text(encoding='utf8'):
            importer.write_text(content,encoding='utf8')
    reference.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print('ElevenLabs ·',len(assets),'efeitos a partir de',len(sources),'fontes. Música preservada.')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--acervo',type=Path,help='Pasta plana com os efeitos de origem do titular')
    acervo=parser.parse_args().acervo
    work=ROOT/'.work'
    work.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=work,prefix='sons-') as tmp:
        scratch=Path(tmp)
        bike()
        terrain()
        air()
        cues()
        publish()

