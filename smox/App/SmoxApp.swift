import SafariServices
import UIKit
import WebKit

private let home = URL(string: "https://smoxtrade.com/")!
private let background = UIColor(named: "Launch")!

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = WebViewController()
        window?.makeKeyAndVisible()
        return true
    }
}

/// Shows the Smox website full screen, as if it were opened from the Home Screen.
final class WebViewController: UIViewController {
    private var webView: WKWebView!
    private let spinner = UIActivityIndicatorView(style: .large)
    private let offline = UIStackView()
    private var failedURL: URL?

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = background

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.applicationNameForUserAgent = "Version/17.0 Mobile/15E148 Safari/604.1 SmoxApp/1.0"
        // The site hides its Download button when this is true.
        config.userContentController.addUserScript(WKUserScript(
            source: "Object.defineProperty(navigator, 'standalone', { get: () => true });",
            injectionTime: .atDocumentStart, forMainFrameOnly: true))

        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = background
        webView.scrollView.backgroundColor = background
        view.addSubview(webView)

        spinner.color = .white
        spinner.startAnimating()
        center(spinner)
        buildOfflineMessage()
        webView.load(URLRequest(url: home))
    }

    private func center(_ item: UIView) {
        item.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(item)
        NSLayoutConstraint.activate([
            item.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            item.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
    }

    private func buildOfflineMessage() {
        let label = UILabel()
        label.text = "Can't reach Smox"
        label.textColor = .white
        label.font = .preferredFont(forTextStyle: .title2)
        let button = UIButton(type: .system, primaryAction: UIAction(title: "Try again") { [weak self] _ in
            guard let self = self else { return }
            self.offline.isHidden = true
            self.spinner.startAnimating()
            self.webView.load(URLRequest(url: self.failedURL ?? home))
        })
        button.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        offline.axis = .vertical
        offline.spacing = 16
        offline.addArrangedSubview(label)
        offline.addArrangedSubview(button)
        offline.isHidden = true
        center(offline)
    }

    private func isSmox(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host == "smoxtrade.com" || host.hasSuffix(".smoxtrade.com")
    }
}

extension WebViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // Links such as mailto: belong to other apps.
        if let url = action.request.url, let scheme = url.scheme?.lowercased(),
           ["mailto", "tel", "sms"].contains(scheme) {
            UIApplication.shared.open(url)
            return decisionHandler(.cancel)
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        spinner.stopAnimating()
        offline.isHidden = true
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        spinner.stopAnimating()
        let error = error as NSError
        guard error.domain == NSURLErrorDomain, error.code != NSURLErrorCancelled else { return }
        failedURL = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL
        offline.isHidden = false
    }

    /// iOS can stop the page to save memory; bring it back instead of showing a blank screen.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }
}

extension WebViewController: WKUIDelegate {
    /// Links that open a new tab: Smox pages stay here, other sites open in a Safari sheet.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = action.request.url else { return nil }
        if isSmox(url) {
            webView.load(action.request)
        } else if ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
            present(SFSafariViewController(url: url), animated: true)
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        show(alert, otherwise: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        show(alert) { completionHandler(false) }
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak alert] _ in
            completionHandler(alert?.textFields?.first?.text)
        })
        show(alert) { completionHandler(nil) }
    }

    /// WebKit crashes the app if a dialog is never answered, so answer when it can't be shown.
    private func show(_ alert: UIAlertController, otherwise answer: () -> Void) {
        if presentedViewController == nil { present(alert, animated: true) } else { answer() }
    }
}
