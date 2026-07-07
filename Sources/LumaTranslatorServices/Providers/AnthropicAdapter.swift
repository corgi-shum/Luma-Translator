import Foundation

public struct AnthropicAdapter: ProviderAdapter {
    public func makeURLRequest(apiKey: String, baseURL: String) -> URLRequest {
        let url = URL(string: "\(baseURL)/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    public func makeRequestBody(messages: [ChatMessage], model: String, stream: Bool) -> Data {
        let systemMessages = messages.filter { $0.role == "system" }
        let nonSystemMessages = messages.filter { $0.role != "system" }

        var body: [String: Any] = [
            "model": model,
            "max_tokens": 4096,
            "stream": stream,
            "messages": nonSystemMessages.map { ["role": $0.role, "content": $0.content] },
        ]
        if let system = systemMessages.first?.content {
            body["system"] = system
        }
        return try! JSONSerialization.data(withJSONObject: body)
    }

    public func parseStreamChunk(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("data: ") else { return nil }
        let payload = String(trimmed.dropFirst(6))
        guard let data = payload.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let type = json["type"] as? String,
            type == "content_block_delta",
            let delta = json["delta"] as? [String: Any],
            let text = delta["text"] as? String
        else { return nil }
        return text
    }

    public func makeModelsRequest(apiKey: String, baseURL: String) -> URLRequest {
        let url = URL(string: "\(baseURL)/models")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        return request
    }

    public func parseModelsResponse(_ data: Data) throws -> [String] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let models = json["data"] as? [[String: Any]]
        else {
            return []
        }
        return models.compactMap { $0["id"] as? String }.sorted()
    }
}
