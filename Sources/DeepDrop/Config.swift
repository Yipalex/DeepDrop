import CoreGraphics
import Foundation

/// All timing and visual constants in one place — tweak here to match the video.
enum Config {
  // MARK: - Animation
  /// Menu fade-in + scale duration (s)
  static let menuAppearDuration: TimeInterval = 0.15
  /// Scale from which menus spring in
  static let menuAppearScaleFrom: CGFloat = 0.96
  /// Dwell time before a hovered folder expands its submenu (s)
  static let submenuDwellDelay: TimeInterval = 0.12
  /// Stagger between level dismissals (s)
  static let dismissStagger: TimeInterval = 0.04
  /// Each level dismiss duration (s)
  static let dismissDuration: TimeInterval = 0.15
  /// Spring animation for placeholder row insertion
  static let placeholderSpringDuration: TimeInterval = 0.25

  // MARK: - Layout
  static let rowHeight: CGFloat = 28
  static let menuWidth: CGFloat = 210
  static let cornerRadius: CGFloat = 10
  static let iconSize: CGFloat = 16
  static let fontSize: CGFloat = 13
  static let secondaryFontSize: CGFloat = 11
  static let horizontalPadding: CGFloat = 8
  static let iconTextGap: CGFloat = 6
  static let highlightCornerRadius: CGFloat = 6
  static let menuPadding: CGFloat = 4  // top/bottom inset inside panel
  static let maxVisibleRows: Int = 20
  static let scrollRowBuffer: Int = 2

  // MARK: - Hover / detection
  /// How long cursor must leave all menus before auto-dismiss (s)
  static let leaveDismissDelay: TimeInterval = 0.30
  /// Polling rate for Accessibility folder-under-cursor check (Hz)
  static let axPollHz: Int = 30
  /// Hover on origin folder before showing level-0 menu (s)
  static let originHoverDelay: TimeInterval = 0.15

}
