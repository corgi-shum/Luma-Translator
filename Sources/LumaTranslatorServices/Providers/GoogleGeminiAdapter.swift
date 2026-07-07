import Foundation

public struct GoogleGeminiAdapter: ProviderAdapter {
    public func makeURLRequest(apiKey: String, baseURL: String) -> URLRequest {
        let url = URL(string: "\(baseURL)/models/gemini-2.5-flash:generateContent?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    public func makeRequestBody(messages: [ChatMessage], model: String, stream: Bool) -> Data {
        let contents: [[String: Any]] =
            messages
            .filter { $0.role != "system" }
            .map { msg in
                let role = msg.role == "assistant" ? "model" : "user"
                return [
                    "role": role,
                    "parts": [["text": msg.content]],
                ]
            }

        var body: [String: Any] = ["contents": contents]

        if let system = messages.first(where: { $0.role == "system" }) {
            body["systemInstruction"] = ["parts": [["text": system.content]]]
        }

        return try! JSONSerialization.data(withJSONObject: body)
    }

    public func parseStreamChunk(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        guard let data = trimmed.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let candidates = json["candidates"] as? [[String: Any]],
            let content = candidates.first?["content"] as? [String: Any],
            let parts = content["parts"] as? [[String: Any]],
            let text = parts.first?["text"] as? String
        else { return nil }
        return text
    }

    public func makeModelsRequest(apiKey: String, baseURL: String) -> URLRequest {
        let url = URL(string: "\(baseURL)/models?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        return request
    }

    public func parseModelsResponse(_ data: Data) throws -> [String] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let models = json["models"] as? [[String: Any]]
        else {
            return []
        }
        return models.compactMap { model in
            guard let name = model["name"] as? String else { return nil }
            // name is "models/gemini-2.5-flash", extract the model ID
            return name.split(separator: "/").last.map(String.init)
        }.sorted()
    }
}
