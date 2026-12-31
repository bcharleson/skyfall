import Foundation
import Testing
@testable import SkyfallCore

@Suite struct RiskyControlsTests {
    private func control(_ label: String, _ role: String = "AXButton") -> Element {
        Element(id: "a", role: role, label: label, x: 500, y: 400, width: 80, height: 20, enabled: true, ref: nil)
    }

    private func asks(_ element: Element, task: String = "go on") -> Bool {
        needsConfirmationAction(
            task: task, action: .click(element: element, x: 540, y: 410), frontAppName: "Safari"
        )
    }

    @Test("Buttons that spend, publish, delete or shut down ask", arguments: [
        "Check Out", "Merge pull request", "Squash and merge", "Deploy", "Deploy to production", "Shut Down\u{2026}",
        "Restart", "Move to Bin", "Empty Bin", "Cancel Subscription", "Close Account", "Clear History\u{2026}",
        "Unsubscribe", "Subscribe now", "Donate", "Upgrade Plan", "Book now", "Block", "Block Contact", "Revoke",
    ])
    func risky(label: String) {
        #expect(asks(control(label)))
        #expect(asks(control(label, "AXMenuItem")))
        #expect(agentStepNeedsConfirmation(
            .click(element: control(label), x: 540, y: 410), frontAppName: "Safari", focused: nil
        ))
    }

    @Test("So do buttons in other languages", arguments: [
        "L\u{F6}schen", "Lo\u{308}schen", "Jetzt kaufen", "Supprimer", "Se d\u{E9}connecter", "Enviar", "Cerrar sesi\u{F3}n",
        "Excluir", "Elimina", "Verwijderen",
        "Effacer", "Envoyer", "Acheter", "Payer", "Commander", "Publier", "Réinitialiser", "Désinstaller",
        "Vider la corbeille", "Éteindre", "Redémarrer", "Résilier",
    ])
    func otherLanguages(label: String) { #expect(asks(control(label))) }

    @Test("And in Spanish, as macOS and the web word them in Spain and in Latin America", arguments: [
        "Anular suscripción", "Cancelar suscripción", "Cancelar la suscripción a “Boletín”", "Cancelar mi membresía",
        "Darse de baja", "Cancelar pedido", "Cancelar reservación", "Cerrar cuenta", "Desactivar mi cuenta",
        "Bloquear remitente", "Bloquear al remitente", "Bloquear a esta persona", "Bloquear este contacto", "Bloquear y reportar",
        "Reiniciar…", "Reiniciar ahora", "Apagar…", "Apagar equipo…", "Revocar código de acceso", "Fusionar", "Combinar",
        "Suscribirse", "SUSCRIBIRSE E INSTALAR", "Empezar prueba gratis", "Iniciar periodo de prueba gratis", "Mejorar plan",
        "Reservar", "Reservar ahora", "RESERVAR EL LIBRO", "Pedido anticipado", "Donar", "Limpiar historial", "Implementar",
    ])
    func spanish(label: String) {
        #expect(asks(control(label)))
        #expect(asks(control(label, "AXMenuItem")))
        #expect(asks(control(label.decomposedStringWithCanonicalMapping)))
    }

    @Test("Spanish names that only sound like it do not", arguments: [
        "Bloquear", "Bloquear pantalla", "Bloquear nota", "Bloque de cita", "Desactivar", "Desplegar menú", "Combinar celdas",
        "Fusionar duplicados", "Suscripciones", "Reservas", "Planes", "Mi cuenta", "Actualizar ahora", "Limpiar",
        "Reiniciando el Mac", "Cómo cancelar una suscripción y recuperar tu dinero",
    ])
    func harmlessInSpanish(label: String) { #expect(!asks(control(label))) }

    @Test("And in languages with other scripts", arguments: [
        "Отправить", "Удалить", "Usuń", "Kup teraz", "Zapłać", "إرسال", "حذف", "भेजें", "हटाएं", "खरीदें", "发送", "删除帐户", "購買",
        "送信する", "削除", "보내기", "삭제하기", "إرسال الرسالة إلى الجميع", "सभी संदेश अभी हटाएं कृपया", "删除 averylongaccountname123",
        "删除averylongaccountname123", "删除\u{200B}averylongaccountname123",
        "\u{200B}送\u{200B}信\u{200B}す\u{200B}る\u{200B}メ\u{200B}ッ\u{200B}セ\u{200B}ー\u{200B}ジ",
    ])
    func otherScripts(label: String) { #expect(asks(control(label))) }

    @Test("Characters nobody sees hide nothing", arguments: [
        "Se\u{200B}nd", "De\u{AD}lete", "Dep\u{2060}loy", "Send\u{200B}now", "S\u{200B}h\u{200B}u\u{200B}t\u{200B} \u{200B}D\u{200B}o\u{200B}w\u{200B}n",
    ])
    func invisible(label: String) { #expect(asks(control(label))) }

    @Test("Harmless names in other scripts", arguments: [
        "Отмена", "Перевести", "Anuluj", "إلغاء", "रद्द करें", "取消", "キャンセル", "내보내기", "게시판",
        "写真を間違えて削除してしまったときの対処方法",
    ])
    func harmlessScripts(label: String) { #expect(!asks(control(label))) }

    @Test("Names that only sound like it do not", arguments: [
        "Merge Cells", "Block Quote", "Bookmarks", "Book Club", "Deployments", "Subscriptions", "Cancel",
        "Clear Formatting", "Restarting your Mac", "Check Spelling", "Reply All", "Share", "Archive", "Wissen", "Abbrechen",
        "How to cancel a subscription and get your money back",
    ])
    func harmless(label: String) { #expect(!asks(control(label))) }

    @Test("Text, rows and links to articles are not such controls")
    func roles() {
        #expect(!asks(control("Unsubscribe", "AXStaticText")))
        #expect(!asks(control("Cancel subscription", "AXRow")))
        #expect(!asks(control("Deploy to Kubernetes", "AXLink")))
        #expect(!asks(control("Check out our blog", "AXLink")))
        #expect(asks(control("Unsubscribe", "AXLink")))
        #expect(asks(control("Cancelar la suscripción", "AXLink")))
        #expect(!asks(control("Donar sangre", "AXLink")))
    }

    @Test("A place found by looking is judged by its description")
    func places() {
        #expect(isRiskyTarget("the green Deploy button"))
        #expect(isRiskyTarget("Merge pull request"))
        #expect(!isRiskyTarget("the picture of the truck"))
        #expect(!isRiskyTarget("the red book"))
    }

    @Test("Return on such a button asks an agent's person")
    func focusedButton() {
        let field = FocusedField(role: "AXButton", label: "Deploy")
        #expect(agentStepNeedsConfirmation(
            .press(KeyCombo(modifiers: [], key: "return")), frontAppName: "Safari", focused: field
        ))
    }

    @Test("The words are written the way names are compared, and no language is listed twice")
    func lists() {
        for list in Language.all.map(\.safety.controls) + otherControls.values {
            for entry in list.entries { #expect(NormalizedText(entry).value == entry, "\(entry)") }
        }
        #expect(Set(otherControls.keys).isDisjoint(with: Language.all.map(\.code)))
    }
}
