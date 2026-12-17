import SwiftUI
import UIKit

struct ChatPhotoViewer: View {
    let request: ChatPhotoViewerRequest
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            ChatPhotoPages(photos: request.photos, initialIndex: request.index)
                .ignoresSafeArea()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.5), in: .circle)
            }
            .padding(16)
            .accessibilityLabel("关闭图片")
        }
        .statusBarHidden()
    }
}

private struct ChatPhotoPages: UIViewControllerRepresentable {
    let photos: [ChatPhotoAttachment]
    let initialIndex: Int
    func makeUIViewController(context: Context) -> ChatPhotoPageController {
        ChatPhotoPageController(photos: photos, initialIndex: initialIndex)
    }
    func updateUIViewController(_ controller: ChatPhotoPageController, context: Context) {}
}

/// Native page + zoom scroll views arbitrate gestures. While zoomed, paging is
/// disabled: horizontal drags move the photo, never change the selected page.
private final class ChatPhotoPageController: UIPageViewController, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
    let photos: [ChatPhotoAttachment]
    let initialIndex: Int
    private var pages: [Int: ChatPhotoZoomController] = [:]

    init(photos: [ChatPhotoAttachment], initialIndex: Int) {
        self.photos = photos
        self.initialIndex = initialIndex
        super.init(transitionStyle: .scroll, navigationOrientation: .horizontal)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        dataSource = self
        delegate = self
        if photos.indices.contains(initialIndex) {
            setViewControllers([page(initialIndex)], direction: .forward, animated: false)
        }
    }
    private func page(_ index: Int) -> ChatPhotoZoomController {
        if let page = pages[index] { return page }
        let page = ChatPhotoZoomController(photo: photos[index], index: index)
        page.onZoom = { [weak self, weak page] zoomed in
            guard let self, self.viewControllers?.first === page else { return }
            self.setPagingEnabled(!zoomed)
        }
        pages[index] = page
        return page
    }
    private func setPagingEnabled(_ enabled: Bool) {
        for scroll in view.subviews.compactMap({ $0 as? UIScrollView }) {
            scroll.isScrollEnabled = enabled && photos.count > 1
        }
    }
    func pageViewController(_ pageViewController: UIPageViewController, viewControllerBefore viewController: UIViewController) -> UIViewController? {
        guard let page = viewController as? ChatPhotoZoomController, page.index > 0 else { return nil }
        return self.page(page.index - 1)
    }
    func pageViewController(_ pageViewController: UIPageViewController, viewControllerAfter viewController: UIViewController) -> UIViewController? {
        guard let page = viewController as? ChatPhotoZoomController, page.index + 1 < photos.count else { return nil }
        return self.page(page.index + 1)
    }
    func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
                            previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
        guard completed, let current = viewControllers?.first as? ChatPhotoZoomController else { return }
        for old in previousViewControllers.compactMap({ $0 as? ChatPhotoZoomController }) { old.resetZoom() }
        setPagingEnabled(!current.isZoomed)
        // Bound the full-resolution working set to current + immediate neighbors.
        pages = pages.filter { abs($0.key - current.index) <= 1 }
    }
}

private final class ChatPhotoZoomController: UIViewController, UIScrollViewDelegate {
    let photo: ChatPhotoAttachment
    let index: Int
    var onZoom: ((Bool) -> Void)?
    private let scroll = UIScrollView()
    private let imageView = UIImageView()
    private var loadTask: Task<Void, Never>?
    private var viewport = CGSize.zero
    var isZoomed: Bool { scroll.zoomScale > 1.01 }

    init(photo: ChatPhotoAttachment, index: Int) {
        self.photo = photo
        self.index = index
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        scroll.delegate = self
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 5
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        view.addSubview(scroll)
        imageView.image = ChatPhotoImages.thumbnail(photo)
        imageView.contentMode = .scaleAspectFit
        imageView.isAccessibilityElement = true
        imageView.accessibilityLabel = "图片，可双指缩放"
        scroll.addSubview(imageView)
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom(_:)))
        doubleTap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(doubleTap)
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard case .local = photo.source, loadTask == nil else { return }
        let photo = photo
        loadTask = Task { [weak self] in
            let original = await Task.detached(priority: .userInitiated) { ChatPhotoImages.original(photo) }.value
            guard !Task.isCancelled, let self else { return }
            if let original { self.imageView.image = UIImage(cgImage: original) }
            else { self.imageView.accessibilityLabel = "原图加载失败，正在显示预览" }
        }
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        loadTask?.cancel()
        loadTask = nil
        // Offscreen pages retain only the bounded thumbnail.
        imageView.image = ChatPhotoImages.thumbnail(photo)
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard viewport != view.bounds.size else { return }
        viewport = view.bounds.size
        scroll.frame = view.bounds
        scroll.zoomScale = 1
        imageView.frame = CGRect(origin: .zero, size: viewport)
        scroll.contentSize = viewport
        onZoom?(false)
    }
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }
    func scrollViewDidZoom(_ scrollView: UIScrollView) { onZoom?(isZoomed) }
    func resetZoom() { scroll.setZoomScale(1, animated: false) }
    @objc private func toggleZoom(_ tap: UITapGestureRecognizer) {
        if isZoomed { scroll.setZoomScale(1, animated: !UIAccessibility.isReduceMotionEnabled) }
        else {
            let point = tap.location(in: imageView)
            let size = CGSize(width: scroll.bounds.width / 2.5, height: scroll.bounds.height / 2.5)
            scroll.zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2,
                                   width: size.width, height: size.height), animated: !UIAccessibility.isReduceMotionEnabled)
        }
    }
}
