import SwiftUI

/// 正例（R14b）：UIKit 符号只出现在注释与字符串里 —— 判定面是剥离后的代码。
public struct R14bPositive: View {
    /// 注释里提到 UIScreen 不该判红。
    private let note = "UIScreen"

    public var body: some View { Color.clear }
}
