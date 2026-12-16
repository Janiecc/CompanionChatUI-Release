import Foundation

/// Author identity for the local Moments fixture. Production has no Moments
/// model yet, so this is deliberately a presentation-only value that maps back
/// to the existing chat participants instead of inventing a second user system.
struct ChatMomentsAuthor: Identifiable, Equatable, Hashable {
    let id: String
    let name: String

    var participant: ChatParticipantPreview {
        switch id {
        case "viewer": .user
        default: .assistant
        }
    }

    static let assistant = Self(id: "assistant", name: "Companion")
    static let viewer = Self(id: "viewer", name: "You")
}

/// Synthetic local photo fixtures. No reference/private photo is imported into
/// the repository; the view paints these procedurally from the fixture identity.
enum ChatMomentsPhotoFixture: String, Equatable, Hashable, Identifiable {
    case demo

    var id: Self { self }
}

enum ChatMomentsLiker: Identifiable, Equatable, Hashable {
    case author(ChatMomentsAuthor)
    case neutral(Int)

    var id: String {
        switch self {
        case .author(let author): "author.\(author.id)"
        case .neutral(let index): "neutral.\(index)"
        }
    }

    var author: ChatMomentsAuthor? {
        if case .author(let author) = self { return author }
        return nil
    }

    var isViewer: Bool { author == .viewer }
}

struct ChatMomentsComment: Identifiable, Equatable {
    let id: UUID
    let author: ChatMomentsAuthor
    /// Only set when the viewer explicitly replied to a comment. The exact
    /// target is stored, never inferred from the order of the list.
    let replyTarget: ChatMomentsAuthor?
    let text: String

    init(id: UUID = UUID(), author: ChatMomentsAuthor, replyTarget: ChatMomentsAuthor? = nil, text: String) {
        self.id = id
        self.author = author
        self.replyTarget = replyTarget
        self.text = text
    }

    /// Figma's two-level comment row: author line, then body. A reply keeps
    /// both names on the first line ("assistant 回复 viewer").
    var authorLine: String {
        guard let replyTarget else { return author.name }
        return "\(author.name) 回复 \(replyTarget.name)"
    }
}

struct ChatMomentsPost: Identifiable, Equatable {
    let id: UUID
    let author: ChatMomentsAuthor
    /// Presentation ordering key. The feed shows the newest ten posts first;
    /// `relativeTime` is the already-localized label drawn in the header.
    let publishedAt: Date
    let relativeTime: String
    let body: String
    let photos: [ChatMomentsPhotoFixture]
    var comments: [ChatMomentsComment]
    /// Base likers. The viewer's avatar is never baked into this list; the
    /// state model inserts/removes it so like animations keep stable identities.
    let likers: [ChatMomentsLiker]

    init(id: UUID = UUID(), author: ChatMomentsAuthor, publishedAt: Date = .distantPast,
         relativeTime: String, body: String, photos: [ChatMomentsPhotoFixture],
         comments: [ChatMomentsComment], likers: [ChatMomentsLiker]) {
        self.id = id
        self.author = author
        self.publishedAt = publishedAt
        self.relativeTime = relativeTime
        self.body = body
        self.photos = photos
        self.comments = comments
        self.likers = likers
    }
}

/// Per-post interaction state. Every card owns its own likes, favorite, action
/// expansion, draft and reply target; nothing is global to the feed.
struct ChatMomentsPostInteraction: Equatable {
    var isLikedByViewer = false
    var isFavoritedByViewer = false
    var actionsExpanded = false
    var draft = ""
    var replyTarget: ChatMomentsAuthor?
}

/// Which source the tab is showing. The production Moments contract does not
/// exist yet, so Release stays `.unavailable`. When it arrives, its adapter maps
/// its DTO into these same `ChatMomentsPost` values and passes `.posts`; the
/// cards, comments and composer are reused unchanged.
enum ChatMomentsSource: Equatable {
    case posts([ChatMomentsPost], isPreview: Bool)
    case unavailable

    static let demo: Self = .posts([
        ChatMomentsPost(author: .assistant, publishedAt: .now, relativeTime: "今天",
                        body: "散步时看到天空变成了橙色。", photos: [.demo],
                        comments: [ChatMomentsComment(author: .viewer, text: "这个颜色真暖。")],
                        likers: [.neutral(0), .neutral(1)])
    ], isPreview: true)
}

struct ChatMomentsState: Equatable {
    /// The feed is capped to the latest ten posts, newest first.
    static let maximumPostCount = 10

    private(set) var posts: [ChatMomentsPost]
    private(set) var isLocalPreview: Bool
    /// True when no source exists at all (Release). Distinct from a connected
    /// feed that is simply empty.
    private(set) var isUnavailable: Bool
    /// At most one composer is active at a time.
    private(set) var activePostID: UUID?
    private(set) var interactions: [UUID: ChatMomentsPostInteraction]

    init(source: ChatMomentsSource) {
        switch source {
        case .posts(let posts, let isPreview):
            let normalized = Self.normalized(posts)
            self.posts = normalized
            self.isLocalPreview = isPreview
            self.isUnavailable = false
            self.activePostID = nil
            self.interactions = Self.emptyInteractions(for: normalized)
        case .unavailable:
            self.posts = []
            self.isLocalPreview = false
            self.isUnavailable = true
            self.activePostID = nil
            self.interactions = [:]
        }
    }

    init(posts: [ChatMomentsPost], isLocalPreview: Bool = true) {
        let normalized = Self.normalized(posts)
        self.posts = normalized
        self.isLocalPreview = isLocalPreview
        self.isUnavailable = false
        self.activePostID = nil
        self.interactions = Self.emptyInteractions(for: normalized)
    }

    var activePost: ChatMomentsPost? {
        activePostID.flatMap(post(id:))
    }

    var canSend: Bool {
        guard let activePostID else { return false }
        return !draft(for: activePostID).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func post(id: UUID) -> ChatMomentsPost? {
        posts.first { $0.id == id }
    }

    func interaction(for postID: UUID) -> ChatMomentsPostInteraction {
        interactions[postID] ?? ChatMomentsPostInteraction()
    }

    func draft(for postID: UUID) -> String {
        interaction(for: postID).draft
    }

    func replyTarget(for postID: UUID) -> ChatMomentsAuthor? {
        interaction(for: postID).replyTarget
    }

    func isLiked(_ postID: UUID) -> Bool {
        interaction(for: postID).isLikedByViewer
    }

    func isFavorited(_ postID: UUID) -> Bool {
        interaction(for: postID).isFavoritedByViewer
    }

    func areActionsExpanded(_ postID: UUID) -> Bool {
        interaction(for: postID).actionsExpanded
    }

    /// The viewer's avatar is inserted at the leading end only while liked.
    /// Base liker identities and order never change.
    func likers(for postID: UUID) -> [ChatMomentsLiker] {
        guard let post = post(id: postID) else { return [] }
        let stable = post.likers.filter { !$0.isViewer }
        return isLiked(postID) ? [.author(.viewer)] + stable : stable
    }

    mutating func setDraft(_ text: String, for postID: UUID) {
        mutate(postID) { $0.draft = text }
    }

    /// Explicit 评论 action: select that post's composer and clear any reply
    /// target. Drafts and reply targets on other posts stay untouched.
    mutating func selectForComment(_ postID: UUID) {
        guard post(id: postID) != nil else { return }
        if let previous = activePostID, previous != postID {
            mutate(previous) { $0.replyTarget = nil }
        }
        activePostID = postID
        mutate(postID) { $0.replyTarget = nil }
    }

    /// Tapping an existing comment selects its owning post and the exact reply
    /// target. Tapping one's own comment stays a plain comment.
    mutating func beginReply(to comment: ChatMomentsComment, in postID: UUID) {
        guard let post = post(id: postID),
              post.comments.contains(where: { $0.id == comment.id }) else { return }
        if let previous = activePostID, previous != postID {
            mutate(previous) { $0.replyTarget = nil }
        }
        activePostID = postID
        mutate(postID) { $0.replyTarget = comment.author == .viewer ? nil : comment.author }
    }

    mutating func clearReply(for postID: UUID) {
        mutate(postID) { $0.replyTarget = nil }
    }

    mutating func toggleLike(for postID: UUID) {
        mutate(postID) { $0.isLikedByViewer.toggle() }
    }

    mutating func toggleFavorite(for postID: UUID) {
        mutate(postID) { $0.isFavoritedByViewer.toggle() }
    }

    mutating func toggleActions(for postID: UUID) {
        mutate(postID) { $0.actionsExpanded.toggle() }
    }

    /// Appends exactly one viewer comment to the active post and returns its id
    /// so the view can reveal it. Empty, whitespace-only, unavailable and
    /// repeated sends are rejected; a successful send clears draft and target.
    @discardableResult
    mutating func send() -> UUID? {
        guard let postID = activePostID,
              let index = posts.firstIndex(where: { $0.id == postID }) else { return nil }
        let interaction = interaction(for: postID)
        let text = interaction.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let comment = ChatMomentsComment(author: .viewer, replyTarget: interaction.replyTarget, text: text)
        posts[index].comments.append(comment)
        mutate(postID) {
            $0.draft = ""
            $0.replyTarget = nil
        }
        return comment.id
    }

    private mutating func mutate(_ postID: UUID, _ body: (inout ChatMomentsPostInteraction) -> Void) {
        guard posts.contains(where: { $0.id == postID }) else { return }
        var value = interactions[postID] ?? ChatMomentsPostInteraction()
        body(&value)
        interactions[postID] = value
    }

    private static func emptyInteractions(for posts: [ChatMomentsPost]) -> [UUID: ChatMomentsPostInteraction] {
        Dictionary(uniqueKeysWithValues: posts.map { ($0.id, ChatMomentsPostInteraction()) })
    }

    private static func normalized(_ posts: [ChatMomentsPost]) -> [ChatMomentsPost] {
        var seen = Set<UUID>()
        var result: [ChatMomentsPost] = []
        for post in posts.sorted(by: { $0.publishedAt > $1.publishedAt }) {
            guard seen.insert(post.id).inserted else { continue }
            result.append(post)
            if result.count == maximumPostCount { break }
        }
        return result
    }
}
