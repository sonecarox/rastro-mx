"""Cortes com precisão de quadros nos AVIs MJPEG do Movie Maker do Godot."""
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / '.work' / 'eleven' / 'filme'
OUT = ROOT / 'entregas' / 'ElevenLabs'
TRACKS = ['Serra da Neblina', 'Vale do Barro', 'Dunas do Farol', 'Arena da Pedreira']
FPS = 60
RATE = 48000
SPF = RATE // FPS


def read(stage):
    report = json.loads((WORK / f'etapa{stage}.json').read_text(encoding='utf8'))
    assert report['stage'] == stage and report['finish'] > 4000
    assert report['hits']['finish'] == 1 and report['hits']['gate'] == 11
    assert len(report['times']) == stage + 1
    return report


def entire(stage):
    first = 12
    # Mantém todos os quadros desde o menu da etapa até a classificação.
    # Finaliza no pódio da Arena, depois da consulta aos dois placares.
    limit = read(stage)['finish'] + (404 if stage < 3 else 1144)
    return (stage, first, ((limit-first)//6)*6)


class Avi:
    """O índice de cada tomada guarda os offsets de pares MJPEG e PCM."""
    def __init__(self, stage):
        self.file = (WORK / f'etapa{stage}.avi').open('rb')
        head = self.file.read(8192)
        assert head[0:4] == b'RIFF' and head[8:12] == b'AVI '
        movi = head.index(b'movi')
        self.file.seek(-524288, 2)
        tail = self.file.read()
        idx = tail.rindex(b'idx1')
        size, = struct.unpack_from('<I', tail, idx+4)
        assert size == len(tail)-idx-8
        table = struct.iter_unpack('<4sIII', tail[idx+8:])
        self.index = [(movi+offset+8, count) for kind, flags, offset, count in table if kind == b'00db']
        assert len(self.index) == size // 32
        assert len(self.index) > read(stage)['finish']

    def export(self, items, out):
        for i in items:
            pos, count = self.index[i]
            self.file.seek(pos)
            frame = self.file.read(count)
            assert frame[:2] == b'\xff\xd8' and len(frame) == count
            out.write(frame)

    def close(self):
        self.file.close()


def sequence(cuts, output):
    current, reader = -1, None
    with output.open('wb') as out:
        try:
            for stage, start, length in cuts:
                if current != stage:
                    if reader:
                        reader.close()
                    current = stage
                    reader = Avi(stage)
                assert start >= 0 and length > 0 and start + length <= len(reader.index)
                reader.export(range(start, start+length), out)
        finally:
            if reader:
                reader.close()


def notes(stage):
    data = read(stage)
    points = data['frames']
    previous = [None]*len(points[0])
    changes = {k:[] for k in [2, 3, 4, 5]}
    for p in points:
        for k in changes:
            if p[k] != previous[k]:
                if k != 3 or p[k]:
                    changes[k].append((p[0], p[k]) if k != 3 else p[0])
        previous = p
    print('Pista',stage,'FIM',data['finish'],'TEMPOS',data['times'][-1])
    for k,title in [(2,'POS'), (3,'AR'), (4,'PISO'), (5,'SETORES')]:
        print(title,changes[k])
    print('MARCAÇÕES',data['markers'])


if __name__ == '__main__':
    import sys
    idx = int(sys.argv[1])
    notes(idx)
    if len(sys.argv)>2:
        frames = [int(i) for i in sys.argv[2:]]
        sequence([(idx, frame, 1) for frame in frames], WORK / f'selecao{idx}.mjpeg')