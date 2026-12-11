import Foundation
import UIKit

final class Haptics: NSObject, HapticsApi {
  private lazy var selectionGenerator = UISelectionFeedbackGenerator()
  private lazy var lightImpactGenerator = UIImpactFeedbackGenerator(style: .light)
  private lazy var mediumImpactGenerator = UIImpactFeedbackGenerator(style: .medium)
  private lazy var heavyImpactGenerator = UIImpactFeedbackGenerator(style: .heavy)
  private lazy var softImpactGenerator = UIImpactFeedbackGenerator(style: .soft)
  private lazy var rigidImpactGenerator = UIImpactFeedbackGenerator(style: .rigid)
  private lazy var notificationGenerator = UINotificationFeedbackGenerator()

  func trigger(type: NativeHapticType) throws {
    if Thread.isMainThread {
      play(type)
    } else {
      DispatchQueue.main.async { [weak self] in
        self?.play(type)
      }
    }
  }

  private func play(_ type: NativeHapticType) {
    switch type {
    case .selection, .tick:
      selectionGenerator.selectionChanged()
    case .toggleOn:
      rigidImpactGenerator.impactOccurred(intensity: 0.72)
    case .toggleOff:
      softImpactGenerator.impactOccurred(intensity: 0.55)
    case .light:
      lightImpactGenerator.impactOccurred(intensity: 0.85)
    case .medium:
      mediumImpactGenerator.impactOccurred(intensity: 0.9)
    case .heavy:
      heavyImpactGenerator.impactOccurred(intensity: 1.0)
    case .soft:
      softImpactGenerator.impactOccurred(intensity: 0.85)
    case .rigid:
      rigidImpactGenerator.impactOccurred(intensity: 0.85)
    case .success:
      notificationGenerator.notificationOccurred(.success)
    case .warning:
      notificationGenerator.notificationOccurred(.warning)
    case .error:
      notificationGenerator.notificationOccurred(.error)
    }
  }
}
