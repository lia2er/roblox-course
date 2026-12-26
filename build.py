#!/usr/bin/env python3
"""Збирає курс в один файл index.html, який працює без інтернету та сервера.

Запуск:  python3 build.py
"""
import base64
import gzip
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent
SRC = ROOT / "src"


def text(rel):
    return (SRC / rel).read_text(encoding="utf-8")


def b64(data):
    return base64.b64encode(data).decode("ascii")


def replace_once(data, old, new):
    if data.count(old) != 1:
        sys.exit(f"рушій змінився: очікувався один збіг для {old[:60]!r}, знайдено {data.count(old)}")
    return data.replace(old, new)


def engine():
    """luau-web розрахований на ES-модуль у вікні. Готуємо його для звичайного Web Worker."""
    lib = (SRC / "vendor/Luau.Web.Asyncify.js").read_bytes()
    lib = replace_once(lib, b"export default Module;", b"self.LuauModule=Module;")
    lib = replace_once(lib, b"ENVIRONMENT_IS_WEB=!!globalThis.window;", b"ENVIRONMENT_IS_WEB=true;")
    lib = replace_once(lib, b"ENVIRONMENT_IS_WORKER=!!globalThis.WorkerGlobalScope;", b"ENVIRONMENT_IS_WORKER=false;")
    lib = lib.replace(b"import.meta.url", b"self.location.href")
    glue = text("vendor/luau-web.js")
    body = glue[glue.index("var Luau = {"):glue.index("export {")]
    glue = "(()=>{const InternalLuauWasmModule=self.LuauModule;\n" + body + "self.LuauState=LuauState;})();"
    return b64(gzip.compress(lib + b"\n;\n" + glue.encode(), 9, mtime=0))


def raw_block(block_id, body):
    """Вкладає довільний текст у <script type="text/plain">."""
    if re.search(r"</script|<!--", body, re.I):
        sys.exit(f"{block_id}: текст містить </script або <!--, вкласти його не можна")
    return f'<script type="text/plain" id="{block_id}">{body}</script>'


CYR = "U+0301,U+0400-045F,U+0490-0491,U+04B0-04B1,U+2116"
LAT = "U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+2000-206F,U+20AC,U+2122,U+2212"
FONTS = [("Onest", "onest-cyrillic", CYR), ("Onest", "onest-latin", LAT), ("JetBrains Mono", "jbmono-cyrillic", CYR), ("JetBrains Mono", "jbmono-latin", LAT)]


def fonts_css():
    return "\n".join(
        f'@font-face{{font-family:"{family}";font-weight:100 900;font-display:swap;'
        f'src:url(data:font/woff2;base64,{b64((SRC / "fonts" / (name + ".woff2")).read_bytes())}) format("woff2");unicode-range:{rng}}}'
        for family, name, rng in FONTS)


def join(folder, pattern):
    return "\n".join(p.read_text(encoding="utf-8") for p in sorted((SRC / folder).glob(pattern)))


def main():
    parts = {
        "STYLE": fonts_css() + "\n" + text("style.css"),
        "BLOCKS": "\n".join([
            raw_block("src-lessons", join("lessons", "*.md")),
            raw_block("src-cheatsheet", text("cheatsheet.md")),
            raw_block("src-sim", join("sim", "*.luau")),
            raw_block("src-worker", text("worker.js")),
            raw_block("src-engine", engine()),
        ]),
        "VIEWER": text("viewer.js"),
        "APP": text("app.js"),
    }
    html = re.sub(r"\{\{(\w+)\}\}", lambda m: parts[m.group(1)], text("template.html"))
    out = ROOT / "index.html"
    out.write_text(html, encoding="utf-8")
    print(f"{out.name}: {out.stat().st_size / 1024:.0f} КБ")


if __name__ == "__main__":
    main()
