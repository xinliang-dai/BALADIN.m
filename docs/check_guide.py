"""Build the guide and check local links, downloads and published results."""

import csv
import re
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit
from xml.etree import ElementTree

from sphinx.cmd.build import main as build

DOCS = Path(__file__).resolve().parent
ROOT = DOCS.parent
SITE = DOCS / "_build" / "html"


class Page(HTMLParser):
    """Read the actual links and section IDs that a browser sees."""

    def __init__(self, path):
        super().__init__()
        self.ids = set()
        self.links = []
        self.downloads = []
        self.feed(path.read_text(encoding="utf-8"))
        self.close()

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == "link" and attrs.get("rel") == "canonical":
            self.canonical = attrs["href"]
        if "id" in attrs:
            self.ids.add(attrs["id"])
        for key in ("href", "src", "action"):
            if key in attrs:
                self.links.append(attrs[key])
        if tag == "a" and "download" in attrs:
            self.downloads.append(attrs["href"])


def check_links(pages):
    # Check the public guide links against this build, even when offline.
    guide = pages[SITE / "index.html"].canonical.removesuffix("index.html")
    links = {path: page.links for path, page in pages.items()}
    for css in SITE.rglob("*.css"):
        links[css] = re.findall(r"""url\(['"]?([^'")]+)""", css.read_text(encoding="utf-8"))
    # These two pages are read directly on GitHub, outside Sphinx.
    for path in (ROOT / "README.md", DOCS / "README.md"):
        links[path] = re.findall(r"\]\(([^)]+)\)", path.read_text(encoding="utf-8"))

    checked = 0
    for source, urls in links.items():
        for url in urls:
            link = urlsplit(url.removeprefix(guide))
            if url.startswith(guide):
                target = SITE / (unquote(link.path) or "index.html")
            elif link.scheme or link.netloc:
                continue
            else:
                target = (source.parent / unquote(link.path)).resolve() if link.path else source
            if not target.exists():
                raise SystemExit(f"Missing file in {source.name} → {url}")
            if link.fragment:
                if target.suffix == ".md":
                    target = SITE / (target.stem + ".html")
                if target.suffix == ".html" and (
                    target not in pages or unquote(link.fragment) not in pages[target].ids
                ):
                    raise SystemExit(f"Missing section in {source.name} → {url}")
            checked += 1
    print(f"Checked {checked} guide links and assets across {len(pages)} HTML pages, CSS and both READMEs.")


def readme_table(path, index):
    """Read the HTML tables used for grouped column headings on GitHub."""
    blocks = re.findall(r"<table>.*?</table>", path.read_text(encoding="utf-8"), re.S)
    if len(blocks) != 3:
        raise SystemExit(f"Expected three result tables in {path}")
    table = ElementTree.fromstring(blocks[index])
    groups, columns = table.findall("thead/tr")
    spans = [(cell.text, int(cell.get("colspan", 1))) for cell in groups]
    expected = [
        [("Case", 1), ("Regions", 1), ("BALADIN", 2), ("MIPS", 2)],
        [("Case", 1), ("Regions", 1), ("BALADIN", 3), ("MIPS", 2)],
        [("Case", 1), ("MIPS", 1), ("BALADIN", len(columns))],
    ]
    if (spans != expected[index] or len(columns) != sum(n for _, n in spans[2:])
            or any(cell.get("rowspan") != "2" for cell in groups[:2])):
        raise SystemExit(f"Check the solver headings in README table {index + 1}")
    rows = []
    for row in table.findall("tbody/tr"):
        if row[0].find("code") is None or row.find(".//a") is not None:
            raise SystemExit("Use unlinked case names in the README tables.")
        rows.append([" ".join(map(str.strip, cell.itertext())) for cell in row])
    return [cell.text for cell in columns], rows


def example_tables(path):
    """Match each timing row to the example and partition in the cost table."""
    text = path.read_text(encoding="utf-8")

    def rows(header):
        if text.count(header) != 1:
            raise SystemExit(f"Expected one table containing {header} in {path}")
        lines = text.split(header, 1)[1].split("\n\n", 1)[0].splitlines()
        return [[cell.strip().strip("`").replace("**", "") for cell in line.strip("|").split("|")]
                for line in lines[2:]]

    if path.name == "README.md":
        cost_labels, costs = readme_table(path, 0)
        time_labels, times = readme_table(path, 1)
        if cost_labels != ["Cost", "Violation (p.u.)"] * 2:
            raise SystemExit("Check the README cost and violation headings.")
        if time_labels != ["Iterations", "Serial (s)", "Parallel est. (s)", "Iterations", "OPF (s)"]:
            raise SystemExit("Check the README timing headings.")
    else:
        costs = rows("| Regions | BALADIN obj. |")
        times = rows("| Case | Regions | BALADIN iter. | Serial (s) | Parallel est. (s) | MIPS iter. | MIPS OPF (s) |")
        for cost in costs:
            if not cost[0].startswith("example_case"):
                raise SystemExit(f"Expected a MATLAB example script in {path}")
            cost[0] = cost[0].removeprefix("example_")
    if len(costs) != 6 or len(times) != 6:
        raise SystemExit(f"Expected six cost rows and six timing rows in {path}")
    for cost, timing in zip(costs, times):
        if len(cost) != 6 or len(timing) != 7:
            raise SystemExit(f"Check the example columns in {path}")
        name, regions, baladin, serial, estimate, mips, opf = timing
        if [name, regions] != cost[:2]:
            raise SystemExit(f"Case or region count differs for {name} in {path}")
        if not (ROOT / "src/example" / f"example_{name}.m").is_file():
            raise SystemExit(f"Missing MATLAB example for {name}")
        if not all(count.isdigit() for count in (regions, baladin, mips)):
            raise SystemExit(f"Check the counts for {name} in {path}")
        if not all(re.fullmatch(r"\d+\.\d{4}", t) for t in (serial, estimate, opf)):
            raise SystemExit(f"Expected seconds with four decimal places for {name} in {path}")
        if float(estimate) > float(serial):
            raise SystemExit(f"Parallel estimate exceeds serial time for {name} in {path}")
    return costs, times


def table(path):
    """Only the guide links individual cases to downloadable CSV files."""
    if path.name == "README.md":
        columns, data = readme_table(path, 2)
        rows = {name: cells for name, *cells in data}
        if len(rows) != len(data):
            raise SystemExit("Repeated benchmark case in README.md")
        return columns, rows

    text = path.read_text(encoding="utf-8")
    header = "| Case | MIPS |"
    if header not in text:
        raise SystemExit(f"Missing benchmark table in {path}")
    lines = text.split(header, 1)[1].split("\n\n", 1)[0].splitlines()
    columns = [s.strip() for s in lines[0].strip().rstrip("|").split("|")]
    rows = {}
    for line in lines[2:]:
        label, *results = [s.strip() for s in line.strip("|").replace("**", "").split("|")]
        match = re.fullmatch(r"\[(\w+)\]\(([^)]+)\)", label)
        if not match:
            raise SystemExit(f"Invalid case link in {path} → {label}")
        name, url = match.groups()
        expected = ROOT / "src/data/partitions" / (name + ".csv")
        if name in rows or (path.parent / url).resolve() != expected:
            raise SystemExit(f"Check the CSV link for {name} in {path}")
        rows[name] = results
    return columns, rows


def check_benchmarks(page):
    columns, rows = table(DOCS / "convergence.md")
    if table(ROOT / "README.md") != (columns, rows):
        raise SystemExit("The README and guide have different benchmark tables.")
    downloads = [SITE / unquote(url) for url in page.downloads]
    if len(downloads) != 29 or [p.stem for p in downloads] != list(rows):
        raise SystemExit("Expected one download per network, in table order.")

    total = passed = mips = every = some = none = 0
    for path in downloads:
        name = path.stem
        source = ROOT / "src/data/partitions" / (name + ".csv")
        if source.read_bytes() != path.read_bytes():
            raise SystemExit(f"Download differs from {source.name}")
        with source.open(encoding="utf-8") as stream:
            counts = [int(row[0]) for row in csv.reader(stream)]
        reference, *cells = rows[name]
        if reference not in ("✓", "✗") or len(cells) != len(columns):
            raise SystemExit(f"Check the result columns for {name}")
        mips += reference == "✓"
        marks = {}
        for column, mark in zip(columns, cells):
            if mark == "–":
                continue
            if mark not in ("✓", "✗"):
                raise SystemExit(f"Unknown result for {name}, {column} regions")
            # The last cell of the 70,000-bus case represents nine assignments.
            regions = range(300, 701, 50) if column == "300–700" else [int(column)]
            for count in regions:
                marks[count] = mark
        if sorted(marks) != sorted(counts):
            raise SystemExit(f"Region counts disagree with {source.name}")
        successes = list(marks.values()).count("✓")
        total += len(counts)
        passed += successes
        every += successes == len(counts)
        some += 0 < successes < len(counts)
        none += successes == 0

    print(f"Verified {len(rows)} CSVs. BALADIN passed {passed}/{total} saved splits.")
    print(f"Networks with all, some or no splits passing = {every}, {some}, {none}. MIPS passed {mips}/{len(rows)}.")
    summaries = [f"{passed} of {total} saved partitions",
                 f"every saved split on {every} networks, some on {some} and none on {none}",
                 f"{mips} of {len(rows)} networks"]
    for path in (ROOT / "README.md", DOCS / "convergence.md"):
        text = " ".join(path.read_text(encoding="utf-8").split())
        for summary in summaries:
            if summary not in text:
                raise SystemExit(f"Check the summary in {path.name}. Expected {summary}.")


def main():
    status = build(["-E", "-n", "-W", "-q", "-b", "html", "-d",
                    str(SITE.parent / "doctrees"), str(DOCS), str(SITE)])
    if status:
        raise SystemExit(status)
    pages = {path: Page(path) for path in SITE.glob("*.html")}
    check_links(pages)
    if example_tables(ROOT / "README.md") != example_tables(DOCS / "examples.md"):
        raise SystemExit("The README and guide have different example results or timings.")
    print("Verified that costs, violations, iterations and times agree for all six examples.")
    check_benchmarks(pages[SITE / "convergence.html"])
    script = ROOT / "src/example/example_case9_line_limit.m"
    links = pages[SITE / "line-limit.html"].downloads
    if len(links) != 1 or (SITE / links[0]).read_bytes() != script.read_bytes():
        raise SystemExit(f"Check the download for {script.name}")
    print("Verified the downloadable case9 tutorial.")


if __name__ == "__main__":
    main()
