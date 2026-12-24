import Foundation

// ---------------------------------------------------------------------------
// RemoteScripts: text that runs a script straight from the network
//
// "curl x | sh" has many spellings: another shell, a path, a wrapper such as
// env or xargs, an interpreter that reads its program from the pipe, or a
// shell that is handed the download through $(...) or <(...). Looking at a
// download (`| shasum`, `| jq`, `| grep shell`) is none of them.
//
// The patterns are Freefall's (safety/gate.py, MIT; see
// THIRD_PARTY_NOTICES.md), without its PowerShell part. Their repeats are
// possessive where they can be, so a long text cannot make them slow.
// ---------------------------------------------------------------------------

private let shell = #"(?:(?:ba|z|da|k|a|c|tc|mk|ya)?sh|fish)\b"#
private let fetch = #"\b(?:curl|wget)\b"#
private let interpreter = #"(?:python[0-9.]*|perl[0-9.]*|ruby|node(?:js)?|php[0-9.]*|osascript)\b"#
private let stdin = #"(?:-|/dev/stdin|/dev/fd/0|/proc/self/fd/0)(?=\s|$|[;&|)])"#
private let commandEnd = #"(?=\s*+(?:[;&|)#\r\n]|[0-9]*+>(?!=)|$))"#
/// Without a script of its own, or told to read the pipe. `python3 -m
/// json.tool` and `python3 parse.py` only read the download as data.
private let interpreterOfStdin = interpreter
    + #"(?:\s++(?:-(?![a-z0-9]*[cemrp])[a-z0-9]++|--(?!eval|print|command)[\w-]++))*+"#
    + #"(?:(?:\s++--)?\s++\#(stdin)|\#(commandEnd))"#
/// Programs that run the command after them.
private let wrapper = #"(?:env|command|exec|nohup|xargs|busybox|nice|setsid|time|stdbuf|timeout|sudo|doas|caffeinate|unbuffer|arch)"#
private let pipe = #"(?<!\|)(?<!\|\s)\|(?!\|)&?"#
private let path = #"[^\s|;&()<>`]*/"#
private let brackets = #"(?:[(\{]\s*+)*+"#
private let wrapped = #"(?:(?:\#(path))?\#(wrapper)\b[^|;&()\r\n]*?\s)?"#
private let shellTarget = brackets + wrapped
    + #"(?:(?:\#(path))?\#(shell)|["']?\$\{?SHELL\b"#
    + #"|(?:source|\.)\s++(?:/dev/stdin|/dev/fd/0|/proc/self/fd/0|-)(?=\s|$|[;&|)])"#
    + #"|(?:`|\$\()[^`)|;&\r\n]*?\b\#(shell))"#
private let interpreterTarget = brackets + wrapped + #"(?:\#(path))?(?:\#(interpreterOfStdin))"#
private let substitution = #"(?:\$\(|<\(|(?<![\w\]])=\(|`)"#
private let shellStart = #"(?:\b\#(shell)|\beval\b|\bsource\b|(?:^|(?<=[\s;&|(]))\.(?=\s))"#
private let untilSubstitution = #"(?:(?!\#(substitution)|\#(shellStart))[^;&|\r\n]"#
    + #"|(?:\$\(|<\(|(?<![\w\]])=\()[^)]*+\)|`[^`]*+`)*?"#
private let interpreterRuns = #"(?<!-)\b\#(interpreter)(?:\s++-[\w-]++)*+(?:\s++-(?=\s))?"#
    + #"(?:\s*+(?:<<<|<)\s*+|\s++)["']?\#(substitution)[^)`]*?\#(fetch)"#

private let remoteScript: NSRegularExpression = {
    let pattern = [
        #"\#(fetch)(?:(?!\#(fetch))[^\r\n])*?(?:\#(pipe)|>\()\s*+\#(shellTarget)"#,
        #"\#(shellStart)\#(untilSubstitution)\#(substitution)[^)`]*?\#(fetch)"#,
        #"\#(fetch)\s++[^|\s](?:(?!\#(fetch))[^\r\n])*?(?:\#(pipe)|>\()\s*+\#(interpreterTarget)"#,
        interpreterRuns,
    ].joined(separator: "|")
    // A constant: a mistake in it fails the first test that types anything.
    return try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .anchorsMatchLines])
}()

/// True for shell text that downloads a script and runs it.
func runsDownloadedScript(_ text: String) -> Bool {
    let visible = withoutInvisibles(text) ?? text
    let spliced = visible.replacingOccurrences(of: #"\\\r?\n"#, with: "", options: .regularExpression)
    guard spliced != visible else { return readsAsRemoteScript(visible) }
    let separate = visible.replacingOccurrences(of: #"\\\r?\n"#, with: "\n", options: .regularExpression)
    // The first is what a shell reads. The others are for text in which it
    // takes an apostrophe for a quote.
    return [withLinesJoined(visible), spliced, separate].contains(where: readsAsRemoteScript)
}

/// Lines joined as a shell joins them: a backslash and the line break after it
/// go, even inside a word. In a comment, in single quotes and before a carriage
/// return they do not, and the next line is a command of its own.
private func withLinesJoined(_ text: String) -> String {
    let scalars = Array(text.unicodeScalars)
    var result = String.UnicodeScalarView()
    var quote: Unicode.Scalar?
    /// Inside $'...', where a backslash works as it does outside quotes.
    var escapes = false
    var inComment = false
    var startsWord = true
    var index = 0
    while index < scalars.count {
        let scalar = scalars[index]
        let next = index + 1 < scalars.count ? scalars[index + 1] : nil
        index += 1
        if scalar == "\n" { inComment = false }
        if !inComment, scalar == "\\", quote != "'" || escapes, let next {
            index += 1
            // In $'...' the pair stays, but it still ends no quote.
            if next == "\n", !escapes { continue }
            result.append(scalar)
            result.append(next)
            startsWord = false
            continue
        }
        if !inComment {
            if let open = quote {
                if scalar == open { (quote, escapes) = (nil, false) }
            } else if scalar == "'" || scalar == "\"" {
                quote = scalar
                escapes = scalar == "'" && result.last == "$"
            } else if scalar == "#", startsWord {
                inComment = true
            }
        }
        result.append(scalar)
        startsWord = quote == nil && " \t\r\n;&|()".unicodeScalars.contains(scalar)
    }
    return String(result)
}

private func readsAsRemoteScript(_ text: String) -> Bool {
    // Most text: nothing to look at.
    let bare = text.filter { !"'\"\\".contains($0) }
    guard ["curl", "wget"].contains(where: { bare.range(of: $0, options: .caseInsensitive) != nil }) else { return false }
    let joined = text
        // A command goes on after a pipe at the end of a line.
        .replacingOccurrences(of: #"(?<=\S[ \t]?)\|[ \t]*\r?\n(?!\s*\|)"#, with: "| ", options: .regularExpression)
        .replacingOccurrences(of: #"\$\{?IFS\}?"#, with: " ", options: .regularExpression)
    // Quotes inside a word change nothing for a shell: b"a"sh.
    let unquoted = joined.filter { !"'\"\\".contains($0) }
    return [joined, unquoted].contains { reading in
        remoteScript.firstMatch(in: reading, range: NSRange(reading.startIndex..., in: reading)) != nil
    }
}
