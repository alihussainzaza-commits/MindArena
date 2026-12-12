//
//  CloudinaryManager.swift
//  MindArena
//
//  Created by Hamza Rasheed on 12/12/2026.
//

import Foundation

enum CloudinaryError: LocalizedError {
    case tooLarge(limitMB: Int)
    case uploadFailed

    var errorDescription: String? {
        switch self {
        case .tooLarge(let limit): "That file is too big. The limit is \(limit) MB."
        case .uploadFailed: "The upload didn't work. Check your connection and try again."
        }
    }
}

// Uploads question media to Cloudinary like in the class lab: a multipart POST
// with an unsigned upload preset, so no API secret is ever stored in the app.
enum CloudinaryManager {
    static let cloudName = "mindarena"
    static let uploadPreset = "mindarena_media"

    // "auto" lets Cloudinary work out if it's an image, audio or video.
    private static var uploadURL: URL? {
        URL(string: "https://api.cloudinary.com/v1_1/\(cloudName)/auto/upload")
    }

    // Returns the secure https link we save on the question.
    static func upload(_ data: Data, fileName: String, mimeType: String, limitMB: Int) async throws -> String {
        guard data.count <= limitMB * 1_024 * 1_024 else { throw CloudinaryError.tooLarge(limitMB: limitMB) }
        guard let uploadURL else { throw CloudinaryError.uploadFailed }

        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: uploadURL)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        // Two parts: the preset name, then the file itself.
        var body = Data()
        body.append("--\(boundary)\r\n")
        body.append("Content-Disposition: form-data; name=\"upload_preset\"\r\n\r\n")
        body.append("\(uploadPreset)\r\n")
        body.append("--\(boundary)\r\n")
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n")
        body.append("Content-Type: \(mimeType)\r\n\r\n")
        body.append(data)
        body.append("\r\n--\(boundary)--\r\n")

        let (responseData, response) = try await URLSession.shared.upload(for: request, from: body)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: responseData) as? [String: Any],
              let secureURL = json["secure_url"] as? String else {
            throw CloudinaryError.uploadFailed
        }
        return secureURL
    }
}

private extension Data {
    mutating func append(_ text: String) {
        append(Data(text.utf8))
    }
}
