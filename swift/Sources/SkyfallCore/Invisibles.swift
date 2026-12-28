import Foundation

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
