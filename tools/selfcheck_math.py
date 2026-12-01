#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""MathUnicode 的行为自测（Python 等价移植）。

Swift 版在手机上跑，写代码时没有 Xcode 可用，这份脚本用同样的算法结构
跑用例，保证映射表与边界行为符合预期。改动 MathUnicode.swift 的规则时，
同步改这里再跑一遍即可。

用法：python tools/selfcheck_math.py
"""

import re

COMMANDS = {
    "alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ",
    "epsilon": "ε", "varepsilon": "ε", "zeta": "ζ", "eta": "η",
    "theta": "θ", "vartheta": "ϑ", "iota": "ι", "kappa": "κ",
    "lambda": "λ", "mu": "μ", "nu": "ν", "xi": "ξ", "omicron": "ο",
    "pi": "π", "varpi": "ϖ", "rho": "ρ", "varrho": "ϱ",
    "sigma": "σ", "varsigma": "ς", "tau": "τ", "upsilon": "υ",
    "phi": "φ", "varphi": "φ", "chi": "χ", "psi": "ψ", "omega": "ω",
    "Gamma": "Γ", "Delta": "Δ", "Theta": "Θ", "Lambda": "Λ",
    "Xi": "Ξ", "Pi": "Π", "Sigma": "Σ", "Upsilon": "Υ",
    "Phi": "Φ", "Psi": "Ψ", "Omega": "Ω",
    "times": "×", "div": "÷", "cdot": "·", "pm": "±", "mp": "∓",
    "ast": "∗", "star": "⋆", "circ": "∘", "bullet": "∙",
    "oplus": "⊕", "ominus": "⊖", "otimes": "⊗", "odot": "⊙",
    "le": "≤", "leq": "≤", "ge": "≥", "geq": "≥", "ne": "≠", "neq": "≠",
    "approx": "≈", "equiv": "≡", "sim": "∼", "simeq": "≃", "cong": "≅",
    "propto": "∝", "ll": "≪", "gg": "≫", "lt": "<", "gt": ">",
    "prec": "≺", "succ": "≻",
    "in": "∈", "notin": "∉", "ni": "∋",
    "subset": "⊂", "supset": "⊃", "subseteq": "⊆", "supseteq": "⊇",
    "cup": "∪", "cap": "∩", "setminus": "∖",
    "emptyset": "∅", "varnothing": "∅", "complement": "∁",
    "forall": "∀", "exists": "∃", "nexists": "∄", "neg": "¬",
    "land": "∧", "wedge": "∧", "lor": "∨", "vee": "∨",
    "implies": "⇒", "iff": "⇔",
    "therefore": "∴", "because": "∵",
    "rightarrow": "→", "to": "→", "longrightarrow": "⟶",
    "leftarrow": "←", "gets": "←", "longleftarrow": "⟵",
    "leftrightarrow": "↔", "Leftrightarrow": "⇔",
    "Rightarrow": "⇒", "Leftarrow": "⇐",
    "mapsto": "↦", "uparrow": "↑", "downarrow": "↓",
    "nearrow": "↗", "searrow": "↘",
    "partial": "∂", "nabla": "∇", "infty": "∞",
    "sum": "∑", "prod": "∏", "coprod": "∐",
    "int": "∫", "iint": "∬", "iiint": "∭", "oint": "∮",
    "prime": "′", "hbar": "ℏ", "ell": "ℓ", "aleph": "ℵ",
    "Re": "ℜ", "Im": "ℑ", "wp": "℘", "degree": "°",
    "angle": "∠", "measuredangle": "∡", "perp": "⊥", "parallel": "∥",
    "triangle": "△", "square": "□", "diamond": "⋄",
    "cdots": "⋯", "ldots": "…", "dots": "…", "vdots": "⋮", "ddots": "⋱",
    "langle": "⟨", "rangle": "⟩",
    "lfloor": "⌊", "rfloor": "⌋", "lceil": "⌈", "rceil": "⌉",
    "colon": ":", "quad": "  ", "qquad": "    ",
    "enspace": " ", "thinspace": " ", "space": " ",
    "text": "", "textrm": "", "textnormal": "", "mathrm": "", "mathit": "",
    "mathbf": "", "mathsf": "", "mathtt": "", "mathbb": "", "mathcal": "",
    "operatorname": "", "mbox": "", "hbox": "", "displaystyle": "",
    "textstyle": "", "scriptstyle": "", "limits": "", "nolimits": "",
    "hline": "", "toprule": "", "midrule": "", "bottomrule": "",
}

SUPERSCRIPT = {
    "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴",
    "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
    "+": "⁺", "-": "⁻", "=": "⁼", "(": "⁽", ")": "⁾",
    "n": "ⁿ", "i": "ⁱ", "∘": "°", "°": "°",
}

SUBSCRIPT = {
    "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄",
    "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉",
    "+": "₊", "-": "₋", "=": "₌", "(": "₍", ")": "₎",
}

WRAP_COMMANDS = {
    "text", "textrm", "textnormal", "textup", "mathrm", "mathit", "mathbf",
    "mathsf", "mathtt", "mathbb", "mathcal", "operatorname", "mbox", "hbox",
    "boxed", "overline", "underline", "underbrace", "overbrace", "vec", "hat",
    "bar", "dot", "ddot", "widehat", "widetilde", "overrightarrow",
}

DELIM_COMMANDS = {
    "left", "right", "middle", "big", "Big", "bigg", "Bigg", "bigl", "bigr",
    "Bigl", "Bigr", "biggl", "biggr", "Biggl", "Biggr",
}


class Converter:
    def __init__(self, text, scripts):
        self.c = list(text)
        self.i = 0
        self.scripts = scripts

    def run(self):
        out = []
        while self.i < len(self.c):
            ch = self.c[self.i]
            if ch == "\\":
                self.i += 1
                if self.i >= len(self.c):
                    break
                if self.c[self.i].isalpha():
                    name = ""
                    while self.i < len(self.c) and self.c[self.i].isalpha():
                        name += self.c[self.i]
                        self.i += 1
                    out.append(self.command(name))
                else:
                    sym = self.c[self.i]
                    self.i += 1
                    out.append(self.escaped(sym))
            elif self.scripts and ch in "^_":
                self.i += 1
                out.append(self.script(ch == "^"))
            elif self.scripts and ch == "{":
                out.append(self.converted(self.raw_group()))
            elif self.scripts and ch == "&":
                self.i += 1
            elif self.scripts and ch == "}":
                self.i += 1
            else:
                out.append(ch)
                self.i += 1
        return "".join(out)

    def skip(self):
        while self.i < len(self.c) and self.c[self.i] in " \t":
            self.i += 1

    def raw_group(self):
        if self.i >= len(self.c) or self.c[self.i] != "{":
            return ""
        start = self.i
        depth = 0
        while self.i < len(self.c):
            ch = self.c[self.i]
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    self.i += 1
                    return "".join(self.c[start + 1:self.i - 1])
            self.i += 1
        return "".join(self.c[start + 1:])

    def argument(self):
        self.skip()
        if self.i >= len(self.c):
            return ""
        ch = self.c[self.i]
        if ch == "{":
            return self.converted(self.raw_group())
        if ch == "\\":
            start = self.i
            self.i += 1
            if self.i >= len(self.c):
                return ""
            if self.c[self.i].isalpha():
                while self.i < len(self.c) and self.c[self.i].isalpha():
                    self.i += 1
            else:
                self.i += 1
            return self.converted("".join(self.c[start:self.i]))
        self.i += 1
        return ch

    def converted(self, raw):
        return Converter(raw, self.scripts).run()

    def script(self, superscript):
        content = self.argument()
        if not content:
            return ""
        table = SUPERSCRIPT if superscript else SUBSCRIPT
        mapped = []
        for ch in content:
            if ch not in table:
                return ("^(" if superscript else "_(") + content + ")"
            mapped.append(table[ch])
        return "".join(mapped)

    def command(self, name):
        if name in ("frac", "dfrac", "tfrac"):
            return self.wrapped(self.argument()) + "/" + self.wrapped(self.argument())
        if name == "sqrt":
            prefix = ""
            self.skip()
            if self.i < len(self.c) and self.c[self.i] == "[":
                self.i += 1
                raw = ""
                while self.i < len(self.c) and self.c[self.i] != "]":
                    raw += self.c[self.i]
                    self.i += 1
                if self.i < len(self.c):
                    self.i += 1
                value = self.converted(raw)
                if value and all(ch in SUPERSCRIPT for ch in value):
                    prefix = "".join(SUPERSCRIPT[ch] for ch in value)
            return prefix + "√(" + self.argument() + ")"
        if name in ("begin", "end"):
            self.argument()
            return ""
        if name in DELIM_COMMANDS:
            self.skip()
            if self.i >= len(self.c):
                return ""
            delim = self.c[self.i]
            self.i += 1
            if name in ("left", "bigl", "Bigl", "biggl", "Biggl"):
                self.skip()
            return "" if delim == "." else delim
        if name in WRAP_COMMANDS:
            return self.argument()
        if name == "color":
            self.argument()
            return ""
        if name in ("textcolor", "colorbox"):
            self.argument()
            return self.argument()
        return COMMANDS.get(name, "")

    @staticmethod
    def wrapped(text):
        value = text.strip()
        if len(value) <= 1:
            return value
        if all(ch.isalpha() or ch.isdigit() or ch in "√π" for ch in value):
            return value
        return "(" + value + ")"

    @staticmethod
    def escaped(sym):
        if sym == "\\":
            return "\n"
        if sym in ",;: ":
            return " "
        if sym == "!":
            return ""
        if sym in "{}$%&#_":
            return sym
        if sym == "|":
            return "‖"
        return COMMANDS.get(sym, sym)


MATH_PATTERNS = [
    r"\$\$([\s\S]+?)\$\$",
    r"\\\[([\s\S]+?)\\\]",
    r"\\\(([\s\S]+?)\\\)",
    r"(?<!\\)\$([^$\n]{1,500}?)\$",
]


def replace_math(text, pattern):
    matches = list(re.finditer(pattern, text))
    result = text
    for match in reversed(matches):
        start, end = match.span(0)
        inner_start, inner_end = match.span(1)
        inner = result[inner_start:inner_end]
        converted = Converter(inner, True).run()
        converted = re.sub(r"[ \t]*\n[ \t]*", "\n", converted).strip(" ")
        converted = re.sub(r" {2,}", " ", converted)
        converted = re.sub(r" +([)\]])", r"\1", converted)
        result = result[:start] + converted + result[end:]
    return result


def convert_text(text):
    result = text
    for pattern in MATH_PATTERNS:
        result = replace_math(result, pattern)
    result = result.replace("^{\\circ}", "°").replace("^\\circ", "°")
    return Converter(result, False).run()


def split(raw):
    out = []
    for index, part in enumerate(raw.split("```")):
        if index % 2 == 1:
            out.append((part, True))
        else:
            pieces = part.split("`")
            for i, piece in enumerate(pieces):
                out.append(("`" + piece + "`", True) if i % 2 == 1 else (piece, False))
    return out


def render(raw):
    return "".join(text if is_code else convert_text(text) for text, is_code in split(raw))


CASES = [
    ("速度上限 $c = 3 \\times 10^8$ m/s",
     "速度上限 c = 3 × 10⁸ m/s"),
    ("$$E = mc^2$$", "E = mc²"),
    ("$\\frac{1}{2}mv^2$", "1/2mv²"),
    ("$\\frac{x+1}{2}$", "(x+1)/2"),
    ("$\\sqrt{x^2 + y^2}$", "√(x² + y²)"),
    ("$\\sqrt[3]{8} = 2$", "³√(8) = 2"),
    ("$H_2O$ 是水", "H₂O 是水"),
    ("$\\int_0^1 x^2 \\, dx$", "∫₀¹ x² dx"),
    ("$\\Delta H < 0$ 放热", "Δ H < 0 放热"),
    ("$\\alpha_1 + \\beta_2 \\le \\gamma$", "α₁ + β₂ ≤ γ"),
    ("\\sqrt{2} 约等于 1.414", "√(2) 约等于 1.414"),
    ("角度 30^\\circ", "角度 30°"),
    ("$\\sum_{i=1}^{n} i$", "∑_(i=1)ⁿ i"),
    ("用 `\\frac{a}{b}` 表示", "用 `\\frac{a}{b}` 表示"),
    ("**加粗** 与 *斜体*", "**加粗** 与 *斜体*"),
    ("$\\left( \\frac{a}{b} \\right)^2$", "(a/b)²"),
    ("$\\begin{aligned} a &= b \\\\ c &= d \\end{aligned}$", "a = b\nc = d"),
    ("snake_case 不要被改", "snake_case 不要被改"),
    ("$2^{10} = 1024$", "2¹⁰ = 1024"),
    ("$x^{-1}$", "x⁻¹"),
]


def main():
    failures = 0
    for source, expected in CASES:
        actual = render(source)
        if actual != expected:
            failures += 1
            print("FAIL")
            print("  in      :", source)
            print("  expected:", expected)
            print("  actual  :", actual)
        else:
            print("ok  ", actual)
    print()
    if failures:
        print("failed:", failures)
        raise SystemExit(1)
    print("all %d cases passed" % len(CASES))


if __name__ == "__main__":
    main()
