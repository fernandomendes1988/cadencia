import Foundation

enum TextNorm {
    /// minúsculas, sem acento, só letras/números
    static func normalize(_ s: String) -> String {
        let f = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR"))
        return String(f.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
    }
}

struct ScriptWord {
    let range: NSRange   // posição no texto exibido
    let norm: String     // forma normalizada para comparar
}

struct ScriptDoc {
    let text: String
    let words: [ScriptWord]

    init(_ text: String) {
        self.text = text
        let ns = text as NSString
        let re = try! NSRegularExpression(pattern: "\\S+")
        var out: [ScriptWord] = []
        re.enumerateMatches(in: text, range: NSRange(location: 0, length: ns.length)) { m, _, _ in
            guard let r = m?.range else { return }
            let n = TextNorm.normalize(ns.substring(with: r))
            if !n.isEmpty { out.append(ScriptWord(range: r, norm: n)) }
        }
        words = out
    }
}

/// Alinha as últimas palavras ouvidas com o roteiro (alinhamento local, tolera erros e palavras puladas).
struct ScriptMatcher {
    let words: [String]
    /// índice da última palavra já falada (-1 = ainda não começou)
    var position = -1
    private var misses = 0

    init(words: [String]) { self.words = words }

    mutating func reset(to pos: Int = -1) { position = pos; misses = 0 }

    /// Retorna true se a posição mudou.
    mutating func update(query q: [String]) -> Bool {
        let n = q.count
        guard n > 0, !words.isEmpty else { return false }
        let wide = misses >= 4                       // perdeu o fio: procura no roteiro todo
        let lo = wide ? 0 : max(0, position - 2)
        let hi = wide ? words.count - 1 : min(words.count - 1, position + 40)
        guard lo <= hi else { return false }
        let m = hi - lo + 1

        var H = Array(repeating: Array(repeating: 0.0, count: m + 1), count: n + 1)
        var best = 0.0
        var bestIdx = -1
        for i in 1...n {
            for j in 1...m {
                let s = Self.sim(q[i - 1], words[lo + j - 1])
                let match = s >= 0.75 ? 2 * s : -1.0
                H[i][j] = max(0, H[i - 1][j - 1] + match, H[i - 1][j] - 1, H[i][j - 1] - 1)
                if i == n && s >= 0.75 {              // a última palavra ouvida precisa casar
                    let idx = lo + j - 1
                    let penalty = Double(max(0, idx - position - 12)) * 0.05
                    let score = H[i][j] - penalty
                    if score > best { best = score; bestIdx = idx }
                }
            }
        }
        let threshold = wide ? 4.0 : (n == 1 ? 1.8 : 3.0)
        if bestIdx >= 0, best >= threshold, (wide || bestIdx > position) {
            let changed = bestIdx != position
            position = bestIdx
            misses = 0
            return changed
        }
        misses += 1
        return false
    }

    static func sim(_ a: String, _ b: String) -> Double {
        if a == b { return 1 }
        let ca = Array(a), cb = Array(b)
        if min(ca.count, cb.count) <= 2 { return 0 }
        if a.hasPrefix(b) || b.hasPrefix(a) { return 0.85 }   // palavra ainda incompleta
        let d = levenshtein(ca, cb)
        return max(0, 1 - Double(d) / Double(max(ca.count, cb.count)))
    }

    private static func levenshtein(_ a: [Character], _ b: [Character]) -> Int {
        var prev = Array(0...b.count)
        for i in 1...a.count {
            var cur = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            prev = cur
        }
        return prev[b.count]
    }
}
