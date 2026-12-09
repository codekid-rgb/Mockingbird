import Foundation

struct LocalLanguageModelService {
    enum ModelError: LocalizedError {
        case invalidEndpoint
        case invalidResponse
        case server(String)
        case emptyResponse

        var errorDescription: String? {
            switch self {
            case .invalidEndpoint: return "Enter a valid local model server URL, such as http://127.0.0.1:11434."
            case .invalidResponse: return "The local model returned an unexpected response."
            case .server(let message): return "Local model error: \(message)"
            case .emptyResponse: return "The local model returned an empty answer."
            }
        }
    }

    struct OllamaInventory {
        let installedModels: [String]
        let loadedModels: [String]
    }

    var endpoint: String {
        UserDefaults.standard.string(forKey: "localLLMEndpoint") ?? "http://127.0.0.1:11434"
    }

    var model: String {
        UserDefaults.standard.string(forKey: "localLLMModel") ?? "qwen3.5:4b"
    }

    /// Reads Ollama's installed and currently loaded model lists.
    func ollamaInventory() async throws -> OllamaInventory {
        guard let baseURL = URL(string: endpoint),
              ["http", "https"].contains(baseURL.scheme?.lowercased() ?? ""),
              baseURL.host != nil else {
            throw ModelError.invalidEndpoint
        }

        async let tagsData = getOllamaEndpoint(baseURL: baseURL, path: "api/tags")
        async let runningData = getOllamaEndpoint(baseURL: baseURL, path: "api/ps")
        let (tags, running) = try await (tagsData, runningData)

        guard let tagsObject = try JSONSerialization.jsonObject(with: tags) as? [String: Any],
              let tagModels = tagsObject["models"] as? [[String: Any]],
              let runningObject = try JSONSerialization.jsonObject(with: running) as? [String: Any],
              let runningModels = runningObject["models"] as? [[String: Any]] else {
            throw ModelError.invalidResponse
        }

        func name(_ object: [String: Any]) -> String? {
            (object["name"] as? String) ?? (object["model"] as? String)
        }
        return OllamaInventory(
            installedModels: tagModels.compactMap(name).sorted(),
            loadedModels: runningModels.compactMap(name)
        )
    }

    private func getOllamaEndpoint(baseURL: URL, path: String) async throws -> Data {
        let url = path.split(separator: "/").reduce(baseURL) { $0.appendingPathComponent(String($1)) }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ModelError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw ModelError.server(String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)")
        }
        return data
    }

    func generate(
        system: String,
        prompt: String,
        onToken: @MainActor (String) -> Void = { _ in }
    ) async throws -> String {
        guard let baseURL = URL(string: endpoint),
              ["http", "https"].contains(baseURL.scheme?.lowercased() ?? ""),
              baseURL.host != nil else {
            throw ModelError.invalidEndpoint
        }
        let url = baseURL.appendingPathComponent("v1").appendingPathComponent("chat").appendingPathComponent("completions")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 240
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model,
            "stream": true,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": prompt]
            ],
            "temperature": 0.2
        ])

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw ModelError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            var body = ""
            for try await line in bytes.lines { body += line + "\\n" }
            throw ModelError.server(body.isEmpty ? "HTTP \\(http.statusCode)" : body)
        }

        var answer = ""
        for try await line in bytes.lines {
            guard line.hasPrefix("data:") else { continue }
            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if payload.isEmpty || payload == "[DONE]" { continue }
            guard let data = payload.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                continue
            }
            if let error = object["error"] as? [String: Any],
               let message = error["message"] as? String {
                throw ModelError.server(message)
            }
            guard let choices = object["choices"] as? [[String: Any]],
                  let delta = choices.first?["delta"] as? [String: Any],
                  let token = delta["content"] as? String,
                  !token.isEmpty else { continue }
            answer += token
            await onToken(token)
        }

        let trimmed = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ModelError.emptyResponse }
        return trimmed
    }

    func summarize(
        _ transcript: String,
        title: String,
        subject: String,
        onUpdate: @MainActor (String, String) -> Void = { _, _ in }
    ) async throws -> String {
        let characters = Array(transcript)
        let chunkSize = 9_000
        let chunks = stride(from: 0, to: characters.count, by: chunkSize).map { start in
            String(characters[start..<min(start + chunkSize, characters.count)])
        }
        let instructions = """
        You are a careful study assistant. Summarize only what the supplied class transcript supports.
        Do not invent facts, fill gaps, or present uncertain transcription as certain. Preserve important
        technical terms. Organize the result into: Overview, Key concepts, Important details, Questions to review.
        Mark unclear or possibly mis-transcribed material for human review.
        """

        if chunks.count <= 1 {
            var output = ""
            await onUpdate("Generating the class summary…", output)
            return try await generate(
                system: instructions,
                prompt: "Class: \\(title)\\nSubject: \\(subject)\\n\\nTRANSCRIPT:\\n\\(transcript)",
                onToken: { token in
                    output += token
                    onUpdate("Writing the summary…", output)
                }
            )
        }

        var partials: [String] = []
        for (index, chunk) in chunks.enumerated() {
            var partial = ""
            await onUpdate("Summarizing excerpt \\(index + 1) of \\(chunks.count)…", partial)
            _ = try await generate(
                system: "Create concise, evidence-faithful study notes from this excerpt. Preserve key terms, details, and uncertainty. Do not add facts.",
                prompt: "Class: \\(title)\\nSubject: \\(subject)\\nExcerpt \\(index + 1) of \\(chunks.count):\\n\\(chunk)",
                onToken: { token in
                    partial += token
                    onUpdate("Summarizing excerpt \\(index + 1) of \\(chunks.count)…", partial)
                }
            )
            partials.append("EXCERPT \\(index + 1):\\n\\(partial)")
        }

        var finalOutput = ""
        await onUpdate("Combining excerpt notes into the complete summary…", finalOutput)
        return try await generate(
            system: instructions,
            prompt: "Synthesize these sequential excerpt summaries into one coherent class summary. Avoid repeating points and do not add unsupported information.\\n\\nClass: \\(title)\\nSubject: \\(subject)\\n\\n\\(partials.joined(separator: "\\n\\n"))",
            onToken: { token in
                finalOutput += token
                onUpdate("Writing the complete summary…", finalOutput)
            }
        )
    }

    func answer(_ question: String, sources: String) async throws -> String {
        try await generate(
            system: """
            Answer using only the supplied class excerpts. If the excerpts do not contain enough evidence,
            say so clearly. Cite every substantive claim using the source labels exactly as supplied, for example
            [Class: Algebra - 2026-12-01, 00:12:30]. Distinguish direct statements from reasonable inference.
            Do not invent citations or claim that an excerpt says something it does not.
            """,
            prompt: "QUESTION:\n\(question)\n\nRETRIEVED CLASS SOURCES:\n\(sources)"
        )
    }
}
