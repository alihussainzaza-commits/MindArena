//
//  SeedData+LiveGame.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

extension SeedData {
    // Ten Mind Sprint questions so a full match can be played.
    static let liveQuestions: [LiveQuestion] = [
        LiveQuestion(id: "ms1", text: "What comes next in the sequence? 2, 4, 8, 16, ?",
                     options: ["24", "30", "32", "64"], correctIndex: 2,
                     explanation: "Each number doubles."),
        LiveQuestion(id: "ms2", text: "What comes next in the sequence? 3, 6, 12, 24, ?",
                     options: ["36", "42", "48", "60"], correctIndex: 2,
                     explanation: "Multiply the previous number by 2."),
        LiveQuestion(id: "ms3", text: "Which number comes next? 1, 4, 9, 16, ?",
                     options: ["20", "25", "27", "32"], correctIndex: 1,
                     explanation: "These are square numbers: 1², 2², 3², 4², 5²."),
        LiveQuestion(id: "ms4", text: "What comes next? 5, 10, 20, 40, ?",
                     options: ["60", "70", "80", "100"], correctIndex: 2,
                     explanation: "Each number doubles."),
        LiveQuestion(id: "ms5", text: "Which number is missing? 2, 5, 8, ?, 14",
                     options: ["10", "11", "12", "13"], correctIndex: 1,
                     explanation: "Add 3 each time."),
        LiveQuestion(id: "ms6", text: "What comes next? 1, 1, 2, 3, 5, 8, ?",
                     options: ["11", "12", "13", "15"], correctIndex: 2,
                     explanation: "Each number is the sum of the two before it."),
        LiveQuestion(id: "ms7", text: "If all Blips are Zogs and some Zogs are Wums, which must be true?",
                     options: ["All Wums are Blips", "Some Blips may be Wums", "No Blips are Zogs", "All Zogs are Blips"],
                     correctIndex: 1,
                     explanation: "Blips are inside Zogs, and only some Zogs are Wums, so it's possible but not certain."),
        LiveQuestion(id: "ms8", text: "What comes next? 100, 90, 81, 73, ?",
                     options: ["64", "65", "66", "67"], correctIndex: 2,
                     explanation: "Subtract 10, then 9, then 8, then 7."),
        LiveQuestion(id: "ms9", text: "Which shape has the most sides?",
                     options: ["Pentagon", "Hexagon", "Octagon", "Heptagon"], correctIndex: 2,
                     explanation: "An octagon has 8 sides."),
        LiveQuestion(id: "ms10", text: "What comes next? 2, 6, 18, 54, ?",
                     options: ["108", "144", "162", "216"], correctIndex: 2,
                     explanation: "Multiply by 3 each time.")
    ]
}
