"""Writes the web pages the App Store asks for: privacy policy, terms, support.

The words come from the app itself (lib/content), so the two always agree.
Run from the project root after changing them:

    python tool/site/build.py

Pages land in site/. `firebase deploy --only hosting` publishes them.
"""

import html
import re
import shutil
from pathlib import Path

SITE = Path("site")
CONTENT = Path("lib/content")

LEAF = (
    '<svg viewBox="0 0 100 100" aria-hidden="true">'
    '<path d="M50 88C20 78 8 52 12 26c22 6 36 26 38 62z" opacity=".5"/>'
    '<path d="M50 88c30-10 42-36 38-62-22 6-36 26-38 62z" opacity=".5"/>'
    '<path d="M50 8c22 22 24 54 0 82C26 62 28 30 50 8z"/></svg>'
)

PAGE = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} · Thicket</title>
<link rel="stylesheet" href="/style.css">
</head>
<body>
<header><a href="/">{leaf}<span>Thicket</span></a><h1>{title}</h1></header>
<main>
{body}
</main>
<footer><a href="/support">Help</a><a href="/privacy">Privacy</a><a href="/terms">Terms</a></footer>
</body>
</html>
"""

CSS = """
@font-face{font-family:Lora;src:url(/fonts/Lora-Regular.ttf);font-display:swap}
@font-face{font-family:Inter;src:url(/fonts/Inter-Regular.ttf);font-display:swap}
@font-face{font-family:Inter;font-weight:600;src:url(/fonts/Inter-SemiBold.ttf);font-display:swap}
:root{color-scheme:light dark;--ground:#e6ebe5;--ink:#141d18;--soft:#4c5a52;--link:#177a4a;--canopy:#1f4a36}
@media(prefers-color-scheme:dark){:root{--ground:#0d1310;--ink:#edf2ee;--soft:#a5b2aa;--link:#45c486;--canopy:#19382a}}
*{box-sizing:border-box}
body{margin:0;background:var(--ground);color:var(--ink);font:17px/1.6 Inter,system-ui,sans-serif}
header{background:var(--canopy);color:#faf7ec;border-bottom-right-radius:96px;padding:28px max(24px,calc(50vw - 340px)) 44px}
header a{display:inline-flex;align-items:center;gap:10px;color:inherit;text-decoration:none;font-weight:600}
header svg{width:30px;fill:currentColor}
h1{font:400 clamp(34px,7vw,48px)/1.15 Lora,Georgia,serif;margin:28px 0 0;text-wrap:balance}
h2{font:400 25px/1.3 Lora,Georgia,serif;margin:40px 0 8px;text-wrap:balance}
main,footer{max-width:680px;margin:auto;padding:8px 24px}
main{min-height:50vh}
main p{margin:16px 0}
ul{padding-left:22px}li{margin:10px 0}
a{color:var(--link)}
footer{display:flex;gap:24px;padding:48px 24px}
"""


def dart_strings(source: str) -> str:
    """The value of a run of adjacent Dart string literals."""
    parts = re.findall(r"'((?:[^'\\]|\\.)*)'|\"((?:[^\"\\]|\\.)*)\"", source)
    return "".join(a or b for a, b in parts).replace("\\'", "'").replace('\\"', '"')


def linked(text: str) -> str:
    return re.sub(
        r"[\w.+-]+@[\w-]+\.\w+(?:\.\w+)*",
        lambda m: f'<a href="mailto:{m[0]}">{m[0]}</a>',
        html.escape(text, quote=False),
    )


def prose(text: str) -> str:
    out, items = [], []

    def close():
        if items:
            out.append("<ul>" + "".join(f"<li>{i}</li>" for i in items) + "</ul>")
            items.clear()

    for line in text.strip().splitlines():
        line = line.strip()
        if line.startswith("- "):
            items.append(linked(line[2:]))
            continue
        close()
        if line.endswith(":"):
            out.append(f"<h2>{linked(line[:-1])}</h2>")
        elif line:
            out.append(f"<p>{linked(line)}</p>")
    close()
    return "\n".join(out)


def main() -> None:
    links = (CONTENT / "app_links.dart").read_text(encoding="utf-8")
    email = re.search(r"supportEmail = '([^']+)'", links)[1]
    legal = (CONTENT / "legal_content.dart").read_text(encoding="utf-8")
    texts = {
        name: body.replace("$supportEmail", email)
        for name, body in re.findall(r"const String (\w+) = '''(.*?)'''", legal, re.S)
    }
    faq_source = (CONTENT / "faq_content.dart").read_text(encoding="utf-8")
    faq = re.findall(
        r"^  \(\n(    .*?),\n(    .*?),?\n  \),", faq_source, re.S | re.M
    )
    assert len(faq) == faq_source.count("\n  (\n"), "An FAQ entry was not read"

    pages = {
        "privacy": ("Privacy policy", prose(texts["privacyPolicyText"])),
        "terms": ("Terms", prose(texts["termsAndConditionsText"])),
        "support": (
            "Help",
            f"<p>Can't find it here? Write to {linked(email)}.</p>\n"
            + "\n".join(
                f"<h2>{linked(dart_strings(q))}</h2>\n<p>{linked(dart_strings(a))}</p>"
                for q, a in faq
            ),
        ),
        "index": (
            "Know what your plants need, and when",
            "<p>Thicket keeps track of watering, feeding and repotting for every "
            "plant you own, and reminds you once a day when something is due.</p>\n"
            '<p>Questions? See <a href="/support">Help</a>.</p>',
        ),
    }
    (SITE / "fonts").mkdir(parents=True, exist_ok=True)
    for font in ("Lora-Regular", "Inter-Regular", "Inter-SemiBold"):
        shutil.copy(f"assets/fonts/{font}.ttf", SITE / "fonts")
    (SITE / "style.css").write_text(CSS.strip() + "\n", encoding="utf-8")
    for name, (title, body) in pages.items():
        (SITE / f"{name}.html").write_text(
            PAGE.format(title=title, leaf=LEAF, body=body), encoding="utf-8"
        )
    print("Wrote", ", ".join(f"{n}.html" for n in pages))


main()
