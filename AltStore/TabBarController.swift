//
//  TabBarController.swift
//  AltStore
//
//  Created by Riley Testut on 9/19/19.
//  Copyright © 2019 Riley Testut. All rights reserved.
//

@preconcurrency import UIKit
import SwiftUI

extension Notification.Name {
    static let emloadDidChangeTabBarLabels = Notification.Name("EmLoadDidChangeTabBarLabels")
}

extension TabBarController
{
    private enum Tab: Int, CaseIterable
    {
        case news
        case sources
        case library
        case settings
    }
}

final class TabBarController: UITabBarController
{
    private var initialSegue: (identifier: String, sender: Any?)?
    
    private var _viewDidAppear = false
    
    private var sourcesViewController: SourcesViewController!
    // Keyed by tab index, not by UITabBarItem instance: the items can be
    // recreated after viewDidLoad, which would leave instance-keyed lookups nil.
    private var originalTabTitles: [String?] = []
    private var originalTabImages: [UIImage?] = []
    private var originalTabSelectedImages: [UIImage?] = []
    
    required init?(coder aDecoder: NSCoder)
    {
        super.init(coder: aDecoder)
        
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.importApp(_:)), name: AppDelegate.importAppDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.presentSources(_:)), name: AppDelegate.addSourceDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.openErrorLog(_:)), name: ToastView.openErrorLogNotification, object: nil)
    }
    
    override func viewDidLoad() 
    {
        super.viewDidLoad()
        debugLog("[TabBarController] viewDidLoad()")
        
        self.delegate = self
        
        // Home replaces the old News tab.
        if let homeItem = self.tabBar.items?.first {
            homeItem.title = NSLocalizedString("Home", comment: "")
            homeItem.image = UIImage(systemName: "house")
            homeItem.selectedImage = UIImage(systemName: "house.fill")
        }

        // Library uses a grid when idle and a filled app icon when selected.
        if let items = self.tabBar.items, items.count > Tab.library.rawValue {
            let libraryItem = items[Tab.library.rawValue]
            libraryItem.image = UIImage(systemName: "app.grid")
            libraryItem.selectedImage = UIImage(systemName: "app.fill")
        }

        for (index, item) in (self.tabBar.items ?? []).enumerated() {
            if self.originalTabTitles.count <= index {
                self.originalTabTitles.append(item.title)
                self.originalTabImages.append(item.image)
                self.originalTabSelectedImages.append(item.selectedImage)
            }
        }

        // Apple Music-style tab bar: the selected item is blue while the rest
        // of the app keeps its monochrome (white / AMOLED black) accent.
        self.applyTabBarAppearance()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(TabBarController.applyTabBarAppearance),
            name: .emloadDidChangeTabBarLabels,
            object: nil
        )
        
        let sourcesNavigationController = self.viewControllers![Tab.sources.rawValue] as! UINavigationController
        self.sourcesViewController = sourcesNavigationController.viewControllers.first as? SourcesViewController
    }
    
    @objc private func applyTabBarAppearance() {
        let hideLabels = UserDefaults.standard.hideTabBarLabels
        let tabBarAppearance = UITabBarAppearance()
        tabBarAppearance.configureWithDefaultBackground()
        for layout in [
            tabBarAppearance.stackedLayoutAppearance,
            tabBarAppearance.compactInlineLayoutAppearance,
            tabBarAppearance.inlineLayoutAppearance
        ] {
            layout.selected.iconColor = .systemBlue
            layout.selected.titleTextAttributes = [.foregroundColor: UIColor.systemBlue]
            layout.normal.titleTextAttributes = [.foregroundColor: UIColor.label]
        }
        self.tabBar.standardAppearance = tabBarAppearance
        self.tabBar.scrollEdgeAppearance = tabBarAppearance
        self.tabBar.tintColor = .systemBlue

        // Hiding labels means *no* tab shows a title. With no title the tab bar
        // gives icons more vertical room, so scale them up slightly as well.
        for (index, item) in (self.tabBar.items ?? []).enumerated() {
            // Storyboard references resolve after -viewDidLoad and can replace
            // the placeholder tab bar items with the real ones. Refresh cached
            // titles from the live items so a placeholder title ("Item") is
            // never restored over the real one ("EmSources"). Needs proper
            // testing on a device where the references resolve late.
            if let currentTitle = item.title, !currentTitle.isEmpty {
                while self.originalTabTitles.count <= index {
                    self.originalTabTitles.append(nil)
                    self.originalTabImages.append(nil)
                    self.originalTabSelectedImages.append(nil)
                }
                self.originalTabTitles[index] = currentTitle
            }

            guard index < self.originalTabTitles.count else { continue }
            let originalTitle = self.originalTabTitles[index]
            let originalImage = self.originalTabImages[index]
            let originalSelectedImage = self.originalTabSelectedImages[index]

            if hideLabels {
                item.title = nil
                if let originalImage { item.image = Self.enlarged(originalImage) }
                if let originalSelectedImage { item.selectedImage = Self.enlarged(originalSelectedImage) }
            } else {
                item.title = originalTitle
                // Never assign nil — leaving the current image in place is safer.
                if let originalImage { item.image = originalImage }
                if let originalSelectedImage { item.selectedImage = originalSelectedImage }
            }
        }
    }

    private static func enlarged(_ image: UIImage) -> UIImage {
        let size = CGSize(width: image.size.width * 1.25, height: image.size.height * 1.25)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }.withRenderingMode(image.renderingMode)
    }

    override func viewDidAppear(_ animated: Bool)
    {
        super.viewDidAppear(animated)
        debugLog("[TabBarController] viewDidAppear() — TabBarController is now visible")
        
        // Storyboard-referenced tabs resolve after viewDidLoad, replacing their
        // items and restoring titles. Re-apply so hidden labels stay hidden on
        // the first launch, not just after toggling the setting.
        self.applyTabBarAppearance()
        
        _viewDidAppear = true
        
        if let (identifier, sender) = self.initialSegue
        {
            self.initialSegue = nil
            self.performSegue(withIdentifier: identifier, sender: sender)
        }

        if EmLoadWhatsNew.shouldShow
        {
            Task { @MainActor [weak self] in
                // Give the main interface and any pairing prompt a moment to settle.
                try? await Task.sleep(nanoseconds: 800_000_000)
                guard let self, self.presentedViewController == nil else { return }

                let hostingController = UIHostingController(rootView: WhatsNewView { [weak self] in
                    self?.dismiss(animated: true)
                })
                hostingController.modalPresentationStyle = .fullScreen
                hostingController.isModalInPresentation = true
                self.present(hostingController, animated: true)
            }
        }
    }
    
    override func performSegue(withIdentifier identifier: String, sender: Any?)
    {
        guard _viewDidAppear else {
            self.initialSegue = (identifier, sender)
            return
        }
        
        super.performSegue(withIdentifier: identifier, sender: sender)
    }
}

extension TabBarController: UITabBarControllerDelegate
{
    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController)
    {
        // A storyboard-referenced tab may resolve only when it is first selected,
        // bringing back its original item (and title). Keep the current label
        // setting applied to that new item as well.
        self.applyTabBarAppearance()
    }
}

extension TabBarController
{
    @objc func presentSources(_ sender: Any)
    {
        if let presentedViewController = self.presentedViewController
        {
            presentedViewController.dismiss(animated: true) {
                self.presentSources(sender)
            }
            
            return
        }
                
        if let notification = (sender as? Notification), let sourceURL = notification.userInfo?[AppDelegate.addSourceDeepLinkURLKey] as? URL
        {
            self.sourcesViewController?.deepLinkSourceURL = sourceURL
        }
        
        self.selectedIndex = Tab.sources.rawValue
    }
}

private extension TabBarController
{
    @objc func importApp(_ notification: Notification)
    {
        self.selectedIndex = Tab.library.rawValue
    }

    @objc func openErrorLog(_ notification: Notification)
    {
        self.selectedIndex = Tab.settings.rawValue
    }
}
