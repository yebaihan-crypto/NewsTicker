import Vision
import AppKit

let imagePath = CommandLine.arguments[1]
guard let image = NSImage(contentsOfFile: imagePath),
      let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    print("Cannot load image: \(imagePath)")
    exit(1)
}

let request = VNRecognizeTextRequest { request, error in
    guard let observations = request.results as? [VNRecognizedTextObservation] else { return }
    let sorted = observations.sorted { $0.boundingBox.minY > $1.boundingBox.minY }
    for obs in sorted {
        let text = obs.topCandidates(1).first?.string ?? ""
        print(String(format: "x: %.4f | w: %.4f | y: %.4f | h: %.4f | %@", obs.boundingBox.minX, obs.boundingBox.width, obs.boundingBox.minY, obs.boundingBox.height, text))
    }
}
request.recognitionLevel = .accurate
request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]

let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
try? handler.perform([request])
