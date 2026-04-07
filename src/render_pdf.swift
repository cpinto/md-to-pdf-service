import AppKit
import Foundation
import WebKit

final class RendererDelegate: NSObject, WKNavigationDelegate {
    private let htmlURL: URL
    private let outputURL: URL
    private var webView: WKWebView?

    init(htmlURL: URL, outputURL: URL) {
        self.htmlURL = htmlURL
        self.outputURL = outputURL
    }

    func start() {
        let configuration = WKWebViewConfiguration()
        let webView = WKWebView(
            frame: NSRect(x: 0, y: 0, width: 794, height: 1123),
            configuration: configuration
        )
        webView.navigationDelegate = self
        self.webView = webView
        webView.loadFileURL(htmlURL, allowingReadAccessTo: URL(fileURLWithPath: "/"))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        waitUntilDocumentIsReady(webView)
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        fail(error.localizedDescription)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        fail(error.localizedDescription)
    }

    private func waitUntilDocumentIsReady(_ webView: WKWebView) {
        let readinessScript = """
        (() => {
          const imagesReady = Array.from(document.images).every((img) => img.complete);
          const fontsReady = !document.fonts || document.fonts.status === 'loaded';
          if (!imagesReady || !fontsReady) {
            return 'pending';
          }
          return [
          Math.max(
            document.documentElement.scrollWidth,
            document.body ? document.body.scrollWidth : 0,
            794
          ),
          Math.max(
            document.documentElement.scrollHeight,
            document.body ? document.body.scrollHeight : 0,
            1123
          )
          ].join(',');
        })()
        """

        webView.evaluateJavaScript(readinessScript) { [weak self] result, error in
            guard let self else {
                return
            }
            if let error {
                self.fail(error.localizedDescription)
                return
            }

            if let state = result as? String, state == "pending" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    self.waitUntilDocumentIsReady(webView)
                }
                return
            }

            let dimensionParts = (result as? String)?
                .split(separator: ",", maxSplits: 1)
                .map(String.init) ?? []
            let width = dimensionParts.count > 0 ? CGFloat(Double(dimensionParts[0]) ?? 794) : 794
            let height = dimensionParts.count > 1 ? CGFloat(Double(dimensionParts[1]) ?? 1123) : 1123

            DispatchQueue.main.async {
                webView.setFrameSize(NSSize(width: width, height: height))
                self.exportPDF(from: webView, width: width, height: height)
            }
        }
    }

    private func exportPDF(from webView: WKWebView, width: CGFloat, height: CGFloat) {
        let configuration = WKPDFConfiguration()
        configuration.rect = CGRect(x: 0, y: 0, width: width, height: height)

        webView.createPDF(configuration: configuration) { [weak self] result in
            guard let self else {
                return
            }

            switch result {
            case .success(let data):
                do {
                    try data.write(to: self.outputURL, options: .atomic)
                    print(self.outputURL.path)
                    exit(EXIT_SUCCESS)
                } catch {
                    self.fail(error.localizedDescription)
                }
            case .failure(let error):
                self.fail(error.localizedDescription)
            }
        }
    }

    private func fail(_ message: String) {
        fputs("render-webkit-pdf: \(message)\n", stderr)
        exit(EXIT_FAILURE)
    }
}

guard CommandLine.arguments.count == 3 else {
    fputs("usage: render-webkit-pdf <input.html> <output.pdf>\n", stderr)
    exit(EXIT_FAILURE)
}

let htmlURL = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
let outputURL = URL(fileURLWithPath: CommandLine.arguments[2]).standardizedFileURL

_ = NSApplication.shared
NSApplication.shared.setActivationPolicy(.prohibited)

let delegate = RendererDelegate(htmlURL: htmlURL, outputURL: outputURL)
DispatchQueue.main.async {
    delegate.start()
}
RunLoop.main.run()
