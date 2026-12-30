"""Print the license texts of the components listed in a JSON file."""
import json
import pathlib
import re
import subprocess
import sys
import tempfile

LICENSE_FILE = re.compile(r"^(licen[sc]e|copying|copyright|notice)", re.IGNORECASE)
NOT_TEXT = {".hs", ".c", ".h", ".py", ".html", ".sh", ".m4", ".json"}
# Directories whose contents are never linked into a program.
NOT_LINKED = re.compile(r"^(tests?|testsuite|.*-tests(uite)?|bench(marks?)?|.*-benchmarks|examples?|docs?|contrib)$", re.IGNORECASE)


# Names nixpkgs uses for download sites, and their public addresses.
MIRRORS = {
    "mirror://gnu/": "https://ftp.gnu.org/gnu/",
    "mirror://hackage/": "https://hackage.haskell.org/package/",
}


def public_url(url):
    for mirror, address in MIRRORS.items():
        url = url.replace(mirror, address)
    return url


def is_linked(component, relative):
    folders = relative.parts[:-1]
    if any(NOT_LINKED.match(folder) for folder in folders):
        return False
    # The compiler's source also holds the compiler itself and its tools. Its
    # libraries are at libraries/<name>, or one level deeper.
    if component["kind"] == "compiler" and folders:
        return folders[0] == "rts" or (folders[0] == "libraries" and len(folders) <= 3)
    return True


def license_files(component, root):
    """License files of a component, as (path shown to the reader, text)."""
    for path in sorted(p for p in root.rglob("*") if p.is_file()):
        relative = path.relative_to(root)
        if not LICENSE_FILE.match(path.name) or path.suffix in NOT_TEXT:
            continue
        if not is_linked(component, relative):
            continue
        yield str(relative), path.read_text(encoding="utf-8", errors="replace").strip()


def license_comments(component, root):
    """Copyright comments from C sources, for a component without license files."""
    seen = set()
    for path in sorted(p for p in root.rglob("*") if p.suffix in (".c", ".h") and p.is_file()):
        if not is_linked(component, path.relative_to(root)):
            continue
        source = path.read_text(encoding="utf-8", errors="replace")
        for comment in re.findall(r"/\*(.*?)\*/", source, re.DOTALL):
            lines = [re.sub(r"^\s*\*? ?", "", line).rstrip() for line in comment.splitlines()]
            text = "\n".join(lines).strip(" -\n")
            if re.search(r"copyright|license", text, re.IGNORECASE) and text not in seen:
                seen.add(text)
                yield f"comment in {path.relative_to(root)}", text


def source_root(src, scratch):
    if src.is_dir():
        return src
    subprocess.run(["tar", "-xf", src, "-C", scratch], check=True)
    entries = list(scratch.iterdir())
    return entries[0] if len(entries) == 1 else scratch


def main():
    tool, listing = sys.argv[1:]
    components = json.loads(pathlib.Path(listing).read_text())
    print(f"Third-party software in {tool}\n")
    print(f"The {tool} executable contains code from the components below, linked")
    print("statically. Each is listed with its source and license texts.")
    seen, missing = {}, []
    for c in components:
        title = f"{c['name']} {c['version']}"
        print(f"\n\n{'=' * 78}\n{title} ({c['kind']})")
        if c["url"]:
            print(f"Source: {public_url(c['url'])}")
        print("=" * 78)
        with tempfile.TemporaryDirectory() as scratch:
            root = source_root(pathlib.Path(c["src"]), pathlib.Path(scratch))
            found = list(license_files(c, root)) or list(license_comments(c, root))
        if not found:
            missing.append(title)
        for path, text in found:
            print(f"\n--- {path}\n")
            if text in seen:
                print(f"(Same text as {seen[text]}.)")
            else:
                seen[text] = f"{path} of {title}"
                print(text)
    if missing:
        sys.exit("no license text found for: " + ", ".join(missing))


main()
