import Foundation

// ---------------------------------------------------------------------------
// TypedText: what was typed does not go into the history, only its length
//
// A message, an address or a code typed for the person has no use in a log.
// After Freefall's typed_text (see THIRD_PARTY_NOTICES.md).
// ---------------------------------------------------------------------------

public func typedPlaceholder(_ text: String) -> String {
    "[typed \(text.count) character\(text.count == 1 ? "" : "s")]"
}

/// `line` without the typed texts. One of a few characters is taken out only
/// where it stands as a word: "ok" is also in "look".
public func withoutTypedText(_ line: String, typed: [String]) -> String {
    let texts = Set(typed.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }).filter { !$0.isEmpty }
    // One pass, the longest first, so nothing is looked for in a placeholder.
    let pattern = texts.sorted { ($0.count, $0) > ($1.count, $1) }.map { text in
        let escaped = NSRegularExpression.escapedPattern(for: text)
        return text.count < 6 ? "(?<![\\p{L}\\p{N}])\(escaped)(?![\\p{L}\\p{N}])" : escaped
    }.joined(separator: "|")
    guard !pattern.isEmpty, let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
        return line
    }
    var result = line
    for match in regex.matches(in: line, range: NSRange(line.startIndex..., in: line)).reversed() {
        // The same UTF-16 places: later ones are replaced first.
        guard let range = Range(match.range, in: result) else { continue }
        result.replaceSubrange(range, with: typedPlaceholder(String(result[range])))
    }
    return result
}

/// A request as the history shows it. What a search looks for stays: the
/// address of its results has it too. What the request says to type never does.
public func requestForHistory(_ request: String, typed: [String]) -> String {
    let queries = searchedFor(request)
    return withoutTypedText(request, typed: typed.filter { !queries.contains($0) } + requestedTexts(request))
}

/// What a search request looks for: all of it, or its part before another
/// step or place. Nothing after that counts: 'search for shoes, then put "My
/// PIN" there' looks for shoes.
private func searchedFor(_ request: String) -> Set<String> {
    guard isSearchRequest(request),
        let verb = request.range(of: #"^\s*(?:search for|look up)\s"#, options: [.regularExpression, .caseInsensitive])
    else { return [] }
    let all = String(request[verb.upperBound...])
    let end = all.range(of: #"[,.;]|\s(?:and|then|in|into|on)\s"#, options: [.regularExpression, .caseInsensitive])
    let quotes = CharacterSet(charactersIn: "\"\u{201C}\u{201D}").union(.whitespaces)
    return Set([all, String(all[..<(end?.lowerBound ?? all.endIndex)])].flatMap { text in
        let bare = text.trimmingCharacters(in: quotes)
        return [bare, searchQuery(bare)]
    })
}

/// What a request says to type: "type hello and press return". Not what to
/// search for: that is in the address of the results anyway.
public func requestedTexts(_ request: String) -> [String] {
    var commands: [Command] = []
    switch parseRequest(request) {
    case .single(let command)?: commands = [command]
    case .compound(let all)?: commands = all
    default: break
    }
    let parsed = commands.compactMap { command -> String? in
        if case .type(let text) = command { return text }
        return nil
    }
    if !parsed.isEmpty { return parsed }
    // "Open Notes and type hello": from the typing verb on.
    guard let verb = request.range(
        of: #"(?:^|\b(?:and|then)\s+|[.,;]\s*)(?:type|write|enter|input|fill in)\s"#,
        options: [.regularExpression, .caseInsensitive]
    ) else { return [] }
    let clause = request[verb].range(of: #"(?:type|write|enter|input|fill in)\s$"#, options: [.regularExpression, .caseInsensitive])
    return typingPayload(String(request[(clause ?? verb).lowerBound...])).map { [$0] } ?? []
}
