import Foundation
import Models
import Testing

/// The S3 learner profile and tool family rules (docs/19-screens.md, S3).
struct LearnerProfileRuleTests {
    /// Every combination of the AI tools page that can be saved: any non-empty set of real tools, or "None yet".
    static let allToolSelections: [[AITool]] = {
        let real: [AITool] = [.chat, .appBuilder, .aiEditor, .terminalAgent]
        var result: [[AITool]] = [[.none]]
        for mask in 1..<(1 << real.count) {
            result.append(real.enumerated().filter { mask & (1 << $0.offset) != 0 }.map(\.element))
        }
        return result
    }()

    // Row 1: Shipper needs real users, Git by hand, and an AI editor or a terminal agent.
    @Test(arguments: [[AITool.aiEditor], [.terminalAgent], [.chat, .aiEditor], [.appBuilder, .terminalAgent],
                      [.chat, .appBuilder, .aiEditor, .terminalAgent]])
    func shipper(tools: [AITool]) {
        #expect(LearnerProfile.place(shippedLevel: .realUsers, gitLevel: .usesIt, aiTools: tools) == .shipper)
    }

    // Row 2: shipped something but missing a Shipper signal is a Builder.
    @Test(arguments: GitLevel.allCases)
    func realUsersWithOnlyChatAndBuildersIsBuilder(git: GitLevel) {
        #expect(LearnerProfile.place(shippedLevel: .realUsers, gitLevel: git, aiTools: [.chat, .appBuilder]) == .builder)
        #expect(LearnerProfile.place(shippedLevel: .realUsers, gitLevel: git, aiTools: [.none]) == .builder)
    }

    @Test(arguments: [GitLevel.neverHeard, .aiDoesIt])
    func realUsersWithoutGitByHandIsBuilder(git: GitLevel) {
        #expect(LearnerProfile.place(shippedLevel: .realUsers, gitLevel: git, aiTools: [.aiEditor, .terminalAgent]) == .builder)
    }

    @Test(arguments: GitLevel.allCases)
    func prototypeIsAlwaysBuilder(git: GitLevel) {
        for tools in Self.allToolSelections {
            #expect(LearnerProfile.place(shippedLevel: .prototype, gitLevel: git, aiTools: tools) == .builder)
        }
    }

    // Row 3: never shipped is a Starter, whatever else.
    @Test(arguments: GitLevel.allCases)
    func neverShippedIsAlwaysStarter(git: GitLevel) {
        for tools in Self.allToolSelections {
            #expect(LearnerProfile.place(shippedLevel: .never, gitLevel: git, aiTools: tools) == .starter)
        }
    }

    /// All 144 answer combinations, checked against the rule table read row by row.
    @Test func everyCombinationFollowsTheTable() {
        for shipped in ShippedLevel.allCases {
            for git in GitLevel.allCases {
                for tools in Self.allToolSelections {
                    let editorOrTerminal = tools.contains(.aiEditor) || tools.contains(.terminalAgent)
                    let expected: LearnerProfile =
                        if shipped == .realUsers && git == .usesIt && editorOrTerminal { .shipper }
                        else if shipped == .prototype || shipped == .realUsers { .builder }
                        else { .starter }
                    #expect(LearnerProfile.place(shippedLevel: shipped, gitLevel: git, aiTools: tools) == expected)
                }
            }
        }
        #expect(Self.allToolSelections.count == 16)
    }

    @Test(arguments: BuildGoal.allCases)
    func buildGoalNeverChangesPlacement(goal: BuildGoal) {
        let answers = SetupAnswers(shippedLevel: .realUsers, gitLevel: .usesIt, aiTools: [.aiEditor], buildGoal: goal)
        #expect(answers.learnerProfile == .shipper)
        #expect(answers.toolFamily == .editorAndTerminal)
    }

    @Test func nilProfileFallsBackToStarterAndAppBuilder() {
        #expect(LearnerProfile.resolved(nil) == .starter)
        #expect(LearnerProfile.resolved(.shipper) == .shipper)
        #expect(ToolFamily.resolved(nil) == .appBuilder)
        #expect(ToolFamily.resolved(.editorAndTerminal) == .editorAndTerminal)
    }
}

struct ToolFamilyRuleTests {
    @Test func editorOrTerminalAnywhereInTheSelection() {
        for tools in LearnerProfileRuleTests.allToolSelections {
            let expected: ToolFamily = tools.contains(.aiEditor) || tools.contains(.terminalAgent)
                ? .editorAndTerminal : .appBuilder
            #expect(ToolFamily.from(aiTools: tools) == expected)
        }
    }

    @Test(arguments: [[AITool.chat], [.appBuilder], [.none], [.chat, .appBuilder]])
    func everythingElseIsAppBuilder(tools: [AITool]) {
        #expect(ToolFamily.from(aiTools: tools) == .appBuilder)
    }
}

struct AIToolSelectionTests {
    @Test func noneYetIsExclusive() {
        #expect(AITool.toggling(.none, in: [.chat, .aiEditor]) == [.none])
        #expect(AITool.toggling(.chat, in: [.none]) == [.chat])
    }

    @Test func togglingKeepsCanonicalOrderAndDeselects() {
        #expect(AITool.toggling(.chat, in: [.terminalAgent]) == [.chat, .terminalAgent])
        #expect(AITool.toggling(.terminalAgent, in: [.chat, .terminalAgent]) == [.chat])
        #expect(AITool.toggling(.none, in: [.none]) == [])
    }

    @Test func validSelections() {
        #expect(AITool.isValidSelection([.chat]))
        #expect(AITool.isValidSelection([.none]))
        #expect(!AITool.isValidSelection([]))
        #expect(!AITool.isValidSelection([.none, .chat]))
        #expect(!AITool.isValidSelection([.chat, .chat]))
    }

    @Test func answersNormalizeTools() {
        let answers = SetupAnswers(shippedLevel: .never, gitLevel: .neverHeard,
                                   aiTools: [.terminalAgent, .none, .chat, .chat], buildGoal: .website)
        #expect(answers.aiTools == [.chat, .terminalAgent])
    }

    @Test func setupAnswersUseTheAPIFieldNames() throws {
        let json = #"{"shippedLevel":"realUsers","gitLevel":"usesIt","aiTools":["chat","terminalAgent"],"buildGoal":"product"}"#
        let answers = try JSONDecoder().decode(SetupAnswers.self, from: Data(json.utf8))
        #expect(answers == SetupAnswers(shippedLevel: .realUsers, gitLevel: .usesIt,
                                        aiTools: [.chat, .terminalAgent], buildGoal: .product))
        #expect(answers.learnerProfile == .shipper)
        let roundTrip = try JSONDecoder().decode(SetupAnswers.self, from: JSONEncoder().encode(answers))
        #expect(roundTrip == answers)
    }
}
