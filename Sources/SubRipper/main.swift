import ArgumentParser

@available(macOS 10.15, macCatalyst 13, iOS 13, tvOS 13, watchOS 6, *)
struct SubRipper: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "subripper",
        abstract: "Extract text from videos and convert to SRT subtitles",
        version: "1.0.0",
        subcommands: [ExtractCommand.self],
        defaultSubcommand: ExtractCommand.self
    )
}

SubRipper.main()
