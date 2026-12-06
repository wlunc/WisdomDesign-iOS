import SwiftUI

/// 反例（R14b）：**没有** import UIKit，却直接用了 UIKit 符号 —— R14 的 import 文本检查抓不到。
public struct R14bBadSymbol: View {
    private let width = UIScreen.main.bounds.width

    public var body: some View { Color.clear }
}
