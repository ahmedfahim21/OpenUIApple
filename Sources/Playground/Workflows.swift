import AppKit
import OpenUIApple

extension Studio {
    /// The host supplies its own warehouse rounding policy to the model.
    static let cartons = AppleFunction("Cartons", parameters: [.init("units", .number), .init("capacity", .number)],
                                       returns: .number, description: "Whole cartons needed for an integer number of units.") { args in
        guard case .number(let units)? = args["units"]?.kind, units.isFinite, units >= 0, units.rounded() == units,
              case .number(let capacity)? = args["capacity"]?.kind, capacity.isFinite,
              capacity >= 1, capacity.rounded() == capacity else { throw CocoaError(.coderInvalidValue) }
        return .number(ceil(units / capacity))
    }

    /// Checkpoints stay in this session. Never save arbitrary pasted or live data implicitly.
    var checkpointFields: Set<String>? {
        guard !liveAnswer, source == .saved, editor.string == Example.all[sample].source else { return nil }
        switch Example.all[sample].title {
        case "Workshop plan": return ["$guests", "$hour"]
        case "Café rehearsal": return ["$i", "$flip", "$review"]
        case "Market countdown": return ["$day", "$lead", "$hour"]
        case "Studio equipment": return ["$deposit"]
        case "Dispatch ledger": return ["$sent"]
        default: return nil
        }
    }

    @objc func saveCheckpoint() {
        guard canExport, let fields = checkpointFields else { return }
        do {
            checkpoints[sample] = try document.storedMessage(fields: fields).encoded
            notice = "Checkpoint saved for this session. Restore it from Use answer."
            displayTarget()
        } catch { NSApp.presentError(error) }
    }

    @objc func restoreCheckpoint() {
        guard canExport, checkpointFields != nil, let text = checkpoints[sample] else { return }
        do {
            notice = "Restored the saved checkpoint."
            try document.restore(StoredAnswer(reading: text))
        } catch { NSApp.presentError(error) }
    }

    @objc func changeAppearance() {
        guard let key = inspectedKey, let detail = answer.inspect(key) else { return }
        let id = detail.statement
        switch appearancePicker.selectedSegment {
        case 1: appearances[id] = .aqua
        case 2: appearances[id] = .darkAqua
        default: appearances.removeValue(forKey: id)
        }
        answer.componentAppearance = { [weak self] statement, _ in
            self?.appearances[statement].flatMap { NSAppearance(named: $0) }
        }
    }
}
