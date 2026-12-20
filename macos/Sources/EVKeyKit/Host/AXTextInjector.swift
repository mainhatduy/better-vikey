import ApplicationServices
import CoreGraphics
import Foundation

struct AXTextEdit: Equatable {
    let text: String
    let caretUTF16: Int
    let trailingVK: UInt16?

    /// Computes the full replacement text and UTF-16 caret offset for `edit` applied at `selectedRange`.
    /// Returns `nil` if `selectedRange` is out of bounds, splits a surrogate pair, or precedes fewer
    /// characters than `edit` deletes.
    static func compute(currentText: String, selectedRange: CFRange, edit: TextEdit) -> AXTextEdit? {
        let deleteChars = edit.prefixEmptyChar ? max(0, edit.backspaces - 1) : edit.backspaces
        let (expandedUnits, cursorBack) = MacroVars.splitCursor(MacroVars.expand(edit.text))
        let expandedText = String(decoding: expandedUnits, as: UTF16.self)

        var inserted = expandedText
        var trailingVK: UInt16?
        switch edit.resend {
        case .char(let unit)?:
            inserted.append(contentsOf: String(decoding: [unit], as: UTF16.self))
        case .vk(let vk)?:
            trailingVK = vk
        case nil:
            break
        }

        let utf16 = currentText.utf16
        let loc = selectedRange.location
        let len = selectedRange.length
        guard loc >= 0, len >= 0, loc + len <= utf16.count else { return nil }

        let startUTF16 = utf16.index(utf16.startIndex, offsetBy: loc)
        let endUTF16 = utf16.index(startUTF16, offsetBy: len)
        guard let cursorIndex = String.Index(startUTF16, within: currentText),
              let selectionEnd = String.Index(endUTF16, within: currentText) else {
            return nil
        }

        var replaceStart = cursorIndex
        for _ in 0..<deleteChars {
            guard replaceStart > currentText.startIndex else { return nil }
            replaceStart = currentText.index(before: replaceStart)
        }

        let prefix = currentText[..<replaceStart]
        let suffix = currentText[selectionEnd...]
        let newText = String(prefix) + inserted + String(suffix)

        var caretIndex: String.Index
        if let back = cursorBack {
            caretIndex = newText.index(newText.startIndex, offsetBy: prefix.count + expandedText.count)
            for _ in 0..<back {
                if caretIndex > newText.startIndex {
                    caretIndex = newText.index(before: caretIndex)
                }
            }
        } else {
            caretIndex = newText.index(newText.startIndex, offsetBy: prefix.count + inserted.count)
        }

        return AXTextEdit(
            text: newText,
            caretUTF16: caretIndex.utf16Offset(in: newText),
            trailingVK: trailingVK
        )
    }
}

enum AXTextInjector {
    /// Replaces text directly through Accessibility so inline autocomplete selections are cleared
    /// atomically without synthetic `U+202F` or backspaces. Returns `false` if any AX step fails.
    static func apply(_ edit: TextEdit, to element: AXUIElement, postTap: (CGEvent) -> Void) -> Bool {
        AXUIElementSetMessagingTimeout(element, 0.05)

        var settable: DarwinBoolean = false
        guard AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &settable) == .success,
              settable.boolValue else {
            return false
        }

        var valueOut: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueOut) == .success,
              let currentText = valueOut as? String else {
            return false
        }

        var rangeOut: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeOut) == .success,
              let rawRange = rangeOut, CFGetTypeID(rawRange) == AXValueGetTypeID() else {
            return false
        }
        let axRangeValue = rawRange as! AXValue
        var selectedRange = CFRange()
        guard AXValueGetType(axRangeValue) == .cfRange,
              AXValueGetValue(axRangeValue, .cfRange, &selectedRange) else {
            return false
        }

        guard let next = AXTextEdit.compute(currentText: currentText, selectedRange: selectedRange, edit: edit) else {
            return false
        }

        guard AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString, next.text as CFString) == .success else {
            return false
        }

        var nextRange = CFRange(location: next.caretUTF16, length: 0)
        guard let nextAXRange = AXValueCreate(.cfRange, &nextRange),
              AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, nextAXRange) == .success else {
            return false
        }

        if let vk = next.trailingVK, let code = KeyMap.keycode(forVK: vk) {
            for down in [true, false] {
                if let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) {
                    event.setIntegerValueField(.eventSourceUserData, value: KeyInjector.marker)
                    postTap(event)
                }
            }
        }
        return true
    }
}
