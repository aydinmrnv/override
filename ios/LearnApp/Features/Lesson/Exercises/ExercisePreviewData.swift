import Foundation
import Models

/// Preview-only items. Real items come from content/.
enum ExercisePreviewData {
    static let predictOutput = PredictOutput(
        id: "po_preview",
        unitId: "u01",
        concepts: ["types"],
        difficulty: 1,
        language: .javascript,
        explanation: "When one side of + is a string, JavaScript joins the values as text.",
        payload: PredictOutputPayload(
            code: ["let a = \"2\";", "let b = 2;", "console.log(a + b);"],
            options: ["4", "22", "\"2\"2", "Error"],
            answerIndex: 1
        )
    )

    static let tapTheLine = TapTheLine(
        id: "ttl_preview",
        unitId: "u01",
        concepts: ["variables"],
        difficulty: 1,
        language: .javascript,
        explanation: "The first line creates count and gives it its starting value of 1.",
        payload: TapTheLinePayload(
            prompt: "Tap the line that makes the counter start at 1.",
            code: ["let count = 1;", "count = count + 1;", "console.log(count);"],
            answerLines: [0]
        )
    )

    static let sortIt = SortIt(
        id: "srt_preview",
        unitId: "u02",
        concepts: ["frontend", "backend", "database"],
        difficulty: 1,
        explanation: "The screen shows things, the server makes decisions, and the database keeps what has to last.",
        payload: SortItPayload(
            prompt: "Where does each piece live?",
            groups: ["Frontend", "Backend", "Database"],
            items: [
                .init(text: "Sign up button", group: 0),
                .init(text: "Password check", group: 1),
                .init(text: "Saved orders", group: 2),
                .init(text: "Error message under the email field", group: 0),
                .init(text: "Sending the welcome email", group: 1),
            ]
        )
    )

    static let sortItTwoGroups = SortIt(
        id: "srt_preview_2",
        unitId: "u01",
        concepts: ["checking-ai-work"],
        difficulty: 1,
        explanation: "Only running it shows that it works.",
        payload: SortItPayload(
            prompt: "Which of these prove the code works?",
            groups: ["Proves it works", "Proves nothing yet"],
            items: [
                .init(text: "You ran it and saw the result", group: 0),
                .init(text: "The AI says it works", group: 1),
                .init(text: "A test you wrote passes", group: 0),
                .init(text: "The code looks clean", group: 1),
            ]
        )
    )

    static let pickTheFile = PickTheFile(
        id: "ptf_preview",
        unitId: "u02",
        concepts: ["project-structure"],
        difficulty: 1,
        explanation: "The button's look lives in its own component file. Changing it there changes it everywhere it is used.",
        payload: PickTheFilePayload(
            goal: "Change the color of the Sign up button.",
            rootName: "my-app",
            files: [
                "package.json",
                ".env",
                "src/App.jsx",
                "src/components/Header.jsx",
                "src/components/SignupButton.jsx",
                "src/lib/api.js",
                "supabase/migrations/001_users.sql",
            ],
            answerFiles: [4]
        )
    )

    static let pickTheFileTwoFiles = PickTheFile(
        id: "ptf_preview_2",
        unitId: "u02",
        concepts: ["project-structure"],
        difficulty: 2,
        explanation: "A new column needs a migration for the database and a change where the screen shows it.",
        payload: PickTheFilePayload(
            goal: "Show each user's birthday on their profile.",
            rootName: "my-app",
            files: [
                "package.json",
                "src/App.jsx",
                "src/pages/Profile.jsx",
                "src/pages/Settings.jsx",
                "supabase/migrations/002_add_birthday.sql",
            ],
            answerFiles: [2, 4]
        )
    )
}
