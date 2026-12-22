import Foundation

/// Validation errors returned when checking calendar account email addresses.
public enum CalendarEmailValidationError: Error, Equatable, Sendable {
    case empty
    case tooLong
    case invalidFormat

    public var message: String {
        switch self {
        case .empty:
            return "Please enter your email address."
        case .tooLong:
            return "That email address is too long."
        case .invalidFormat:
            return "Please enter a valid email address (for example, alex@domain.com)."
        }
    }
}

/// Pure, Sendable RFC-like email normalizer and validator for external calendar connections.
public enum CalendarEmailValidator: Sendable {
    private static let allowedLocalScalars = CharacterSet(
        charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.!#$%&'*+/=?^_`{|}~-"
    )

    /// Trims surrounding whitespace/newlines and lowercases the email address.
    public static func normalize(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Returns `true` when `email` satisfies RFC-like local and domain syntax rules.
    public static func isValid(_ email: String) -> Bool {
        if case .success = validate(email) {
            return true
        }
        return false
    }

    /// Validates and normalizes `email`, returning either a normalized address or a typed error.
    public static func validate(_ email: String) -> Result<String, CalendarEmailValidationError> {
        let normalized = normalize(email)
        guard !normalized.isEmpty else {
            return .failure(.empty)
        }
        guard normalized.count <= 254 else {
            return .failure(.tooLong)
        }
        guard !normalized.contains(where: \.isWhitespace) else {
            return .failure(.invalidFormat)
        }

        let parts = normalized.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2 else {
            return .failure(.invalidFormat)
        }

        let local = String(parts[0])
        let domain = String(parts[1])
        guard isValidLocalPart(local), isValidDomainPart(domain) else {
            return .failure(.invalidFormat)
        }
        return .success(normalized)
    }

    private static func isValidLocalPart(_ local: String) -> Bool {
        guard (1...64).contains(local.count),
              !local.hasPrefix("."),
              !local.hasSuffix("."),
              !local.contains("..") else {
            return false
        }
        return local.unicodeScalars.allSatisfy { allowedLocalScalars.contains($0) }
    }

    private static func isValidDomainPart(_ domain: String) -> Bool {
        guard (3...253).contains(domain.count),
              !domain.hasPrefix("."),
              !domain.hasSuffix("."),
              !domain.contains("..") else {
            return false
        }
        let labels = domain.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2 else {
            return false
        }
        guard labels.allSatisfy({ isValidDomainLabel(String($0)) }) else {
            return false
        }
        guard let tld = labels.last, tld.count >= 2 else {
            return false
        }
        return tld.allSatisfy { $0.isASCII && $0.isLetter }
    }

    private static func isValidDomainLabel(_ label: String) -> Bool {
        guard (1...63).contains(label.count),
              let first = label.first,
              let last = label.last,
              isASCIIAlphanumeric(first),
              isASCIIAlphanumeric(last) else {
            return false
        }
        return label.allSatisfy { isASCIIAlphanumeric($0) || $0 == "-" }
    }

    private static func isASCIIAlphanumeric(_ character: Character) -> Bool {
        character.isASCII && (character.isLetter || character.isNumber)
    }
}
