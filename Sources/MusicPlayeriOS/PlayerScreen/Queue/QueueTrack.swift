import Foundation

// TODOWDB: queue is messed up
struct QueueTrack: Identifiable, Equatable {

    let id: URL
    let url: URL
    let title: String
    let author: String

    init(url: URL, title: String, author: String) {
        self.id = url
        self.url = url
        self.title = title
        self.author = author
    }
}
