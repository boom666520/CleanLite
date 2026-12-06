import Foundation

enum MediaKind {
    case photo
    case video
    case livePhoto
    case gif

    var label: String {
        switch self {
        case .photo: return "照片"
        case .video: return "视频"
        case .livePhoto: return "实况"
        case .gif: return "GIF"
        }
    }

    var symbol: String {
        switch self {
        case .photo: return "photo"
        case .video: return "play.rectangle.fill"
        case .livePhoto: return "livephoto"
        case .gif: return "square.stack.3d.down.right"
        }
    }
}

struct MediaItem: Identifiable, Equatable {
    let id: String
    let kind: MediaKind
    let creationDate: Date
    let duration: TimeInterval
    let isFavorite: Bool
    let pixelWidth: Int
    let pixelHeight: Int

    var durationText: String {
        guard duration > 0 else { return "" }
        let total = Int(duration.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct MonthBucket: Identifiable {
    let year: Int
    let month: Int
    let count: Int

    var id: String { "\(year)-\(month)" }
    var title: String { "\(year) 年 \(month) 月" }
}
