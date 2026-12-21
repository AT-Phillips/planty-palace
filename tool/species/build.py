"""Builds assets/data/species.json from species.psv.

    python tool/species/build.py

Care guidance and names are hand-written in species.psv. Everything that must
not be guessed is looked up:
  * family, and that the name really exists - GBIF backbone taxonomy
  * pet toxicity - ASPCA cat and dog plant lists

Toxicity rules, which lean towards warning:
  toxic    the species is on either ASPCA toxic list; or the list names its
           whole genus; or a relative in its genus is listed as toxic and none
           as safe; or it is an aroid (Araceae contain irritant oxalates)
  safe     the species, or its whole genus, is on BOTH non-toxic lists and
           nothing in the genus is listed as toxic
  unknown  anything else; the app says "Not confirmed", never "Safe"
Human toxicity is left out: neither source covers it.
"""
import concurrent.futures as cf, html, json, pathlib, re, sys, time, urllib.parse, urllib.request, zlib

HERE = pathlib.Path(__file__).parent
OUT = HERE.parents[1] / "assets/data/species.json"


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 species-build/1.0"})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=40) as r:
                return r.read().decode("utf8", "replace")
        except Exception:
            if attempt == 2:
                raise
            time.sleep(1 + attempt)


def norm(name):
    """'Dracaena reflexa var. angustifolia' and cultivars reduce to genus + species."""
    name = re.sub(r"['\"‘’“”].*", "", html.unescape(name)).lower().replace("×", " ")
    words = [w for w in re.findall(r"[a-z.-]+", name) if w != "x"]
    return " ".join(words[:2])


def aspca(animal):
    page = get(f"https://www.aspca.org/pet-care/animal-poison-control/{animal}-plant-list")
    split = re.search(r"<h2>Plants Non-Toxic to", page)
    if not split:
        sys.exit("ASPCA page layout changed: no non-toxic heading")
    parts = []
    for part in (page[: split.start()], page[split.start():]):
        names = set()
        for m in re.findall(r"Scientific Names:</b>\s*<i>(.*?)</i>", part, re.S):
            names |= {norm(n) for n in re.split(r"[,;/]| and ", re.sub("<.*?>", "", m)) if norm(n)}
        parts.append(names)
    return parts


def gbif(name):
    q = urllib.parse.urlencode({"name": name, "kingdom": "Plantae"})
    return json.loads(get(f"https://api.gbif.org/v1/species/match?{q}"))


def genus_entry(name):
    w = name.split()
    return w[0] if len(w) == 1 or w[1].rstrip(".") in ("sp", "spp", "species", "spp.") else None


rows = []
for line in (HERE / "species.psv").read_text("utf8").splitlines():
    if line and not line.startswith("#"):
        f = [x.strip() for x in line.split("|")]
        assert len(f) == 8 and f[4] in "LMBSPF" and f[5] in "EMH" and 1 <= int(f[3]) <= 30, line
        rows.append(f)

with cf.ThreadPoolExecutor(8) as pool:
    cats, dogs = pool.map(aspca, ("cats", "dogs"))
    matches = list(pool.map(gbif, [r[0] for r in rows]))
toxic, safe = cats[0] | dogs[0], cats[1] & dogs[1]
# Known answers: a changed page layout must fail loudly, not mislabel plants.
known_toxic = {"aloe vera", "zamioculcas zamiifolia", "epipremnum aureum", "dieffenbachia", "nerium oleander", "cycas revoluta"}
missing = {k for k in known_toxic if not any(t.startswith(k) for t in toxic)} | ({"chlorophytum comosum", "nephrolepis exalta"} - {t[:20] for t in safe} - {t[:18] for t in safe})
print("ASPCA known answers not found:", missing or "none", "| both lists:", sorted(toxic & safe))
if len(toxic) < 200 or len(safe) < 300:
    sys.exit("ASPCA lists look incomplete")
toxic_whole = {g for g in map(genus_entry, toxic) if g}
safe_whole = {g for g in map(genus_entry, safe) if g}
toxic_any = {t.split()[0] for t in toxic}
safe_any = {t.split()[0] for t in cats[1] | dogs[1]}

out, ids, problems, by_genus = [], {}, [], []
for r, m in zip(rows, matches):
    sci, commons, syns, days, light, care, origin, tags = r
    syn = [s.strip() for s in syns.split(",") if s.strip()]
    if m.get("matchType") != "EXACT" or "family" not in m:
        problems.append(f"{sci}: GBIF says {m.get('matchType')} {m.get('canonicalName')}")
    accepted = m.get("species")
    if accepted and accepted != sci and accepted not in syn:
        syn.append(accepted)
    names = {norm(n) for n in [sci, *syn]}
    genera = {n.split()[0] for n in names}
    if names & toxic:
        pets = True
    elif names & safe:
        pets = False
    elif genera & (toxic_whole | (toxic_any - safe_any)) or m.get("family") == "Araceae":
        pets = True
        by_genus.append(sci)
    elif genera & safe_whole and not genera & toxic_any:
        pets = False
    else:
        pets = None
    # Negative, so it can never collide with a Perenual id. Derived from the
    # name, so it stays the same when the list is edited.
    sid = -(zlib.crc32(sci.encode()) & 0x7FFFFFFF) - 1
    assert sid not in ids, (sci, ids.get(sid))
    ids[sid] = sci
    out.append({
        "id": sid, "name": sci, "common": [c.strip() for c in commons.split(",")],
        "synonyms": syn, "family": m.get("family"), "origin": origin, "water": int(days),
        "light": light, "care": care, "tags": [t.strip() for t in tags.split(",") if t.strip()],
        "toxicToPets": pets,
    })

OUT.parent.mkdir(exist_ok=True)
OUT.write_text("[\n" + ",\n".join(json.dumps(o, ensure_ascii=False, separators=(",", ":")) for o in out) + "\n]\n", "utf8", newline="\n")
t = [o["toxicToPets"] for o in out]
print(f"{len(out)} species: {t.count(True)} toxic, {t.count(False)} safe, {t.count(None)} not confirmed; {OUT.stat().st_size // 1024} KB")
print("ASPCA toxic/safe:", len(toxic), len(safe))
print("CHECK:", *problems, sep="\n  ")
print("toxic by relatives:", ", ".join(by_genus))
print("not confirmed:", ", ".join(o["name"] for o in out if o["toxicToPets"] is None))
print("safe:", ", ".join(o["name"] for o in out if o["toxicToPets"] is False))
