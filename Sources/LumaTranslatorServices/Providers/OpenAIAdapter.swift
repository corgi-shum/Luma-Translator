import Foundation

public struct OpenAIAdapter: ProviderAdapter {
    public func makeURLRequest(apiKey: String, baseURL: String) -> URLRequest {
        let url = URL(string: "\(baseURL)/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    public func makeRequestBody(messages: [ChatMessage], model: String, stream: Bool) -> Data {
        let body: [String: Any] = [
            "model": model,
            "stream": stream,
            "messages": messages.map { ["role": $0.role, "content": $0.content] },
        ]
        return try! JSONSerialization.data(withJSONObject: body)
    }

    public func parseStreamChunk(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("data: ") else { return nil }
        let payload = String(trimmed.dropFirst(6))
        guard payload != "[DONE]" else { return nil }
        guard let data = payload.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let choices = json["choices"] as? [[String: Any]],
            let delta = choices.first?["delta"] as? [String: Any],
            let content = delta["content"] as? String
        else { return nil }
        return content
    }

    public func makeModelsRequest(apiKey: String, baseURL: String) -> URLRequest {
        let url = URL(string: "\(baseURL)/models")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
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
