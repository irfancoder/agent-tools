#!/usr/bin/env python3
"""ansi2svg.py <title> < ansi.txt > out.svg

Draws a terminal's coloured output as an SVG window, for the README. Handles the
SGR codes lib.sh uses: reset, bold, dim, the 16 colours and 38;5;<n>. Standard
library only. Regenerate the images with docs/img/render.sh.
"""
import html
import re
import sys

FG = "#d4d4d8"
BG = "#18181b"
# The 16 colours: 0-7, then their bright versions 8-15.
PALETTE = ["#3f3f46", "#f87171", "#4ade80", "#facc15", "#60a5fa", "#e879f9", "#22d3ee", "#e4e4e7",
           "#71717a", "#fca5a5", "#86efac", "#fde047", "#93c5fd", "#f0abfc", "#67e8f9", "#fafafa"]


def xterm256(n):
    if n < 16:
        return PALETTE[n]
    if n < 232:
        n -= 16
        steps = [0, 95, 135, 175, 215, 255]
        return "#%02x%02x%02x" % (steps[n // 36], steps[n // 6 % 6], steps[n % 6])
    v = 8 + (n - 232) * 10
    return "#%02x%02x%02x" % (v, v, v)


def parse(text):
    """Lines of (char, fg, bold, dim) cells."""
    lines, cur = [], []
    fg, bold, dim = None, False, False
    for tok in re.split(r"(\x1b\[[0-9;]*[A-Za-z])", text):
        if tok.startswith("\x1b["):
            if tok[-1] != "m":
                continue
            it = iter(int(c) if c else 0 for c in tok[2:-1].split(";"))
            for c in it:
                if c == 0:
                    fg, bold, dim = None, False, False
                elif c == 1:
                    bold = True
                elif c == 2:
                    dim = True
                elif 30 <= c <= 37:
                    fg = PALETTE[c - 30]
                elif 90 <= c <= 97:
                    fg = PALETTE[c - 90 + 8]
                elif c == 38 and next(it, None) == 5:
                    fg = xterm256(next(it, 0))
            continue
        for ch in tok.replace("\r", ""):
            if ch == "\b":  # macOS script echoes "^D" then backs over it
                if cur:
                    cur.pop()
            elif ch == "\n":
                lines.append(cur)
                cur = []
            else:
                cur.append((ch, fg, bold, dim))
    lines.append(cur)
    while lines and all(c == " " for c, *_ in lines[-1]):
        lines.pop()
    return lines


def render(title, lines):
    cw, lh, pad, top = 8.4, 19, 20, 44
    cols = max((len(l) for l in lines), default=0)
    w = int(cols * cw + pad * 2)
    h = int(top + len(lines) * lh + pad)
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" role="img" aria-label="{html.escape(title)}">',
        f'<rect width="{w}" height="{h}" rx="10" fill="{BG}"/>',
        '<circle cx="20" cy="18" r="6" fill="#ff5f57"/><circle cx="40" cy="18" r="6" fill="#febc2e"/><circle cx="60" cy="18" r="6" fill="#28c840"/>',
        f'<text x="{w / 2}" y="22" fill="#71717a" font-family="ui-sans-serif,-apple-system,Segoe UI,sans-serif" font-size="12" text-anchor="middle">{html.escape(title)}</text>',
        '<g font-family="ui-monospace,SFMono-Regular,Menlo,Consolas,monospace" font-size="14" xml:space="preserve">',
    ]
    for row, line in enumerate(lines):
        y = top + row * lh + 14
        spans, col = [], 0
        # Renderers collapse spaces at a span's edges and widen or narrow
        # fallback glyphs, so: a span starts at its first glyph, ends at a style
        # change, a non-ASCII glyph or a gap of 2+ spaces, and is fixed to the
        # grid; each non-ASCII glyph gets a span of its own.
        while col < len(line):
            ch, fg, bold, dim = line[col]
            if ch == " ":
                col += 1
                continue
            end = col + 1
            if ch.isascii():
                while (end < len(line) and line[end][0].isascii() and line[end][1:] == (fg, bold, dim)
                       and not (line[end][0] == " " and end + 1 < len(line) and line[end + 1][0] == " ")):
                    end += 1
            run = "".join(c for c, *_ in line[col:end]).rstrip(" ")
            attrs = f' fill="{fg}"' if fg else ""
            if bold:
                attrs += ' font-weight="700"'
            if dim:
                attrs += ' opacity="0.55"'
            if len(run) > 1:
                attrs += f' textLength="{len(run) * cw:.1f}" lengthAdjust="spacingAndGlyphs"'
            spans.append(f'<tspan x="{pad + col * cw:.1f}"{attrs}>{html.escape(run)}</tspan>')
            col = end
        if spans:
            out.append(f'<text y="{y}" fill="{FG}">{"".join(spans)}</text>')
    out += ["</g>", "</svg>"]
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    sys.stdout.write(render(sys.argv[1] if len(sys.argv) > 1 else "", parse(sys.stdin.read())))
