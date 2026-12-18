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

    static let codeReview = CodeReview(
        id: "cr_preview",
        unitId: "u12",
        concepts: ["secrets"],
        difficulty: 1,
        language: .javascript,
        explanation: "The API key is in frontend code, so anyone can copy it. Keep keys on a server.",
        payload: CodeReviewPayload(
            prTitle: "Add API call for weather",
            prDescription: "Fetches the weather and shows it. Works great!",
            fileName: "weather.js",
            code: [
                "async function showWeather(city) {",
                "  const key = \"WEATHER-KEY-123\";",
                "  const res = await fetch(`https://api.example.com/weather?q=${city}&key=${key}`);",
                "  const data = await res.json();",
                "  render(data);",
                "}",
            ],
            verdict: .security,
            problemLines: [1]
        )
    )
}
