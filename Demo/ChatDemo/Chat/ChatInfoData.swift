import ChatMotion
import Foundation

/// Presentation values supplied by a source for the same conversation.
struct ChatInfoData {
    struct Model: Identifiable, Equatable {
        let id: String
        let displayName: String
        let qualityOptions: [String]
    }

    struct ModelSelection: Equatable {
        let model: Model
        let quality: String
    }

    struct InjectionRecord: Identifiable {
        let id: Int
        let title: String
        let detail: String
    }

    struct InjectionSummary {
        let requestedAt: Date
        let retrieved: Int
        let included: Int
    }

    struct ContextCategory: Identifiable {
        let title: String
        let count: Int
        var id: String { title }
    }

    struct CacheUsage {
        let hit: Int
        let miss: Int

        var fraction: Double {
            let total = Double(hit) + Double(miss)
            return total > 0 ? Double(hit) / total : 0
        }
    }

    let selection: ModelSelection
    let models: [Model]
    let injection: InjectionSummary
    let injectionRecords: [InjectionRecord]
    let context: [ContextCategory]
    let contextMeasuredAt: Date
    let contextUnit: String
    let cache: CacheUsage?
    var cacheLoadStage: ChatInfoCacheStage = .ready
    var hasValidCacheSnapshot = true
    let history: [ChatMessagePreview]
    let moments: ChatMomentsSource

    var injectionLabel: String { "已加入 \(injection.included) 条" }
    var contextLabel: String { "\(context.reduce(0) { $0 + $1.count }.formatted()) \(contextUnit)" }
}
