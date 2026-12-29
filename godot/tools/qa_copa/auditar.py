"""Confira os resultados sem iniciar o jogo. Usa apenas a biblioteca padrão."""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import struct
import sys
import zlib
from itertools import groupby
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "relatorios" / "copa"
SUITES = ("routes", "rules", "cup", "modes", "solo", "ui", "menus", "transitions", "visual")
POINTS = (25, 20, 16, 13, 11, 10)
LENGTHS = (2000, 1800, 2200, 1400)


def require(ok: bool, reason: str) -> None:
    if not ok:
        raise ValueError(reason)


def close(a: float, b: float) -> bool:
    return math.isfinite(a) and math.isfinite(b) and abs(a - b) < 0.001


def signature(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def referenced(folder: Path, name: str, sha: str) -> Path:
    path = (folder / name).resolve()
    require(path.parent == folder and path.name == name, "Arquivo fora da pasta do ensaio")
    require(signature(path) == sha, f"Arquivo divergente {name}")
    return path


def audit_image(folder: Path, stem: str, data: dict) -> None:
    require(data["file"] == stem + ".png", f"Nome da captura {stem}")
    raw = referenced(folder, data["file"], data["sha256"]).read_bytes()
    require(raw[:8] == b"\x89PNG\r\n\x1a\n", f"Assinatura PNG {stem}")
    require(struct.unpack(">II", raw[16:24]) == (1920, 1080), f"Resolução {stem}")
    require([data["width"], data["height"]] == [1920, 1080], f"Metadados {stem}")
    offset, chunks = 8, []
    while offset < len(raw):
        size, kind = struct.unpack_from(">I4s", raw, offset)
        crc_at = offset + 8 + size
        checksum = struct.unpack_from(">I", raw, crc_at)[0]
        require(checksum == zlib.crc32(raw[offset + 4:crc_at]), f"Bloco PNG {stem}")
        chunks.append(kind)
        offset = crc_at + 4
    require(chunks[0] == b"IHDR" and b"IDAT" in chunks and chunks[-1] == b"IEND", f"PNG incompleto {stem}")


def audit_routes(data: dict) -> None:
    require(data["lengthM"] == sum(LENGTHS) and len(data["courses"]) == 4, "Distância da Copa")
    for stage, entry in enumerate(data["courses"]):
        filename = f"course_{stage}.json" if stage else "course.json"
        source = ROOT / "projeto" / "data" / filename
        require(signature(source) == entry["sha256"], f"Origem da pista {stage + 1} mudou")
        track = json.loads(source.read_bytes())
        coords = [(p["x"], p["z"]) for p in track["line"]]
        length = sum(math.dist(coords[i - 1], p) for i, p in enumerate(coords))
        require(len(coords) == entry["lengthM"] == LENGTHS[stage], f"Amostras na pista {stage + 1}")
        require(abs(length - entry["measuredPlanarLengthM"]) < 0.005, f"Distância na pista {stage + 1}")
        require(track["checkpoints"] == entry["postsM"] and len(entry["postsM"]) == 12, "Postos")
        require(len(track["jumps"]) == entry["jumps"] and len(track["pools"]) == entry["pools"], "Relevo e poças")
    pairs = data["pairs"]
    require({tuple(p["stages"]) for p in pairs} == {(a, b) for b in range(4) for a in range(b)}, "Pares de pistas")
    for compared in pairs:
        left, right = [data["courses"][i]["headingChangesRad"] for i in compared["stages"]]
        n = len(left)
        rms = min(math.dist(left, right[i:] + right[:i]) for i in range(n)) / math.sqrt(n)
        require(rms > 0.025 and close(math.degrees(rms), compared["minimumRmsTurnDifferenceDegrees"]), "Curvas e traçado")


def audit_rows(rows: list[dict]) -> None:
    require(len(rows) == 6 and {r["id"] for r in rows} == set(range(6)), "Participantes")
    require(len({r["number"] for r in rows}) == 6, "Números duplicados")
    require(rows == sorted(rows, key=lambda x: (x["time"], x["id"])), "Ordem de chegada")
    for pos, row in enumerate(rows):
        require(row["points"] == POINTS[pos], f"Pontos da posição {pos + 1}")
        require(row["time"] > 0 and math.isfinite(row["time"]), "Tempo inválido")


def audit_cup(cup: dict, completed: list[dict]) -> None:
    require(len(cup["results"]) == cup["round"] == len(completed) <= 4, "Número de etapas")
    total = {key: [0, 0, 0.0] for key in range(6)}
    for index, rows in enumerate(cup["results"]):
        audit_rows(rows)
        require(completed[index]["stage"] == index, "Etapa fora de sequência")
        for place, row in enumerate(rows):
            orig = completed[index]["results"][place]
            require(row["id"] == orig["id"] and close(row["time"], orig["time"]), "Histórico alterado")
            score = total[row["id"]]
            score[0] += POINTS[place]
            score[1] += int(place == 0)
            score[2] += row["time"]
    order = sorted(total, key=lambda key: (-total[key][0], -total[key][1], total[key][2], key))
    require([row["id"] for row in cup["standings"]] == order, "Classificação ou desempate")
    for row in cup["standings"]:
        points, wins, seconds = total[row["id"]]
        require((points, wins) == (row["points"], row["wins"]) and close(seconds, row["time"]), "Total da classificação")


def audit_race(folder: Path, race: dict, bests: list[float]) -> None:
    key, index, time = race["id"], race["stage"], race["elapsed"]
    require(race["lengthM"] == LENGTHS[index] and time > 0, key + " · distância e tempo")
    splits = race["splits"]
    require(len(splits) == 12 and min(splits) > 0 and close(sum(splits), time), key + " · setores")
    require(race["checkpoints"] == list(range(12)), key + " · ordem de postos")
    bests[index] = min(time, bests[index]) if bests[index] > 0 else time
    require(close(bests[index], race["best"]) and len(race["records"]) == 4, key + " · recorde")
    require(all(close(a, b) for a, b in zip(bests, race["records"])), key + " · recordes das outras pistas")
    trace = json.loads(referenced(folder, race["trace"], race["sha256"]).read_bytes())
    require(len(trace) == race["samples"] and trace, key + " · amostras")
    require([int(k) for k, _ in groupby(row["checkpoint"] for row in trace)] == list(range(12)), key + " · postos na telemetria")
    times = [row["ms"] for row in trace]
    require(times == sorted(times) and times[-1] <= time * 1000 + 1, key + " · relógio")
    if race["grid"]:
        audit_rows(race["results"])
        require(race["activePeak"] == 5 and race["overlapSamples"] == 0, key + " · presença e separação dos rivais")
        player = race["results"][race["position"] - 1]
        require(player["number"] == 27 and player["id"] == 0 and close(player["time"], time), key + " · piloto")
        numbers = {row["number"] for row in race["results"] if row["id"] != 0}
        require(race["rankMismatches"] == 0 and race["rankComparisons"] > 0, key + " · ultrapassagens")
        for sample in trace:
            rivals = sample["rivals"]
            require({r[0] for r in rivals} == numbers and len(rivals) == 5, key + " · pelotão")
            if 20 < sample["s"] < LENGTHS[index] - 20 and all(abs(r[1] - sample["s"]) > 0.3 for r in rivals):
                rank = 1 + sum(r[1] > sample["s"] for r in rivals)
                require(rank == sample["position"], key + " · posição no pelotão")
    else:
        require(not race["results"] and all(not t["rivals"] for t in trace), key + " · contrarrelógio")


def audit_transitions(report: dict) -> None:
    steps = report["transitions"]
    require([(s["stage"], s["action"]) for s in steps] == [(0, "championship"), (2, "stage2")], "Destinos de transição")
    for step in steps:
        key = step["action"]
        samples = step["samples"]
        alpha = [s["a"] for s in samples]
        require(alpha[0] == alpha[-1] == 0 and max(alpha) == 1 and min(alpha) == 0, key + " · opacidade")
        peak = alpha.index(1)
        before, after = alpha[:peak], alpha[peak + 1:]
        require(before == sorted(before) and max(before) > 0, key + " · entrada gradual")
        require(after == sorted(after, reverse=True) and any(0 < a < 1 for a in after), key + " · dissolução")
        phases = [phase for phase, _ in groupby(sample["phase"] for sample in samples)]
        require(phases == ["menu", "countdown"], key + " · sequência da transição")
        for shot in ("transicao", "largada", "corrida"):
            image = report["screenshots"][key + "-" + shot]
            require(image["stage"] == step["stage"], key + " · circuito")
            if shot == "corrida":
                require(image["phase"] == "running" and image["s"] >= 5 and image["speedKmh"] > 21.6, key + " · acelerador")
                require(image["assist"], key + " · assistência ligada por teclado")
            else:
                require(image["phase"] == "countdown" and image["elapsed"] == 0, key + " · largada parada")
                require(not image["assist"], key + " · freio manual ao iniciar")


def audit_solo(report: dict) -> None:
    ride, recovery = report["ride"], report["recovery"]
    require(ride["phase"] == "finish" and ride["checkpoints"] == list(range(12)), "Volta solo incompleta")
    require(len(ride["splits"]) == 12 and min(ride["splits"]) > 0 and close(sum(ride["splits"]), ride["elapsed"]), "Parciais solo")
    require(close(ride["elapsed"], ride["best"]), "Recorde solo")
    require(abs(recovery["offsetM"]) > 4.5 and recovery["elapsedS"] > 0.8, "Queda e penalidade")
    require(abs(recovery["returnS"] - 166.0) < 0.4 and recovery["collisionS"] > 166, "Recuperação no posto")
    for key in ("crash", "go", "gear", "splash", "landing", "gate", "finish"):
        require(report["audioEvents"][key] > 0, "Evento de áudio ausente " + key)


def audit_suite(base: Path, name: str, with_images: bool) -> dict:
    folder = (base / name).resolve()
    require(folder.parent == base, "Pasta de suíte inesperada")
    source = folder / "report.json"
    report = json.loads(source.read_bytes())
    require(report["suite"] == name and report["round"] == base.name, "Identificação do ensaio")
    require(report["status"] == "passed" and report["failed"] == 0, "O roteiro falhou")
    require(report["checks"] and all(c["ok"] for c in report["checks"]), "Verificações incompletas")
    require(report["physicsHz"] == 120 and report["audio"] == "Dummy", "Ambiente")
    require(report["testProfile"] == (name in {"rules", "cup", "modes"}), "Isolamento")
    if name == "routes":
        audit_routes(report["routes"])
    if name == "rules":
        require(report["syntheticFixtures"] and not report["races"], "Testes sintéticos")
    pictures = report["screenshots"]
    if name in {"visual", "menus", "transitions"}:
        require(pictures and report["renderer"] == "forward_plus" and report["driver"] == "vulkan", "Renderização")
    else:
        require(not pictures and report["display"] == "headless", "Ensaio sem janela")
    for stem, metadata in pictures.items():
        require(metadata["file"] == stem + ".png" and re.fullmatch("[0-9a-f]{64}", metadata["sha256"]), "Referência da imagem")
        require([metadata["width"], metadata["height"]] == [1920, 1080], "Metadados da imagem")
        if with_images:
            audit_image(folder, stem, metadata)
    if name == "transitions":
        audit_transitions(report)
    if name == "solo":
        audit_solo(report)
    if name == "menus":
        require(pictures["assistido"]["assist"] and pictures["largada-assistida"]["assist"], "Freio assistido na largada")
        require(not pictures["01-largada"]["assist"], "Volta ao modo manual")
    if name == "visual":
        require({"ultima-corrida", "classificacao-final", "menu-final"} <= pictures.keys(), "Fim da Copa")
        require(pictures["04-resultado"]["podium"] and pictures["podio-reaberto"]["podium"], "Cerimônia")
        require(not pictures["menu-final"]["podium"] and not pictures["copa-completa"]["podium"], "Saída da cerimônia")
        for index in range(4):
            for shot in ("largada", "pelotao", "pista", "resultado"):
                photo = pictures[f"{index + 1:02}-{shot}"]
                require(photo["stage"] == index and photo["cup"] and photo["grid"], "Cena de outra etapa")
                if shot == "pelotao":
                    require(len(set(photo["ridersInFrustum"])) >= 2, "Pelotão fora do enquadramento")
    races = report["races"]
    snapshots = {entry["label"]: entry for entry in report["snapshots"]}
    completed = []
    bests = [-1.0] * 4
    for race in races:
        audit_race(folder, race, bests)
        if race["championship"]:
            completed.append(race)
        audit_cup(snapshots[race["id"]]["cup"], completed)
    if name in {"cup", "visual"}:
        require(len(completed) == 4, "Copa incompleta")
        ranking = snapshots[completed[-1]["id"]]["cup"]["standings"]
        podium = report["podium"]
        require(podium["liftM"] > 0.3, "Entrega do troféu")
        require(podium["topThree"] == [{k: entry[k] for k in ("id", "name", "points")} for entry in ranking[:3]], "Pódio divergente")
        replay = snapshots["rever-podio"]
        require(replay["podium"] and replay["stage"] == 3 and replay["phase"] == "finish", "Revisão da premiação")
        audit_cup(replay["cup"], completed)
    if name == "cup":
        audit_cup(snapshots["retomar-primeira"]["cup"], completed[:1])
        audit_cup(snapshots["retomar-final"]["cup"], completed)
        require(snapshots["retomar-primeira"]["assist"] and not snapshots["retomar-final"]["assist"], "Preferência de frenagem")
    if name == "modes":
        require(len(completed) == 1 and min(bests) > 0, "Troca de modos incompleta")
        audit_cup(snapshots["apos-modos"]["cup"], completed)
    return {
        "reportSHA256": signature(source), "checks": len(report["checks"]), "photos": len(pictures),
        "races": len(races) + int(name == "solo"),
        "sectors": sum(len(r["splits"]) for r in races) + (12 if name == "solo" else 0),
        "distanceM": sum(r["lengthM"] for r in races) + (LENGTHS[0] if name == "solo" else 0),
        "gridRaces": sum(int(r["grid"]) for r in races),
        "sampledFrames": sum(r["frameChecks"] for r in races),
        "rankComparisons": sum(r["rankComparisons"] for r in races),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rodada", default="01")
    parser.add_argument("--suites", nargs="+", choices=SUITES, default=SUITES)
    parser.add_argument("--diagnose", action="store_true", help="Lê a pasta temporária de diagnóstico")
    parser.add_argument("--sem-imagens", action="store_true", help="Confere apenas os JSONs e a geometria no pacote sem PNGs")
    args = parser.parse_args()
    if not re.fullmatch(r"[\w-]{1,48}", args.rodada):
        parser.error("Identificador inválido")
    target = ROOT / ".work" / "copa" / "qa" / "diagnosticos" if args.diagnose else BASE
    base = (target / args.rodada).resolve()
    require(base.is_dir() and base.parent == target.resolve(), "Rodada não encontrada")
    data = {"round": args.rodada, "suites": {}, "errors": [], "checkPngFiles": not args.sem_imagens}
    original = base / "audit.json"
    if args.sem_imagens:
        require(original.is_file(), "É preciso incluir o audit.json da rodada completa")
        supplied = json.loads(original.read_bytes())
        require(supplied["passed"] and supplied["checkPngFiles"], "A rodada original não foi aprovada com os PNGs")
    for name in args.suites:
        try:
            result = audit_suite(base, name, not args.sem_imagens)
            if args.sem_imagens:
                require(result == supplied["suites"][name], "Resumo difere da rodada original")
            data["suites"][name] = result
        except (KeyError, OSError, ValueError, TypeError, IndexError, struct.error) as ex:
            data["errors"].append(f"{name} · {ex}")
    for key in ("checks", "photos", "races", "sectors", "distanceM", "gridRaces", "sampledFrames", "rankComparisons"):
        data[key] = sum(v[key] for v in data["suites"].values())
    data["passed"] = not data["errors"]
    data["verifiedPngFiles"] = 0 if args.sem_imagens else data["photos"]
    text = json.dumps(data, indent=2, ensure_ascii=False) + "\n"
    print(text)
    # A partial verification is useful while developing individual suites, but
    # cannot replace the full report preserved with the project.
    if set(args.suites) == set(SUITES) and data["passed"] and not args.sem_imagens:
        original.write_text(text, encoding="utf-8")
    return int(not data["passed"])


if __name__ == "__main__":
    sys.exit(main())
