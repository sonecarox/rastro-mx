"""Gera os três eixos novos. Requer Python 3, NumPy e SciPy somente na autoria.

Execute este arquivo e depois rode bake_course.gd com -- 1 2 3.
Os pontos são (x, z, raio) em metros de projeto, antes do ajuste à extensão final.
"""
from pathlib import Path
import json
import math
import sys

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.interpolate import PchipInterpolator

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / 'projeto/data'
ORIGINAL = json.loads((DATA / 'course.json').read_text(encoding='utf-8'))
LENGTHS = {1:1800, 2:2200, 3:1400}

# Eixo local Y para cima, marcha inicial em -Z. Os raios definem a cadência.
POINTS = {
    1: [(0,0,0), (0,-160,56), (160,-330,75), (245,-233,35),
        (388,-370,40), (485,-295,50), (370,-150,36), (511,-50,67),
        (424,85,69), (302,26,90), (205,-109,38), (117,-45,38),
        (207,145,40), (0,120,50)],
    2: [(0,0,0), (0,-410,75), (175,-510,80), (375,-440,120),
        (490,-530,46), (592,-387,100), (465,-192,88), (292,-258,66),
        (223,-192,49), (356,-60,66), (483,38,59), (377,152,86),
        (170,70,90), (0,142,52)],
    3: [(0,0,0),(0,-196,23),(48,-196,23),(48,55,23),(96,55,23),
        (96,-150,27),(168,-180,32),(230,-151,25),(230,-68,25),
        (147,-55,25),(147,0,23),(230,20,23),(230,100,25),(0,100,27)],
}

def even(points, n):
    poly = np.vstack([points, points[0]])
    arcs = np.r_[0.0, np.linalg.norm(np.diff(poly,axis=0),axis=1).cumsum()]
    samples = np.arange(n) * arcs[-1] / n
    return np.array([np.interp(samples,arcs,c) for c in poly.T]).T, arcs[-1]

def route(stage):
    n = LENGTHS[stage]
    p = np.array(POINTS[stage], float)
    vertices = p[:,:2]
    pieces = []
    for i,(x,z,radius) in enumerate(p):
        if radius == 0:
            pieces.append(np.array([[x,z]]))
            continue
        u = vertices[i] - vertices[i-1]
        v = vertices[(i+1)%len(p)] - vertices[i]
        u /= np.linalg.norm(u)
        v /= np.linalg.norm(v)
        turn = math.atan2(u[0]*v[1]-u[1]*v[0],u@v)
        cut = radius * math.tan(abs(turn)*.5)
        start = vertices[i] - u*cut
        inward = np.sign(turn)*np.array([-u[1],u[0]])
        theta = np.linspace(0,abs(turn),max(3,int(abs(turn)*radius*8)))[:,None]
        arc = start + radius * (np.sin(theta)*u + (1-np.cos(theta))*inward)
        if (arc[0]-pieces[-1][-1])@u < 0:
            raise ValueError('Raios em conflito na curva %d' % i)
        pieces.append(arc)
    # Suavização periódica cria as transições de entrada e saída dos peraltes.
    rough, length = even(np.vstack(pieces),n*8)
    width = {1:9.5,2:14.5,3:4.8}[stage]
    smooth = gaussian_filter1d(rough,width*8*n/length,axis=0,mode='wrap')
    points, length = even(smooth,n)
    points = (points-points[0])*n/length
    delta = np.roll(points,-1,axis=0)-np.roll(points,1,axis=0)
    yaw = np.arctan2(delta[:,0],-delta[:,1])
    turn = np.angle(np.exp(1j*(np.roll(yaw,-1)-np.roll(yaw,1))))*.5
    return points, yaw, turn

def preview():
    for stage in LENGTHS:
        xy,yaw,turn = route(stage)
        print('Stage',stage,'min/max bounds',xy.min(axis=0),xy.max(axis=0),
              'radius min',1/np.abs(turn).max())
        for s in range(0,len(xy),25):
            x,z=xy[s]
            print('%4d %4d %4d %4d %5d' % (s,round(x),round(z),round(np.degrees(yaw[s])),
                                          round(1/turn[s]) if abs(turn[s])>.001 else 0))

PROFILE = {
    1: [(0,4),(32,4),(90,7),(187,14),(280,22),(337,21),(410,14),(472,11),
        (574,23),(661,27),(766,14),(873,4),(997,1),(1068,6),(1140,15),(1233,14),
        (1310,7),(1370,6),(1492,18),(1556,17),(1643,10),(1730,4),(1800,4)],
    2: [(0,12),(30,12),(110,6),(184,2.5),(285,2.8),(337,3.1),(402,5.9),
        (508,7.8),(631,4.4),(718,6.1),(835,12.8),(905,11.4),(1034,5.6),(1154,3.2),
        (1211,4),(1349,12.6),(1449,18),(1608,8.6),(1725,4),(1816,3.6),
        (1922,7.3),(2051,14.8),(2114,12.8),(2163,12),(2200,12)],
    3: [(0,0),(112,0),(182,.58),(264,0),(392,0),(448,.38),(492,0),(628,.33),
        (740,1.05),(831,0),(942,.77),(1054,.2),(1142,0),(1260,0),(1323,.46),(1368,0),(1400,0)]
}
GATES = {
    1: [0,150,284,441,562,690,834,958,1093,1274,1425,1594],
    2: [0,182,357,549,775,958,1126,1325,1530,1690,1823,1973],
    3: [0,141,238,342,459,569,657,766,854,981,1112,1273],
}
GRAVEL = {
    1: [[118,173],[372,463],[642,719],[775,854],[929,989],[1123,1168],
        [1308,1411],[1552,1595],[1657,1735]],
    2: [[161,216],[317,384],[547,590],[761,845],[968,1010],[1171,1272],
        [1352,1398],[1641,1710],[1791,1890],[2110,2160]],
    3: [[174,213],[249,285],[429,474],[609,691],[776,805],[917,964],
        [1029,1072],[1134,1179],[1298,1336]],
}
# Posição, altura, comprimento da subida e da descida, velocidade sugerida (km/h).
JUMPS = {
    1: [(75,1.6,12,19,74),(207,2.1,15,24,73),(331,1.22,10,16,54),
        (485,2.7,17,24,70),(620,1.1,10,16,55),(735,2.15,13,20,63),
        (874,1.9,13,21,68),(1005,1.1,10,15,53),(1133,1.65,12,18,60),
        (1226,2.8,18,26,68),(1359,.95,10,14,42),(1450,1.7,13,17,62),
        (1480,1.45,10,15,55),(1630,2.45,14,23,68)],
    2: [(115,1.7,16,24,95),(246,2.45,21,29,100),(430,1.5,14,22,82),
        (603,1.37,14,23,89),(727,.97,12,17,73),(884,1.8,16,23,76),
        (1042,2.02,18,26,90),(1226,1.55,16,20,80),(1438,1.35,15,19,84),
        (1495,1.20,14,20,86),(1555,1.57,17,22,82),(1854,1.32,15,23,86),
        (1919,1.30,15,22,77),(2015,1.56,16,22,74)],
    3: [(58,1.8,11,17,68),(105,2.2,13,19,65),
        (260,.90,7,11,49),(282,1.06,8,12,50),(304,.96,7,11,49),(326,.92,7,10,48),
        (364,1.74,10,16,60),(520,1.32,8,13,54),(549,1.53,9,14,52),
        (586,1.92,11,18,61),(686,1.13,9,13,55),(745,1.05,9,11,50),
        (815,1.26,9,13,50),(890,1.32,9,12,54),(1004,1.28,9,13,50),
        (1150,.84,6,10,47),(1168,.90,6,10,47),(1186,.84,6,10,47),
        (1231,2.2,13,19,64)],
}

def legal_margins(points, yaw):
    # Distância ao plano médio entre trechos, projetada em cada normal.
    # A sobreposição das bordas externas é ajustada em circuit.gd.
    n = len(points)
    axis = np.column_stack([np.cos(yaw),np.sin(yaw)])
    limits = np.full((n,2),95.0)
    for i in range(n):
        delta = points - points[i]
        norm = 2*(delta @ axis[i])
        dsq = (delta**2).sum(axis=1)
        # Evita erros de arredondamento entre amostras quase consecutivas.
        norm[np.arange(i-6,i+7)%n] = 0
        for side,x in enumerate((-norm,norm)):
            use = x > 0.001
            if use.any():
                limits[i,side]=min(95.0, (dsq[use]/x[use]).min())
    return limits

def perimeter(points, yaw, limits, height):
    # O terreno no encontro de dois braços da estrada deve ter a mesma
    # altura mesmo se um for descida e o outro for uma rampa de salto.
    axis = np.column_stack([np.cos(yaw), np.sin(yaw)])
    edge = np.minimum(limits * 1.025, 71.0) * [-1,1]
    rim = (points[:,None,:] + edge[:,:,None] * axis[:,None,:]).reshape(-1,2)
    smooth = gaussian_filter1d(height, 15.0, mode='wrap')
    target = []
    for q in rim:
        dsq = ((points[::5] - q)**2).sum(axis=1)
        weights = np.exp(-dsq / (2 * 31**2))
        target.append(round(float(weights @ smooth[::5] / weights.sum()),5))
    return target

def generate(stage):
    points,yaw,curve = route(stage)
    n = len(points)
    s = np.arange(n)
    limits = legal_margins(points,yaw)
    assert limits.min()>16.0, limits.min()
    u = 2*np.pi*s/n
    profile = np.array(PROFILE[stage],dtype=float)
    h = PchipInterpolator(profile[:,0],profile[:,1])(s)
    fade = np.clip((np.minimum(s,n-s)-24)/20,0,1)
    trill = {1:.16,2:.32,3:.028}[stage]
    h += (np.sin(u*24+.7)+.42*np.sin(u*46-1.55))*trill*fade
    for center,peak,up,down,_ in JUMPS[stage]:
        dx = s - center
        alpha = np.maximum(0,np.where(dx<0,1+dx/up,1-dx/down))
        h += peak*alpha**2*(1.5-.5*alpha)
    pitch = np.arctan((np.roll(h,-1)-np.roll(h,1))*.5)
    bank = -np.tanh(curve*36)*{1:.157,2:.121,3:.182}[stage]*fade
    width = {1:5.75,2:6.15,3:5.56}[stage]+.18*np.sin(5*u+.33)+.19*np.cos(11*u)
    width += np.minimum(.69,np.abs(curve)*21)
    width = 6.25+(width-6.25)*fade
    line=[]
    for i in range(n):
        surface = 'gravel' if any(a<=i<=b for a,b in GRAVEL[stage]) else 'soil'
        line.append(dict(s=i,x=round(points[i,0],8), y=round(h[i],8), z=round(points[i,1],8),
                         yaw=round(yaw[i],10),curve=round(curve[i],10),bank=round(bank[i],8),
                         halfWidth=round(width[i],7), pitch=round(pitch[i],9),surface=surface))
    data=dict(length=n,checkpoints=GATES[stage],pools=[],jumps=[row[:4] for row in JUMPS[stage]],
              ramps=[[row[0],row[-1]] for row in JUMPS[stage]],zones=dict(mud=[],gravel=GRAVEL[stage]),
              roadOffsets=[i*0.5 for i in range(-18,19)],marginOffsets=ORIGINAL['marginOffsets'],
              limits=limits.round(6).ravel().tolist(),line=line)
    if stage in (1,2):
        data['rimHeight'] = perimeter(points,yaw,limits,h)
    assert np.max(np.abs(pitch))<.37
    assert len(GATES[stage])==12 and all(min(abs(s-j[0]) for j in JUMPS[stage])>=14 for s in GATES[stage])
    print('Pista %d: %d m, cota %.2f a %.2f, inclinação %.1f graus, folga mínima %.2f m' %
          (stage,n,h.min(),h.max(),np.max(np.abs(pitch))*180/math.pi,limits.min()))
    dest = DATA / ('course_%d.json'%stage)
    dest.write_text(json.dumps(data,separators=(',',':'))+'\n',encoding='utf-8')

if __name__ == '__main__':
    if '--preview' in sys.argv:
        preview()
    else:
        for index in LENGTHS:
            generate(index)
