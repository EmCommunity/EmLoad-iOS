//
//  NewsCollectionViewCell.swift
//  AltStore
//
//  Created by Riley Testut on 8/29/19.
//  Copyright © 2019 Riley Testut. All rights reserved.
//

@preconcurrency import UIKit

final class NewsCollectionViewCell: UICollectionViewCell
{
    @IBOutlet var titleLabel: UILabel!
    @IBOutlet var captionLabel: UILabel!
    @IBOutlet var imageView: UIImageView!
    @IBOutlet var contentBackgroundView: UIView!
    private var glassView: UIVisualEffectView?

    override func awakeFromNib()
    {
        super.awakeFromNib()

        let descriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .title2).bolded()
        self.titleLabel.font = UIFont(descriptor: descriptor, size: 0.0)
        self.titleLabel.textColor = .label
        self.captionLabel.textColor = .secondaryLabel

        self.contentView.preservesSuperviewLayoutMargins = true

        self.contentBackgroundView.layer.cornerRadius = 30
        self.contentBackgroundView.clipsToBounds = true
        self.contentBackgroundView.backgroundColor = .clear

        // Liquid Glass on iOS 26+, with a material-blur fallback on older iOS.
        let effect: UIVisualEffect
        if #available(iOS 26.0, *) {
            effect = UIGlassEffect(style: .regular)
        } else {
            effect = UIBlurEffect(style: .systemUltraThinMaterial)
        }
        let glass = UIVisualEffectView(effect: effect)
        glass.translatesAutoresizingMaskIntoConstraints = false
        self.contentBackgroundView.insertSubview(glass, at: 0)
        NSLayoutConstraint.activate([
            glass.topAnchor.constraint(equalTo: self.contentBackgroundView.topAnchor),
            glass.leadingAnchor.constraint(equalTo: self.contentBackgroundView.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: self.contentBackgroundView.trailingAnchor),
            glass.bottomAnchor.constraint(equalTo: self.contentBackgroundView.bottomAnchor)
        ])
        self.glassView = glass

        self.imageView.layer.cornerRadius = 30
        self.imageView.clipsToBounds = true
    }
}
