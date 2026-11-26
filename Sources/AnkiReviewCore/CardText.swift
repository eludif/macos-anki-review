import Foundation

/// Converts Anki card HTML into the plain text shown in the popup.
/// Mirrors the behaviour of the Omarchy widget's `plain_text` helper.
public enum CardText {
    private static let hiddenTags: Set<String> = ["script", "style", "template"]
    private static let breakBefore: Set<String> = ["br", "hr", "div", "p", "li", "tr"]
    private static let breakAfter: Set<String> = ["div", "p", "li", "tr"]
    private static let token = try! NSRegularExpression(
        pattern: #"<!--.*?-->|<(/?)([a-zA-Z][a-zA-Z0-9-]*)\b[^>]*>"#,
        options: [.dotMatchesLineSeparators]
    )
    private static let sound = try! NSRegularExpression(pattern: #"\[sound:[^\]]+\]"#)
    private static let answerRule = try! NSRegularExpression(
        pattern: #"<hr\b[^>]*\bid\s*=\s*["']?answer\b[^>]*>"#,
        options: [.caseInsensitive]
    )

    public static func plain(_ html: String) -> String {
        let source = html as NSString
        var parts: [String] = []
        var hidden: String?
        var cursor = 0

        func emit(upTo end: Int) {
            guard hidden == nil, end > cursor else { return }
            parts.append(decodeEntities(source.substring(with: NSRange(location: cursor, length: end - cursor))))
        }

        for match in token.matches(in: html, range: NSRange(location: 0, length: source.length)) {
            emit(upTo: match.range.location)
            cursor = match.range.location + match.range.length
            guard match.range(at: 2).location != NSNotFound else { continue } // comment
            let closing = source.substring(with: match.range(at: 1)) == "/"
            let tag = source.substring(with: match.range(at: 2)).lowercased()

            if closing {
                if tag == hidden { hidden = nil }
                else if hidden == nil, breakAfter.contains(tag) { parts.append("\n") }
            } else if hiddenTags.contains(tag), hidden == nil {
                hidden = tag
            } else if hidden == nil, breakBefore.contains(tag) {
                parts.append("\n")
            }
        }
        emit(upTo: source.length)

        let joined = parts.joined()
        let text = sound.stringByReplacingMatches(
            in: joined, range: NSRange(location: 0, length: (joined as NSString).length), withTemplate: "")
        let lines = text.components(separatedBy: .newlines)
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            .filter { !$0.isEmpty }
        return String(lines.joined(separator: "\n").prefix(16000))
    }

    /// Anki's answer HTML repeats the question; keep only what follows `<hr id=answer>`.
    public static func answerOnly(_ html: String) -> String {
        let range = NSRange(location: 0, length: (html as NSString).length)
        guard let match = answerRule.firstMatch(in: html, range: range) else { return html }
        return (html as NSString).substring(from: match.range.location + match.range.length)
    }

    private static let named: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{00A0}",
        "ndash": "–", "mdash": "—", "hellip": "…", "lsquo": "‘", "rsquo": "’",
        "ldquo": "“", "rdquo": "”", "middot": "·", "times": "×", "divide": "÷",
        "rarr": "→", "larr": "←", "uarr": "↑", "darr": "↓", "harr": "↔",
        "deg": "°", "plusmn": "±", "copy": "©", "reg": "®", "trade": "™",
        "laquo": "«", "raquo": "»", "bull": "•", "euro": "€", "pound": "£",
    ]
    private static let entity = try! NSRegularExpression(pattern: #"&(#[0-9]+|#[xX][0-9a-fA-F]+|[a-zA-Z]+);"#)

    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        let source = text as NSString
        var result = ""
        var cursor = 0
        for match in entity.matches(in: text, range: NSRange(location: 0, length: source.length)) {
            result += source.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            let body = source.substring(with: match.range(at: 1))
            var replacement: String?
            if body.hasPrefix("#") {
                let digits = body.dropFirst()
                let value = digits.first.map { $0 == "x" || $0 == "X" } == true
                    ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
                replacement = value.flatMap(Unicode.Scalar.init).map { String(Character($0)) }
            } else {
                replacement = named[body]
            }
            result += replacement ?? source.substring(with: match.range)
            cursor = match.range.location + match.range.length
        }
        return result + source.substring(from: cursor)
    }
}
