// ---------------------------------------------------------------------------
// OtherControls: risky buttons in languages that have no file yet
//
// Skyfall takes no requests in these, but the apps it clicks in can be in any
// of them. When one gets a file of its own, its words move there.
//
// Left out are words that are also titles, such as the Dutch "wissen", in
// German a section of the news.
// ---------------------------------------------------------------------------

/// By ISO 639-1 code; read like `SafetyWords.controls`.
let otherControls: [String: WordList] = [
    "de": WordList(words: [
        "löschen", "entfernen", "senden", "absenden", "verschicken", "kaufen", "bezahlen", "bestellen",
        "überweisen", "veröffentlichen", "kündigen", "zurücksetzen", "deinstallieren", "abmelden",
        "papierkorb leeren", "ausschalten", "neustart",
    ]),
    "it": WordList(words: [
        "elimina", "cancella", "rimuovi", "invia", "acquista", "compra", "paga", "pubblica", "disinstalla",
        "ripristina", "svuota",
    ]),
    "nl": WordList(words: [
        "verwijderen", "verwijder", "verzenden", "versturen", "verstuur", "kopen", "betalen", "uitloggen",
    ]),
    "pt": WordList(words: [
        "eliminar", "enviar", "comprar", "pagar", "publicar", "transferir", "desinstalar",
        "excluir", "apagar", "remover", "redefinir",
    ]),
    // The rest is from Freefall (see THIRD_PARTY_NOTICES.md).
    // Not "перевести": on a button it is mostly "translate".
    "ru": WordList(words: [
        "отправить", "отправь", "удалить", "удали", "купить", "оплатить", "опубликовать", "стереть", "отписаться",
        "заказать", "оформить заказ", "очистить корзину",
    ]),
    "ar": WordList(parts: [
        "أرسل", "ارسل", "احذف", "امسح", "ادفع", "حذف", "إرسال", "ارسال", "شراء", "إزالة", "ازالة", "إلغاء الاشتراك",
    ]),
    // A vowel sign belongs to the letter before it, so "भेज" is not in "भेजें".
    "hi": WordList(parts: [
        "भेज", "भेजें", "भेजे", "भेजो", "भेजिए", "हटा", "मिटा", "डिलीट", "खरीद", "खरीदें", "खरीदे", "खरीदो", "खरीदिए",
        "भुगतान", "सबमिट", "सदस्यता रद्द",
    ]),
    "ja": WordList(parts: [
        "送信", "削除", "購入", "支払", "投稿", "送金", "提出", "配信停止", "購読解除", "登録解除", "注文する", "注文を確定",
        "注文確定", "消去",
    ]),
]
