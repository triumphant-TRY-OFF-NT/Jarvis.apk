import SwiftUI
import PhotosUI
import CoreImage
import CoreImage.CIFilterBuiltins
import UserNotifications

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

    static func sepia(_ image: UIImage) -> UIImage? {
        let f = CIFilter.sepiaTone(); f.intensity = 0.85
        return render(image, filter: f)
    }
    static func mono(_ image: UIImage) -> UIImage? {
        let f = CIFilter.photoEffectMono()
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
    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    tool("Editing", "wand.and.stars", "Filters, rotate, crop") { EditingView() }
                    tool("Enhancer", "sparkles", "Sharper, clearer picture") { EnhancerView() }
                    tool("Learning", "book.fill", "Chalkboard lessons") { LearningView() }
                    tool("Calculator", "function", "Calculator board") { CalculatorView() }
                    tool("Games", "gamecontroller.fill", "XO against Jarvis") { GamesView() }
                    tool("Reminder", "bell.fill", "Jarvis reminds you") { ReminderView() }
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
                        Button { sharing = true } label: {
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
    @State private var message = ""
    var body: some View {
        PictureToolShell(title: "Editing", image: $image, message: $message, onSave: {
            if store.countCreate() { return true }
            message = "FREE create limit for today is finished (3). It resets tomorrow, or VIP removes the limit."
            return false
        }) {
            if image != nil {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    editButton("Sepia") { image = image.flatMap(ImageWork.sepia) }
                    editButton("Mono") { image = image.flatMap(ImageWork.mono) }
                    editButton("Vivid") { image = image.flatMap(ImageWork.vivid) }
                    editButton("Rotate") { image = image.flatMap(ImageWork.rotate90) }
                    editButton("Crop square") { image = image.flatMap(ImageWork.cropSquare) }
                }
            }
        }
    }
    private func editButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.subheadline.weight(.semibold)).foregroundColor(.white)
            .frame(maxWidth: .infinity).padding(.vertical, 11)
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
                         message: $message, onSave: { true }) {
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
                            message = "FREE enhance limit for today is finished (3). It resets tomorrow, or VIP removes the limit."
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
    @State private var board: [String] = Array(repeating: "", count: 9)
    @State private var status = "You are X. Tap a square."
    @State private var youScore = 0
    @State private var jarvisScore = 0
    @State private var finished = false
    private let lines = [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]]

    var body: some View {
        VStack(spacing: 18) {
            Text("XO against Jarvis").font(.title3.weight(.bold)).foregroundColor(.white)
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
                    .disabled(finished || !board[i].isEmpty)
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
        board[i] = "X"
        if endIfNeeded() { return }
        status = "Jarvis is thinking..."
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            if let move = bestMove() { board[move] = "O" }
            if !endIfNeeded() { status = "Your turn." }
        }
    }

    private func bestMove() -> Int? {
        let empty = board.indices.filter { board[$0].isEmpty }
        for mark in ["O", "X"] { // win first, then block you
            for i in empty {
                var copy = board; copy[i] = mark
                if winner(copy) == mark { return i }
            }
        }
        if board[4].isEmpty { return 4 }
        return empty.randomElement()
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
                let content = UNMutableNotificationContent()
                content.title = "Jarvis"
                content.body = text.isEmpty ? "Jarvis reminder" : text
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: TimeInterval(minutes * 60), repeats: false)
                let request = UNNotificationRequest(
                    identifier: "jarvis-reminder-\(UUID().uuidString)",
                    content: content, trigger: trigger)
                center.add(request) { error in
                    DispatchQueue.main.async {
                        message = error == nil
                            ? "Done. Jarvis will remind you in \(minutes) minute\(minutes == 1 ? "" : "s")."
                            : "Could not set it: \(error!.localizedDescription)"
                    }
                }
            }
        }
    }
}
