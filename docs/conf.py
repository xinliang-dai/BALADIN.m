"""Build the public BALADIN.m guide without scanning the research tree."""
from importlib.metadata import distribution
from pathlib import Path
from shutil import copy2

from docutils import nodes
from docutils.utils.math.latex2mathml import tex2mathml

project = "BALADIN.m"
extensions = ["myst_parser", "sphinxcontrib.matlab", "sphinx.ext.autodoc",
              "sphinx.ext.githubpages"]
html_baseurl = "https://xinliang-dai.github.io/BALADIN.m/"
myst_enable_extensions = ["dollarmath"]
myst_heading_anchors = 2
html_math_renderer = "mathml"
primary_domain = "mat"
highlight_language = "none"
html_theme = "sphinx_rtd_theme"
html_title = project
html_theme_options = {"style_nav_header_background": "#135958"}
html_static_path = ["_static"]
html_css_files = ["baladin.css"]
html_show_sourcelink = False
html_copy_source = False
html_show_copyright = False
exclude_patterns = ["_build", "README.md"]

# Only the serial entry points selected here belong to the reference manual.
# Stage a copy at build time so Windows checkouts need no symbolic links.
root = Path(__file__).resolve().parent.parent
source = root / "docs" / "_build" / "matlab"
public = source / "baladin"
public.mkdir(parents=True, exist_ok=True)
solver = root / "src" / "solver" / "BALADIN"
for script in (solver / "run_distopf.m", solver / "option" / "baladin_options.m",
               root / "src" / "test" / "test_baladin.m"):
    copy2(script, public)
add_module_names = False
matlab_src_dir = str(source)


def copy_notices(app, exception):
    """Keep the license notices with the generated website."""
    if exception or app.builder.format != "html":
        return
    for package, filename in (("Sphinx", "LICENSE.rst"),
                              ("sphinx-rtd-theme", "LICENSE")):
        dist = distribution(package)
        license_file = next(f for f in dist.files if f.name == filename and
                            ".dist-info/" in str(f))
        copy2(license_file.locate(), Path(app.outdir) / "_static" / (package + ".txt"))


def render_math(translator, node):
    """Convert the Markdown equations at build time for offline viewing."""
    block = isinstance(node, nodes.math_block)
    tag = "div" if block else "span"
    translator.body.append(translator.starttag(node, tag, "", CLASS="math notranslate"))
    translator.body.append(tex2mathml(node.astext(), as_block=block))
    translator.body.append(f"</{tag}>")
    raise nodes.SkipNode


def setup(app):
    app.connect("build-finished", copy_notices)
    app.add_html_math_renderer("mathml", (render_math, None), (render_math, None))
