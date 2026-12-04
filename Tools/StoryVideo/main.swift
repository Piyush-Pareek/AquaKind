import AppKit
import AVFoundation
import CoreVideo
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Makes the AquaKind story video.
//   swiftc -O Draw.swift Scenes.swift Story.swift main.swift -o make_story_video
//   ./make_story_video <AquaKind project folder> [--stills]
// Voices come from the Mac's speech voices, music and sounds from AquaKind/Sounds.

let args = CommandLine.arguments
let project = URL(fileURLWithPath: args.count > 1 ? args[1] : FileManager.default.currentDirectoryPath)
let stillsOnly = args.contains("--stills")
let outDir = project.appendingPathComponent("StoryVideo")
let voiceDir = outDir.appendingPathComponent("voice")
let soundsDir = project.appendingPathComponent("AquaKind/Sounds")
try? FileManager.default.createDirectory(at: voiceDir, withIntermediateDirectories: true)

let fps = 30
let crossfadeTime = 0.6
let lineGap = 0.35

func log(_ s: String) { FileHandle.standardError.write((s + "\n").data(using: .utf8)!) }

// MARK: 1. Voice lines (recorded with the Mac's best Indian English voices)

func hash(_ s: String) -> String {
    var h: UInt64 = 5381
    for b in s.utf8 { h = (h &* 33) ^ UInt64(b) }
    return String(h, radix: 36)
}

let synth = AVSpeechSynthesizer()

/// Records one line with AVSpeechSynthesizer (natural pitch and speed
/// changes, no robotic pitch-shifting) and caches it.
func voiceFile(_ line: Line) -> URL {
    let st = line.voice.style
    let url = voiceDir.appendingPathComponent("\(line.voice.rawValue)_\(hash(st.id + "\(st.rate)\(st.pitch)" + line.text)).caf")
    if FileManager.default.fileExists(atPath: url.path) { return url }
    let u = AVSpeechUtterance(string: line.text)
    u.voice = AVSpeechSynthesisVoice(identifier: st.id)
    u.rate = st.rate
    u.pitchMultiplier = st.pitch
    u.preUtteranceDelay = 0
    u.postUtteranceDelay = 0
    var file: AVAudioFile?
    var done = false
    synth.write(u) { buffer in
        guard let pcm = buffer as? AVAudioPCMBuffer else { return }
        if pcm.frameLength == 0 { done = true; return }
        if file == nil {
            file = try? AVAudioFile(forWriting: url, settings: pcm.format.settings, commonFormat: pcm.format.commonFormat,
                                    interleaved: pcm.format.isInterleaved)
        }
        try? file?.write(from: pcm)
    }
    let started = Date()
    while !done && Date().timeIntervalSince(started) < 60 { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    file = nil
    return url
}

let sampleRate = 44100.0

/// Any sound file as mono samples at 44.1 kHz.
func loadSamples(_ url: URL) -> [Float] {
    guard let f = try? AVAudioFile(forReading: url),
          let inBuf = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)),
          (try? f.read(into: inBuf)) != nil,
          let outFmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false),
          let conv = AVAudioConverter(from: f.processingFormat, to: outFmt) else { return [] }
    let cap = AVAudioFrameCount(Double(inBuf.frameLength) * sampleRate / f.processingFormat.sampleRate) + 8192
    guard let out = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: cap) else { return [] }
    var given = false
    var error: NSError?
    conv.convert(to: out, error: &error) { _, status in
        if given { status.pointee = .endOfStream; return nil }
        given = true
        status.pointee = .haveData
        return inBuf
    }
    return Array(UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength)))
}

/// A voice line's samples with the silence at both ends cut off, so the
/// timeline knows exactly when the words start and stop.
var voiceCache: [URL: [Float]] = [:]
func voiceSamples(_ url: URL) -> [Float] {
    if let hit = voiceCache[url] { return hit }
    let all = loadSamples(url)
    let threshold: Float = 0.012
    let first = all.firstIndex { abs($0) > threshold } ?? 0
    let last = all.lastIndex { abs($0) > threshold } ?? max(0, all.count - 1)
    let pad = Int(0.04 * sampleRate)
    let trimmed = all.isEmpty ? [] : Array(all[max(0, first - pad)...min(all.count - 1, last + pad)])
    voiceCache[url] = trimmed
    return trimmed
}

func duration(_ url: URL) -> Double { Double(voiceSamples(url).count) / sampleRate }

let pages = buildFilm()
log("Recording voices…")
for line in pages.flatMap({ $0.lines }) { _ = voiceFile(line) }

// The logo as pictures, for slides and the app.
func savePNG(_ img: CGImage, _ url: URL) {
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil); CGImageDestinationFinalize(dest)
}
do {
    let size = 1024
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x: 0, y: CGFloat(size)); c.scaleBy(x: 1, y: -1)
    drawLogoIcon(c, centre: P(512, 500), size: 900, t: 0.6)
    savePNG(c.makeImage()!, outDir.appendingPathComponent("AquaKind_Logo_Icon.png"))
    let wide = CGContext(data: nil, width: 1800, height: 1100, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    wide.translateBy(x: 0, y: 1100); wide.scaleBy(x: 1, y: -1)
    drawLogoIcon(wide, centre: P(900, 400), size: 620, t: 0.6)
    drawWordmark(wide, centre: P(900, 920), size: 210)
    savePNG(wide.makeImage()!, outDir.appendingPathComponent("AquaKind_Logo.png"))
}
log("Story: \(pages.count) pages")

// MARK: 2. Timeline

struct Placed {
    var page: Page
    var start: Double
    var dur: Double
    var lineStarts: [Double]
    var lineEnds: [Double]
    var files: [URL]
}

var placed: [Placed] = []
var cursor = 0.0
for page in pages {
    var starts: [Double] = [], ends: [Double] = [], files: [URL] = []
    var t = page.lead
    for line in page.lines {
        let f = voiceFile(line)
        let d = duration(f)
        starts.append(t); ends.append(t + d); files.append(f)
        t += d + lineGap
    }
    let dur = t - lineGap + page.tail
    placed.append(Placed(page: page, start: cursor, dur: dur, lineStarts: starts, lineEnds: ends, files: files))
    cursor += dur - crossfadeTime
}
let total = cursor + crossfadeTime
let placedEnd = total
// When every line is spoken (to check the sound lines up with the pictures).
do {
    var rows: [String] = []
    for p in placed { for (i, line) in p.page.lines.enumerated() { rows.append(String(format: "%.3f\t%.3f\t%@", p.start + p.lineStarts[i], p.start + p.lineEnds[i], line.text)) } }
    try? rows.joined(separator: "\n").write(to: outDir.appendingPathComponent("timeline.txt"), atomically: true, encoding: .utf8)
}
log(String(format: "Length: %.1f s", total))

// MARK: 3. Drawing a frame

func drawPage(_ c: CGContext, _ p: Placed, at t: Double) {
    let k = Clock(t: t, d: p.dur, starts: p.lineStarts, ends: p.lineEnds)
    let stage = Stage()
    // A slow camera push and drift, different on each page.
    let u = clamp(t / p.dur)
    let zoom = 1 + 0.05 * CGFloat(smooth(u))
    let dir: CGFloat = Int(p.start * 7) % 2 == 0 ? 1 : -1
    c.saveGState()
    c.translateBy(x: W / 2 + dir * 30 * CGFloat(u), y: H / 2)
    c.scaleBy(x: zoom, y: zoom)
    c.translateBy(x: -W / 2, y: -H / 2)
    p.page.draw(c, k, stage)
    c.restoreGState()
    cinematic(c)
    func onScreen(_ q: CGPoint) -> CGPoint {
        P(W / 2 + dir * 30 * CGFloat(u) + (q.x - W / 2) * zoom, H / 2 + (q.y - H / 2) * zoom)
    }
    for (i, line) in p.page.lines.enumerated() {
        let s = p.lineStarts[i], e = p.lineEnds[i]
        if let who = line.speaker {
            guard let anchor = stage.anchors[who] else { continue }
            let pop = step(t, s - 0.15, s + 0.25) * (1 - step(t, e + 0.35, e + 0.6))
            speechBubble(c, text: line.text, anchor: onScreen(anchor), pop: pop, whisper: line.voice == .jelly)
        } else if p.page.subtitles {
            let a = step(t, s - 0.2, s + 0.1) * (1 - step(t, e + 0.25, e + 0.5))
            subtitle(c, line.text, alpha: a, spoken: clamp((t - s) / max(0.1, e - s) * 1.04))
        }
    }
}

func drawFrame(_ c: CGContext, time: Double) {
    c.setFillColor(rgb(0x000000)); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
    let active = placed.filter { time >= $0.start && time < $0.start + $0.dur }
    for (n, p) in active.enumerated() {
        let local = time - p.start
        if n == 0 {
            drawPage(c, p, at: local)
        } else {
            let a = clamp(local / crossfadeTime)
            c.saveGState(); c.setAlpha(CGFloat(a)); c.beginTransparencyLayer(auxiliaryInfo: nil)
            drawPage(c, p, at: local)
            c.endTransparencyLayer(); c.restoreGState()
        }
    }
    // Fade in and out of black.
    let edge = min(step(time, 0, 0.8), 1 - step(time, total - 1.2, total))
    if edge < 1 { fillRect(c, CGRect(x: 0, y: 0, width: W, height: H), rgb(0x000000, CGFloat(1 - edge))) }
}

func makeContext(_ data: UnsafeMutableRawPointer?, bytesPerRow: Int) -> CGContext {
    let c = CGContext(data: data, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    c.translateBy(x: 0, y: H); c.scaleBy(x: 1, y: -1)   // top-left origin
    c.interpolationQuality = .high
    c.setShouldAntialias(true)
    return c
}

// MARK: Stills (to check the look quickly)

if stillsOnly {
    let dir = outDir.appendingPathComponent("stills")
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    for (i, p) in placed.enumerated() {
        for (j, f) in [0.35, 0.8].enumerated() {
            let c = makeContext(nil, bytesPerRow: 0)
            drawFrame(c, time: p.start + p.dur * f)
            let img = c.makeImage()!
            let url = dir.appendingPathComponent(String(format: "p%02d_%d.png", i, j))
            let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
            CGImageDestinationAddImage(dest, img, nil); CGImageDestinationFinalize(dest)
        }
    }
    log("Stills in \(dir.path)")
    exit(0)
}

// MARK: 4. Sound: voices, music and effects, mixed sample by sample
//
// Every sound is placed at an exact sample position, so the voices always
// line up with the pictures (no scheduling, no drift).

func renderAudio(to url: URL) throws {
    let total = Int((placedEnd + 0.5) * sampleRate)
    var mix = [Float](repeating: 0, count: total)
    func add(_ samples: [Float], at seconds: Double, gain: Float) {
        let start = Int(max(0, seconds) * sampleRate)
        guard start < total else { return }
        let n = min(samples.count, total - start)
        samples.withUnsafeBufferPointer { src in
            mix.withUnsafeMutableBufferPointer { dst in
                for i in 0..<n { dst[start + i] += src[i] * gain }
            }
        }
    }

    // When someone is talking (the music dips under them).
    var talking = [Bool](repeating: false, count: total / 512 + 2)
    for p in placed {
        for i in p.lineStarts.indices {
            let a = Int((p.start + p.lineStarts[i] - 0.25) * sampleRate) / 512
            let b = Int((p.start + p.lineEnds[i] + 0.3) * sampleRate) / 512
            for k in max(0, a)...min(talking.count - 1, max(a, b)) { talking[k] = true }
        }
    }

    // Music: one stretch per run of pages with the same tune, looped, faded.
    var runs: [(Music, Double, Double)] = []
    for p in placed {
        if let last = runs.last, last.0 == p.page.music { runs[runs.count - 1].2 = p.start + p.dur } else { runs.append((p.page.music, p.start, p.start + p.dur)) }
    }
    var musicCache: [Music: [Float]] = [:]
    for (music, s, e) in runs {
        let loop = musicCache[music] ?? loadSamples(soundsDir.appendingPathComponent(music.rawValue + ".m4a"))
        musicCache[music] = loop
        guard !loop.isEmpty else { continue }
        let n = Int((e - s + 0.8) * sampleRate)
        let start = Int(s * sampleRate)
        let fade = Int(1.2 * sampleRate)
        var gain: Float = 1
        for i in 0..<n where start + i < total {
            let k = (start + i) / 512
            let target: Float = (k < talking.count && talking[k]) ? 0.38 : 1.0
            gain += (target - gain) * 0.0003
            let edge = min(1, Float(min(i, n - 1 - i)) / Float(fade))
            mix[start + i] += loop[i % loop.count] * 0.26 * gain * edge
        }
    }

    // Voices and effects.
    var sfxCache: [String: [Float]] = [:]
    for p in placed {
        for (i, line) in p.page.lines.enumerated() {
            add(voiceSamples(p.files[i]), at: p.start + p.lineStarts[i], gain: line.voice.style.volume * 1.15)
        }
        for fx in p.page.sfx {
            let local: Double
            switch fx.at {
            case .page(let x): local = x
            case .lineStart(let i, let x): local = p.lineStarts[min(i, p.lineStarts.count - 1)] + x
            case .lineEnd(let i, let x): local = p.lineEnds[min(i, p.lineEnds.count - 1)] + x
            }
            let samples = sfxCache[fx.name] ?? loadSamples(soundsDir.appendingPathComponent(fx.name + ".m4a"))
            sfxCache[fx.name] = samples
            add(samples, at: p.start + local, gain: fx.volume * 0.8)
        }
    }

    // A gentle limiter so nothing clips.
    var peak: Float = 0
    for x in mix { peak = max(peak, abs(x)) }
    let norm: Float = peak > 0.95 ? 0.95 / peak : 1
    for i in mix.indices { mix[i] = tanhf(mix[i] * norm * 1.1) / 1.1 }

    let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)!
    let out = try AVAudioFile(forWriting: url, settings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 160_000,
    ], commonFormat: .pcmFormatFloat32, interleaved: false)
    let chunk = 32768
    var i = 0
    while i < total {
        let n = min(chunk, total - i)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n))!
        buf.frameLength = AVAudioFrameCount(n)
        mix.withUnsafeBufferPointer { src in
            buf.floatChannelData![0].update(from: src.baseAddress! + i, count: n)
        }
        try out.write(from: buf)
        i += n
    }
}

let audioURL = outDir.appendingPathComponent("story_audio.m4a")
try? FileManager.default.removeItem(at: audioURL)
log("Mixing sound…")
try renderAudio(to: audioURL)

// MARK: 5. Pictures

let videoURL = outDir.appendingPathComponent("story_video_only.mov")
try? FileManager.default.removeItem(at: videoURL)
let writer = try AVAssetWriter(outputURL: videoURL, fileType: .mov)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(W), AVVideoHeightKey: Int(H),
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 14_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
])
input.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: Int(W), kCVPixelBufferHeightKey as String: Int(H),
])
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)
let frameCount = Int(total * Double(fps))
log("Drawing \(frameCount) frames…")
for n in 0..<frameCount {
    while !input.isReadyForMoreMediaData { usleep(2000) }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
    guard let buffer = pb else { fatalError("no pixel buffer") }
    CVPixelBufferLockBaseAddress(buffer, [])
    let c = makeContext(CVPixelBufferGetBaseAddress(buffer), bytesPerRow: CVPixelBufferGetBytesPerRow(buffer))
    drawFrame(c, time: Double(n) / Double(fps))
    CVPixelBufferUnlockBaseAddress(buffer, [])
    adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(n), timescale: CMTimeScale(fps)))
    if n % 300 == 0 { log("  frame \(n) / \(frameCount)") }
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
if writer.status != .completed { log("Video failed: \(String(describing: writer.error))"); exit(1) }

// MARK: 6. Pictures + sound together

log("Joining picture and sound…")
let finalURL = outDir.appendingPathComponent("AquaKind_Film.mp4")
try? FileManager.default.removeItem(at: finalURL)
let comp = AVMutableComposition()
let vAsset = AVURLAsset(url: videoURL), aAsset = AVURLAsset(url: audioURL)
let vTrack = vAsset.tracks(withMediaType: .video)[0], aTrack = aAsset.tracks(withMediaType: .audio)[0]
let range = CMTimeRange(start: .zero, duration: vAsset.duration)
try comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(range, of: vTrack, at: .zero)
try comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!
    .insertTimeRange(CMTimeRange(start: .zero, duration: min(aAsset.duration, vAsset.duration)), of: aTrack, at: .zero)
let export = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough)!
export.outputURL = finalURL
export.outputFileType = .mp4
let exported = DispatchSemaphore(value: 0)
export.exportAsynchronously { exported.signal() }
exported.wait()
if export.status != .completed { log("Export failed: \(String(describing: export.error))"); exit(1) }
try? FileManager.default.removeItem(at: videoURL)
log("Done: \(finalURL.path)")
