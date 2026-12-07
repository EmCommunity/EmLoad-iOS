//
//  EmLoadUpdatesHeaderView.swift
//  EmLoad
//
//  Home-screen header showing the latest EmLoad releases from GitHub as
//  Liquid Glass cards (with a material-blur fallback on older iOS versions).
//

@preconcurrency import UIKit

struct EmLoadRelease: Decodable {
    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: URL
    let publishedAt: Date

    private enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
        case publishedAt = "published_at"
    }
}

enum EmLoadUpdatesFetcher {
    static let releasesURL = URL(string: "https://api.github.com/repos/EmTechFlagship/EmLoadServer/releases?per_page=5")!

    static func fetch() async throws -> [EmLoadRelease] {
        var request = URLRequest(url: Self.releasesURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("EmLoad-iOS", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([EmLoadRelease].self, from: data)
    }
}

private final class ReleaseCardView: UIView {
    let release: EmLoadRelease
    var onTap: (() -> Void)?

    private let effectView: UIVisualEffectView = {
        if #available(iOS 26.0, *) {
            return UIVisualEffectView(effect: UIGlassEffect(style: .regular))
        } else {
            return UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
        }
    }()

    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .headline)
        label.textColor = .label
        label.numberOfLines = 1
        return label
    }()

    private let bodyLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .caption1)
        label.textColor = .secondaryLabel
        label.numberOfLines = 3
        return label
    }()

    private let dateLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .caption2)
        label.textColor = .tertiaryLabel
        return label
    }()

    init(release: EmLoadRelease) {
        self.release = release
        super.init(frame: .zero)

        self.layer.cornerRadius = 20
        self.layer.masksToBounds = true
        self.layer.borderWidth = 0.5
        self.layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor

        self.effectView.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.effectView)
        NSLayoutConstraint.activate([
            self.effectView.topAnchor.constraint(equalTo: self.topAnchor),
            self.effectView.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            self.effectView.trailingAnchor.constraint(equalTo: self.trailingAnchor),
            self.effectView.bottomAnchor.constraint(equalTo: self.bottomAnchor)
        ])

        let stack = UIStackView(arrangedSubviews: [self.titleLabel, self.bodyLabel, self.dateLabel])
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        self.effectView.contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: self.effectView.contentView.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: self.effectView.contentView.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: self.effectView.contentView.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: self.effectView.contentView.bottomAnchor, constant: -14)
        ])

        self.titleLabel.text = release.name?.isEmpty == false ? release.name : release.tagName
        self.bodyLabel.text = release.body?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.dateLabel.text = DateFormatter.localizedString(from: release.publishedAt, dateStyle: .medium, timeStyle: .none)

        self.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(self.openRelease)))
        self.isAccessibilityElement = true
        self.accessibilityLabel = "\(self.titleLabel.text ?? ""), \(self.dateLabel.text ?? "")"
        self.accessibilityTraits.insert(.button)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func openRelease() {
        self.onTap?()
    }
}

final class EmLoadUpdatesHeaderView: UICollectionReusableView {
    var onOpenRelease: ((EmLoadRelease) -> Void)?

    private let titleLabel: UILabel = {
        let label = UILabel()
        label.text = NSLocalizedString("EmLoad Updates", comment: "")
        label.font = .preferredFont(forTextStyle: .headline)
        label.textColor = .label
        return label
    }()

    private let activityIndicator = UIActivityIndicatorView(style: .medium)
    private let scrollView: UIScrollView = {
        let scrollView = UIScrollView()
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        return scrollView
    }()

    private let cardsStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)

        self.titleLabel.translatesAutoresizingMaskIntoConstraints = false
        self.activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.titleLabel)
        self.addSubview(self.activityIndicator)
        self.addSubview(self.scrollView)
        self.scrollView.addSubview(self.cardsStack)

        NSLayoutConstraint.activate([
            self.titleLabel.topAnchor.constraint(equalTo: self.topAnchor, constant: 8),
            self.titleLabel.leadingAnchor.constraint(equalTo: self.layoutMarginsGuide.leadingAnchor),

            self.activityIndicator.centerYAnchor.constraint(equalTo: self.titleLabel.centerYAnchor),
            self.activityIndicator.leadingAnchor.constraint(equalTo: self.titleLabel.trailingAnchor, constant: 8),

            self.scrollView.topAnchor.constraint(equalTo: self.titleLabel.bottomAnchor, constant: 12),
            self.scrollView.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            self.scrollView.trailingAnchor.constraint(equalTo: self.trailingAnchor),
            self.scrollView.bottomAnchor.constraint(equalTo: self.bottomAnchor),

            self.cardsStack.topAnchor.constraint(equalTo: self.scrollView.topAnchor),
            self.cardsStack.leadingAnchor.constraint(equalTo: self.scrollView.leadingAnchor, constant: 20),
            self.cardsStack.trailingAnchor.constraint(equalTo: self.scrollView.trailingAnchor, constant: -20),
            self.cardsStack.bottomAnchor.constraint(equalTo: self.scrollView.bottomAnchor),
            self.cardsStack.heightAnchor.constraint(equalTo: self.scrollView.heightAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with releases: [EmLoadRelease]) {
        for view in self.cardsStack.arrangedSubviews {
            self.cardsStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        if releases.isEmpty {
            self.activityIndicator.startAnimating()
            return
        }

        self.activityIndicator.stopAnimating()
        for release in releases {
            let card = ReleaseCardView(release: release)
            card.widthAnchor.constraint(equalToConstant: 250).isActive = true
            card.onTap = { [weak self] in
                self?.onOpenRelease?(release)
            }
            self.cardsStack.addArrangedSubview(card)
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        self.activityIndicator.stopAnimating()
    }
}
