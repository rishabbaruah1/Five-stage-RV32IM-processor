"""Small helper to draw the images in docs/media as SVG."""

from html import escape

INK, MUTED, LINE, SURFACE = "#191919", "#666666", "#d9d9d9", "#ffffff"
BLUE, ORANGE, GREEN = "#257de0", "#f47230", "#008a17"
BLUE_WASH, ORANGE_WASH, GRAY_WASH = "#e9f2fd", "#fdeee6", "#f5f5f5"
SANS = "Inter, -apple-system, 'Segoe UI', Helvetica, Arial, sans-serif"
MONO = "'DejaVu Sans Mono', Menlo, Consolas, monospace"


class Canvas:
    def __init__(self, width, height, background=SURFACE, title=""):
        self.width, self.height = width, height
        self.items = [f"<title>{escape(title)}</title>"] if title else []
        self.items.append(f'<rect width="{width}" height="{height}" rx="8" fill="{background}"/>')

    def rect(self, x, y, w, h, fill=SURFACE, stroke=None, radius=6, width=1.5, dash=None):
        line = f' stroke="{stroke}" stroke-width="{width}"' if stroke else ""
        line += f' stroke-dasharray="{dash}"' if dash else ""
        self.items.append(
            f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" rx="{radius}" '
            f'fill="{fill}"{line}/>'
        )

    def bar(self, x, y, length, thickness, fill):
        """Horizontal bar: square at the baseline, rounded at the data end."""
        r = min(4, length / 2)
        self.items.append(
            f'<path d="M{x:g},{y:g}h{length - r:.1f}q{r:g},0 {r:g},{r:g}v'
            f'{thickness - 2 * r:g}q0,{r:g} -{r:g},{r:g}h-{length - r:.1f}z" '
            f'fill="{fill}"/>'
        )

    def text(self, x, y, text, size=16, color=INK, anchor="start", bold=False, mono=False):
        weight = ' font-weight="600"' if bold else ""
        self.items.append(
            f'<text x="{x:g}" y="{y:g}" font-size="{size}" fill="{color}" '
            f'text-anchor="{anchor}"{weight} font-family="{MONO if mono else SANS}" '
            f'xml:space="preserve">{escape(text)}</text>'
        )

    def box(self, x, y, w, h, title, lines=(), fill=SURFACE, stroke=MUTED, size=17):
        """Box with a bold title and smaller lines, centered as a group."""
        self.rect(x, y, w, h, fill, stroke)
        gap = size + 3
        top = y + (h - gap * len(lines)) / 2 + size * 0.36
        self.text(x + w / 2, top, title, size, anchor="middle", bold=True)
        for number, line in enumerate(lines, 1):
            self.text(x + w / 2, top + gap * number, line, size - 3, MUTED, "middle")

    def line(self, points, color=MUTED, width=2, arrow=False, dash=None):
        path = " ".join(f"{x:g},{y:g}" for x, y in points)
        extra = f' stroke-dasharray="{dash}"' if dash else ""
        self.items.append(
            f'<polyline points="{path}" fill="none" stroke="{color}" '
            f'stroke-width="{width}" stroke-linejoin="round"{extra}/>'
        )
        if arrow:
            (x0, y0), (x, y) = points[-2:]
            dx, dy = (x > x0) - (x < x0), (y > y0) - (y < y0)
            tip = [
                (x, y),
                (x - 10 * dx - 6 * dy, y - 10 * dy - 6 * dx),
                (x - 10 * dx + 6 * dy, y - 10 * dy + 6 * dx),
            ]
            self.items.append(
                '<polygon points="'
                + " ".join(f"{a:g},{b:g}" for a, b in tip)
                + f'" fill="{color}"/>'
            )

    def svg(self):
        return (
            f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {self.width} {self.height}" '
            f'width="{self.width}" height="{self.height}">\n' + "\n".join(self.items) + "\n</svg>\n"
        )
