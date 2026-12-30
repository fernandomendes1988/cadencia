import SwiftUI
import UIKit

/// Texto do roteiro: palavras já faladas esmaecem, a próxima fica em âmbar e a rolagem a acompanha.
/// Rolagem manual (arrastar) pausa o acompanhamento por 3 s. Tocar numa palavra move a posição para ela.
struct TeleprompterText: UIViewRepresentable {
    let doc: ScriptDoc
    let position: Int          // última palavra falada
    let fontSize: CGFloat
    var onTapWord: (Int) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let tv = UITextView()
        tv.isEditable = false
        tv.isSelectable = false
        tv.backgroundColor = .clear
        tv.showsVerticalScrollIndicator = false
        tv.textContainer.lineFragmentPadding = 0
        tv.textContainerInset = UIEdgeInsets(top: 40, left: 20, bottom: 260, right: 20)
        tv.delegate = context.coordinator
        tv.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator,
                                                       action: #selector(Coordinator.tapped(_:))))
        context.coordinator.tv = tv
        return tv
    }

    func updateUIView(_ tv: UITextView, context: Context) {
        let c = context.coordinator
        c.onTapWord = onTapWord
        c.doc = doc
        if c.shownText != doc.text || c.shownSize != fontSize {
            c.rebuild(fontSize: fontSize, position: position)
        } else if c.shownPos != position {
            c.restyle(from: c.shownPos, to: position)
        }
        c.followIfAllowed(position: position)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        weak var tv: UITextView?
        var doc = ScriptDoc("")
        var onTapWord: (Int) -> Void = { _ in }
        var shownText: String?
        var shownSize: CGFloat = 0
        var shownPos = -2
        private var dragging = false
        private var pausedUntil = Date.distantPast

        private static let spoken = UIColor(white: 1, alpha: 0.30)
        private static let next = UIColor(red: 1.0, green: 0.78, blue: 0.25, alpha: 1)
        private static let ahead = UIColor.white

        private func color(_ idx: Int, _ pos: Int) -> UIColor {
            idx <= pos ? Self.spoken : (idx == pos + 1 ? Self.next : Self.ahead)
        }

        func rebuild(fontSize: CGFloat, position: Int) {
            guard let tv else { return }
            let style = NSMutableParagraphStyle()
            style.lineSpacing = fontSize * 0.28
            let attr = NSMutableAttributedString(string: doc.text, attributes: [
                .font: UIFont.systemFont(ofSize: fontSize, weight: .semibold),
                .foregroundColor: Self.ahead,
                .paragraphStyle: style
            ])
            for (i, w) in doc.words.enumerated() {
                attr.addAttribute(.foregroundColor, value: color(i, position), range: w.range)
            }
            let off = tv.contentOffset
            tv.attributedText = attr
            tv.setContentOffset(off, animated: false)
            shownText = doc.text; shownSize = fontSize; shownPos = position
        }

        func restyle(from old: Int, to new: Int) {
            guard let tv else { return }
            let lo = max(0, min(old, new) - 1), hi = min(doc.words.count - 1, max(old, new) + 1)
            guard lo <= hi else { shownPos = new; return }
            tv.textStorage.beginEditing()
            for i in lo...hi {
                tv.textStorage.addAttribute(.foregroundColor, value: color(i, new), range: doc.words[i].range)
            }
            tv.textStorage.endEditing()
            shownPos = new
        }

        func followIfAllowed(position: Int) {
            guard let tv, !doc.words.isEmpty, !dragging, Date() >= pausedUntil else { return }
            let idx = max(0, min(position + 1, doc.words.count - 1))
            let lm = tv.layoutManager
            let glyphs = lm.glyphRange(forCharacterRange: doc.words[idx].range, actualCharacterRange: nil)
            let rect = lm.boundingRect(forGlyphRange: glyphs, in: tv.textContainer)
            let y = rect.minY + tv.textContainerInset.top
            let maxOff = max(0, tv.contentSize.height - tv.bounds.height)
            let target = max(0, min(y - tv.bounds.height * 0.22, maxOff))
            if abs(tv.contentOffset.y - target) > 1 {
                UIView.animate(withDuration: 0.3, delay: 0, options: [.beginFromCurrentState, .curveEaseOut]) {
                    tv.contentOffset = CGPoint(x: 0, y: target)
                }
            }
        }

        @objc func tapped(_ g: UITapGestureRecognizer) {
            guard let tv else { return }
            var p = g.location(in: tv)
            p.x -= tv.textContainerInset.left; p.y -= tv.textContainerInset.top
            let ch = tv.layoutManager.characterIndex(for: p, in: tv.textContainer,
                                                     fractionOfDistanceBetweenInsertionPoints: nil)
            if let i = doc.words.firstIndex(where: { $0.range.location + $0.range.length > ch }) {
                pausedUntil = .distantPast
                onTapWord(i - 1)     // a palavra tocada vira a "próxima a falar"
            }
        }

        func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { dragging = true }
        func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
            dragging = false
            pausedUntil = Date().addingTimeInterval(3)
        }
    }
}
