import Foundation

// ---------------------------------------------------------------------------
// RiskyControls: names of controls that spend, publish, delete or shut down
//
// The acts of a language are looked for in requests too, so they hold only
// words that are risky wherever they stand. The names here are read on a
// control alone: "Merge" can be a word of any sentence, "Merge pull request"
// on a button is not. The words are in Languages.
// ---------------------------------------------------------------------------

/// No button has a longer word in a language whose words are found as `parts`.
private let maxWordWithParts = 16

private let actingRoles: Set<String> = ["AXButton", "AXMenuItem", "AXLink"]

/// True for a control whose name says that a click cannot be taken back.
public func isRiskyControl(_ element: Element) -> Bool {
    actingRoles.contains(element.role) && isRiskyName(NormalizedText(element.label), isLink: element.role == "AXLink")
}

/// The same for a place found by looking: `target` is how the request
/// describes it, such as "the green Deploy button".
func isRiskyTarget(_ target: String) -> Bool {
    if let visible = withoutInvisibles(target), isRiskyTarget(visible) { return true }
    var name = NormalizedText(target).value.split(separator: " ")
    while let first = name.first, ["the", "a", "an", "this", "that"].contains(first) { name.removeFirst() }
    let isButton = name.last.map { ["button", "link"].contains($0) } ?? false
    while let last = name.last, ["button", "link", "icon"].contains(last) { name.removeLast() }
    // A color or a place can come before the name of a button. Without that
    // word it may be a thing: "the red book".
    return name.indices.prefix(isButton ? name.count : 1).contains { isRiskyName(NormalizedText(name[$0...].joined(separator: " ")), isLink: false) }
}

/// The words that are not too long. "删除report2026" is two: a word of another
/// script next to Latin letters or digits is one of its own.
private func shortWords(_ name: String) -> String {
    name.replacingOccurrences(of: "(?<=[a-z0-9])(?=[^a-z0-9 ])|(?<=[^a-z0-9 ])(?=[a-z0-9])", with: " ", options: .regularExpression)
        .split(separator: " ").filter { $0.count <= maxWordWithParts }.joined(separator: " ")
}

private func isRiskyName(_ name: NormalizedText, isLink: Bool) -> Bool {
    // Longer names are titles of rows and cards, not what a button does.
    let words = (name.unhidden ?? name.value).split(separator: " ")
    guard words.count <= 6 else { return false }
    return (Language.all.map(\.safety.controls) + otherControls.values).contains { list in
        var list = list
        if isLink { list.openings = [] }
        // In languages without spaces a title is one long word: `parts` count
        // only in the others.
        guard words.contains(where: { $0.count > maxWordWithParts }) else { return list.matches(name) }
        let parts = WordList(parts: list.parts, except: list.except)
        if !parts.isEmpty, [name.value, name.unhidden].contains(where: { parts.matches(shortWords($0 ?? "")) }) { return true }
        list.parts = []
        return list.matches(name)
    }
}
