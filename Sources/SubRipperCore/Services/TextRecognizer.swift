import Vision
import CoreGraphics
import CoreImage

public actor TextRecognizer {
    private let languages: [String]
    private let recognitionLevel: VNRequestTextRecognitionLevel
    private let smartFilter: SmartTextFilter
    private let preprocessor: ImagePreprocessor
    private weak var logger: OperationalLogger?

    public init(
        languages: [String],
        recognitionLevel: VNRequestTextRecognitionLevel = .accurate,  // Use .accurate for cleaner text (gibberish reduction)
        filterConfig: SmartTextFilter.FilterConfiguration = .default,
        preprocessingMode: ImagePreprocessor.PreprocessingMode = .binarize,  // Binarization removes shadows/noise
        logger: OperationalLogger? = nil
    ) {
        self.languages = languages
        self.recognitionLevel = recognitionLevel
        self.smartFilter = SmartTextFilter(config: filterConfig)
        self.preprocessor = ImagePreprocessor(mode: preprocessingMode)
        self.logger = logger
    }

    func recognizeText(in image: CGImage) async throws -> [RecognizedText] {
        // Preprocess image to remove noise and enhance text
        let preprocessedImage = await preprocessor.preprocess(image)
        
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = recognitionLevel
        
        // Set language recognition with priority order (French first for French videos)
        request.recognitionLanguages = languages
        request.usesLanguageCorrection = true
        
        // For better French accent recognition
        request.customWords = []  // Can add French-specific words if needed

        // Configure for subtitle-like text
        request.minimumTextHeight = 0.01 // Lower threshold, let smart filter handle it
        
        // IMPORTANT: Enable automatic text splitting to detect each line separately
        // This helps with multi-line subtitles (e.g., two lines stacked)
        request.automaticallyDetectsLanguage = true
        
        // Use fast recognition for initial pass, can upgrade to accurate if needed
        // This helps detect individual lines better in multi-line subtitles
        if #available(macOS 13.0, *) {
            // On macOS 13+, we can use additional options for better line detection
            request.revision = VNRecognizeTextRequestRevision3
        }

        let handler = VNImageRequestHandler(cgImage: preprocessedImage, options: [:])

        try handler.perform([request])

        guard let observations = request.results else {
            return []
        }

        // DEBUG: Show raw OCR results BEFORE filtering
        if !observations.isEmpty {
            print("🔬 RAW OCR: Found \(observations.count) text observations (Languages: \(languages.joined(separator: ", ")))")
            for (i, obs) in observations.prefix(5).enumerated() {  // Show up to 5 observations
                if let text = obs.topCandidates(1).first {
                    let lineCount = text.string.components(separatedBy: .newlines).filter { !$0.isEmpty }.count
                    let preview = text.string.replacingOccurrences(of: "\n", with: " ⏎ ")  // Show newlines visibly
                    print("   [\(i)] \"\(preview)\" (\(lineCount) line\(lineCount == 1 ? "" : "s"))")
                    print("       at Y=\(String(format: "%.2f", obs.boundingBox.midY)) (conf: \(String(format: "%.0f%%", text.confidence * 100)))")
                }
            }
            fflush(stdout)
        }

        // Apply smart filtering to remove logos, watermarks, etc.
        let filteredObservations = await smartFilter.filterText(observations)
        
        print("   After filtering: \(filteredObservations.count) / \(observations.count) observations kept")
        fflush(stdout)

        // Sort observations from top to bottom, left to right
        let sortedObservations = filteredObservations.sorted { obs1, obs2 in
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
            
            // Clean and validate text (especially for French)
            let cleanedText = await smartFilter.cleanFrenchText(topCandidate.string)
            let isValidFrench = await smartFilter.isValidFrenchText(cleanedText)
            
            // Use cleaned text for analysis
            let textToAnalyze = cleanedText.isEmpty ? topCandidate.string : cleanedText

            // Analyze text pattern for additional filtering
            let analysis = await smartFilter.analyzeTextPattern(
                textToAnalyze,
                boundingBox: observation.boundingBox
            )

            // DEBUG: Show why text is kept or rejected
            if !analysis.isLikelySubtitle || analysis.confidence <= 0.3 || !isValidFrench {
                print("   ❌ REJECTED: \"\(topCandidate.string.prefix(30))\"")
                if cleanedText != topCandidate.string {
                    print("      (Cleaned: \"\(cleanedText.prefix(30))\")")
                }
                print("      isLikelySubtitle: \(analysis.isLikelySubtitle), confidence: \(String(format: "%.2f", analysis.confidence)), validFrench: \(isValidFrench)")
                if !analysis.reasons.isEmpty {
                    print("      Reasons: \(analysis.reasons.joined(separator: ", "))")
                }
                fflush(stdout)
            } else {
                let displayText = cleanedText.isEmpty ? topCandidate.string : cleanedText
                print("   ✅ KEPT: \"\(displayText.prefix(30))\" (conf: \(String(format: "%.0f%%", analysis.confidence * 100)))")
                if cleanedText != topCandidate.string && !cleanedText.isEmpty {
                    print("      (Cleaned from: \"\(topCandidate.string.prefix(30))\")")
                }
                fflush(stdout)
            }

            // Only include if likely a subtitle and valid French text
            if analysis.isLikelySubtitle && analysis.confidence > 0.3 && isValidFrench {
                recognizedTexts.append(RecognizedText(
                    text: cleanedText.isEmpty ? topCandidate.string : cleanedText,
                    confidence: topCandidate.confidence * analysis.confidence,
                    boundingBox: observation.boundingBox
                ))
            }
        }

        if !recognizedTexts.isEmpty {
            print("   📊 Final: \(recognizedTexts.count) subtitle candidates")
            fflush(stdout)
        }

        return recognizedTexts
    }

    func recognizeTextLines(in image: CGImage) async throws -> String? {
        let recognizedTexts = try await recognizeText(in: image)

        // Filter low confidence results
        // NOTE: Confidence is already multiplied (OCR * analysis), so use a lower threshold
        let highConfidenceTexts = recognizedTexts.filter { $0.confidence > 0.25 }

        guard !highConfidenceTexts.isEmpty else {
            // Log when no text is found after filtering
            await logger?.logOCRResult(time: 0, textFound: false, text: nil, confidence: nil)
            return nil
        }

        // Join text lines with newlines
        let result = highConfidenceTexts
            .map { $0.text }
            .joined(separator: "\n")
        
        // DEBUG: Show final combined result
        let lineCount = result.components(separatedBy: .newlines).filter { !$0.isEmpty }.count
        print("📝 FINAL RESULT: \(lineCount) line\(lineCount == 1 ? "" : "s") combined")
        print("   \"\(result.replacingOccurrences(of: "\n", with: " ⏎ "))\"")
        fflush(stdout)
        
        // Log successful text recognition
        await logger?.logOCRResult(
            time: 0,
            textFound: true,
            text: result,
            confidence: highConfidenceTexts.first?.confidence
        )

        return result
    }

    /// Reset the filter state (call between videos)
    public func reset() async {
        await smartFilter.reset()
    }
}

public struct RecognizedText {
    public let text: String
    public let confidence: Float
    public let boundingBox: CGRect
}
