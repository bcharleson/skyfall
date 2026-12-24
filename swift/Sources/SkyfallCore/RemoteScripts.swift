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
    // A shell takes a backslash and the line break after it out, even inside a
    // word. Not in a comment, though, and not before a carriage return: there
    // the next line is a command of its own.
    let spliced = visible.replacingOccurrences(of: #"\\\r?\n"#, with: "", options: .regularExpression)
    let separate = visible.replacingOccurrences(of: #"\\\r?\n"#, with: "\n", options: .regularExpression)
    return (spliced == visible ? [visible] : [spliced, separate]).contains(where: readsAsRemoteScript)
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
