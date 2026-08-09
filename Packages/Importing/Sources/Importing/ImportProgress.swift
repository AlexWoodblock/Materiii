public enum ImportProgress: Sendable {
    case importing(Double)
    case done(ImportResult)
}
