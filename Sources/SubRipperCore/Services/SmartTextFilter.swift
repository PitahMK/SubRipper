import Foundation
import Vision
import CoreGraphics

/// Smart text filtering to distinguish subtitles from logos, watermarks, and other graphics
public actor SmartTextFilter {

    // Configuration
    private let config: FilterConfiguration

    // Tracking for static text detection
    private var textHistory: [String: TextOccurrence] = [:]
    private let historyLimit = 10 // Track last N frames

    public struct FilterConfiguration {
        // Position filtering - subtitles are typically in bottom third
        public let subtitleRegion: SubtitleRegion

        // Size filtering
        public let minimumTextHeight: Float // Ignore very small text (watermarks)
        public let maximumTextHeight: Float // Ignore very large text (title cards)

        // Static text detection
        public let staticTextThreshold: Int // If text appears in same position N times, it's likely a logo
        public let positionTolerance: CGFloat // How much position can vary

        // Confidence thresholds
        public let minimumConfidence: Float
        
        // Duration filtering
        public let minimumSubtitleDuration: TimeInterval // Minimum duration (seconds) for a subtitle to be valid
        
        // Text similarity for grouping frames
        public let textSimilarityThreshold: Double // 0.0-1.0, how similar text must be to be grouped together

        // Feature flags
        public let filterStaticText: Bool
        public let filterByPosition: Bool
        public let filterBySize: Bool
        public let useImageClassification: Bool

        public init(
            subtitleRegion: SubtitleRegion = .bottom,
            minimumTextHeight: Float = 0.02,
            maximumTextHeight: Float = 0.15,
            staticTextThreshold: Int = 5,
            positionTolerance: CGFloat = 0.05,
            minimumConfidence: Float = 0.5,
            minimumSubtitleDuration: TimeInterval = 0.5,
            textSimilarityThreshold: Double = 0.85,
            filterStaticText: Bool = true,
            filterByPosition: Bool = true,
            filterBySize: Bool = true,
            useImageClassification: Bool = true
        ) {
            self.subtitleRegion = subtitleRegion
            self.minimumTextHeight = minimumTextHeight
            self.maximumTextHeight = maximumTextHeight
            self.staticTextThreshold = staticTextThreshold
            self.positionTolerance = positionTolerance
            self.minimumConfidence = minimumConfidence
            self.minimumSubtitleDuration = minimumSubtitleDuration
            self.textSimilarityThreshold = textSimilarityThreshold
            self.filterStaticText = filterStaticText
            self.filterByPosition = filterByPosition
            self.filterBySize = filterBySize
            self.useImageClassification = useImageClassification
        }

        public static var `default`: FilterConfiguration {
            FilterConfiguration(
                minimumConfidence: 0.3,          // Lower confidence threshold to catch more text
                minimumSubtitleDuration: 0.5,    // Text must stay visible for at least 0.5s
                textSimilarityThreshold: 0.85,   // 85% similar = same subtitle
                filterStaticText: false,         // DISABLED: Music videos have static lyrics
                filterByPosition: false,         // Accept text anywhere
                filterBySize: false              // Accept all text sizes
            )
        }
        
        public static var extractAll: FilterConfiguration {
            FilterConfiguration(
                minimumConfidence: 0.1,          // Very low threshold - extract almost everything
                minimumSubtitleDuration: 0.3,    // Allow brief text (0.3s minimum)
                textSimilarityThreshold: 0.80,   // More lenient similarity (80%)
                filterStaticText: false,         // Don't filter static text
                filterByPosition: false,         // Accept text anywhere on screen
                filterBySize: false,             // Accept all text sizes
                useImageClassification: false    // Skip logo detection
            )
        }
        
        public static var strictDuration: FilterConfiguration {
            FilterConfiguration(
                minimumConfidence: 0.4,          // Good confidence
                minimumSubtitleDuration: 2.0,    // Text must stay for 2 seconds minimum
                textSimilarityThreshold: 0.90,   // Very strict similarity (90%)
                filterStaticText: false,
                filterByPosition: false,
                filterBySize: false
            )
        }

        public static var aggressive: FilterConfiguration {
            FilterConfiguration(
                staticTextThreshold: 3,
                filterStaticText: true,
                filterByPosition: true,
                filterBySize: true
            )
        }

        public static var permissive: FilterConfiguration {
            FilterConfiguration(
                staticTextThreshold: 10,
                filterStaticText: false,
                filterByPosition: false,
                filterBySize: true
            )
        }
    }

    public enum SubtitleRegion {
        case bottom      // Bottom third (most common for subtitles)
        case top         // Top third
        case center      // Middle third
        case anywhere    // Don't filter by position

        func contains(_ boundingBox: CGRect) -> Bool {
            let centerY = boundingBox.midY

            switch self {
            case .bottom:
                return centerY < 0.70  // Expanded to bottom 70% (was 0.35) - captures center text
            case .top:
                return centerY > 0.65  // Top third
            case .center:
                return centerY >= 0.35 && centerY <= 0.65
            case .anywhere:
                return true
            }
        }
    }

    private struct TextOccurrence {
        var count: Int
        var positions: [CGPoint]
        var firstSeen: Date
        var lastSeen: Date

        var isStatic: Bool {
            // Check if positions are very similar (static text like logos)
            guard positions.count > 1 else { return false }

            let avgX = positions.map { $0.x }.reduce(0, +) / CGFloat(positions.count)
            let avgY = positions.map { $0.y }.reduce(0, +) / CGFloat(positions.count)

            let maxDeviation = positions.map { pos in
                sqrt(pow(pos.x - avgX, 2) + pow(pos.y - avgY, 2))
            }.max() ?? 0

            return maxDeviation < 0.05 // Very small position change = static
        }
    }

    public init(config: FilterConfiguration = .default) {
        self.config = config
    }

    /// Filter recognized text observations to keep only likely subtitles
    public func filterText(_ observations: [VNRecognizedTextObservation]) -> [VNRecognizedTextObservation] {
        var filtered = observations

        // 1. Filter by confidence
        filtered = filtered.filter { observation in
            guard let topCandidate = observation.topCandidates(1).first else { return false }
            return topCandidate.confidence >= config.minimumConfidence
        }

        // 2. Filter by position (subtitles are usually at bottom)
        if config.filterByPosition {
            filtered = filtered.filter { observation in
                config.subtitleRegion.contains(observation.boundingBox)
            }
        }

        // 3. Filter by size
        if config.filterBySize {
            filtered = filtered.filter { observation in
                let height = Float(observation.boundingBox.height)
                return height >= config.minimumTextHeight && height <= config.maximumTextHeight
            }
        }

        // 4. Track and filter static text (logos, watermarks)
        if config.filterStaticText {
            filtered = filterStaticText(filtered)
        }

        return filtered
    }

    private func filterStaticText(_ observations: [VNRecognizedTextObservation]) -> [VNRecognizedTextObservation] {
        var result: [VNRecognizedTextObservation] = []

        for observation in observations {
            guard let text = observation.topCandidates(1).first?.string else { continue }

            let position = CGPoint(x: observation.boundingBox.midX, y: observation.boundingBox.midY)
            let key = text.lowercased()

            // Update tracking
            if var occurrence = textHistory[key] {
                occurrence.count += 1
                occurrence.positions.append(position)
                occurrence.lastSeen = Date()

                // Keep only recent positions
                if occurrence.positions.count > historyLimit {
                    occurrence.positions.removeFirst()
                }

                textHistory[key] = occurrence

                // Filter out if it's detected as static (logo/watermark)
                if occurrence.count >= config.staticTextThreshold && occurrence.isStatic {
                    // Skip this text - it's likely a logo or watermark
                    continue
                }
            } else {
                // First time seeing this text
                textHistory[key] = TextOccurrence(
                    count: 1,
                    positions: [position],
                    firstSeen: Date(),
                    lastSeen: Date()
                )
            }

            result.append(observation)
        }

        // Clean up old entries
        cleanupHistory()

        return result
    }

    /// Classify image to detect logos, graphics, etc.
    public func classifyImage(_ image: CGImage) async throws -> ImageClassification {
        guard config.useImageClassification else {
            return ImageClassification(hasLogo: false, hasBranding: false, confidence: 0)
        }

        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])

        try handler.perform([request])

        guard let observations = request.results else {
            return ImageClassification(hasLogo: false, hasBranding: false, confidence: 0)
        }

        // Check for logo-related classifications
        let logoKeywords = ["logo", "brand", "watermark", "trademark", "symbol", "emblem", "badge"]

        var hasLogo = false
        var hasBranding = false
        var maxConfidence: Float = 0

        for observation in observations.prefix(5) {
            let identifier = observation.identifier.lowercased()
            maxConfidence = max(maxConfidence, observation.confidence)

            if logoKeywords.contains(where: { identifier.contains($0) }) {
                if observation.confidence > 0.3 {
                    hasLogo = true
                    hasBranding = true
                }
            }
        }

        return ImageClassification(
            hasLogo: hasLogo,
            hasBranding: hasBranding,
            confidence: maxConfidence
        )
    }

    /// Analyze text pattern to determine if it's likely a subtitle
    public func analyzeTextPattern(_ text: String, boundingBox: CGRect) -> TextAnalysis {
        var isLikelySubtitle = true
        var reasons: [String] = []
        var confidence: Float = 1.0

        // Check position (only if position filtering is enabled)
        if config.filterByPosition && !config.subtitleRegion.contains(boundingBox) {
            isLikelySubtitle = false
            reasons.append("Position: Not in subtitle region (\(boundingBox.midY))")
            confidence *= 0.5
        }

        // Check for gibberish/OCR noise patterns
        if isGibberish(text) {
            confidence *= 0.3
            reasons.append("Likely OCR noise/gibberish")
            isLikelySubtitle = false
        }

        // Check length - subtitles are usually 1-3 lines, reasonable length
        let lineCount = text.components(separatedBy: .newlines).count
        let characterCount = text.count

        if characterCount < 3 {
            // Very short text might be a logo or single letter
            confidence *= 0.7
            reasons.append("Very short text")
        } else if characterCount > 200 {
            // Very long text is unusual for subtitles
            confidence *= 0.6
            reasons.append("Unusually long text")
        }

        if lineCount > 4 {
            // Subtitles are rarely more than 3 lines
            confidence *= 0.5
            reasons.append("Too many lines for subtitle")
        }

        // Check for common logo patterns
        let logoPatterns = [
            "©", "®", "™", "HD", "4K", "1080p", "720p",
            "SUBSCRIBE", "LIKE", "FOLLOW", "SHARE"
        ]

        for pattern in logoPatterns {
            if text.uppercased().contains(pattern) {
                confidence *= 0.4
                reasons.append("Contains common non-subtitle text: \(pattern)")
                isLikelySubtitle = false
            }
        }

        // Check for all caps (often logos or titles, not subtitles)
        // NOTE: Music videos often have all-caps lyrics, so be lenient
        // Only penalize if it's short text (likely a logo/title)
        if text == text.uppercased() && text.count > 5 && text.count < 20 {
            confidence *= 0.7
            reasons.append("All caps text (short)")
        }

        return TextAnalysis(
            isLikelySubtitle: isLikelySubtitle,
            confidence: confidence,
            reasons: reasons
        )
    }
    
    /// Detect gibberish text that's likely OCR noise (shadows, artifacts, etc.)
    private func isGibberish(_ text: String) -> Bool {
        // Remove whitespace for analysis
        let cleanText = text.replacingOccurrences(of: " ", with: "")
        guard cleanText.count > 2 else { return false }
        
        // Count special characters
        let specialChars = CharacterSet.alphanumerics.inverted
        let specialCount = cleanText.unicodeScalars.filter { specialChars.contains($0) }.count
        let letterCount = cleanText.unicodeScalars.filter { CharacterSet.letters.contains($0) }.count
        
        // If more than 40% is special characters, it's likely noise
        if Float(specialCount) / Float(cleanText.count) > 0.4 {
            return true
        }
        
        // Check for excessive mixed case in single "words" (e.g., "tEU", "CRo")
        let words = text.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        for word in words {
            if hasMixedCaseNoise(word) {
                return true
            }
        }
        
        // Check for common OCR noise patterns
        // NOTE: Removed "TEAZE" - it's valid French slang (from "tiser" = to smoke/drink)
        let noisePatterns = [
            "&8", "Ef&", "tEU", "CRO QUE", "￿", "AirroMATIQUE",
            "pER￿cTIoN", "DEfE￿[E", "FArr", "Goirrs", "Toirr", "TOLrr",
            "GoLrr", "AirrRE", "SEMBLAKf", "SEKr", "DEfEKfE",
            // French-specific noise patterns (not valid words)
            "[cite_start]", "[cite_end]"
        ]
        
        for pattern in noisePatterns {
            if text.contains(pattern) {
                return true
            }
        }
        
        // Check consonant-to-vowel ratio (gibberish often has too many consonants)
        // Include French accented vowels in the check
        let vowels = CharacterSet(charactersIn: "aeiouAEIOUàâäéèêëïîôùûüÿœæÀÂÄÉÈÊËÏÎÔÙÛÜŸŒÆ")
        let vowelCount = cleanText.unicodeScalars.filter { vowels.contains($0) }.count
        
        if letterCount > 5 {
            let vowelRatio = Float(vowelCount) / Float(letterCount)
            // Normal text has 35-45% vowels; gibberish often has < 20%
            if vowelRatio < 0.15 {
                return true
            }
        }
        
        return false
    }
    
    /// Validate and clean French text with common OCR corrections
    public func cleanFrenchText(_ text: String) -> String {
        var cleaned = text
        
        // Common French OCR errors and their corrections
        let frenchCorrections: [(pattern: String, replacement: String)] = [
            // Accent corrections - common misreads
            ("SEPAREZ", "SÉPAREZ"),
            ("SEPAREE", "SÉPARÉE"),
            ("PETE", "PÉTÉ"),
            ("PETEE", "PÉTÉE"),
            ("REPETE", "RÉPÈTE"),
            ("REPETEE", "RÉPÉTÉE"),
            
            // Slang/verlan specific patterns
            ("ler-par", "lé-par"),
            ("le-par", "lé-par"),
            ("ler par", "lé-par"),
            
            // Common verb misreads
            ("ETAIT", "ÉTAIT"),
            ("ETRE", "ÊTRE"),
            ("ETE", "ÉTÉ"),
            
            // Citation markers from OCR noise
            ("[cite_start]", ""),
            ("[cite_end]", ""),
            ("cite_start", ""),
            ("cite_end", ""),
            
            // Common misreads (apostrophes and slang)
            ("TEH'", "teh'"),
            ("TER'", "ter'"),
            ("D'", "d'"),  // Sometimes read as D with space
            ("L'", "l'"),
            ("J'", "j'"),
            ("N'", "n'"),
            ("C'", "c'"),
            ("M'", "m'"),
            ("T'", "t'"),
            ("S'", "s'"),
            
            // Common punctuation spacing issues in French
            (" !", " !"),   // French uses space before !
            (" ?", " ?"),   // French uses space before ?
            (" :", " :"),   // French uses space before :
            (" ;", " ;"),   // French uses space before ;
            
            // Remove incorrect spacing around commas and periods
            (" ,", ","),
            (" .", "."),
            
            // Guillemet spacing (French quotes)
            ("«", "« "),
            ("»", " »"),
            ("  «", " «"),
            ("»  ", "» "),
            
            // Multiple spaces
            ("   ", " "),
            ("  ", " ")
        ]
        
        for (pattern, replacement) in frenchCorrections {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: replacement, options: .literal)
        }
        
        // Fix case-insensitive accent issues (for words in all caps that should have accents)
        let caseInsensitiveCorrections: [(pattern: String, replacement: String)] = [
            ("separez", "séparez"),
            ("repete", "répète"),
            ("pete", "pété"),
            ("etait", "était"),
            ("etre", "être"),
            ("ete", "été")
        ]
        
        for (pattern, replacement) in caseInsensitiveCorrections {
            let caseSensitivePattern = pattern
            
            // Replace while preserving original case style
            if cleaned.lowercased().contains(caseSensitivePattern) {
                let words = cleaned.components(separatedBy: " ")
                let correctedWords = words.map { word -> String in
                    let lowercaseWord = word.lowercased()
                    if lowercaseWord == pattern {
                        // Match case style
                        if word == word.uppercased() {
                            return replacement.uppercased()
                        } else if word.first?.isUppercase == true {
                            return replacement.prefix(1).uppercased() + replacement.dropFirst()
                        } else {
                            return replacement
                        }
                    }
                    return word
                }
                cleaned = correctedWords.joined(separator: " ")
            }
        }
        
        // Trim whitespace and newlines
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Remove any remaining citation artifacts
        cleaned = cleaned.replacingOccurrences(of: "\\[cite[^\\]]*\\]", with: "", options: .regularExpression)
        
        return cleaned
    }
    
    /// Validate that text contains valid French characters
    public func isValidFrenchText(_ text: String) -> Bool {
        // French uses Latin alphabet + accents
        let frenchCharacters = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,!?;:'-àâäéèêëïîôùûüÿœæÀÂÄÉÈÊËÏÎÔÙÛÜŸŒÆ()[]\"«»")
        
        // Check if text contains mostly valid French characters
        let validCharCount = text.unicodeScalars.filter { frenchCharacters.contains($0) }.count
        let totalCharCount = text.count
        
        guard totalCharCount > 0 else { return false }
        
        let validRatio = Float(validCharCount) / Float(totalCharCount)
        
        // At least 90% should be valid French characters
        return validRatio >= 0.9
    }
    
    /// Detect suspicious mixed case within a single word (e.g., "tEU", "CRo")
    private func hasMixedCaseNoise(_ word: String) -> Bool {
        guard word.count > 2 else { return false }
        
        var caseChanges = 0
        var previousWasUpper: Bool?
        
        for char in word {
            if char.isLetter {
                let isUpper = char.isUppercase
                if let prev = previousWasUpper, prev != isUpper {
                    caseChanges += 1
                }
                previousWasUpper = isUpper
            }
        }
        
        // More than 2 case changes in a short word is suspicious
        return caseChanges > 2 && word.count < 8
    }

    private func cleanupHistory() {
        let cutoff = Date().addingTimeInterval(-30) // Keep last 30 seconds
        textHistory = textHistory.filter { $0.value.lastSeen > cutoff }
    }

    /// Reset the filter state (useful between videos)
    public func reset() {
        textHistory.removeAll()
    }
    
    /// Check if text should be considered as the same subtitle (for duration tracking)
    /// This helps determine when text stays visible vs when it changes
    /// - Parameters:
    ///   - text1: First text to compare
    ///   - text2: Second text to compare
    ///   - threshold: Similarity threshold (0.0-1.0). Default 0.85 to handle minor OCR variations
    /// - Returns: True if texts should be considered the same subtitle
    public func isSameSubtitle(_ text1: String, _ text2: String, threshold: Double = 0.85) -> Bool {
        guard !text1.isEmpty && !text2.isEmpty else { return false }
        
        // Exact match
        if text1 == text2 {
            return true
        }
        
        // Case-insensitive match
        if text1.lowercased() == text2.lowercased() {
            return true
        }
        
        // Calculate similarity for near matches (handles minor OCR variations)
        let similarity = calculateLevenshteinSimilarity(text1, text2)
        return similarity >= threshold
    }
    
    /// Calculate text similarity using Levenshtein distance (more accurate than character set)
    /// This properly handles OCR variations like "Hello world" vs "Hello world!"
    private func calculateLevenshteinSimilarity(_ s1: String, _ s2: String) -> Double {
        if s1 == s2 { return 1.0 }
        
        let a1 = Array(s1.lowercased())
        let a2 = Array(s2.lowercased())
        
        // Handle empty strings
        if a1.isEmpty { return 0.0 }
        if a2.isEmpty { return 0.0 }
        
        // Calculate Levenshtein distance
        var dist = Array(repeating: Array(repeating: 0, count: a2.count + 1), count: a1.count + 1)
        
        for i in 0...a1.count {
            dist[i][0] = i
        }
        
        for j in 0...a2.count {
            dist[0][j] = j
        }
        
        for i in 1...a1.count {
            for j in 1...a2.count {
                let cost = a1[i-1] == a2[j-1] ? 0 : 1
                dist[i][j] = min(
                    dist[i-1][j] + 1,      // deletion
                    dist[i][j-1] + 1,      // insertion
                    dist[i-1][j-1] + cost  // substitution
                )
            }
        }
        
        let distance = dist[a1.count][a2.count]
        let maxLength = max(a1.count, a2.count)
        
        // Convert distance to similarity (1.0 = identical, 0.0 = completely different)
        return 1.0 - (Double(distance) / Double(maxLength))
    }
    
    /// Legacy method for backward compatibility
    private func calculateSimilarity(_ s1: String, _ s2: String) -> Double {
        return calculateLevenshteinSimilarity(s1, s2)
    }
}

// MARK: - Supporting Types

public struct ImageClassification {
    public let hasLogo: Bool
    public let hasBranding: Bool
    public let confidence: Float
}

public struct TextAnalysis {
    public let isLikelySubtitle: Bool
    public let confidence: Float
    public let reasons: [String]
}
