import LocalAuthentication

enum Authenticator {
    /// 用触控 ID 或 Mac 登录密码验证本人。用户取消或所在的任务被取消时返回 false，无法验证时抛错。
    static func authenticate() async throws -> Bool {
        let context = LAContext()
        do {
            return try await withTaskCancellationHandler {
                try await context.evaluatePolicy(
                    .deviceOwnerAuthentication, localizedReason: String(localized: "show your hidden items"))
            } onCancel: {
                context.invalidate()
            }
        } catch let error as LAError
            where [.userCancel, .appCancel, .systemCancel, .authenticationFailed].contains(error.code)
        {
            return false
        }
    }
}
