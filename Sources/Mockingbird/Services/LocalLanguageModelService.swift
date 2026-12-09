import Foundation

struct LocalLanguageModelService {
    enum ModelError: LocalizedError {
        case invalidEndpoint
        case invalidResponse
        case server(String)
        case emptyResponse

        var errorDescription: String? {
            switch self {
            case .invalidEndpoint:
                return "Enter a valid OpenAI-compatible model server URL, such as http://127.0.0.1:8081."
            case .invalidResponse:
                return "The local model returned an unexpected response."
            case .server(let message):
                return "Local model error: \(message)"
            case .emptyResponse:
                return "The local model returned an empty answer."
            }
        }
    }

    var endpoint: String {
        UserDefaults.standard.string(forKey: "localLLMEndpoint") ?? "http://127.0.0.1:8081"
    }

    var model: String {
        UserDefaults.standard.string(forKey: "localLLMModel") ?? "local-model"
    }

    func generate(system: String, prompt: String) async throws -> String {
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
            "stream": false,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": prompt]
            ],
            "temperature": 0.2
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ModelError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw ModelError.server(body)
        }
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = object["choices"] as? [[String: Any]],
              let firstChoice = choices.first,
              let message = firstChoice["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw ModelError.invalidResponse
        }
        let answer = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !answer.isEmpty else { throw ModelError.emptyResponse }
        return answer
    }

    func summarize(_ transcript: String, title: String, subject: String) async throws -> String {
        let characters = Array(transcript)
        let chunkSize = 18_000
        let chunks = stride(from: 0, to: characters.count, by: chunkSize).map { start in
            String(characters[start..<min(start + chunkSize, characters.count)])
        }
        let summaryInstructions = """
        You are a careful study assistant. Summarize only what the supplied class transcript supports.
        Do not invent facts, fill gaps, or present uncertain transcription as certain. Preserve important
        technical terms. Organize the result into: Overview, Key concepts, Important details, Questions to review.
        Mark unclear or possibly mis-transcribed material for human review.
        """
        if chunks.count <= 1 {
            return try await generate(
                system: summaryInstructions,
                prompt: "Class: \(title)\nSubject: \(subject)\n\nTRANSCRIPT:\n\(transcript)"
            )
        }

        var partialSummaries: [String] = []
        for (index, chunk) in chunks.enumerated() {
            let partial = try await generate(
                system: "Create concise, evidence-faithful study notes from this excerpt. Preserve key terms, details, and uncertainty. Do not add facts.",
                prompt: "Class: \(title)\nSubject: \(subject)\nExcerpt \(index + 1) of \(chunks.count):\n\(chunk)"
            )
            partialSummaries.append("EXCERPT \(index + 1):\n\(partial)")
        }
        return try await generate(
            system: summaryInstructions,
            prompt: "Synthesize these sequential excerpt summaries into one coherent class summary. Avoid repeating points and do not add unsupported information.\n\nClass: \(title)\nSubject: \(subject)\n\n\(partialSummaries.joined(separator: "\n\n"))"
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
