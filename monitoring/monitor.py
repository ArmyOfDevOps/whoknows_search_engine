# Simple monitor: calls the whoknows app and logs status code, response time and number of results.
import csv
import sys
import time
from datetime import datetime

import requests

BASE = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8080"
OUT = sys.argv[2] if len(sys.argv) > 2 else "monitor_log.csv"

PAGES = ["/", "/about", "/login", "/register"]
SEARCHES = [
    "python", "flask", "sqlite", "docker", "git", "search engine", "version control",
    "REST API", "SQL injection", "what's docker", "python's syntax", "don't",
    "programmeringssprog", "søgemaskine", "versionsstyring", "webframework",
]

# wait for the app to start
for _ in range(50):
    try:
        requests.get(BASE + "/about", timeout=1)
        break
    except requests.ConnectionError:
        time.sleep(0.2)

rows = []
for path in PAGES:
    t = time.time()
    r = requests.get(BASE + path, timeout=5)
    rows.append([datetime.now().isoformat(timespec="seconds"), path, r.status_code, round((time.time() - t) * 1000), ""])

for q in SEARCHES:
    t = time.time()
    r = requests.get(BASE + "/api/search", params={"q": q}, timeout=5)
    ms = round((time.time() - t) * 1000)
    count = len(r.json()["search_results"]) if r.status_code == 200 else ""
    rows.append([datetime.now().isoformat(timespec="seconds"), "/api/search?q=" + q, r.status_code, ms, count])

with open(OUT, "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["time", "request", "status", "ms", "results"])
    w.writerows(rows)

for row in rows:
    print(*row, sep="  |  ")
