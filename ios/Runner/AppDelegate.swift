import Flutter
import PDFKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var pdfChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "com.naveenneog.spendlens/pdf_text",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "extractText" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let arguments = call.arguments as? [String: Any],
        let typedData = arguments["bytes"] as? FlutterStandardTypedData
      else {
        result(
          FlutterError(
            code: "BAD_ARGUMENTS",
            message: "PDF bytes were not provided.",
            details: nil
          )
        )
        return
      }

      let password = arguments["password"] as? String
      DispatchQueue.global(qos: .userInitiated).async {
        guard let document = PDFDocument(data: typedData.data) else {
          DispatchQueue.main.async {
            result(
              FlutterError(
                code: "EXTRACTION_FAILED",
                message: "The PDF could not be opened.",
                details: nil
              )
            )
          }
          return
        }

        if document.isEncrypted && !document.isUnlocked {
          guard
            let password,
            !password.isEmpty,
            document.unlock(withPassword: password)
          else {
            DispatchQueue.main.async {
              result(
                FlutterError(
                  code: "PASSWORD_REQUIRED",
                  message: "This statement is password protected.",
                  details: nil
                )
              )
            }
            return
          }
        }

        let text = (0..<document.pageCount)
          .compactMap { document.page(at: $0)?.string }
          .joined(separator: "\n")
        DispatchQueue.main.async {
          if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result(
              FlutterError(
                code: "IMAGE_ONLY",
                message: "No selectable text was found in the PDF.",
                details: nil
              )
            )
          } else {
            result(text)
          }
        }
      }
    }
    pdfChannel = channel
  }
}
