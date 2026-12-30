import SwiftUI
import PhotosUI
import CoreImage
import CoreImage.CIFilterBuiltins
import UserNotifications
import MessageUI // JV_MAIL_V204

struct ShareSheet: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

enum ImageWork {
    static let context = CIContext()

    static func render(_ image: UIImage, filter: CIFilter?) -> UIImage? {
        guard let input = CIImage(image: image), let filter else { return image }
        filter.setValue(input, forKey: kCIInputImageKey)
        guard let out = filter.outputImage,
              let cg = context.createCGImage(out, from: out.extent) else { return image }
        return UIImage(cgImage: cg, scale: image.scale, orientation: .up)
    }

    // JV_V220 Sepia/Mono respect the strength slider.
    static func sepia(_ image: UIImage, strength: Double = 0.85) -> UIImage? {
        let k = max(0, min(1, strength))
        if k <= 0 { return image }
        let f = CIFilter.sepiaTone(); f.intensity = Float(k)
        return render(image, filter: f)
    }
    static func mono(_ image: UIImage, strength: Double = 1) -> UIImage? {
        let k = max(0, min(1, strength))
        if k <= 0 { return image }
        // photoEffectMono has no intensity, so saturation
        // 1 -> 0 blends colour to mono exactly with the slider.
        let f = CIFilter.colorControls()
        f.saturation = Float(1 - k)
        f.contrast = Float(1 + 0.08 * k)
        return render(image, filter: f)
    }
    static func vivid(_ image: UIImage) -> UIImage? {
        let f = CIFilter.colorControls()
        f.saturation = 1.45; f.contrast = 1.12; f.brightness = 0.03
        return render(image, filter: f)
    }
    static func enhance(_ image: UIImage) -> UIImage? {
        guard let input = CIImage(image: image) else { return image }
        let sharp = CIFilter.sharpenLuminance()
        sharp.inputImage = input
        sharp.sharpness = 1.6
        sharp.radius = 2.2
        guard let sharpOut = sharp.outputImage else { return image }
        let controls = CIFilter.colorControls()
        controls.inputImage = sharpOut
        controls.contrast = 1.14
        controls.saturation = 1.22
        controls.brightness = 0.02
        guard let out = controls.outputImage,
              let cg = context.createCGImage(out, from: out.extent) else { return image }
        return UIImage(cgImage: cg, scale: image.scale, orientation: .up)
    }
    // JV_EDIT_FX_V189 picture effects with strength (preview = save)
    static func effect(_ image: UIImage, _ name: String,
                       strength: Double) -> UIImage? {
        let k = max(0, min(1, strength))
        if k <= 0 { return image } // JV_FIX_V191 strength 0 = off
        guard let input = CIImage(image: image) else { return image }
        func out(_ f: CIFilter) -> UIImage? {
            f.setValue(input, forKey: kCIInputImageKey)
            guard let o = f.outputImage,
                  let cg = context.createCGImage(o, from: o.extent)
            else { return image }
            return UIImage(cgImage: cg, scale: image.scale,
                           orientation: .up)
        }
        switch name {
        case "Blur":
            let f = CIFilter.gaussianBlur(); f.radius = Float(2 + 18 * k)
            return out(f)
        case "Glow":
            let f = CIFilter.bloom(); f.intensity = Float(0.3 + k)
            f.radius = Float(4 + 16 * k); return out(f)
        case "Vignette":
            let f = CIFilter.vignette()
            f.intensity = Float(0.4 + 1.4 * k)
            f.radius = Float(1 + 2 * k); return out(f)
        case "Grain":
            let f = CIFilter.colorMonochrome()
            f.intensity = Float(0.25 * k); return out(f)
        case "Flash":
            let f = CIFilter.colorControls()
            f.brightness = Float(0.12 + 0.35 * k)
            f.contrast = Float(1 + 0.25 * k); return out(f)
        case "Sharpen":
            let f = CIFilter.sharpenLuminance()
            f.sharpness = Float(0.4 + 2 * k); f.radius = 2.2; return out(f)
        case "Vivid":
            let f = CIFilter.colorControls()
            f.saturation = Float(1 + 0.8 * k)
            f.contrast = Float(1 + 0.25 * k); return out(f)
        default:
            let f = CIFilter.colorControls()
            f.brightness = Float(0.25 * k - 0.05); return out(f)
        }
    }
    static func watermark(_ image: UIImage) -> UIImage? {
        let r = UIGraphicsImageRenderer(size: image.size)
        return r.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
            let text = "TRY-OFF-NT" as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(
                    ofSize: max(16, image.size.width * 0.032)),
                .foregroundColor: UIColor.white.withAlphaComponent(0.85)]
            let sz = text.size(withAttributes: attrs)
            text.draw(at: CGPoint(x: image.size.width - sz.width - 14,
                                  y: image.size.height - sz.height - 10),
                      withAttributes: attrs)
        }
    }
    static func rotate90(_ image: UIImage) -> UIImage? {
        let size = CGSize(width: image.size.height, height: image.size.width)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            ctx.cgContext.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.cgContext.rotate(by: .pi / 2)
            image.draw(in: CGRect(x: -image.size.width / 2, y: -image.size.height / 2,
                                  width: image.size.width, height: image.size.height))
        }
    }
    static func cropSquare(_ image: UIImage) -> UIImage? {
        guard let cg = image.cgImage else { return image }
        let side = min(cg.width, cg.height)
        let rect = CGRect(x: (cg.width - side) / 2, y: (cg.height - side) / 2,
                          width: side, height: side)
        guard let cropped = cg.cropping(to: rect) else { return image }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: .up)
    }
}

struct ToolsView: View {
    @EnvironmentObject var store: JarvisStore
    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    tool("Editing", "wand.and.stars", store.isVIP ? "Effects, filters, strength" : "VIP only - effects, filters") { EditingView() }
                    tool("Enhancer", "sparkles", store.isVIP ? "Sharper, clearer picture" : "VIP only - sharper picture") { EnhancerView() }
                    tool("Learning", "book.fill", "Chalkboard lessons") { LearningView() }
                    tool("Calculator", "function", "Calculator board") { CalculatorView() }
                    tool("Games", "gamecontroller.fill", store.isVIP ? "Smart XO against Jarvis" : "XO (smart Jarvis: VIP)") { GamesView() }
                    tool("Suit Mode", "person.fill.viewfinder", store.isVIP ? "Helmet / suit view" : "VIP only - helmet / suit") { SuitView() }
                    tool("Coding", "chevron.left.forwardslash.chevron.right", store.isVIP ? "Write code, Jarvis helps" : "VIP only - coding help") { CodingView() }
                    tool("Busy Mode", "moon.fill", store.isVIP ? "Busy auto-reply, selected people" : "VIP only - busy auto-reply") { BusyView() }
                    tool("Jarvis Call", "phone.fill", store.isVIP ? "Talk to Jarvis like a call" : "VIP only - Jarvis call") { JarvisCallView() }
                    tool("Reminder", "bell.fill", "Jarvis reminds you") { ReminderView() }
                    tool("Morning Brief", "sunrise.fill", store.isVIP ? "Morning notification + call screen" : "VIP only - Morning Brief call") { MorningBriefView() }
                    tool("Email", "envelope.fill", store.isVIP ? "Email up to 50 people" : "Email 1 person (many: VIP)") { EmailManyView() }
                    tool("WhatsApp Bot", "message.fill", store.isVIP ? "OFF - not connected yet" : "VIP only - WhatsApp Bot") { WhatsAppBotView() } // JV_WA_BOT_V204
                }
                .padding(16)
            }
            .background(JarvisTheme.navy.ignoresSafeArea())
            .navigationTitle("Tools")
        }
        .navigationViewStyle(.stack)
    }

    private func tool<Destination: View>(_ title: String, _ icon: String, _ detail: String,
                                         @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination()) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.title2).foregroundColor(JarvisTheme.bright)
                Text(title).font(.headline).foregroundColor(.white)
                Text(detail).font(.caption).foregroundColor(JarvisTheme.muted)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(JarvisTheme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }
}

// Shared picture picker + save/share bar for Editing and Enhancer.
struct PictureToolShell<Controls: View>: View {
    var title: String
    @Binding var image: UIImage?
    @Binding var message: String
    var onSave: () -> Bool
    var onShare: (() -> Bool)? = nil
    @ViewBuilder var controls: () -> Controls
    @State private var pickerItem: PhotosPickerItem?
    @State private var sharing = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let image {
                    Image(uiImage: image)
                        .resizable().scaledToFit()
                        .frame(maxHeight: 380)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 44)).foregroundColor(JarvisTheme.muted)
                        Text("Pick a picture to start").foregroundColor(JarvisTheme.muted)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 60)
                    .background(JarvisTheme.panel)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Pick picture", systemImage: "photo")
                        .font(.headline).foregroundColor(.white)
                        .padding(.horizontal, 20).padding(.vertical, 12)
                        .background(JarvisTheme.accent).clipShape(Capsule())
                }
                controls()
                if image != nil {
                    HStack(spacing: 12) {
                        Button {
                            if onSave(), let image {
                                UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                                message = "Saved to your Photos."
                            }
                        } label: {
                            Label("Save", systemImage: "square.and.arrow.down")
                                .foregroundColor(.white)
                                .padding(.horizontal, 18).padding(.vertical, 11)
                                .background(JarvisTheme.panelLight).clipShape(Capsule())
                        }
                        Button {
                            if (onShare ?? onSave)() { sharing = true }
                        } label: {
                            Label("Share", systemImage: "square.and.arrow.up")
                                .foregroundColor(.white)
                                .padding(.horizontal, 18).padding(.vertical, 11)
                                .background(JarvisTheme.panelLight).clipShape(Capsule())
                        }
                    }
                }
                if !message.isEmpty {
                    Text(message).font(.subheadline).foregroundColor(JarvisTheme.bright)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(16)
        }
        .background(JarvisTheme.navy.ignoresSafeArea())
        .navigationTitle(title)
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self),
                   let picked = UIImage(data: data) {
                    image = picked
                    message = ""
                }
            }
        }
        .sheet(isPresented: $sharing) {
            if let image { ShareSheet(items: [image]) }
        }
    }
}

struct EditingView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var image: UIImage?
    @State private var original: UIImage? // JV_V220 restore point
    @State private var history: [UIImage] = [] // JV_V220 undo stack
    @State private var countedCreateForCurrent = false // JV_V220 Save+Share count once
    @State private var message = ""
    @State private var strength = 0.6
    var body: some View {
        PictureToolShell(title: "Editing",
                         image: Binding(get: { image },
                                        set: { picked in
                                            // New picture = new session:
                                            // fresh original/history/count.
                                            image = picked
                                            original = picked
                                            history = []
                                            countedCreateForCurrent = false
                                        }),
                         message: $message,
                         onSave: { countCreateOnce() },
                         onShare: { countCreateOnce() }) {
            if image != nil {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Effect strength: " + String(Int(strength * 100)) + "%")
                        .foregroundColor(.white)
                    Slider(value: $strength, in: 0...1)
                }
                HStack(spacing: 10) {
                    editButton("Undo") { undo() }
                        .disabled(history.isEmpty)
                        .opacity(history.isEmpty ? 0.45 : 1)
                    editButton("Original") { restoreOriginal() }
                        .disabled(original == nil)
                        .opacity(original == nil ? 0.45 : 1)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    // JV_EDIT_FX_V189 categorized effects
                    // JV_V220 Sepia/Mono use the strength slider.
                    editButton("Sepia") {
                        applyEdit("Sepia (" + String(Int(strength * 100)) + "%)") {
                            ImageWork.sepia($0, strength: strength)
                        }
                    }
                    editButton("Mono") {
                        applyEdit("Mono (" + String(Int(strength * 100)) + "%)") {
                            ImageWork.mono($0, strength: strength)
                        }
                    }
                    editButton("Vivid") { applyFx("Vivid") }
                    editButton("Blur") { applyFx("Blur") }
                    editButton("Glow") { applyFx("Glow") }
                    editButton("Vignette") { applyFx("Vignette") }
                    editButton("Grain") { applyFx("Grain") }
                    editButton("Flash") { applyFx("Flash") }
                    editButton("Sharpen") { applyFx("Sharpen") }
                    editButton("Rotate") {
                        applyEdit("Rotate") { ImageWork.rotate90($0) }
                    }
                    editButton("Crop square") {
                        applyEdit("Crop square") { ImageWork.cropSquare($0) }
                    }
                    editButton("Watermark") {
                        applyEdit("Watermark") { ImageWork.watermark($0) }
                    }
                }
            }
        }
    }
    /// JV_V220 Save then Share of the same edited image
    /// counts create once, not twice. A new edit or a new
    /// picked picture is a new edited image and counts again.
    private func countCreateOnce() -> Bool {
        guard store.isVIP else {
            message = "Editing is VIP only. VIP Unlimited is $5 - DM TRY-OFF-NT."
            return false
        }
        if countedCreateForCurrent { return true }
        if store.countCreate() {
            countedCreateForCurrent = true
            return true
        }
        message = "Save failed. Try again."
        return false
    }
    private func applyEdit(_ name: String,
                           _ transform: (UIImage) -> UIImage?) {
        guard store.isVIP else {
            message = "Editing is VIP only. VIP Unlimited is $5 - DM TRY-OFF-NT."
            return
        }
        guard let current = image else { return }
        history.append(current)
        if history.count > 20 { history.removeFirst(history.count - 20) }
        image = transform(current) ?? current
        countedCreateForCurrent = false
        message = name + " applied."
    }
    private func applyFx(_ name: String) {
        applyEdit(name) { ImageWork.effect($0, name, strength: strength) }
        if store.isVIP && image != nil {
            message = name + " applied at " +
                String(Int(strength * 100)) + "% strength."
        }
    }
    private func undo() {
        guard let previous = history.popLast() else { return }
        image = previous
        countedCreateForCurrent = false
        message = "Undone."
    }
    private func restoreOriginal() {
        guard let original, let current = image,
              current !== original else { return }
        history.append(current)
        image = original
        countedCreateForCurrent = false
        message = "Original restored. Undo brings your edit back."
    }
    private func editButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title) {
            guard store.isVIP else {
                message = "Editing is VIP only. VIP Unlimited is $5 - DM TRY-OFF-NT."
                return
            }
            action()
        }
            .font(.subheadline.weight(.semibold)).foregroundColor(.white)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, 6)
            .background(JarvisTheme.panel).clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct EnhancerView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var image: UIImage?
    @State private var before: UIImage?
    @State private var showBefore = false
    @State private var message = ""
    var body: some View {
        PictureToolShell(title: "Enhancer",
                         image: Binding(get: { showBefore ? (before ?? image) : image },
                                        set: { image = $0; before = nil; showBefore = false }),
                         message: $message, onSave: { store.isVIP || before == nil },
                         onShare: {
                            if store.isVIP || before == nil { return true }
                            message = "Enhancing is VIP only. VIP Unlimited is $5 - DM TRY-OFF-NT."
                            return false
                         }) {
            if image != nil {
                VStack(spacing: 12) {
                    Button {
                        guard let current = image else { return }
                        if store.countEnhance() {
                            before = current
                            image = ImageWork.enhance(current)
                            showBefore = false
                            message = "Enhanced: sharper edges, stronger contrast. Hold Before to compare."
                        } else {
                            message = "Enhancing is VIP only. VIP Unlimited is $5 - DM TRY-OFF-NT. Butler voice stays Normal."
                        }
                    } label: {
                        Label("Enhance picture", systemImage: "sparkles")
                            .font(.headline).foregroundColor(.white)
                            .padding(.horizontal, 22).padding(.vertical, 13)
                            .background(JarvisTheme.accent).clipShape(Capsule())
                    }
                    if before != nil {
                        Toggle("Show before", isOn: $showBefore)
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                    }
                }
            }
        }
    }
}

// MARK: Learning chalkboard

struct Lesson: Identifiable {
    var id: String { title }
    var title: String
    var subject: String
    var board: String
}

struct LearningView: View {
    private let lessons: [Lesson] = [
        Lesson(title: "Fractions made easy", subject: "Maths",
               board: "A fraction is part of a whole.\n\n1/2 + 1/4\nMake the bottom numbers the same:\n1/2 = 2/4\n2/4 + 1/4 = 3/4\n\nRule: same bottom, add the top."),
        Lesson(title: "Past tense", subject: "English",
               board: "Past tense = it already happened.\n\nwalk -> walked\nplay -> played\ngo -> went\neat -> ate\n\nYesterday I went to school."),
        Lesson(title: "Why the sky is blue", subject: "Science",
               board: "Sunlight looks white, but it holds\nmany colours.\n\nAir scatters blue light most,\nso blue reaches your eyes\nfrom every direction.\n\nThat is why the sky looks blue."),
        Lesson(title: "Loops in coding", subject: "Coding",
               board: "A loop repeats work for you.\n\nfor number in 1...5:\n    print(number)\n\nIt prints 1, 2, 3, 4, 5.\nWrite once, run many times.")
    ]
    @State private var selected: Lesson?
    @State private var strokes: [[CGPoint]] = []
    @State private var current: [CGPoint] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(lessons) { lesson in
                    Button {
                        selected = lesson
                        strokes = []
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(lesson.title).font(.headline).foregroundColor(.white)
                                Text(lesson.subject).font(.caption).foregroundColor(JarvisTheme.muted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(JarvisTheme.muted)
                        }
                        .padding(14)
                        .background(JarvisTheme.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
                chalkboard
                HStack {
                    Text("Draw on the board with your finger.")
                        .font(.caption).foregroundColor(JarvisTheme.muted)
                    Spacer()
                    Button("Clean board") { strokes = []; current = [] }
                        .foregroundColor(JarvisTheme.bright)
                }
            }
            .padding(16)
        }
        .background(JarvisTheme.navy.ignoresSafeArea())
        .navigationTitle("Learning")
    }

    private var chalkboard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(red: 0.05, green: 0.22, blue: 0.16))
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color(red: 0.45, green: 0.30, blue: 0.16), lineWidth: 8)
            VStack(alignment: .leading, spacing: 8) {
                Text(selected?.title ?? "Pick a lesson above")
                    .font(.title3.weight(.bold))
                    .foregroundColor(.white)
                Text(selected?.board ?? "Jarvis will write the lesson here in chalk.")
                    .font(.system(.body, design: .rounded))
                    .foregroundColor(Color.white.opacity(0.92))
            }
            .padding(20)
            Canvas { context, _ in
                for stroke in strokes + [current] where stroke.count > 1 {
                    var path = Path()
                    path.move(to: stroke[0])
                    for point in stroke.dropFirst() { path.addLine(to: point) }
                    context.stroke(path, with: .color(.white.opacity(0.9)),
                                   style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .frame(height: 420)
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { value in current.append(value.location) }
            .onEnded { _ in
                if current.count > 1 { strokes.append(current) }
                current = []
            })
    }
}

// MARK: Calculator board

struct CalculatorView: View {
    @State private var display = "0"
    @State private var stored: Double?
    @State private var pendingOp: String?
    @State private var typing = false

    private let rows: [[String]] = [
        ["AC", "+/-", "%", "÷"],
        ["7", "8", "9", "×"],
        ["4", "5", "6", "-"],
        ["1", "2", "3", "+"],
        ["0", ".", "="]
    ]

    var body: some View {
        VStack(spacing: 16) {
            ZStack(alignment: .bottomTrailing) {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(red: 0.05, green: 0.22, blue: 0.16))
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color(red: 0.45, green: 0.30, blue: 0.16), lineWidth: 8)
                Text(display)
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1).minimumScaleFactor(0.4)
                    .padding(22)
            }
            .frame(height: 150)
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 12) {
                    ForEach(row, id: \.self) { key in
                        Button { press(key) } label: {
                            Text(key)
                                .font(.title2.weight(.semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 62)
                                .background(keyColor(key))
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
            }
            Spacer()
        }
        .padding(16)
        .background(JarvisTheme.navy.ignoresSafeArea())
        .navigationTitle("Calculator")
    }

    private func keyColor(_ key: String) -> Color {
        if ["÷", "×", "-", "+", "="].contains(key) { return JarvisTheme.accent }
        if ["AC", "+/-", "%"].contains(key) { return JarvisTheme.panelLight }
        return JarvisTheme.panel
    }

    private func press(_ key: String) {
        switch key {
        case "AC":
            display = "0"; stored = nil; pendingOp = nil; typing = false
        case "+/-":
            if let v = Double(display) { display = format(-v) }
        case "%":
            if let v = Double(display) { display = format(v / 100) }
        case "+", "-", "×", "÷":
            applyPending()
            stored = Double(display)
            pendingOp = key
            typing = false
        case "=":
            applyPending()
            pendingOp = nil; stored = nil; typing = false
        case ".":
            if !typing { display = "0."; typing = true }
            else if !display.contains(".") { display += "." }
        default:
            if !typing || display == "0" { display = key; typing = true }
            else if display.count < 14 { display += key }
        }
    }

    private func applyPending() {
        guard let op = pendingOp, let left = stored, let right = Double(display) else { return }
        let result: Double
        switch op {
        case "+": result = left + right
        case "-": result = left - right
        case "×": result = left * right
        case "÷": result = right == 0 ? .nan : left / right
        default: result = right
        }
        display = result.isNaN ? "Error" : format(result)
        stored = result
    }

    private func format(_ v: Double) -> String {
        if v == v.rounded() && abs(v) < 1e15 { return String(Int64(v)) }
        var s = String(format: "%.8f", v)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }
}

// MARK: Games: XO against Jarvis

struct GamesView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var board: [String] = Array(repeating: "", count: 9)
    @State private var status = "You are X. Tap a square."
    @State private var youScore = 0
    @State private var jarvisScore = 0
    @State private var finished = false
    @State private var jarvisThinking = false // JV_V220 XO race lock
    @State private var gameGeneration = 0 // JV_V220 cancels pending Jarvis move
    private let lines = [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]]

    var body: some View {
        VStack(spacing: 18) {
            Text(store.isVIP ? "Smart XO against Jarvis (VIP)" : "XO against Jarvis").font(.title3.weight(.bold)).foregroundColor(.white)
            if !store.isVIP {
                Text("Normal: basic Jarvis. Smart Jarvis (never loses) is VIP.")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
            }
            HStack(spacing: 24) {
                Text("You: \(youScore)").foregroundColor(JarvisTheme.bright)
                Text("Jarvis: \(jarvisScore)").foregroundColor(.red.opacity(0.85))
            }
            .font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(0..<9, id: \.self) { i in
                    Button { play(i) } label: {
                        Text(board[i].isEmpty ? " " : board[i])
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .foregroundColor(board[i] == "X" ? JarvisTheme.bright : .red)
                            .frame(maxWidth: .infinity).frame(height: 92)
                            .background(JarvisTheme.panel)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .disabled(finished || jarvisThinking || !board[i].isEmpty) // JV_V220
                }
            }
            Text(status).foregroundColor(JarvisTheme.muted).multilineTextAlignment(.center)
            Button("New game") { reset() }
                .font(.headline).foregroundColor(.white)
                .padding(.horizontal, 22).padding(.vertical, 12)
                .background(JarvisTheme.accent).clipShape(Capsule())
            Spacer()
        }
        .padding(16)
        .background(JarvisTheme.navy.ignoresSafeArea())
        .navigationTitle("Games")
    }

    private func winner(_ b: [String]) -> String? {
        for line in lines {
            let a = b[line[0]]
            if !a.isEmpty && a == b[line[1]] && a == b[line[2]] { return a }
        }
        return b.contains("") ? nil : "draw"
    }

    private func play(_ i: Int) {
        // JV_V220 double tap / tap while Jarvis thinks or
        // game over can never place a second X.
        guard !finished, !jarvisThinking, board[i].isEmpty else { return }
        board[i] = "X"
        if endIfNeeded() { return }
        jarvisThinking = true
        status = "Jarvis is thinking..."
        let generation = gameGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            // JV_V220 New game bumped the generation, so this
            // pending move is cancelled: no O on a fresh board.
            guard generation == gameGeneration, jarvisThinking, !finished else { return }
            if let move = bestMove() { board[move] = "O" }
            jarvisThinking = false
            if !endIfNeeded() { status = "Your turn." }
        }
    }

    private func bestMove() -> Int? {
        let empty = board.indices.filter { board[$0].isEmpty }
        guard store.isVIP else { return empty.randomElement() } // Normal basic
        // VIP smart: minimax, Jarvis never loses.
        var bestScore = Int.min
        var best: Int? = nil
        for i in empty {
            var copy = board; copy[i] = "O"
            let score = minimax(copy, isJarvisTurn: false)
            if score > bestScore { bestScore = score; best = i }
        }
        return best
    }
    private func minimax(_ b: [String], isJarvisTurn: Bool) -> Int {
        if let w = winner(b) {
            return w == "O" ? 10 : (w == "X" ? -10 : 0)
        }
        let empty = b.indices.filter { b[$0].isEmpty }
        if isJarvisTurn {
            var best = Int.min
            for i in empty {
                var copy = b; copy[i] = "O"
                best = max(best, minimax(copy, isJarvisTurn: false))
            }
            return best
        } else {
            var best = Int.max
            for i in empty {
                var copy = b; copy[i] = "X"
                best = min(best, minimax(copy, isJarvisTurn: true))
            }
            return best
        }
    }

    @discardableResult
    private func endIfNeeded() -> Bool {
        guard let result = winner(board) else { return false }
        finished = true
        switch result {
        case "X": youScore += 1; status = "You win. Well played."
        case "O": jarvisScore += 1; status = "Jarvis wins this one. Try again."
        default: status = "Draw. Nobody wins."
        }
        return true
    }

    private func reset() {
        gameGeneration += 1 // JV_V220 cancel pending Jarvis move
        jarvisThinking = false
        board = Array(repeating: "", count: 9)
        finished = false
        status = "You are X. Tap a square."
    }
}

// MARK: Reminder (Jarvis own app notification)

struct ReminderView: View {
    @State private var text = "Time to check Jarvis"
    @State private var minutes = 5
    @State private var message = ""
    var body: some View {
        Form {
            Section("Reminder") {
                TextField("What should Jarvis remind you?", text: $text)
                Stepper("In \(minutes) minute\(minutes == 1 ? "" : "s")", value: $minutes, in: 1...1440)
                Button("Set reminder") { schedule() }
            }
            if !message.isEmpty {
                Section { Text(message) }
            }
            Section("Honest note") {
                Text("This is a local notification from the Jarvis app itself. Apple does not let this free-signed build send push notifications or wake in the background like Android.")
                    .font(.footnote)
            }
        }
        .navigationTitle("Reminder")
    }

    private func schedule() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                guard granted else {
                    message = "Notifications are off. Turn them on in Settings, Notifications, Jarvis."
                    return
                }
                // A reminder is its own local notification with
                // the typed text, after the chosen minutes. It
                // never touches the Morning Brief setting.
                let clean = text.trimmingCharacters(
                    in: .whitespacesAndNewlines)
                let content = UNMutableNotificationContent()
                content.title = "Jarvis reminder"
                content.body = clean.isEmpty
                    ? "Time to check Jarvis" : clean
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: TimeInterval(minutes * 60),
                    repeats: false)
                let request = UNNotificationRequest(
                    identifier: "jarvis-reminder-" + UUID().uuidString,
                    content: content, trigger: trigger)
                center.add(request) { error in
                    DispatchQueue.main.async {
                        if let error {
                            message = "Reminder failed: "
                                + error.localizedDescription
                        } else {
                            message = "Done. Jarvis will remind you in "
                                + "\(minutes) minute"
                                + (minutes == 1 ? "" : "s") + ": "
                                + content.body
                        }
                    }
                }
            }
        }
    }
}

struct MorningBriefCallView: View {
    @EnvironmentObject var store: JarvisStore
    @Environment(\.dismiss) private var dismiss
    @State private var answered = false
    @State private var briefText = ""
    @State private var briefError = ""
    @State private var loadingBrief = false
    @State private var showLive = false
    var body: some View {
        if !store.isVIP {
            VipLockView(title: "Morning Brief",
                        detail: "Morning Brief call is VIP only. Butler voice stays included in Normal and VIP.")
        } else if answered {
            // JV_V208: Answer fetches the real brief from
            // /briefing?morning=1 and speaks + shows it. It must
            // never just drop into Live with no brief.
            VStack(spacing: 0) {
                Text("Morning Brief call - in-app only, not a phone-network call.")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20).padding(.top, 12)
                if showLive {
                    Text("Mic stops after 5 seconds of silence (speech resets it); say only ignore to stop.")
                        .font(.caption).foregroundColor(JarvisTheme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                    LiveView()
                } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            OrbView(thinking: loadingBrief, waking: loadingBrief, size: 110, status: store.orbStatusText)
                            if loadingBrief {
                                Text("Getting your Morning Brief...")
                                    .foregroundColor(JarvisTheme.muted)
                            } else if !briefError.isEmpty {
                                Text(briefError)
                                    .foregroundColor(.red.opacity(0.9))
                                    .multilineTextAlignment(.center)
                                Button("Try again") { loadBrief() }
                                    .font(.headline).foregroundColor(.white)
                                    .padding(.horizontal, 22).padding(.vertical, 12)
                                    .background(JarvisTheme.accent).clipShape(Capsule())
                            } else if !briefText.isEmpty {
                                Text(briefText)
                                    .foregroundColor(.white)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Button("Hear it again") {
                                    SpeechManager.shared.speak(
                                        briefText, rate: Float(store.voiceRate),
                                        voiceName: store.effectiveVoiceName)
                                }
                                .foregroundColor(JarvisTheme.bright)
                                Button("Talk to Jarvis") {
                                    SpeechManager.shared.stopSpeaking()
                                    showLive = true
                                }
                                .font(.headline).foregroundColor(.white)
                                .padding(.horizontal, 22).padding(.vertical, 12)
                                .background(JarvisTheme.accent).clipShape(Capsule())
                            }
                        }
                        .padding(20)
                    }
                }
                Button("End call") {
                    SpeechManager.shared.stopSpeaking()
                    dismiss()
                }
                .foregroundColor(.red).padding(.bottom, 16)
            }
            .background(JarvisTheme.navy.ignoresSafeArea())
        } else {
            VStack(spacing: 18) {
                Spacer()
                OrbView(thinking: false, waking: true, size: 150, status: store.orbStatusText)
                Text("JARVIS IS CALLING").font(.caption.weight(.bold))
                    .foregroundColor(JarvisTheme.muted)
                Text("Morning Brief").font(.title2.weight(.bold)).foregroundColor(.white)
                Text("Tap Answer for your brief. This call screen is inside Jarvis only.")
                    .foregroundColor(JarvisTheme.muted).multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                HStack(spacing: 16) {
                    Button("Answer") { answered = true; loadBrief() }
                        .font(.headline).foregroundColor(.white)
                        .padding(.horizontal, 26).padding(.vertical, 14)
                        .background(Color.green).clipShape(Capsule())
                    Button("Decline") { dismiss() }
                        .font(.headline).foregroundColor(.white)
                        .padding(.horizontal, 26).padding(.vertical, 14)
                        .background(Color.red).clipShape(Capsule())
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JarvisTheme.navy.ignoresSafeArea())
        }
    }

    private func loadBrief() {
        loadingBrief = true
        briefError = ""
        Task { @MainActor in
            do {
                let brief = try await store.morningBrief()
                briefText = brief
                loadingBrief = false
                SpeechManager.shared.speak(
                    brief, rate: Float(store.voiceRate),
                    voiceName: store.effectiveVoiceName)
            } catch {
                // Honest fail: show the server/network words, no
                // invented brief and no silent jump into Live.
                briefText = ""
                briefError = "I could not get your Morning Brief. "
                    + error.localizedDescription
                loadingBrief = false
            }
        }
    }
}


// MARK: Email (JV_MAIL_V204, JV_V208 single-person Normal)
// Compose to many people with To/CC/BCC, preview/edit first, then the
// system mail sheet (MFMailComposeViewController) or a mailto fallback.
// The USER taps Send in their own mail app: Jarvis never sends
// silently and never asks for any email password. JV_V208
// recipient parity with the backend: email to ONE person is
// Normal; email to many people is VIP (50 recipients total,
// To+CC+BCC). Butler/basic chat stay in Normal.
struct MailComposeSheet: UIViewControllerRepresentable {
    var to: [String]
    var cc: [String]
    var bcc: [String]
    var subject: String
    var body: String
    @Environment(\.dismiss) private var dismiss
    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.mailComposeDelegate = context.coordinator
        vc.setToRecipients(to)
        if !cc.isEmpty { vc.setCcRecipients(cc) }
        if !bcc.isEmpty { vc.setBccRecipients(bcc) }
        vc.setSubject(subject)
        vc.setMessageBody(body, isHTML: false)
        return vc
    }
    func updateUIViewController(_ vc: MFMailComposeViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(dismiss: dismiss) }
    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let dismiss: DismissAction
        init(dismiss: DismissAction) { self.dismiss = dismiss }
        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult,
                                   error: Error?) {
            dismiss() // sent/cancelled/failed: user decided in mail sheet
        }
    }
}

struct EmailManyView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var toText = ""
    @State private var ccText = ""
    @State private var bccText = ""
    @State private var subject = ""
    @State private var bodyText = ""
    @State private var showMailSheet = false
    @State private var note = ""
    private var limit: Int { store.emailRecipientLimit } // JV_V208 Normal 1, VIP 50
    private func parse(_ s: String) -> [String] {
        s.split(whereSeparator: { ",;\n ".contains($0) })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
    // JV_V208: duplicates count once. Dedupe case-insensitively
    // across To/CC/BCC, keeping the first (To before CC before BCC).
    private func deduped(_ lists: [[String]]) -> [[String]] {
        var seen = Set<String>()
        return lists.map { list in
            list.filter { seen.insert($0.lowercased()).inserted }
        }
    }
    private var lists: [[String]] {
        // CC/BCC are VIP: if VIP expires while this screen is open
        // (or state survives), hidden CC/BCC must not count, show
        // in the preview, or reach the mail sheet. onChange below
        // also clears the typed state itself.
        deduped([parse(toText),
                 store.isVIP ? parse(ccText) : [],
                 store.isVIP ? parse(bccText) : []])
    }
    private var toList: [String] { lists[0] }
    private var ccList: [String] { lists[1] }
    private var bccList: [String] { lists[2] }
    private var total: Int { toList.count + ccList.count + bccList.count }
    private func isValidEmail(_ s: String) -> Bool {
        // Stronger than contains @/.: one @, sane local part,
        // dotted domain with a real TLD, no spaces or dot tricks.
        guard s.count <= 254, !s.contains("..") else { return false }
        let parts = s.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return false }
        let local = String(parts[0]), domain = String(parts[1])
        guard !local.isEmpty, local.count <= 64,
              !local.hasPrefix("."), !local.hasSuffix("."),
              local.range(of: "^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+$",
                          options: .regularExpression) != nil
        else { return false }
        let labels = domain.split(separator: ".",
                                  omittingEmptySubsequences: false)
        guard labels.count >= 2,
              let tld = labels.last, tld.count >= 2,
              tld.allSatisfy({ $0.isLetter })
        else { return false }
        return labels.allSatisfy { label in
            !label.isEmpty && label.count <= 63
                && !label.hasPrefix("-") && !label.hasSuffix("-")
                && label.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
        }
    }
    private var invalid: [String] {
        (toList + ccList + bccList).filter { !isValidEmail($0) }
    }
    private var problem: String {
        if toList.isEmpty { return "Add at least one To email address." }
        if !invalid.isEmpty { return "Check these addresses: \(invalid.joined(separator: ", "))" }
        if total > limit {
            return store.isVIP
                ? "VIP limit is 50 recipients total. You have \(total)."
                : "Normal email is 1 person. Email to many people (up to 50) is VIP."
        }
        return ""
    }
    var body: some View {
        Form {
            Section(store.isVIP ? "Email many people (VIP, up to 50)"
                                : "Email 1 person (Normal)") {
                TextField("To (separate with commas)", text: $toText)
                    .keyboardType(.emailAddress).autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if store.isVIP {
                    TextField("CC (optional)", text: $ccText)
                        .keyboardType(.emailAddress).autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    TextField("BCC (optional, hidden from others)", text: $bccText)
                        .keyboardType(.emailAddress).autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                TextField("Subject", text: $subject)
                TextEditor(text: $bodyText).frame(height: 140)
                Text("Recipients: \(total) / \(limit)" + (store.isVIP ? " (VIP)" : " (Normal: 1 person; many is VIP)"))
                    .font(.caption).foregroundColor(JarvisTheme.muted)
            }
            Section("Preview (edit above before sending)") {
                Text("To: \(toList.joined(separator: ", "))").font(.footnote)
                if !ccList.isEmpty { Text("CC: \(ccList.joined(separator: ", "))").font(.footnote) }
                if !bccList.isEmpty { Text("BCC: \(bccList.joined(separator: ", "))").font(.footnote) }
                Text("Subject: \(subject)").font(.footnote)
                Text(bodyText.isEmpty ? "(no message yet)" : bodyText).font(.footnote)
            }
            Section {
                if !problem.isEmpty {
                    Text(problem).font(.footnote).foregroundColor(.red)
                }
                Button("Open mail app to send") { openMail() }
                    .disabled(!problem.isEmpty)
                if !note.isEmpty { Text(note).font(.footnote) }
                Text("Jarvis only prepares the email. You check it and tap Send yourself in your mail app. Jarvis never sends silently and never asks for your email password.")
                    .font(.footnote).foregroundColor(JarvisTheme.muted)
            }
        }
        .navigationTitle("Email")
        .onChange(of: store.isVIP) { vip in
            if !vip {
                // JV_V208 expiry: clear VIP-only CC/BCC state so a
                // Normal email is truly 1 person, nothing hidden.
                ccText = ""
                bccText = ""
                note = "VIP ended, so CC/BCC were cleared. Normal email is 1 person; email to many people (up to 50) is VIP."
            }
        }
        .sheet(isPresented: $showMailSheet) {
            MailComposeSheet(to: toList, cc: ccList, bcc: bccList,
                             subject: subject, body: bodyText)
        }
    }
    private func openMail() {
        guard problem.isEmpty else { note = problem; return }
        if MFMailComposeViewController.canSendMail() {
            showMailSheet = true
            note = "Check everything in the mail sheet, then tap Send yourself."
        } else {
            // mailto fallback: same To/CC/BCC/subject/body, user sends.
            var parts: [String] = []
            let queryValue = CharacterSet.alphanumerics
                .union(CharacterSet(charactersIn: "-._~"))
            func enc(_ s: String) -> String {
                s.addingPercentEncoding(withAllowedCharacters: queryValue) ?? ""
            }
            if !ccList.isEmpty { parts.append("cc=" + ccList.map(enc).joined(separator: ",")) }
            if !bccList.isEmpty { parts.append("bcc=" + bccList.map(enc).joined(separator: ",")) }
            if !subject.isEmpty { parts.append("subject=" + enc(subject)) }
            if !bodyText.isEmpty { parts.append("body=" + enc(bodyText)) }
            let urlString = "mailto:" + toList.joined(separator: ",")
                + (parts.isEmpty ? "" : "?" + parts.joined(separator: "&"))
            if let url = URL(string: urlString) {
                UIApplication.shared.open(url)
                note = "Opened your mail app. Check it, then tap Send yourself."
            } else {
                note = "Could not open a mail app. Set up Mail on this iPhone first."
            }
        }
    }
}

// MARK: WhatsApp Bot connection spot (JV_WA_BOT_V204)
// VIP only (clean lock on Normal; Butler/basic chat stay in Normal).
// Status is honestly OFF / not connected: the bot is NOT live until
// official Meta WhatsApp Cloud API setup is finished. No pairing
// code, no unofficial QR login, never an OTP/password in Jarvis.
// Compose person/group is preview-only while OFF (Send disabled);
// when connected, the final Send tap is the user's only. Groups:
// Jarvis replies only when tagged. Busy Mode is joined to the bot.
struct WhatsAppBotView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var targetKind = "Person"
    @State private var target = ""
    @State private var messageText = ""
    var body: some View {
        if !store.isVIP {
            VipLockView(title: "WhatsApp Bot",
                        detail: "WhatsApp Bot connection and compose are VIP only. Butler voice and basic chat stay in Normal.")
        } else {
            Form {
                Section("Status") {
                    Label("OFF - not connected", systemImage: "xmark.circle.fill")
                        .foregroundColor(.red)
                    Text("The WhatsApp bot is not live yet. It stays OFF (fail-closed) until official Meta setup is finished. Nothing is sent from here while it is OFF.")
                        .font(.footnote)
                    Text("Official Meta WhatsApp Cloud API only. No pairing code, no unofficial QR login. Jarvis never asks for your WhatsApp OTP or password.")
                        .font(.footnote).foregroundColor(JarvisTheme.muted)
                }
                Section("Connect (summary)") {
                    Text("1. On Meta for Developers, create the app: Connect with customers through WhatsApp, named Jarvis.")
                    Text("2. Test number first - never your main number first. Your second line is for the real bot later.")
                    Text("3. The owner pastes the token/number himself into the server secrets (Render). Never in chat, never inside Jarvis.")
                    Text("4. Verify the webhook, send a test message, then this status can turn connected.")
                }
                Section("Compose (preview only while OFF)") {
                    Picker("Send to", selection: $targetKind) {
                        Text("Person").tag("Person")
                        Text("Group").tag("Group")
                    }
                    .pickerStyle(.segmented)
                    TextField(targetKind == "Group" ? "Group name" : "Person name or number",
                              text: $target)
                        .autocorrectionDisabled()
                    TextEditor(text: $messageText).frame(height: 110)
                    Text("Preview: \(targetKind) - \(target.isEmpty ? "(who?)" : target)")
                        .font(.footnote)
                    Text(messageText.isEmpty ? "(no message yet)" : messageText)
                        .font(.footnote)
                    if targetKind == "Group" {
                        Text("In groups Jarvis replies only when tagged (@Jarvis), never to every message.")
                            .font(.footnote).foregroundColor(JarvisTheme.muted)
                    }
                    Button("Send") {}
                        .disabled(true)
                    Text("Send is disabled honestly while the bot is OFF. When connected, you preview first and the final Send tap is yours only - Jarvis never sends silently.")
                        .font(.footnote).foregroundColor(JarvisTheme.muted)
                }
                Section("Busy Mode (joined)") {
                    Text(store.busyMode ? "Busy Mode is ON. Selected people only; important messages still come through."
                                         : "Busy Mode is off. Turn it on in Busy Mode; it joins this bot so Busy replies work when the bot connects.")
                        .font(.footnote)
                    NavigationLink("Open Busy Mode") { BusyView() }
                }
            }
            .navigationTitle("WhatsApp Bot")
        }
    }
}


// MARK: VIP lock + Suit / Coding / Busy / Call / Morning Brief
// (build268 parity: these Tools destinations are real screens.
// Butler voice and basic chat stay in Normal; premium named
// voices, Suit, Coding, Busy, Jarvis Call, Morning Brief,
// email to many people (1 person Normal, up to 50 VIP) and the
// WhatsApp Bot spot (honestly OFF) are VIP.)

struct VipLockView: View {
    var title: String
    var detail: String
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 44))
                .foregroundColor(.yellow)
            Text(title).font(.title2.weight(.bold))
                .foregroundColor(.white)
            Text(detail).foregroundColor(JarvisTheme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Text("VIP Unlimited is $5 - DM TRY-OFF-NT on WhatsApp. "
                 + "Paid VIP turns on with a one-account code you "
                 + "redeem in Settings > Your plan; the private VIP "
                 + "file is only for the creator and close friends. "
                 + "Butler voice and basic chat stay in Normal.")
                .font(.subheadline).foregroundColor(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JarvisTheme.navy.ignoresSafeArea())
        .navigationTitle(title)
    }
}

struct SuitView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var status = "Suit systems ready."
    var body: some View {
        if !store.isVIP {
            VipLockView(title: "Suit Mode",
                        detail: "Suit Mode (helmet / suit view) is VIP only. Butler voice stays included in Normal and VIP.")
        } else {
            VStack(spacing: 16) {
                OrbView(thinking: store.thinking, waking: true, size: 170, status: store.orbStatusText)
                    .padding(.top, 24)
                Text("SUIT MODE").font(.caption.weight(.bold))
                    .foregroundColor(JarvisTheme.muted)
                Text(status).foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                HStack(spacing: 12) {
                    suitLabel("Brain", store.effectiveBrain.label)
                    suitLabel("Voice", store.effectiveVoiceName)
                    suitLabel("Plan", "VIP")
                }
                NavigationLink {
                    LiveView()
                } label: {
                    Label("Talk to Jarvis", systemImage: "mic.fill")
                        .font(.headline).foregroundColor(.white)
                        .padding(.horizontal, 22).padding(.vertical, 13)
                        .background(JarvisTheme.accent).clipShape(Capsule())
                }
                Text("Honest iPhone limit: this is the in-app helmet view. Apple does not let Jarvis float over other apps, replace Siri, or control the phone with eye/hand tracking in this build.")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JarvisTheme.navy.ignoresSafeArea())
            .navigationTitle("Suit Mode")
            .onAppear {
                status = "Hello \(store.nickname.isEmpty ? "sir" : store.nickname). Suit systems ready."
            }
        }
    }
    private func suitLabel(_ name: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(name.uppercased()).font(.caption2.weight(.bold))
                .foregroundColor(JarvisTheme.muted)
            Text(value).font(.subheadline.weight(.semibold))
                .foregroundColor(JarvisTheme.bright)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(JarvisTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct CodingView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var code = ""
    @State private var answer = ""
    @State private var asking = false
    var body: some View {
        if !store.isVIP {
            VipLockView(title: "Coding",
                        detail: "Coding help is VIP only. Butler voice and basic chat stay in Normal.")
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Write or paste code, or say what to build. Jarvis explains, fixes or writes it with you.")
                        .foregroundColor(JarvisTheme.muted)
                    TextEditor(text: $code)
                        .font(.system(.body, design: .monospaced))
                        .frame(height: 220)
                        .padding(8)
                        .background(Color.white.opacity(0.92))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    Button {
                        ask()
                    } label: {
                        Label(asking ? "Jarvis is thinking..." : "Ask Jarvis about this code",
                              systemImage: "chevron.left.forwardslash.chevron.right")
                            .font(.headline).foregroundColor(.white)
                            .padding(.horizontal, 20).padding(.vertical, 13)
                            .background(JarvisTheme.accent).clipShape(Capsule())
                    }
                    .disabled(asking || code.trimmingCharacters(
                        in: .whitespacesAndNewlines).isEmpty)
                    if !answer.isEmpty {
                        Text(answer).foregroundColor(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(JarvisTheme.panel)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding(16)
            }
            .background(JarvisTheme.navy.ignoresSafeArea())
            .navigationTitle("Coding")
        }
    }
    private func ask() {
        asking = true
        let prompt = "Coding help. Explain or fix this, simply, "
            + "and give corrected code if needed:\n\n" + code
        Task { @MainActor in
            answer = await store.send(prompt)
            asking = false
        }
    }
}

struct BusyView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var selectedText = ""
    @State private var note = ""
    @State private var syncing = false
    var body: some View {
        if !store.isVIP {
            VipLockView(title: "Busy Mode",
                        detail: "Busy auto-reply is VIP only, for selected people only. Butler voice and basic chat stay in Normal.")
        } else {
            Form {
                Section("Busy Mode") {
                    Toggle("Busy auto-reply", isOn: Binding(
                        get: { store.busyMode },
                        set: { store.setBusyMode($0) }))
                    TextField("Selected people (separate with commas)",
                              text: $selectedText)
                        .autocorrectionDisabled()
                    Text("Only the people you select get a Busy reply. Important messages still come through. Never everyone, never groups by default.")
                        .font(.footnote).foregroundColor(JarvisTheme.muted)
                }
                Section("WhatsApp Bot (joined)") {
                    Label("OFF - not connected", systemImage: "xmark.circle.fill")
                        .foregroundColor(.red)
                    Text("Busy Mode joins the WhatsApp bot, but the bot is honestly OFF until official Meta WhatsApp Cloud API setup is finished. Syncing saves your Busy choice on the Jarvis server; nothing is sent on WhatsApp while the bot is OFF.")
                        .font(.footnote)
                    Button(syncing ? "Syncing..." : "Sync Busy choice") {
                        sync()
                    }
                    .disabled(syncing)
                    if !note.isEmpty {
                        Text(note).font(.footnote)
                    }
                }
            }
            .navigationTitle("Busy Mode")
        }
    }
    private func sync() {
        syncing = true
        let selected = selectedText
            .split(whereSeparator: { ",;\n".contains($0) })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        Task { @MainActor in
            do {
                note = try await store.syncBusy(selected: selected)
            } catch {
                note = "Sync failed: " + error.localizedDescription
            }
            syncing = false
        }
    }
}

struct JarvisCallView: View {
    @EnvironmentObject var store: JarvisStore
    @Environment(\.dismiss) private var dismiss
    @State private var answered = false
    var body: some View {
        if !store.isVIP {
            VipLockView(title: "Jarvis Call",
                        detail: "Jarvis Call is VIP only. Butler voice stays included in Normal and VIP.")
        } else if answered {
            VStack(spacing: 0) {
                Text("Jarvis call - inside Jarvis only, not a phone-network call. Mic stops after 5 seconds of silence (speech resets it); say only ignore to stop.")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20).padding(.top, 12)
                LiveView()
                Button("End call") {
                    SpeechManager.shared.stopSpeaking()
                    dismiss()
                }
                .foregroundColor(.red).padding(.bottom, 16)
            }
            .background(JarvisTheme.navy.ignoresSafeArea())
            .navigationTitle("Jarvis Call")
        } else {
            VStack(spacing: 18) {
                Spacer()
                OrbView(thinking: false, waking: true, size: 150, status: store.orbStatusText)
                Text("JARVIS IS CALLING").font(.caption.weight(.bold))
                    .foregroundColor(JarvisTheme.muted)
                Text("Talk to Jarvis like a call, inside the app.")
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                HStack(spacing: 16) {
                    Button("Answer") { answered = true }
                        .font(.headline).foregroundColor(.white)
                        .padding(.horizontal, 26).padding(.vertical, 14)
                        .background(Color.green).clipShape(Capsule())
                    Button("Decline") { dismiss() }
                        .font(.headline).foregroundColor(.white)
                        .padding(.horizontal, 26).padding(.vertical, 14)
                        .background(Color.red).clipShape(Capsule())
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JarvisTheme.navy.ignoresSafeArea())
            .navigationTitle("Jarvis Call")
        }
    }
}

struct MorningBriefView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var enabled = true
    @State private var time = Calendar.current.date(
        bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var note = ""
    @State private var showCall = false
    var body: some View {
        if !store.isVIP {
            VipLockView(title: "Morning Brief",
                        detail: "Morning Brief call is VIP only. Butler voice stays included in Normal and VIP.")
        } else {
            Form {
                Section("Morning Brief call (VIP)") {
                    Toggle("Morning Brief notification", isOn: $enabled)
                    DatePicker("Time", selection: $time,
                               displayedComponents: .hourAndMinute)
                    Button("Save Morning Brief time") { save() }
                    if !note.isEmpty {
                        Text(note).font(.footnote)
                    }
                    // JV_V225 honest status: scheduled,
                    // asking, denied or off.
                    if !store.morningNotificationStatus.isEmpty {
                        Text(store.morningNotificationStatus)
                            .font(.footnote)
                    }
                    Text("At your chosen time Jarvis sends a local notification; tap it to open the Morning Brief call screen inside Jarvis and hear your brief. Opening Jarvis reschedules the following morning, and it stops if VIP expires. Apple does not allow boot/power-on ringing or a real phone-network call.")
                        .font(.footnote).foregroundColor(JarvisTheme.muted)
                }
                Section {
                    Button("Hear my Morning Brief now") {
                        showCall = true
                    }
                }
            }
            .navigationTitle("Morning Brief")
            .onAppear { loadSaved() }
            .sheet(isPresented: $showCall) {
                MorningBriefCallView().environmentObject(store)
            }
        }
    }
    private func loadSaved() {
        let defaults = UserDefaults.standard
        enabled = defaults.object(forKey: "jv_morning_enabled") == nil
            ? true : defaults.bool(forKey: "jv_morning_enabled")
        let hour = defaults.object(forKey: "jv_morning_hour") == nil
            ? 7 : defaults.integer(forKey: "jv_morning_hour")
        let minute = defaults.integer(forKey: "jv_morning_minute")
        time = Calendar.current.date(
            bySettingHour: hour, minute: minute, second: 0,
            of: Date()) ?? time
    }
    private func save() {
        let parts = Calendar.current.dateComponents(
            [.hour, .minute], from: time)
        let hour = parts.hour ?? 7
        let minute = parts.minute ?? 0
        // JV_V225 explicit OFF never prompts.
        if !enabled {
            store.setMorningBriefEnabled(
                false, hour: hour, minute: minute)
            note = "Morning Brief notification is off."
            return
        }
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                guard granted || !enabled else {
                    note = "Notifications are off. Turn them on in Settings, Notifications, Jarvis, then save again."
                    return
                }
                store.setMorningBriefEnabled(
                    enabled, hour: hour, minute: minute)
                note = enabled
                    ? "Done. Morning Brief notification set for the next "
                        + String(format: "%02d:%02d", hour, minute)
                        + ". Tap it to open the call screen."
                    : "Morning Brief notification is off."
            }
        }
    }
}

