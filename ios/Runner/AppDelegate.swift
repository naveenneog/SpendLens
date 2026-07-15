import Flutter
import PDFKit
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var pdfChannel: FlutterMethodChannel?
  private var documentPickerChannel: FlutterMethodChannel?
  private var storagePrivacyChannel: FlutterMethodChannel?
  private var documentPickerDelegate: PdfDocumentPickerDelegate?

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

        if document.isEncrypted && document.isLocked {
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

    let pickerChannel = FlutterMethodChannel(
      name: "com.naveenneog.spendlens/document_picker",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    pickerChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pickPdf" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.presentPdfPicker(result: result)
    }
    documentPickerChannel = pickerChannel

    let privacyChannel = FlutterMethodChannel(
      name: "com.naveenneog.spendlens/storage_privacy",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    privacyChannel.setMethodCallHandler { call, result in
      guard call.method == "excludeDatabaseFromBackup" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let arguments = call.arguments as? [String: Any],
        let path = arguments["path"] as? String
      else {
        result(
          FlutterError(
            code: "BAD_ARGUMENTS",
            message: "Database path was not provided.",
            details: nil
          )
        )
        return
      }
      do {
        try Self.excludeFromBackup(URL(fileURLWithPath: path))
        try Self.excludeFromBackup(
          URL(fileURLWithPath: path).deletingLastPathComponent()
        )
        result(nil)
      } catch {
        result(
          FlutterError(
            code: "BACKUP_EXCLUSION_FAILED",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    }
    storagePrivacyChannel = privacyChannel
  }

  private static func excludeFromBackup(_ url: URL) throws {
    var mutableURL = url
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try mutableURL.setResourceValues(values)
  }

  private func presentPdfPicker(result: @escaping FlutterResult) {
    guard documentPickerDelegate == nil else {
      result(
        FlutterError(
          code: "PICKER_BUSY",
          message: "Another document picker is already open.",
          details: nil
        )
      )
      return
    }
    guard let presenter = topViewController() else {
      result(
        FlutterError(
          code: "PICKER_FAILED",
          message: "The document picker could not be presented.",
          details: nil
        )
      )
      return
    }

    let delegate = PdfDocumentPickerDelegate(
      result: result,
      onFinish: { [weak self] in self?.documentPickerDelegate = nil }
    )
    documentPickerDelegate = delegate
    let picker = UIDocumentPickerViewController(
      forOpeningContentTypes: [UTType.pdf],
      asCopy: true
    )
    picker.delegate = delegate
    picker.allowsMultipleSelection = false
    presenter.present(picker, animated: true)
  }

  private func topViewController() -> UIViewController? {
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
    var controller = scene?.windows.first { $0.isKeyWindow }?.rootViewController
    while let presented = controller?.presentedViewController {
      controller = presented
    }
    return controller
  }
}

private final class PdfDocumentPickerDelegate: NSObject, UIDocumentPickerDelegate {
  private let result: FlutterResult
  private let onFinish: () -> Void
  private var finished = false

  init(
    result: @escaping FlutterResult,
    onFinish: @escaping () -> Void
  ) {
    self.result = result
    self.onFinish = onFinish
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController,
    didPickDocumentsAt urls: [URL]
  ) {
    guard let url = urls.first else {
      finish(with: nil)
      return
    }
    let accessing = url.startAccessingSecurityScopedResource()
    defer {
      if accessing {
        url.stopAccessingSecurityScopedResource()
      }
      try? FileManager.default.removeItem(at: url)
    }
    do {
      let values = try url.resourceValues(forKeys: [.fileSizeKey])
      if let size = values.fileSize, size > 25 * 1024 * 1024 {
        finish(
          with: FlutterError(
            code: "FILE_TOO_LARGE",
            message: "This PDF is larger than 25 MB.",
            details: nil
          )
        )
        return
      }
      let data = try Data(contentsOf: url)
      finish(
        with: [
          "name": url.lastPathComponent,
          "bytes": FlutterStandardTypedData(bytes: data),
        ]
      )
    } catch {
      finish(
        with: FlutterError(
          code: "PICKER_FAILED",
          message: error.localizedDescription,
          details: nil
        )
      )
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(with: nil)
  }

  private func finish(with value: Any?) {
    guard !finished else { return }
    finished = true
    result(value)
    onFinish()
  }
}
