import Foundation

/// Parsed tool invocation extracted from Qwen3.5 XML or Hermes JSON model output.
public struct LiviiParsedToolCall: Equatable, Sendable {
    public let name: String
    public let argumentsJSONData: Data

    public init(name: String, argumentsJSONData: Data) {
        self.name = name
        self.argumentsJSONData = argumentsJSONData
    }

    /// Decodes `argumentsJSONData` into a Foundation JSON dictionary for inspection or tests.
    public func decodedArguments() -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: argumentsJSONData)) as? [String: Any] ?? [:]
    }
}

/// Parses Qwen3.5 native XML tool calls (`<tool_call><function=...><parameter=...>`) with JSON fallback.
public enum LiviiToolCallParser: Sendable {
    /// Keys whose values must stay serialized JSON strings per the v4.1 tool contract.
    public static let rawStringParameterKeys: Set<String> = [
        "operations_json",
        "tasksJSON"
    ]

    private static let xmlFramedPattern =
        #"<tool_call>\s*<function=([a-zA-Z0-9_]+)>(.*?)</function>\s*</tool_call>"#
    private static let xmlBarePattern =
        #"<function=([a-zA-Z0-9_]+)>(.*?)</function>"#
    private static let xmlParameterPattern =
        #"<parameter=([a-zA-Z0-9_]+)>\s*(.*?)\s*</parameter>"#
    private static let jsonFramedPattern =
        #"<tool_call>\s*(\{.*?\})\s*</tool_call>"#
    private static let integerPattern = #"^-?\d+$"#

    /// Extracts ordered tool calls from raw model output, preferring native Qwen3.5 XML syntax.
    public static func parse(from rawText: String) -> [LiviiParsedToolCall] {
        guard !rawText.isEmpty else { return [] }

        let framedXML = parseXMLCalls(in: rawText, pattern: xmlFramedPattern)
        if !framedXML.isEmpty {
            return framedXML
        }

        let bareXML = parseXMLCalls(in: rawText, pattern: xmlBarePattern)
        if !bareXML.isEmpty {
            return bareXML
        }

        return parseJSONCalls(in: rawText)
    }

    /// Returns `true` when `rawText` contains tool-call XML/framing markup.
    public static func containsToolCallMarkup(_ rawText: String) -> Bool {
        let lowered = rawText.lowercased()
        return lowered.contains("<tool_call") || lowered.contains("<function=")
    }

    /// Strips `<tool_call>...</tool_call>` and bare `<function=...>...</function>` blocks from display text.
    public static func stripToolCallBlocks(from rawText: String) -> String {
        var cleaned = removingMatches(of: #"<tool_call>.*?</tool_call>"#, in: rawText)
        cleaned = removingMatches(of: #"<function=[a-zA-Z0-9_]+>.*?</function>"#, in: cleaned)
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseXMLCalls(in rawText: String, pattern: String) -> [LiviiParsedToolCall] {
        guard let fnRegex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]),
              let paramRegex = try? NSRegularExpression(
                pattern: xmlParameterPattern,
                options: [.dotMatchesLineSeparators]
              ) else {
            return []
        }

        let nsText = rawText as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)
        let matches = fnRegex.matches(in: rawText, options: [], range: fullRange)
        var results: [LiviiParsedToolCall] = []
        results.reserveCapacity(matches.count)

        for match in matches where match.numberOfRanges >= 3 {
            let nameRange = match.range(at: 1)
            let bodyRange = match.range(at: 2)
            guard nameRange.location != NSNotFound, bodyRange.location != NSNotFound else { continue }
            let functionName = nsText.substring(with: nameRange).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !functionName.isEmpty else { continue }

            let body = nsText.substring(with: bodyRange)
            let args = parseXMLParameters(in: body, regex: paramRegex)
            let data = serializeArguments(args)
            results.append(LiviiParsedToolCall(name: functionName, argumentsJSONData: data))
        }
        return results
    }

    private static func parseXMLParameters(in body: String, regex: NSRegularExpression) -> [String: Any] {
        let nsBody = body as NSString
        let range = NSRange(location: 0, length: nsBody.length)
        let matches = regex.matches(in: body, options: [], range: range)
        var args: [String: Any] = [:]

        for match in matches where match.numberOfRanges >= 3 {
            let keyRange = match.range(at: 1)
            let valueRange = match.range(at: 2)
            guard keyRange.location != NSNotFound, valueRange.location != NSNotFound else { continue }
            let key = nsBody.substring(with: keyRange).trimmingCharacters(in: .whitespacesAndNewlines)
            let value = nsBody.substring(with: valueRange).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else { continue }
            args[key] = decodeParameterValue(value, forKey: key)
        }
        return args
    }

    private static func decodeParameterValue(_ rawValue: String, forKey key: String) -> Any {
        if rawStringParameterKeys.contains(key) {
            return rawValue
        }
        if rawValue == "true" { return true }
        if rawValue == "false" { return false }
        if isIntegerLiteral(rawValue), let intValue = Int(rawValue) {
            return intValue
        }
        let isJSONContainer = rawValue.hasPrefix("[") || rawValue.hasPrefix("{")
        if isJSONContainer,
           let data = rawValue.data(using: .utf8),
           let parsed = try? JSONSerialization.jsonObject(with: data) {
            return parsed
        }
        return rawValue
    }

    private static func parseJSONCalls(in rawText: String) -> [LiviiParsedToolCall] {
        guard let regex = try? NSRegularExpression(
            pattern: jsonFramedPattern,
            options: [.dotMatchesLineSeparators]
        ) else {
            return []
        }

        let nsText = rawText as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)
        let matches = regex.matches(in: rawText, options: [], range: fullRange)
        var results: [LiviiParsedToolCall] = []

        for match in matches where match.numberOfRanges >= 2 {
            let jsonRange = match.range(at: 1)
            guard jsonRange.location != NSNotFound else { continue }
            let jsonString = nsText.substring(with: jsonRange)
            guard let data = jsonString.data(using: .utf8),
                  let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                continue
            }
            let functionObj = object["function"] as? [String: Any]
            let name = (object["name"] as? String) ?? (functionObj?["name"] as? String)
            guard let resolvedName = name?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !resolvedName.isEmpty else {
                continue
            }
            let rawArgs = object["arguments"] ?? functionObj?["arguments"]
            let argsDict: [String: Any]
            if let dict = rawArgs as? [String: Any] {
                argsDict = dict
            } else if let argsString = rawArgs as? String,
                      let argsData = argsString.data(using: .utf8),
                      let parsed = (try? JSONSerialization.jsonObject(with: argsData)) as? [String: Any] {
                argsDict = parsed
            } else {
                argsDict = [:]
            }
            results.append(LiviiParsedToolCall(name: resolvedName, argumentsJSONData: serializeArguments(argsDict)))
        }
        return results
    }

    private static func serializeArguments(_ args: [String: Any]) -> Data {
        guard JSONSerialization.isValidJSONObject(args),
              let data = try? JSONSerialization.data(withJSONObject: args, options: [.sortedKeys]) else {
            return Data("{}".utf8)
        }
        return data
    }

    private static func isIntegerLiteral(_ value: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: integerPattern) else { return false }
        let range = NSRange(location: 0, length: (value as NSString).length)
        return regex.firstMatch(in: value, options: [], range: range) != nil
    }

    private static func removingMatches(of pattern: String, in text: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.dotMatchesLineSeparators, .caseInsensitive]
        ) else {
            return text
        }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "")
    }

    private static let readOnlyTools: Set<String> = [
        "list_today_tasks",
        "get_workspace_snapshot",
        "list_calendar_events",
        "get_weather"
    ]

    /// Executes any raw Qwen3.5 XML/JSON tool calls not natively intercepted by the runtime.
    public static func resolveUnparsedToolCalls(
        in initialReply: String,
        runtime: any LiviiInferenceRuntime,
        registry: LiviiTaskToolRegistry,
        maxFollowUpHops: Int = 2
    ) async throws -> String {
        var currentReply = initialReply
        var remainingHops = max(0, maxFollowUpHops)

        while true {
            let parsedCalls = parse(from: currentReply)
            guard !parsedCalls.isEmpty else { return currentReply }

            var outputs: [String] = []
            outputs.reserveCapacity(parsedCalls.count)
            for call in parsedCalls {
                try Task.checkCancellation()
                let output = try await LiviiToolExecutor.dispatch(
                    name: call.name,
                    argumentsJSONData: call.argumentsJSONData,
                    registry: registry
                )
                outputs.append("<tool_response>\n\(output)\n</tool_response>")
            }

            let allReadOnly = parsedCalls.allSatisfy { readOnlyTools.contains($0.name) }
            guard allReadOnly, remainingHops > 0 else {
                let cleaned = stripToolCallBlocks(from: currentReply)
                return cleaned.isEmpty ? currentReply : cleaned
            }
            remainingHops -= 1
            currentReply = try await runtime.send(parts: [.text(outputs.joined(separator: "\n"))])
        }
    }
}
