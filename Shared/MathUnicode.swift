//
//  MathUnicode.swift
//  LaTeX → Unicode 的轻量转换器。
//
//  目标：DeepSeek 万一带了 LaTeX（\frac、\sqrt、x^2、$\Delta$）回来，
//  手表上也要显示成人能读的字符，而不是一堆反斜杠。
//  原则：只用 Apple 系统字体稳定覆盖的字符；映射不到的一律退化成
//  ^(...) / _(...) 这种 ASCII 写法，宁可朴素，绝不出豆腐块。
//

import Foundation

enum MathUnicode {

    // MARK: - 入口

    static func render(_ raw: String) -> String {
        var output = ""
        for segment in split(raw) {
            output += segment.isCode ? segment.text : convertText(segment.text)
        }
        return output
    }

    // MARK: - 代码段保护（代码里出现的 ^ _ \ 不做任何转换）

    private struct Segment {
        let text: String
        let isCode: Bool
    }

    private static func split(_ raw: String) -> [Segment] {
        var segments: [Segment] = []
        let fenced = raw.components(separatedBy: "```")
        for (index, part) in fenced.enumerated() {
            if index % 2 == 1 {
                segments.append(Segment(text: part, isCode: true))
            } else {
                segments.append(contentsOf: splitInlineCode(part))
            }
        }
        return segments
    }

    private static func splitInlineCode(_ raw: String) -> [Segment] {
        let parts = raw.components(separatedBy: "`")
        guard parts.count > 1 else { return [Segment(text: raw, isCode: false)] }
        return parts.enumerated().map { index, part in
            let isCode = index % 2 == 1
            return Segment(text: isCode ? "`" + part + "`" : part, isCode: isCode)
        }
    }

    // MARK: - 正文转换

    private static func convertText(_ text: String) -> String {
        var result = text
        result = replaceMath(result, pattern: "\\$\\$([\\s\\S]+?)\\$\\$")
        result = replaceMath(result, pattern: "\\\\\\[([\\s\\S]+?)\\\\\\]")
        result = replaceMath(result, pattern: "\\\\\\(([\\s\\S]+?)\\\\\\)")
        result = replaceMath(result, pattern: "(?<!\\\\)\\$([^$\\n]{1,500}?)\\$")
        // 30^\circ 这种写法在正文里也要变成 30°
        result = result.replacingOccurrences(of: "^{\\circ}", with: "°")
        result = result.replacingOccurrences(of: "^\\circ", with: "°")
        // 正文（未被 $ 包住的）只处理反斜杠命令，不碰 ^ _，避免把 snake_case 之类改坏
        var converter = LaTeXConverter(result, convertsScripts: false)
        result = converter.run()
        return result
    }

    private static func replaceMath(_ text: String, pattern: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return text }
        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
        guard matches.isEmpty == false else { return text }

        var result = text
        // 从后往前替换，前面的 range 才不会失效
        for match in matches.reversed() {
            guard let fullRange = Range(match.range(at: 0), in: result),
                  let innerRange = Range(match.range(at: 1), in: result) else { continue }
            let inner = String(result[innerRange])
            var converter = LaTeXConverter(inner, convertsScripts: true)
            let converted = tidy(converter.run())
            result.replaceSubrange(fullRange, with: converted)
        }
        return result
    }

    /// 数学段落里的空格只用于分隔，压缩掉多余的部分，给手表省横向空间。
    private static func tidy(_ text: String) -> String {
        var value = regexReplace(text, "[ \\t]*\\n[ \\t]*", "\n")
        value = value.trimmingCharacters(in: .whitespaces)
        value = regexReplace(value, " {2,}", " ")
        value = regexReplace(value, " +([)\\]])", "$1")
        return value
    }

    private static func regexReplace(_ text: String, _ pattern: String, _ template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return text }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }

    // MARK: - 符号表

    static let commands: [String: String] = [
        // 希腊字母（小写）
        "alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ",
        "epsilon": "ε", "varepsilon": "ε", "zeta": "ζ", "eta": "η",
        "theta": "θ", "vartheta": "ϑ", "iota": "ι", "kappa": "κ",
        "lambda": "λ", "mu": "μ", "nu": "ν", "xi": "ξ", "omicron": "ο",
        "pi": "π", "varpi": "ϖ", "rho": "ρ", "varrho": "ϱ",
        "sigma": "σ", "varsigma": "ς", "tau": "τ", "upsilon": "υ",
        "phi": "φ", "varphi": "φ", "chi": "χ", "psi": "ψ", "omega": "ω",
        // 希腊字母（大写）
        "Gamma": "Γ", "Delta": "Δ", "Theta": "Θ", "Lambda": "Λ",
        "Xi": "Ξ", "Pi": "Π", "Sigma": "Σ", "Upsilon": "Υ",
        "Phi": "Φ", "Psi": "Ψ", "Omega": "Ω",
        // 运算
        "times": "×", "div": "÷", "cdot": "·", "pm": "±", "mp": "∓",
        "ast": "∗", "star": "⋆", "circ": "∘", "bullet": "∙",
        "oplus": "⊕", "ominus": "⊖", "otimes": "⊗", "odot": "⊙",
        // 关系
        "le": "≤", "leq": "≤", "ge": "≥", "geq": "≥", "ne": "≠", "neq": "≠",
        "approx": "≈", "equiv": "≡", "sim": "∼", "simeq": "≃", "cong": "≅",
        "propto": "∝", "ll": "≪", "gg": "≫", "lt": "<", "gt": ">",
        "prec": "≺", "succ": "≻",
        // 集合与逻辑
        "in": "∈", "notin": "∉", "ni": "∋",
        "subset": "⊂", "supset": "⊃", "subseteq": "⊆", "supseteq": "⊇",
        "cup": "∪", "cap": "∩", "setminus": "∖",
        "emptyset": "∅", "varnothing": "∅", "complement": "∁",
        "forall": "∀", "exists": "∃", "nexists": "∄", "neg": "¬",
        "land": "∧", "wedge": "∧", "lor": "∨", "vee": "∨",
        "implies": "⇒", "iff": "⇔",
        "therefore": "∴", "because": "∵",
        // 箭头
        "rightarrow": "→", "to": "→", "longrightarrow": "⟶",
        "leftarrow": "←", "gets": "←", "longleftarrow": "⟵",
        "leftrightarrow": "↔", "Leftrightarrow": "⇔",
        "Rightarrow": "⇒", "Leftarrow": "⇐",
        "mapsto": "↦", "uparrow": "↑", "downarrow": "↓",
        "nearrow": "↗", "searrow": "↘",
        // 分析与微积分
        "partial": "∂", "nabla": "∇", "infty": "∞",
        "sum": "∑", "prod": "∏", "coprod": "∐",
        "int": "∫", "iint": "∬", "iiint": "∭", "oint": "∮",
        "prime": "′", "hbar": "ℏ", "ell": "ℓ", "aleph": "ℵ",
        "Re": "ℜ", "Im": "ℑ", "wp": "℘", "degree": "°",
        // 几何与杂项
        "angle": "∠", "measuredangle": "∡", "perp": "⊥", "parallel": "∥",
        "triangle": "△", "square": "□", "diamond": "⋄",
        "cdots": "⋯", "ldots": "…", "dots": "…", "vdots": "⋮", "ddots": "⋱",
        "langle": "⟨", "rangle": "⟩",
        "lfloor": "⌊", "rfloor": "⌋", "lceil": "⌈", "rceil": "⌉",
        "colon": ":", "quad": "  ", "qquad": "    ",
        "enspace": " ", "thinspace": " ", "space": " ",
        // 只取参数、丢掉命令外壳
        "text": "", "textrm": "", "textnormal": "", "mathrm": "", "mathit": "",
        "mathbf": "", "mathsf": "", "mathtt": "", "mathbb": "", "mathcal": "",
        "operatorname": "", "mbox": "", "hbox": "", "displaystyle": "",
        "textstyle": "", "scriptstyle": "", "limits": "", "nolimits": "",
        "hline": "", "toprule": "", "midrule": "", "bottomrule": ""
    ]

    /// 只使用 Unicode 上标区块（⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁼⁽⁾ⁿⁱ）+ 度数符号，
    /// 这些字符 SF Pro / SF Compact 稳定覆盖。其余字母一律退化。
    static let superscriptMap: [Character: Character] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴",
        "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
        "+": "⁺", "-": "⁻", "=": "⁼", "(": "⁽", ")": "⁾",
        "n": "ⁿ", "i": "ⁱ",
        // 30^\circ
        "∘": "°", "°": "°"
    ]

    /// 下标只用 ₀₋₉（U+2080–2089 / U+208A–208E），H₂O、CO₂ 这类写法覆盖率最高。
    static let subscriptMap: [Character: Character] = [
        "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄",
        "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉",
        "+": "₊", "-": "₋", "=": "₌", "(": "₍", ")": "₎"
    ]
}

// MARK: - 递归下降转换器

private struct LaTeXConverter {
    private let characters: [Character]
    private var index = 0
    private let convertsScripts: Bool

    init(_ text: String, convertsScripts: Bool) {
        characters = Array(text)
        self.convertsScripts = convertsScripts
    }

    mutating func run() -> String {
        var output = ""
        while index < characters.count {
            let character = characters[index]
            if character == "\\" {
                index += 1
                guard index < characters.count else { break }
                if characters[index].isLetter {
                    var name = ""
                    while index < characters.count, characters[index].isLetter {
                        name.append(characters[index])
                        index += 1
                    }
                    output += command(named: name)
                } else {
                    let symbol = characters[index]
                    index += 1
                    output += escaped(symbol)
                }
            } else if convertsScripts, character == "^" || character == "_" {
                index += 1
                output += script(isSuperscript: character == "^")
            } else if convertsScripts, character == "{" {
                let body = rawGroup()
                output += converted(body)
            } else if convertsScripts, character == "&" {
                // LaTeX 表格/对齐用的 & 在数学段落里没有显示意义
                index += 1
            } else if convertsScripts, character == "}" {
                index += 1
            } else {
                output.append(character)
                index += 1
            }
        }
        return output
    }

    // MARK: 参数解析

    private mutating func skipSpaces() {
        while index < characters.count, characters[index] == " " || characters[index] == "\t" {
            index += 1
        }
    }

    /// 读一个花括号分组，返回内部原文（不含括号）。index 停在 "}" 之后。
    private mutating func rawGroup() -> String {
        guard index < characters.count, characters[index] == "{" else { return "" }
        let start = index
        var depth = 0
        while index < characters.count {
            let character = characters[index]
            if character == "{" {
                depth += 1
            } else if character == "}" {
                depth -= 1
                if depth == 0 {
                    index += 1
                    if start + 1 < index - 1 {
                        return String(characters[(start + 1)..<(index - 1)])
                    }
                    return ""
                }
            }
            index += 1
        }
        if start + 1 < characters.count {
            return String(characters[(start + 1)...])
        }
        return ""
    }

    /// 读一个参数：{...} 分组、单个命令、或单个字符。
    private mutating func argument() -> String {
        skipSpaces()
        guard index < characters.count else { return "" }
        let character = characters[index]
        if character == "{" {
            let body = rawGroup()
            return converted(body)
        }
        if character == "\\" {
            let start = index
            index += 1
            guard index < characters.count else { return "" }
            if characters[index].isLetter {
                while index < characters.count, characters[index].isLetter { index += 1 }
            } else {
                index += 1
            }
            let raw = String(characters[start..<index])
            return converted(raw)
        }
        index += 1
        return String(character)
    }

    /// 递归转换一段原文
    private func converted(_ raw: String) -> String {
        var converter = LaTeXConverter(raw, convertsScripts: convertsScripts)
        return converter.run()
    }

    private mutating func script(isSuperscript: Bool) -> String {
        let content = argument()
        guard content.isEmpty == false else { return "" }
        let map = isSuperscript ? MathUnicode.superscriptMap : MathUnicode.subscriptMap
        var mapped = ""
        for character in content {
            guard let target = map[character] else {
                return isSuperscript ? "^(\(content))" : "_(\(content))"
            }
            mapped.append(target)
        }
        return mapped
    }

    // MARK: 命令

    private mutating func command(named name: String) -> String {
        // \frac / \dfrac / \tfrac
        if name == "frac" || name == "dfrac" || name == "tfrac" {
            let numerator = argument()
            let denominator = argument()
            return wrapped(numerator) + "/" + wrapped(denominator)
        }

        // \sqrt{x} / \sqrt[3]{x}
        if name == "sqrt" {
            var prefix = ""
            skipSpaces()
            if index < characters.count, characters[index] == "[" {
                index += 1
                var raw = ""
                while index < characters.count, characters[index] != "]" {
                    raw.append(characters[index])
                    index += 1
                }
                if index < characters.count { index += 1 }
                let convertedIndex = converted(raw)
                var mapped = ""
                for character in convertedIndex {
                    if let target = MathUnicode.superscriptMap[character] {
                        mapped.append(target)
                    } else {
                        mapped = ""
                        break
                    }
                }
                prefix = mapped
            }
            let radicand = argument()
            return prefix + "√(" + radicand + ")"
        }

        // 环境：\begin{aligned} ... \end{aligned}
        if name == "begin" || name == "end" {
            _ = argument()
            return ""
        }

        // 尺寸/定界符：\left( \right) \big|
        if name == "left" || name == "right" || name == "middle"
            || name == "big" || name == "Big" || name == "bigg" || name == "Bigg"
            || name == "bigl" || name == "bigr" || name == "Bigl" || name == "Bigr"
            || name == "biggl" || name == "biggr" || name == "Biggl" || name == "Biggr" {
            skipSpaces()
            guard index < characters.count else { return "" }
            let delimiter = characters[index]
            index += 1
            if name == "left" || name == "bigl" || name == "Bigl"
                || name == "biggl" || name == "Biggl" {
                // \left( \frac... 吃掉左括号后多余的空格
                skipSpaces()
            }
            return delimiter == "." ? "" : String(delimiter)
        }

        // 取参数、丢掉外壳的命令
        if name == "text" || name == "textrm" || name == "textnormal" || name == "textup"
            || name == "mathrm" || name == "mathit" || name == "mathbf" || name == "mathsf"
            || name == "mathtt" || name == "mathbb" || name == "mathcal" || name == "operatorname"
            || name == "mbox" || name == "hbox" || name == "boxed"
            || name == "overline" || name == "underline" || name == "underbrace" || name == "overbrace"
            || name == "vec" || name == "hat" || name == "bar" || name == "dot" || name == "ddot"
            || name == "widehat" || name == "widetilde" || name == "overrightarrow" {
            return argument()
        }

        // 颜色：\color{red} 丢掉参数；\textcolor{red}{x} 保留正文
        if name == "color" {
            _ = argument()
            return ""
        }
        if name == "textcolor" || name == "colorbox" {
            _ = argument()
            return argument()
        }

        if let replacement = MathUnicode.commands[name] {
            return replacement
        }

        // 未知命令：直接吞掉。宁可少一个符号，也不要在夜里留下一串反斜杠。
        return ""
    }

    private func wrapped(_ text: String) -> String {
        let value = text.trimmed
        if value.count <= 1 { return value }
        let simple = value.allSatisfy { character in
            character.isLetter || character.isNumber || character == "√" || character == "π"
        }
        return simple ? value : "(" + value + ")"
    }

    private func escaped(_ symbol: Character) -> String {
        switch symbol {
        case "\\": return "\n"
        case ",", ";", ":", " ": return " "
        case "!": return ""
        case "{", "}", "%", "$", "&", "#", "_": return String(symbol)
        case "|": return "‖"
        default:
            if let replacement = MathUnicode.commands[String(symbol)] { return replacement }
            return String(symbol)
        }
    }
}
