import Testing
@testable import SkyfallCore

@Suite struct WholeWordCorrectionTests {
    @Test("A correction changes whole words only", arguments: [
        ("Say no now, no.", ["no": "Notes"], "Say Notes now, Notes."),
        ("open Get Hub's page", ["get hub": "GitHub"], "open GitHub's page"),
        ("open get hubs", ["get hub": "GitHub"], "open get hubs"),
        ("forget hub", ["get hub": "GitHub"], "forget hub"),
        ("nono no", ["no": "no no"], "nono no no"),
        ("play café", ["caf": "x"], "play café"),
        ("open c++ docs", ["c++": "Swift"], "open Swift docs"),
        ("깃헙을 열어", ["깃헙": "GitHub"], "GitHub을 열어"),
        ("type no", ["no": "Notes"], "type no"),
    ])
    func wholeWords(text: String, words: [String: String], expected: String) {
        #expect(CustomWords.apply(text, user: words) == expected)
    }

    @Test("The built-in corrections still work")
    func builtIn() {
        #expect(CustomWords.applyToSpeech("go to archive.org") == "go to arxiv.org")
        #expect(CustomWords.applyToSpeech("open the internet archive at archive.org")
            == "open the internet archive at archive.org")
    }
}
