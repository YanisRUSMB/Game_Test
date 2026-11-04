"""Résume les mesures d'une ou plusieurs expériences.
Usage : python analyse.py [dossier_metrics]
Par défaut : %APPDATA%/Godot/app_userdata/Cobaye Roguelike/metrics
"""
import csv, glob, os, statistics, sys
from collections import defaultdict

folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.environ.get("APPDATA", ""), "Godot", "app_userdata", "Cobaye Roguelike", "metrics")

WARMUP_S = 3  # on ignore les premières secondes (connexions, chargement)


def pct(values, p):
    values = sorted(values)
    return values[min(len(values) - 1, int(len(values) * p))]


rtts = defaultdict(list)
for path in glob.glob(os.path.join(folder, "client_*.csv")):
    tag = os.path.basename(path).split("_")[1]
    with open(path, newline="") as f:
        rtts[tag] += [float(r["rtt_ms"]) for r in csv.DictReader(f)]

print(f"Dossier : {folder}\n")
print("LATENCE PERÇUE (client)")
print(f"{'expérience':<14}{'mesures':>9}{'moy.':>9}{'p50':>9}{'p95':>9}{'max':>9}  (ms)")
for tag, v in sorted(rtts.items()):
    if v:
        print(f"{tag:<14}{len(v):>9}{statistics.mean(v):>9.2f}{pct(v, .5):>9.2f}{pct(v, .95):>9.2f}{max(v):>9.2f}")

print("\nSERVEUR (moyennes après échauffement)")
print(f"{'expérience':<14}{'sessions':>9}{'intent/s':>10}{'logique':>10}{'mém.':>8}{'envoi':>10}{'envoi/joueur':>14}")
print(f"{'':<14}{'':>9}{'':>10}{'ms/s':>10}{'Mo':>8}{'Ko/s':>10}{'Ko/s':>14}")
for path in sorted(glob.glob(os.path.join(folder, "server_*.csv"))):
    tag = os.path.basename(path)[len("server_"):-4]
    with open(path, newline="") as f:
        rows = [r for r in csv.DictReader(f) if float(r["t_s"]) > WARMUP_S and int(r["sessions"]) > 0]
    if not rows:
        continue
    m = lambda k: statistics.mean(float(r[k]) for r in rows)
    sessions = m("sessions")
    print(f"{tag:<14}{sessions:>9.1f}{m('intents_per_s'):>10.1f}{m('logic_ms_per_s'):>10.3f}"
          f"{max(float(r['mem_static_mb']) for r in rows):>8.2f}{m('sent_kb_per_s'):>10.2f}{m('sent_kb_per_s') / sessions:>14.2f}")

print("\nPROCESSUS SERVEUR (vu par Windows, après échauffement)")
print(f"{'expérience':<14}{'mémoire Mo':>12}{'CPU % (1 cœur)':>17}")
for path in sorted(glob.glob(os.path.join(folder, "process_*.csv"))):
    tag = os.path.basename(path)[len("process_"):-4]
    with open(path, newline="") as f:
        rows = [r for r in csv.DictReader(f) if float(r["t_s"]) > WARMUP_S]
    if len(rows) < 2:
        continue
    mem = statistics.mean(float(r["working_set_mb"]) for r in rows)
    dt = float(rows[-1]["t_s"]) - float(rows[0]["t_s"])
    cpu = (float(rows[-1]["cpu_s"]) - float(rows[0]["cpu_s"])) / dt * 100
    print(f"{tag:<14}{mem:>12.1f}{cpu:>17.1f}")
