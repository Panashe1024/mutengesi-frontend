import Flutter
import UIKit
import VisionKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let productSubjectLiftChannelName = "mutengesi/product_subject_lift"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: productSubjectLiftChannelName,
        binaryMessenger: controller.binaryMessenger
      )
      let handler = ProductSubjectLiftHandler()
      channel.setMethodCallHandler { call, result in
        handler.handle(call: call, result: result)
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

private final class ProductSubjectLiftHandler {
  func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      if #available(iOS 16.0, *) {
        result(ImageAnalyzer.isSupported)
      } else {
        result(false)
      }

    case "liftSubjectAtPoint":
      guard #available(iOS 16.0, *) else {
        result(
          FlutterError(
            code: "unsupported",
            message: "Tap to lift requires iOS 16 or newer.",
            details: nil
          )
        )
        return
      }

      guard
        let arguments = call.arguments as? [String: Any],
        let imageData = arguments["imageBytes"] as? FlutterStandardTypedData,
        let tapX = arguments["tapX"] as? Double,
        let tapY = arguments["tapY"] as? Double,
        let viewWidth = arguments["viewWidth"] as? Double,
        let viewHeight = arguments["viewHeight"] as? Double
      else {
        result(
          FlutterError(
            code: "bad_args",
            message: "Missing subject-lift image or tap arguments.",
            details: nil
          )
        )
        return
      }

      Task { @MainActor in
        do {
          let bytes = try await liftSubject(
            imageData: imageData.data,
            tapPoint: CGPoint(x: tapX, y: tapY),
            displaySize: CGSize(width: viewWidth, height: viewHeight)
          )
          result(FlutterStandardTypedData(bytes: bytes))
        } catch let error as FlutterError {
          result(error)
        } catch {
          result(
            FlutterError(
              code: "subject_lift_failed",
              message: error.localizedDescription,
              details: nil
            )
          )
        }
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.0, *)
  @MainActor
  private func liftSubject(
    imageData: Data,
    tapPoint: CGPoint,
    displaySize: CGSize
  ) async throws -> Data {
    guard ImageAnalyzer.isSupported else {
      throw FlutterError(
        code: "unsupported",
        message: "This iPhone does not support tap-to-lift subject detection.",
        details: nil
      )
    }

    guard
      let image = UIImage(data: imageData),
      displaySize.width > 1,
      displaySize.height > 1
    else {
      throw FlutterError(
        code: "bad_image",
        message: "The selected image could not be prepared for subject lifting.",
        details: nil
      )
    }

    let imageView = UIImageView(frame: CGRect(origin: .zero, size: displaySize))
    imageView.image = image
    imageView.contentMode = .scaleToFill
    imageView.isUserInteractionEnabled = true

    let analyzer = ImageAnalyzer()
    let configuration = ImageAnalyzer.Configuration([.imageSubject])
    let analysis = try await analyzer.analyze(image, configuration: configuration)

    let interaction = ImageAnalysisInteraction()
    interaction.preferredInteractionTypes = .imageSubject
    interaction.analysis = analysis
    imageView.addInteraction(interaction)

    guard let subject = await interaction.subject(at: tapPoint) else {
      throw FlutterError(
        code: "no_subject",
        message: "Could not find a product at the tapped point. Try tapping closer to the product.",
        details: nil
      )
    }

    let subjectImage = subject.image
    guard let pngData = subjectImage.pngData() else {
      throw FlutterError(
        code: "no_subject_image",
        message: "The tapped product was found, but its cutout image could not be created.",
        details: nil
      )
    }

    return pngData
  }
}
