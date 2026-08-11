import Foundation

/// Namespace for the value-semantic business model.
///
/// The prototype already contains a SwiftData class named `Pet`. Keeping the
/// new model under a namespace prevents persistence details from leaking into
/// the rest of the app and makes the clean-slate boundary explicit.
nonisolated enum LaundryDomain {}
