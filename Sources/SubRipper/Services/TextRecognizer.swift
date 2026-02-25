import Vision
import CoreGraphics
import CoreImage

actor TextRecognizer {
    private let languages: [String]
    private let recognitionLevel: VNRequestTextRecognitionLevel

    init(languages: [String], recognitionLevel: VNRequestTextRecognitionLevel = .accurate) {
        self.languages = languages
        self.recognitionLevel = recognitionLevel
    }

    func recognizeText(in image: CGImage) async throws -> [RecognizedText] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = recognitionLevel
        request.recognitionLanguages = languages
        request.usesLanguageCorrection = true

        // Configure for subtitle-like text
        request.minimumTextHeight = 0.02 // Ignore very small text

        let handler = VNImageRequestHandler(cgImage: image, options: [:])

        try handler.perform([request])

        guard let observations = request.results else {
            return []
        }

        // Sort observations from top to bottom, left to right
        let sortedObservations = observations.sorted { obs1, obs2 in
            // Sort by Y coordinate (top to bottom)
            if abs(obs1.boundingBox.origin.y - obs2.boundingBox.origin.y) > 0.05 {
                return obs1.boundingBox.origin.y > obs2.boundingBox.origin.y
            }
            // Then by X coordinate (left to right)
            return obs1.boundingBox.origin.x < obs2.boundingBox.origin.x
        }

        var recognizedTexts: [RecognizedText] = []

        for observation in sortedObservations {
            guard let topCandidate = observation.topCandidates(1).first else {
                continue
            }

            recognizedTexts.append(RecognizedText(
                text: topCandidate.string,
                confidence: topCandidate.confidence,
                boundingBox: observation.boundingBox
            ))
        }

        return recognizedTexts
    }

    func recognizeTextLines(in image: CGImage) async throws -> String? {
        let recognizedTexts = try await recognizeText(in: image)

        // Filter low confidence results
        let highConfidenceTexts = recognizedTexts.filter { $0.confidence > 0.5 }

        guard !highConfidenceTexts.isEmpty else {
            return nil
        }

        // Join text lines with newlines
        return highConfidenceTexts
            .map { $0.text }
            .joined(separator: "\n")
    }
}

struct RecognizedText {
    let text: String
    let confidence: Float
    let boundingBox: CGRect
}
