"""Génère docs/donnees.js pour la démo web, à partir des fichiers du projet.

Sources versionnées : 01_inline.qvs, controles.json et README.md.
Source locale : logs/reprise/deploiements.csv, l'historique reconstitué des livraisons.

Lancer : python scripts/generer_demo.py
"""

import csv
import json
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent


def lire(chemin: str) -> str:
    return (RACINE / chemin).read_text(encoding="utf-8-sig")


def primes() -> list[dict]:
    script = lire("scripts/01_extract/01_inline.qvs")
    bloc = re.search(r"Primes:\s*LOAD \* INLINE \[\s*(.*?)\s*\];", script, re.S)
    lignes = [[c.strip() for c in x.split(",")] for x in bloc.group(1).splitlines()]
    return [dict(zip(lignes[0], ligne)) for ligne in lignes[1:]]


def reference() -> dict:
    controles = json.loads(lire("tests/reference/controles.json"))
    return {
        "lignes": controles["qualite"]["DQ01"]["attendu"],
        "centimes": controles["kpi_centimes"],
    }


def livraisons() -> list[dict]:
    contenu = lire("logs/reprise/deploiements.csv").splitlines()
    lignes = csv.DictReader(contenu, delimiter=";")
    executions: dict[str, dict] = {}
    for x in sorted(lignes, key=lambda x: x["timestamp_utc"]):
        cle = f"{x['run_id']}-{x['run_attempt']}"
        execution = executions.setdefault(
            cle, {"debut": x["timestamp_utc"], "env": {}}
        )
        execution["env"][x["environment"]] = x["deployment_status"] == "SUCCESS"
    return list(executions.values())


def promotion() -> list[dict]:
    texte = lire("README.md").split("### Détail par environnement", 1)[1]
    lignes = [x for x in texte.split("\n\n")[1].splitlines()][2:]
    cellules = [[c.strip() for c in x.strip("|").split("|")] for x in lignes]
    return [
        {"env": c[0], "job": c[1], "etl": c[3], "reporting": c[4], "dq": c[5]}
        for c in cellules
    ]


def main() -> None:
    donnees = {
        "primes": primes(),
        "reference": reference(),
        "livraisons": livraisons(),
        "promotion": promotion(),
    }
    contenu = json.dumps(donnees, ensure_ascii=False, indent=2)
    sortie = "// Fichier généré par scripts/generer_demo.py : ne pas modifier à la main.\n"
    sortie += f"window.DEMO = {contenu};\n"
    (RACINE / "docs/donnees.js").write_text(sortie, encoding="utf-8", newline="\n")
    total = sum(len(x["env"]) for x in donnees["livraisons"])
    print(f"{len(donnees['primes'])} primes, {total} livraisons")


if __name__ == "__main__":
    main()
