public import Foundation
import System

extension URL {
    /// 文件的完整路径，末尾不带斜杠。不是文件地址时为空字符串，不会和任何文件相等。
    ///
    /// 不用 `path(percentEncoded: false)`：它会保留文件夹末尾的斜杠，拼接和比较路径时都会出错。
    /// Foundation 计划提供同名属性（swift-foundation issue 1011），有了之后删掉这里即可。
    public var fileSystemPath: String { FilePath(self)?.string ?? "" }
}
