"""Finds a freely licensed photo for every species in species.json.

    pip install pillow
    python tool/species/photos.py <cache folder>

Writes assets/species/<n>.webp (square, 480 px) and assets/data/photos.json
with who took each one, the licence and where it came from. The app shows
that credit, which these licences require.

The photo is the species' first freely licensed one on iNaturalist, or failing
that the lead image of its Wikipedia article. Both are chosen by people, but
not always well: look through the result, then list bad ones in
photo_choices.psv, as
    species|3            to use iNaturalist's third usable photo
    species|obs:123      the first photo of an iNaturalist observation
    species|wiki         to use Wikipedia's
    species|File.jpg     to use that file from Wikimedia Commons
    species|none         to have no photo
"""
import concurrent.futures as cf, html, io, json, pathlib, re, sys, time, urllib.error, urllib.parse, urllib.request
from PIL import Image, ImageOps

HERE = pathlib.Path(__file__).parent
ASSETS = HERE.parents[1] / "assets"
CACHE = pathlib.Path(sys.argv[1]); CACHE.mkdir(parents=True, exist_ok=True)
AGENT = {"User-Agent": "plant-image-fetch/1.0"}
FREE = re.compile(r"^(cc0|cc[ -]by([ -]sa)?([ -]\d.*)?|public domain|pd.*|no restrictions)$", re.I)


def get(url, binary=False):
    key = CACHE / re.sub(r"\W+", "_", url)[-150:]
    if key.exists():
        data = key.read_bytes()
    else:
        if "api.inaturalist" in url or "wikimedia" in url:
            time.sleep(1.1)  # both ask for no more than about one a second
        for attempt in range(9):
            try:
                with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=40) as r:
                    data = r.read()
                break
            except urllib.error.HTTPError as e:
                if e.code == 404 or attempt == 8:
                    raise
                wait = min(int(e.headers.get("Retry-After") or 0) or 5 * 2 ** attempt, 60)
                print("  asked to wait", wait, "s:", e.code, url[:90], flush=True)
                time.sleep(wait)
            except Exception:
                if attempt == 8:
                    raise
                time.sleep(min(2 ** attempt, 30))
        key.write_bytes(data)
    return data if binary else json.loads(data)


def api(site, **q):
    return get(f"https://{site}/w/api.php?" + urllib.parse.urlencode({"format": "json", "formatversion": 2, "action": "query", **q}))


def text(v):
    v = html.unescape(re.sub(r"<[^>]*>", " ", v or ""))
    return re.sub(r"\s+", " ", v).strip()


def chunks(xs, n):
    return [xs[i:i + n] for i in range(0, len(xs), n)]


def lead_images(names):
    """name -> Commons file name of its Wikipedia article's lead image."""
    found = {}
    for part in chunks(names, 50):
        q = api("en.wikipedia.org", titles="|".join(part), redirects=1, prop="pageimages", piprop="name", pilimit=50).get("query", {})
        step = {r["from"]: r["to"] for k in ("normalized", "redirects") for r in q.get(k, [])}
        image = {p["title"]: p.get("pageimage") for p in q.get("pages", [])}
        for n in part:
            t = n
            while t in step and step[t] != t:
                t = step[t]
            # A species redirected to its genus shows some other plant.
            if image.get(t) and not (" " not in t and t == n.split()[0]):
                found[n] = image[t]
    return found


def commons(files):
    """file name -> its picture address, credit and licence, if it is free to use."""
    out = {}
    files = sorted(set(files))
    # More than ten at a time comes back incomplete, and sometimes ten do too.
    for part in (p for n in (10, 3) for p in chunks([f for f in files if f not in out], n)):
        q = api("commons.wikimedia.org", titles="|".join("File:" + f for f in part), prop="imageinfo", iiprop="url|extmetadata|mime", iiurlwidth=960)["query"]
        back = {r["to"]: r["from"] for r in q.get("normalized", [])}
        for p in q["pages"]:
            if not p.get("imageinfo"):
                continue
            i = p["imageinfo"][0]; m = i.get("extmetadata", {})
            lic = text(m.get("LicenseShortName", {}).get("value"))
            if i.get("mime") not in ("image/jpeg", "image/png", "image/webp") or not FREE.match(lic):
                continue
            f = back.get(p["title"], p["title"])[5:]
            out[f.replace("_", " ")] = {"url": (i.get("thumburl") or i["url"]).split("?")[0], "by": text(m.get("Artist", {}).get("value"))[:70] or "Unknown", "license": lic, "page": i["descriptionurl"]}
    return out


def inat_ids(names):
    """name -> iNaturalist taxon id."""
    def find(name):
        plain = name.lower().replace("× ", "").replace("×", "")
        hits = get("https://api.inaturalist.org/v1/taxa?" + urllib.parse.urlencode({"q": plain, "per_page": 10, "iconic_taxa": "Plantae"}))["results"]
        for same in (lambda h: h["name"].lower().replace("× ", ""), lambda h: (h.get("matched_term") or "").lower()):
            for h in hits:
                if same(h) == plain:
                    return h["id"]
    with cf.ThreadPoolExecutor(1) as pool:
        return {n: i for n, i in zip(names, pool.map(find, names)) if i}


CODES = {"cc0": "CC0", "cc-by": "CC BY", "cc-by-sa": "CC BY-SA", "pd": "Public domain"}


def inat_photo(p):
    return {"url": re.sub(r"/square\b", "/large", p["url"]), "by": re.sub(r"^\(c\) |, (some|no) rights reserved.*$", "", p.get("attribution") or "")[:70] or "Unknown",
            "license": CODES[p["license_code"]], "page": f"https://www.inaturalist.org/photos/{p['id']}"}


def from_observation(number):
    p = get(f"https://api.inaturalist.org/v1/observations/{number}")["results"][0]["photos"][0]
    return inat_photo(p) if p.get("license_code") in CODES else None


def inat_photos(ids):
    """taxon id -> its freely licensed photos, best first."""
    out = {}
    for part in chunks(sorted(set(ids)), 30):
        for t in get("https://api.inaturalist.org/v1/taxa/" + ",".join(map(str, part)))["results"]:
            out[t["id"]] = [inat_photo(tp["photo"]) for tp in t.get("taxon_photos", []) if tp["photo"].get("license_code") in CODES]
    return out


species = json.loads((ASSETS / "data/species.json").read_text("utf8"))
choices = {}
if (HERE / "photo_choices.psv").exists():
    for line in (HERE / "photo_choices.psv").read_text("utf8").splitlines():
        if line and not line.startswith("#"):
            k, v = line.split("|", 1); choices[k.strip()] = v.strip()

names = [s["name"] for s in species]
ids = inat_ids(names)
missing = [x for s in species if s["name"] not in ids for x in s["synonyms"]]
ids |= inat_ids([x for x in missing if x not in ids])
photos = inat_photos(ids.values())


def from_inat(s, nth=1):
    for n in [s["name"], *s["synonyms"]]:
        got = photos.get(ids.get(n), [])
        if len(got) >= nth:
            return got[nth - 1]


wanted = {}
wiki = [s for s in species if choices.get(s["name"]) == "wiki" or (s["name"] not in choices and not from_inat(s))]
lead = lead_images(sorted({n for s in wiki for n in [s["name"], *s["synonyms"]]}))
for s in wiki:
    f = next((lead[n] for n in [s["name"], *s["synonyms"]] if n in lead), None)
    if f:
        wanted[s["name"]] = f
wanted |= {n: c for n, c in choices.items() if "." in c and not c.startswith("obs:")}
info = commons([f.replace("_", " ") for f in wanted.values()])


def small(url):
    """A Wikimedia picture at 500 px, one of the sizes they keep ready to serve."""
    if "/thumb/" in url:
        return re.sub(r"/\d+px-", "/500px-", url)
    head, name = url.rsplit("/", 1)
    return head.replace("/commons/", "/commons/thumb/") + f"/{name}/500px-{name}"


def one(s):
    name = s["name"]; c = choices.get(name, "")
    if c == "none":
        return name, None
    try:
        found = from_observation(c[4:]) if c.startswith("obs:") else info.get(wanted[name].replace("_", " ")) if name in wanted else from_inat(s, int(c) if c.isdigit() else 1)
        if not found:
            return name, None
        im = ImageOps.exif_transpose(Image.open(io.BytesIO(get(small(found["url"]) if "wikimedia" in found["url"] else found["url"], True)))).convert("RGB")
        im = ImageOps.fit(im, (480, 480), Image.LANCZOS)
        im.save(ASSETS / f"species/{-s['id']}.webp", quality=64, method=6)
        return name, found
    except Exception as e:
        print("  failed:", name, repr(e)[:150], flush=True)
        return name, None


(ASSETS / "species").mkdir(exist_ok=True)
with cf.ThreadPoolExecutor(6) as pool:
    result = dict(pool.map(one, [s for s in species if s["name"] not in wanted]))
for s in species:  # Wikimedia asks for one at a time
    if s["name"] in wanted:
        result[s["name"]] = one(s)[1]
credits = {str(s["id"]): result[s["name"]] for s in species if result[s["name"]]}
keep = {f"{-int(i)}.webp" for i in credits}
for f in (ASSETS / "species").iterdir():
    if f.name not in keep:
        f.unlink()
(ASSETS / "data/photos.json").write_text("{\n" + ",\n".join(f'"{k}":' + json.dumps(v, ensure_ascii=False, separators=(",", ":")) for k, v in credits.items()) + "\n}\n", "utf8", newline="\n")
print(f"{len(credits)} of {len(species)} have a photo, {sum((ASSETS / 'species' / k).stat().st_size for k in keep) / 1e6:.1f} MB")
print("none:", ", ".join(n for n in names if not result[n]))
