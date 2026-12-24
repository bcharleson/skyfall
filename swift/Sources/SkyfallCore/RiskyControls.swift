import Foundation

// ---------------------------------------------------------------------------
// RiskyControls: names of controls that spend, publish, delete or shut down
//
// `IRREVERSIBLE` is looked for in requests too, so it holds only words that
// are risky wherever they stand. The names here are read on a control alone:
// "Merge" can be a word of any sentence, "Merge pull request" on a button
// is not. Names that often only open a sheet or an editor ("Reply All",
// "Share", "Archive") are left to the second opinion.
// ---------------------------------------------------------------------------

/// The whole name of the control. Many go on harmlessly: "Check out our blog",
/// "Block quote", "Merge cells".
private let riskyNames: Set<String> = [
    "check out", "merge", "block", "restart", "shut down", "revoke", "terminate", "deactivate",
    "subscribe", "unsubscribe", "donate", "deploy", "wipe", "book", "reserve",
]

/// How the name of a button or a menu command starts.
private let riskyOpenings = [
    "merge pull request", "squash and merge", "rebase and merge", "merge when ready", "force push",
    "deploy to", "deploy now", "redeploy", "roll back", "promote to production",
    "move to bin", "empty bin", "clear history", "clear all", "clear data", "wipe",
    "close account", "close my account", "deactivate account", "terminate",
    "cancel subscription", "cancel my subscription", "cancel membership", "cancel plan",
    "cancel booking", "cancel reservation", "end subscription",
    "shut down", "restart now", "restart computer", "revoke",
    "subscribe now", "subscribe and", "unsubscribe", "donate", "upgrade plan", "upgrade now",
    "book now", "reserve now", "rent now", "place bid", "start free trial", "start trial",
    "block user", "block contact", "block caller", "block sender", "block this", "block and report",
]

/// Words of other languages, anywhere in a short name. Left out:
/// words that are also titles, such as the Dutch "wissen", in German a section of
/// the news. Korean attaches endings to its words and needs more than a list.
private let riskyForeignWords = [
    // German
    "l\u{F6}schen", "entfernen", "senden", "absenden", "verschicken", "kaufen", "bezahlen", "bestellen",
    "\u{FC}berweisen", "ver\u{F6}ffentlichen", "k\u{FC}ndigen", "zur\u{FC}cksetzen", "deinstallieren", "abmelden",
    "papierkorb leeren", "ausschalten", "neustart",
    // French
    "supprimer", "effacer", "envoyer", "acheter", "payer", "commander", "publier", "r\u{E9}initialiser",
    "d\u{E9}sinstaller", "se d\u{E9}connecter", "vider la corbeille", "\u{E9}teindre", "red\u{E9}marrer", "r\u{E9}silier",
    // Spanish and Portuguese
    "eliminar", "borrar", "enviar", "comprar", "pagar", "publicar", "transferir", "desinstalar",
    "restablecer", "cerrar sesi\u{F3}n", "vaciar papelera", "excluir", "apagar", "remover", "redefinir",
    // Italian
    "elimina", "cancella", "rimuovi", "invia", "acquista", "compra", "paga", "pubblica", "disinstalla",
    "ripristina", "svuota",
    // Dutch
    "verwijderen", "verwijder", "verzenden", "versturen", "verstuur", "kopen", "betalen", "uitloggen",
]

/// More words, from Freefall (see THIRD_PARTY_NOTICES.md) and for Polish.
private let riskyWordsWithSpaces = [
    // Russian. Not "перевести": on a button it is mostly "translate".
    "отправить", "отправь", "удалить", "удали", "купить", "оплатить", "опубликовать", "стереть", "отписаться",
    "заказать", "оформить заказ", "очистить корзину",
    // Polish
    "usuń", "wyślij", "kup", "kup teraz", "kupuję", "zapłać", "opublikuj", "zamów", "zamawiam", "odinstaluj",
    "wyloguj", "wyloguj się", "opróżnij kosz", "przelej",
]
/// Languages that put no space around a word, or endings on it: found
/// anywhere in a name.
private let riskyPieces = [
    // Arabic
    "أرسل", "ارسل", "احذف", "امسح", "ادفع", "حذف", "إرسال", "ارسال", "شراء", "إزالة", "ازالة", "إلغاء الاشتراك",
    // Hindi
    "भेज", "हटा", "मिटा", "डिलीट", "खरीद", "भुगतान", "सबमिट", "सदस्यता रद्द",
    // Chinese
    "发送", "删除", "购买", "付款", "支付", "发布", "转账", "提交", "退订", "取消订阅", "下单", "移除", "清空回收站", "清空废纸篓",
    "發送", "刪除", "購買", "轉帳", "取消訂閱",
    // Japanese
    "送信", "削除", "購入", "支払", "投稿", "送金", "提出", "配信停止", "購読解除", "登録解除", "注文する", "注文を確定", "注文確定", "消去",
    // Korean
    "보내기", "전송", "삭제", "구매", "결제", "게시", "송금", "제출", "구독 취소", "구독취소", "주문하", "지우기", "제거", "탈퇴",
].map { Array($0.unicodeScalars) }
/// Names those pieces are in by chance: "export" and "message board" in Korean.
private let harmlessPieces = ["내보내기", "게시판"]
/// Longer names in these languages are titles, not what a button does.
private let maxPiecedName = 16

/// Characters that show nothing: zero-width spaces and joiners, soft hyphens,
/// marks of direction. From Freefall (see THIRD_PARTY_NOTICES.md).
private func isInvisible(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar.value {
    case 0xAD, 0x34F, 0x61C, 0x115F, 0x1160, 0x17B4, 0x17B5, 0x180B...0x180F, 0x200B...0x200F, 0x202A...0x202E,
         0x2060...0x206F, 0x3164, 0xFE00...0xFE0F, 0xFEFF, 0xFFA0:
        return true
    default: return false
    }
}

/// The text without characters nobody sees; nil when it has none.
func withoutInvisibles(_ text: String) -> String? {
    guard text.unicodeScalars.contains(where: isInvisible) else { return nil }
    return String(String.UnicodeScalarView(text.unicodeScalars.filter { !isInvisible($0) }))
}

private let actingRoles: Set<String> = ["AXButton", "AXMenuItem", "AXLink"]

/// True for a control whose name says that a click cannot be taken back.
public func isRiskyControl(_ element: Element) -> Bool {
    guard actingRoles.contains(element.role) else { return false }
    return isRiskyName(element.label, isLink: element.role == "AXLink")
}

/// The same for a place found by looking: `target` is how the request
/// describes it, such as "the green Deploy button".
func isRiskyTarget(_ target: String) -> Bool {
    var name = words(target)
    while let first = name.first, ["the", "a", "an", "this", "that"].contains(first) { name.removeFirst() }
    while let last = name.last, ["button", "link", "icon"].contains(last) { name.removeLast() }
    // A color or a place can come before the name.
    return name.indices.contains { isRiskyName(name[$0...].joined(separator: " "), isLink: false) }
}

private func isRiskyName(_ label: String, isLink: Bool) -> Bool {
    if let visible = withoutInvisibles(label), isRiskyName(visible, isLink: isLink) { return true }
    // Composed, so that an "\u{F6}" made of two characters is the same letter.
    let name = words(label.precomposedStringWithCanonicalMapping)
    // Longer names are titles of rows and cards, not what a button does.
    guard !name.isEmpty, name.count <= 6 else { return false }
    let phrase = name.joined(separator: " ")
    if riskyNames.contains(phrase) { return true }
    // "Unsubscribe from this list" is a link that does it, "Deploy to
    // Kubernetes" one to an article: links count by their whole name.
    if !isLink, riskyOpenings.contains(where: { "\(phrase) ".hasPrefix("\($0) ") }) { return true }
    if (riskyForeignWords + riskyWordsWithSpaces).contains(where: { containsPhrase(haystack: phrase, needle: $0) }) {
        return true
    }
    guard label.count <= maxPiecedName else { return false }
    let shown = Array(harmlessPieces.reduce(label.precomposedStringWithCanonicalMapping) {
        $0.replacingOccurrences(of: $1, with: " ")
    }.unicodeScalars)
    // Scalars: as characters, a Hindi word is not found with a vowel sign after it.
    return riskyPieces.contains { shown.contains($0) }
}

/// True when the request says the control's whole name: "click Share" has
/// chosen Share. A name Skyfall picked for "let the others see it" has not.
public func requestSpellsOut(task: String, element: Element) -> Bool {
    let name = words(element.label)
    guard !name.isEmpty else { return false }
    return containsPhrase(haystack: task, needle: name.joined(separator: " "))
}
