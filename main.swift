import UniformTypeIdentifiers

import AppKit
import SwiftUI

struct Chapter: Codable, Identifiable, Hashable {
    let id: Int
    let title: String?
    let order: Int?
    var printedNumber: Int? {
        guard let title, let r = title.range(of: #"^(?:第\s*)?([0-9０-９]{1,3})(?:\s*回|[.．、:：]|\s)"#, options: .regularExpression) else { return nil }
        return Int(String(title[r]).applyingTransform(.fullwidthToHalfwidth, reverse: false)?.filter(\.isNumber) ?? "")
    }
    var heading: String {
        let s = (title ?? "授業").replacingOccurrences(of: #"^(?:第\s*)?[0-9０-９]{1,3}(?:\s*回|[.．、:：]|\s)\s*"#, with: "", options: .regularExpression)
        return s.isEmpty ? "授業" : s
    }
}
extension Chapter {
    func display(_ ordinal:Int) -> String {
        if printedNumber == nil && (title?.contains("補足") == true || title?.contains("参考資料") == true) {return "付録"}
        return "第\(printedNumber ?? ordinal)回"
    }
    func coverNumber(_ ordinal:Int) -> String {
        display(ordinal) == "付録" ? "+" : String(format:"%02d",printedNumber ?? ordinal)
    }
}
struct Course: Codable, Identifiable {
    let courseId: Int
    var title: String
    let chapters: [Chapter]
    var id: Int { courseId }
}
struct JobRequest: Decodable {
    let courseId: Int?
    let chapters: [Int]?
    let chapterRange: String?
}
struct Job: Decodable {
    let id: String
    let status: String
    let kind: String?
    let request: JobRequest?
}
struct Jobs: Decodable { let jobs: [Job] }
struct JobReply: Decodable { let job: Job }
struct JobDetail: Decodable { let log: String }
struct JobMeter: Equatable {
    let phase:String
    let progress:Double?
    let remaining:String?
    static func read(_ log:String) -> JobMeter {
        let lines = log.split(separator:"\n")
        let last = lines.last.map(String.init) ?? ""
        let rx = try! NSRegularExpression(pattern:#"^\[([^\]]+)\].*HLS segments: ([0-9]+)/([0-9]+)"#)
        let date = ISO8601DateFormatter()
        date.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
        func segment(_ line:String)->(count:Int,total:Int,time:Date?)? {
            guard let m=rx.firstMatch(in:line,range:NSRange(line.startIndex...,in:line)),
                let n=Range(m.range(at:2),in:line),let t=Range(m.range(at:3),in:line),
                let stamp=Range(m.range(at:1),in:line),let i=Int(line[n]),let max=Int(line[t]),max>0,i<=max else {return nil}
            return (i,max,date.date(from:String(line[stamp])))
        }
        if let latest=segment(last), latest.count < latest.total {
            var prior=latest
            for l in lines.dropLast().reversed() {
                guard let p=segment(String(l)),p.total == latest.total,p.count < prior.count else {break}
                prior=p
            }
            var remaining:String?
            if let start=prior.time,let end=latest.time,latest.count > prior.count,end.timeIntervalSince(start) >= 2 {
                let value = end.timeIntervalSince(start) * Double(latest.total-latest.count)/Double(latest.count-prior.count)
                if value.isFinite && value > 0 && value < 21600 {
                    let time = value < 60 ? "約\(max(5,Int((value/5).rounded(.up))*5))秒" : "約\(Int((value/60).rounded(.up)))分"
                    remaining = "この動画の取得は残り"+time
                }
            }
            return JobMeter(phase:"動画を取得中",progress:Double(latest.count)/Double(latest.total),remaining:remaining)
        }
        if last.localizedCaseInsensitiveContains("ocr") {return JobMeter(phase:"資料を文字にしています",progress:nil,remaining:nil)}
        if last.contains("Whisper") || last.contains("Extracting audio") || last.contains("Transcri") {return JobMeter(phase:"動画を文字にしています",progress:nil,remaining:nil)}
        return JobMeter(phase:"教材を保存しています",progress:nil,remaining:nil)
    }
}
struct CourseRef {
    let id: Int
    let chapterId: Int?
    static func parse(_ input: String) -> CourseRef? {
        guard let u = URLComponents(string: input.trimmingCharacters(in: .whitespacesAndNewlines)),
              u.scheme?.lowercased() == "https", ["www.nnn.ed.nico","nnn.ed.nico"].contains(u.host?.lowercased() ?? ""),
              u.user == nil, u.password == nil, u.port == nil else {return nil}
        let p = u.path.split(separator: "/")
        guard p.count >= 2, p[0] == "courses", let id = Int(p[1]), id > 0 else {return nil}
        return CourseRef(id:id, chapterId:p.count >= 4 && p[2] == "chapters" ? Int(p[3]) : nil)
    }
}
enum LocalAPI {
    static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 25; cfg.timeoutIntervalForResource = 34
        cfg.connectionProxyDictionary = [:]
        return URLSession(configuration: cfg)
    }()
    static func data(_ path: String, body: [String:Any]? = nil) async throws -> Data {
        var req = URLRequest(url: URL(string: "http://127.0.0.1:8788" + path)!)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        if let body { req.httpMethod = "POST"; req.setValue("application/json", forHTTPHeaderField:"Content-Type"); req.httpBody = try JSONSerialization.data(withJSONObject:body) }
        let (data,res) = try await session.data(for:req)
        guard let h = res as? HTTPURLResponse, (200..<300).contains(h.statusCode) else {throw URLError(.badServerResponse)}
        return data
    }
    static func get<T:Decodable>(_ path:String, as type:T.Type) async throws -> T {
        try JSONDecoder().decode(T.self, from: await data(path))
    }
}
struct TermFolders: Codable {
    var numbers:[String] = ["2026-4"]
    var membership:[Int:String] = [:]
    static func key(_ year:Int,_ quarter:Int)->String? {
        guard (2020...2100).contains(year),(1...4).contains(quarter) else {return nil}
        return "\(year)-\(quarter)"
    }
    static func title(_ key:String)->String {
        let parts=key.split(separator:"-")
        guard parts.count==2 else {return "未分類"}
        return "\(parts[0])年度 \(parts[1])Q"
    }
    mutating func create(_ year:Int,_ quarter:Int)->String? {
        guard let key=Self.key(year,quarter) else{return nil}
        if !numbers.contains(key) {numbers.append(key);numbers.sort(by:>)}
        return key
    }
    mutating func assign(_ course:Int,_ term:String?) {
        if let term,numbers.contains(term) {membership[course]=term}
        else if term == nil {membership.removeValue(forKey:course)}
    }
    func includes(_ course:Int,in filter:String)->Bool {
        filter == "all" || (filter == "none" ? membership[course] == nil : membership[course] == filter)
    }
}
enum ReadingTab: String, CaseIterable {
    case transcript = "文字起こし", ocr = "資料の文字", files = "フォルダ"
}
@MainActor final class Shelf: ObservableObject {
    @Published var courses:[Course] = []
    @Published var terms = TermFolders()
    @Published var folderView = "all"
    @Published var termSheet = false
    @Published var termYear = "2026"
    @Published var termQuarter = 4
    @Published var addTerm = "none"
    @Published var activeID:Int? = nil
    @Published var hovered:Int?
    @Published var meterByID:[String:JobMeter] = [:]
    @Published var chapterID:Int? = nil
    @Published var tab = ReadingTab.transcript
    @Published var adding = false
    @Published var settings = false
    @Published var archiveSheet = false
    @Published var jobsSheet = false
    @Published var marked:Set<Int> = []
    @Published var archiveNotice = ""
    @Published var archiveMultiple = false
    @Published var withMaterials = true
    @Published var transcriptFormat = "txt"
    @Published var concurrent = 3
    @Published var showAdvanced = false
    @Published var urlInput = ""
    @Published var nameInput = ""
    @Published var loading = false
    @Published var saving = false
    @Published var connected = false
    @Published var message = ""
    @Published var progress = ""
    @Published var jobs:[Job] = []
    @Published var files:[URL] = []
    @Published var present:Set<Int> = []
    @Published var readable = ""
    @Published var keepVideo = true { didSet {defaults.set(keepVideo,forKey:"keepVideo")} }
    @Published var withOCR = true { didSet {defaults.set(withOCR,forKey:"withOCR")} }
    @Published var withTranscript = true { didSet {defaults.set(withTranscript,forKey:"withTranscript")} }
    @Published var withTests = true { didSet {defaults.set(withTests,forKey:"withTests")} }
    private let defaults: UserDefaults
    let base: URL
    static let catalogChanged = Notification.Name("ZenbukkoShelf.catalogChanged")
    @Published var catalogError = false
    @Published var renaming: Course?
    @Published var removing: Course?
    @Published var renameDraft = ""
    @Published var renameFailed = false
    var started = false
    var worker: Process?
    var current:Course? { courses.first{ $0.id == activeID } }
    var selected:Chapter? { current?.chapters.first{$0.id == chapterID} }
    var ordinal:Int? { current?.chapters.firstIndex{$0.id == chapterID}.map{$0+1} }

    init(defaults d: UserDefaults = .standard, base: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/share/zenbukko/data/downloads", isDirectory:true)) {
        self.defaults = d
        self.base = base
        loadCatalog()
        if let saved=d.string(forKey:"active-course-folder-v1"), saved == "none" || saved == "all" || terms.numbers.contains(saved) {folderView=saved}
        activeID = visibleCourses.first?.id
        keepVideo = d.object(forKey:"keepVideo") as? Bool ?? true
        withOCR = d.object(forKey:"withOCR") as? Bool ?? true
        withTranscript = d.object(forKey:"withTranscript") as? Bool ?? true
        withTests = d.object(forKey:"withTests") as? Bool ?? true
    }
    var visibleCourses:[Course] {courses.filter{terms.includes($0.id,in:folderView)}}
    var folderTitle:String {folderView == "all" ? "すべての科目" : folderView == "none" ? "未分類" : TermFolders.title(folderView)}
    func setFolder(_ key:String){
        folderView=key
        defaults.set(key,forKey:"active-course-folder-v1")
        activeID=nil; chapterID=nil; refreshFiles()
    }
    private func loadCatalog() {
        if let data = defaults.data(forKey:"courses-shelf-v1"),
           let saved = try? JSONDecoder().decode([Course].self, from:data) { courses = saved }
        if let data = defaults.data(forKey:"course-folders-v1"),
           let stored = try? JSONDecoder().decode(TermFolders.self, from:data) { terms = stored }
    }
    // Every window owns its selection, but edits must not resurrect a removed course in another window.
    func reloadCatalog() {
        let index = visibleCourses.firstIndex { $0.id == activeID }
        loadCatalog()
        if let index, !visibleCourses.contains(where: { $0.id == activeID }) {
            selectAfterRemoval(at:index)
        } else if chapterID != nil && selected == nil {
            chapterID = nil
            refreshFiles()
        }
    }
    private func persistCatalog(_ next: [Course], folders: TermFolders) -> Bool {
        guard let data = try? JSONEncoder().encode(next),
              let folderData = try? JSONEncoder().encode(folders) else { return false }
        defaults.set(data, forKey:"courses-shelf-v1")
        defaults.set(folderData, forKey:"course-folders-v1")
        courses = next
        terms = folders
        NotificationCenter.default.post(name:Self.catalogChanged, object:self)
        return true
    }
    func saveTerms(){
        if let data = try? JSONEncoder().encode(terms) {
            defaults.set(data,forKey:"course-folders-v1")
            NotificationCenter.default.post(name:Self.catalogChanged, object:self)
        }
    }
    func nameProblem(_ name: String, for id: Int) -> String? {
        let title = name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard let course = courses.first(where: { $0.id == id }) else { return "この科目はもう本棚にありません。" }
        guard !title.isEmpty else { return "科目名を入力してください。" }
        guard title.rangeOfCharacter(from:.controlCharacters.union(.newlines)) == nil else { return "科目名は1行で入力してください。" }
        if title != course.title && courses.contains(where: {
            $0.id != id && terms.membership[$0.id] == terms.membership[id] &&
            $0.title.localizedCaseInsensitiveCompare(title) == .orderedSame
        }) { return "このフォルダに同じ名前の科目があります。" }
        return nil
    }
    func renameCourse(_ id: Int, to name: String) -> Bool {
        guard nameProblem(name, for:id) == nil,
              let i = courses.firstIndex(where: { $0.id == id }) else { return false }
        var next = courses
        next[i].title = name.trimmingCharacters(in:.whitespacesAndNewlines)
        return persistCatalog(next, folders:terms)
    }
    // Index only. Download paths, pending jobs and ZEN Study are deliberately untouched.
    func removeCourse(_ id: Int) {
        guard courses.contains(where: { $0.id == id }) else { return }
        let index = visibleCourses.firstIndex { $0.id == id } ?? 0
        var folders = terms
        folders.assign(id, nil)
        guard persistCatalog(courses.filter { $0.id != id }, folders:folders) else {
            catalogError = true
            return
        }
        if activeID == id { selectAfterRemoval(at:index) }
    }
    private func selectAfterRemoval(at index: Int) {
        let remaining = visibleCourses
        activeID = remaining.isEmpty ? nil : remaining[min(index, remaining.count - 1)].id
        chapterID = nil
        hovered = nil
        tab = .transcript
        marked.removeAll()
        message = ""
        progress = ""
        archiveNotice = ""
        archiveSheet = false
        refreshFiles()
    }
    func createFolder(){
        guard let y=Int(termYear.trimmingCharacters(in:.whitespaces)),let key=terms.create(y,termQuarter) else{return}
        saveTerms();termSheet=false;setFolder(key)
    }
    func move(_ id:Int,to term:String?){
        guard courses.contains(where:{$0.id==id}) else{return}
        terms.assign(id,term);saveTerms()
        if !terms.includes(id,in:folderView) && activeID == id {
            setFolder(term ?? "none"); choose(id)
        }
    }
    func openAdd(){
        message="";addTerm = folderView=="all" ? "none" : folderView;adding=true
    }
    func exportStudy() {
        guard let c=current,let ch=selected,let i=ordinal,let dir=checkedFolder(i),!isActive else {return}
        let panel=NSSavePanel()
        panel.title="AI学習用の資料を書き出す"
        panel.allowedContentTypes=[.zip]
        panel.nameFieldStringValue=(c.title+"-"+ch.display(i)+".zip").replacingOccurrences(of:"/",with:"-")
        panel.directoryURL=FileManager.default.urls(for:.downloadsDirectory,in:.userDomainMask).first
        panel.message="文字起こし・OCR・PDFをまとめます。AIへの送信は行いません。"
        guard panel.runModal() == .OK,let destination=panel.url else {return}
        let title=c.title+" "+ch.display(i)+" "+ch.heading
        Task {
            do { try await Task.detached { try StudyExport.make(from:dir,chapterID:ch.id,title:title,destination:destination) }.value
                message="AI学習用ZIPを保存しました。"
            } catch {message=error.localizedDescription}
        }
    }
    func openLogin() {
        let url=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents/Zenbukko/初回ログイン.command")
        if FileManager.default.fileExists(atPath:url.path){ NSWorkspace.shared.open(url) }
        else { message="先にMac版のセットアップを実行してください。" }
    }
    func ensureService() async -> Bool {
        if (try? await LocalAPI.data("/healthz")) != nil { connected = true; return true }
        connected = false
        if worker?.isRunning != true {
            let p = Process()
            p.executableURL = URL(fileURLWithPath:"/bin/zsh")
            p.arguments = [FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents/Zenbukko/Zenbukkoを開く.command").path,"--no-open"]
            p.standardInput = FileHandle.nullDevice; p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
            do {try p.run(); worker = p} catch {return false}
        }
        for _ in 0..<25 {
            try? await Task.sleep(for:.milliseconds(300))
            if (try? await LocalAPI.data("/healthz")) != nil { connected = true; return true }
        }
        return false
    }
    func bootstrap() async {
        guard !started else {return}; started = true
        if !(await ensureService()) {message = "Zenbukkoに接続できません。"}
        while !Task.isCancelled {
            await poll()
            try? await Task.sleep(for:.seconds(3))
        }
    }
    func storeCourse(_ incoming: Course, name: String, term: String?) -> Bool {
        var course = incoming
        var next = courses, folders = terms
        let index = next.firstIndex { $0.id == course.id }
        let label = name.trimmingCharacters(in:.whitespacesAndNewlines)
        if !label.isEmpty { course.title = label }
        else if let index { course.title = next[index].title }
        else if course.title == "オンデマンド" || course.title.isEmpty { course.title = "科目 \(course.id)" }
        if let index { next[index] = course } else { next.append(course) }
        if let term, index == nil || term != "none" { folders.assign(course.id, term == "none" ? nil : term) }
        return persistCatalog(next, folders:folders)
    }
    func addFromForm() async {
        guard !loading else {return}
        guard let ref = CourseRef.parse(urlInput) else {message = "ZEN Studyの科目ページ、または授業ページのURLを貼ってください。"; return}
        await add(ref,name:nameInput,selectFirst:true,term:addTerm)
    }
    func add(_ ref:CourseRef,name:String,selectFirst:Bool,term:String? = nil) async {
        guard !loading else { return }
        loading = true; message = ""; defer { loading = false }
        guard await ensureService() else {message = "Zenbukkoに接続できません。"; return}
        do {
            let course = try await LocalAPI.get("/api/courses/\(ref.id)",as:Course.self)
            guard course.id == ref.id, !course.chapters.isEmpty else {message = "授業回が見つかりませんでした。"; return}
            guard storeCourse(course, name:name, term:term) else { message = "科目を保存できませんでした。"; return }
            if !terms.includes(course.id,in:folderView) {setFolder(terms.membership[course.id] ?? "none")}
            activeID = course.id
            chapterID = course.chapters.first(where:{$0.id == ref.chapterId})?.id ?? (selectFirst ? course.chapters.first?.id : nil)
            adding = false; urlInput = ""; nameInput = ""
            refreshFiles()
        } catch { message = "授業回を取得できませんでした。URLと、Zenbukkoのログイン状態を確認してください。" }
    }
    func choose(_ id:Int) { activeID = id; chapterID = nil; refreshFiles() }
    func chooseChapter(_ id:Int) { chapterID = id; tab = .transcript; message = ""; refreshFiles() }
    func folder(_ index:Int) -> URL? {
        guard let current else {return nil}
        return base.appendingPathComponent("course-\(current.id)",isDirectory:true).appendingPathComponent(String(format:"%02d",index),isDirectory:true)
    }
    func checkedFolder(_ index:Int) -> URL? {
        guard let folder = folder(index), folder.resolvingSymlinksInPath().path == folder.path,
              (try? folder.resourceValues(forKeys:[.isDirectoryKey]).isDirectory) == true else {return nil}
        return folder
    }
    func refreshFiles() {
        let fm = FileManager.default
        let chapters = current?.chapters ?? []
        var p = Set<Int>()
        for (i,c) in chapters.enumerated() {
            guard let d=checkedFolder(i+1), let entries = try? fm.contentsOfDirectory(atPath:d.path), !entries.isEmpty else {continue}
            p.insert(c.id)
        }
        if present != p { present = p }
        guard let ordinal, let dir = checkedFolder(ordinal) else {
            if !files.isEmpty {files = []}; if !readable.isEmpty {readable = ""}; return
        }
        let keys:Set<URLResourceKey> = [.isRegularFileKey,.isSymbolicLinkKey,.isDirectoryKey]
        let iter = fm.enumerator(at:dir,includingPropertiesForKeys:Array(keys),options:[.skipsHiddenFiles,.skipsPackageDescendants])
        var found:[URL] = []
        while let file = iter?.nextObject() as? URL, found.count < 900 {
            let res = try? file.resourceValues(forKeys:keys)
            if res?.isSymbolicLink == true {iter?.skipDescendants(); continue}
            if res?.isRegularFile == true,
               ["pdf","md","txt","json","mp4","m4a","ts","wav","srt","vtt"].contains(file.pathExtension.lowercased()) {found.append(file)}
        }
        let next = found.sorted{$0.path.localizedStandardCompare($1.path) == .orderedAscending}
        if files != next {files = next}
        readSelected()
    }
    func readSelected() {
        let ending = tab == .transcript ? "_transcription.md" : "_ocr.md"
        let expected = selected.map {"chapter-\($0.id)\(ending)"}
        guard tab != .files, let f=files.first(where:{$0.lastPathComponent == expected && $0.deletingLastPathComponent().resolvingSymlinksInPath().path == folder(ordinal ?? 0)?.path}),
              ((try? f.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 4_000_000) < 2_000_000,
              let s = try? String(contentsOf:f,encoding:.utf8) else { if !readable.isEmpty {readable = ""}; return }
        let next = Self.pretty(s,transcript:tab == .transcript)
        if readable != next {readable = next}
    }
    nonisolated static func pretty(_ s:String,transcript:Bool)->String {
        s.split(separator:"\n",omittingEmptySubsequences:false).map {
            let line = String($0)
            if transcript, let r = line.range(of:#"^## ([0-9]+)\s+"#,options:.regularExpression) {
                let n = Int(String(line[r]).filter(\.isNumber)) ?? 0
                return n > 0 ? "パート \(n)  ｜  " + line[r.upperBound...] : line
            }
            return line.replacingOccurrences(of:#"^#{1,6}\s+"#,with:"",options:.regularExpression)
        }.joined(separator:"\n")
    }
    func related(_ job:Job)->Bool {
        guard job.request?.courseId == activeID, let selected, let ordinal else {return false}
        return job.request?.chapters?.contains(selected.id) == true || job.request?.chapterRange == String(ordinal)
    }
    var isActive:Bool {
        guard let selected,let current else {return false}
        return isPending(selected.id,course:current)
    }
    var selectedJob:Job? {jobs.first{related($0) && ["queued","running"].contains($0.status)}}
    func poll() async {
        if let r = try? await LocalAPI.get("/api/jobs",as:Jobs.self) {
            if !connected {connected = true}
            jobs = r.jobs
            if let j = r.jobs.first(where:{$0.status == "running"}),
               let d = try? await LocalAPI.get("/api/jobs/\(j.id)",as:JobDetail.self) {
                let m=JobMeter.read(d.log)
                if meterByID[j.id] != m {meterByID = [j.id:m]}
            } else if !meterByID.isEmpty {meterByID = [:]}
            if let j=selectedJob {progress = meterByID[j.id]?.phase ?? (j.status == "queued" ? "順番を待っています" : "処理しています")}
            else if jobs.first(where:{related($0)})?.status == "failed" {progress = "保存できなかった項目があります"}
            else {progress = ""}
        } else if connected { connected = false }
        refreshFiles()
    }
    func beginArchive(_ ids:Set<Int>, multiple:Bool) {
        marked = ids; archiveMultiple = multiple; archiveNotice = ""; showAdvanced = false; archiveSheet = true
    }
    var pendingCount:Int { jobs.filter{["queued","running"].contains($0.status)}.count }
    func isPending(_ id:Int, course:Course) -> Bool {
        let n = course.chapters.firstIndex{$0.id == id}.map{$0+1}
        return jobs.contains { j in
            guard ["queued","running"].contains(j.status) else {return false}
            if j.kind == "download-all" {return true}
            guard j.request?.courseId == course.id else {return false}
            let picked = j.request?.chapters ?? []
            let range = j.request?.chapterRange ?? ""
            if picked.isEmpty && range.isEmpty {return true}
            return picked.contains(id) || n.map{Self.inRange($0,range)} == true
        }
    }
    nonisolated static func inRange(_ n:Int,_ range:String) -> Bool {
        range.split(separator:",").contains{ t in
            let ends=t.split(separator:"-").compactMap{Int($0.trimmingCharacters(in:.whitespaces))}
            if ends.count == 1 {return n == ends[0]}
            return ends.count == 2 && ends[0] <= n && n <= ends[1]
        }
    }
    func jobLabel(_ j:Job) -> String {
        if j.kind == "ocr-materials" {return "保存済み資料の文字認識"}
        guard let course=courses.first(where:{$0.id == j.request?.courseId}) else {return j.kind == "download-all" ? "全科目の保存" : "授業の保存"}
        let labels=course.chapters.enumerated().filter { i,c in (j.request?.chapters ?? []).contains(c.id) || Self.inRange(i+1,j.request?.chapterRange ?? "") }.map{$0.element.display($0.offset+1)}
        return course.title + (labels.isEmpty ? "" : "  /  " + (labels.count > 3 ? "\(labels.count)件" : labels.joined(separator:"・")))
    }
    var choicesCount:Int {marked.count}
    func archiveSelection() async {
        guard !saving, let current, !marked.isEmpty else {return}
        let ids = current.chapters.map(\.id).filter{marked.contains($0) && !isPending($0,course:current)}
        guard !ids.isEmpty else {archiveNotice = "選んだ回はすでに処理中です。";return}
        let body:[String:Any] = ["kind":"download","learningUrl":"https://www.nnn.ed.nico/courses/\(current.id)","chapters":ids,"firstLectureOnly":false,"media":keepVideo || withTranscript,"transcribe":withTranscript,"transcribeFormat":transcriptFormat,"materials":withMaterials || withOCR,"ocrMaterials":withOCR,"confirmationTests":withTests,"deleteMediaAfterTranscribe":!keepVideo,"maxConcurrency":concurrent]
        if await createJob(body) {
            archiveSheet = false
            if archiveMultiple {jobsSheet = true}
        }
    }
    func reOCR() async {
        guard !saving, !isActive, let course=current, let i=ordinal,
              checkedFolder(i) != nil, files.contains(where:{$0.pathExtension.lowercased() == "pdf"}) else {return}
        let body:[String:Any] = ["kind":"ocr-materials","inputDir":"course-\(course.id)/\(String(format:"%02d",i))","ocrForce":true]
        if await createJob(body) {jobsSheet = true}
    }
    func createJob(_ body:[String:Any]) async -> Bool {
        saving = true; message = ""; archiveNotice = ""; defer {saving = false}
        guard await ensureService() else {archiveNotice = "Zenbukkoに接続できません。";message = archiveNotice;return false}
        do {
            let request = try await LocalAPI.data("/api/jobs",body:body)
            jobs.insert(try JSONDecoder().decode(JobReply.self,from:request).job,at:0)
            progress = "保存を開始しました";return true
        } catch {archiveNotice = "処理を始められませんでした。ログインと接続を確認してください。";message = archiveNotice;return false}
    }
}

let paper = Color(red:0.949,green:0.938,blue:0.910)
let ink = Color(red:0.09,green:0.105,blue:0.099)
let muted = Color(red:0.33,green:0.34,blue:0.31)
let shelfColors:[Color] = [Color(red:0.98,green:0.63,blue:0.22),Color(red:0.21,green:0.64,blue:0.91),Color(red:0.57,green:0.73,blue:0.49)]
let covers:[Color] = [Color(red:0.96,green:0.76,blue:0.34),Color(red:0.86,green:0.40,blue:0.26),Color(red:0.62,green:0.76,blue:0.85),Color(red:0.77,green:0.78,blue:0.53),Color(red:0.88,green:0.72,blue:0.75)]
struct Main: View {
    @StateObject var shelf = Shelf()
    @Environment(\.accessibilityReduceMotion) var reduced
    @Namespace var coverMotion
    var rhythm:Animation? { reduced ? nil : .spring(response:0.43,dampingFraction:0.89) }
    var layout: some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:14) {
                Text("〈 〉").font(.system(size:23,weight:.semibold,design:.serif)).padding(.bottom,12)
                ScrollView {
                    VStack(alignment:.leading,spacing:6){
                        HStack {
                            Text("フォルダ").font(.caption.weight(.semibold)).foregroundStyle(muted)
                            Spacer()
                            Button { shelf.termSheet=true } label:{Image(systemName:"folder.badge.plus")}
                                .buttonStyle(.plain).accessibilityLabel("学期フォルダを追加").help("学期フォルダを追加")
                        }.padding(.bottom,4)
                        folderRow("all","すべての科目",icon:"books.vertical",count:shelf.courses.count)
                        ForEach(shelf.terms.numbers,id:\.self){term in
                            folderRow(term,TermFolders.title(term),icon:"folder",count:shelf.courses.filter{shelf.terms.membership[$0.id] == term}.count)
                        }
                        folderRow("none","未分類",icon:"tray",count:shelf.courses.filter{shelf.terms.membership[$0.id] == nil}.count)
                        Divider().padding(.vertical,8)
                        Text("科目").font(.caption.weight(.semibold)).foregroundStyle(muted)
                        ForEach(shelf.visibleCourses) { c in
                            Button {withAnimation(rhythm){shelf.choose(c.id)}} label:{courseRow(c)}
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(shelf.activeID == c.id ? .isSelected : [])
                                .contextMenu { courseActions(c) }
                        }
                        Button {shelf.openAdd()} label:{Label("科目を追加",systemImage:"plus").font(.system(size:13,weight:.medium))}
                            .buttonStyle(.plain).padding(.top,7).padding(.leading,7)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.scrollIndicators(.never)
                Spacer()
                Button {shelf.jobsSheet = true} label:{Label(shelf.pendingCount > 0 ? "保存状況 \(shelf.pendingCount)" : "保存状況",systemImage:"tray.full")}.buttonStyle(.plain)
                Button {shelf.settings = true} label:{Label("設定",systemImage:"gearshape")}.buttonStyle(.plain)
                HStack(spacing:7) { Circle().fill(shelf.connected ? Color(red:0.35,green:0.59,blue:0.36):Color.orange).frame(width:7,height:7)
                    Text(shelf.connected ? "このMacに保存" : "接続を確認中").font(.caption).foregroundStyle(muted) }
            }.padding(17).frame(width:184).frame(maxHeight:.infinity,alignment:.topLeading).background(ink.opacity(0.031))
            Rectangle().fill(ink.opacity(0.10)).frame(width:1)
            if let chapter = shelf.selected { reader(chapter) }
            else { catalog }
        }
        .background(paper).foregroundStyle(ink).preferredColorScheme(.light)
        .task {await shelf.bootstrap()}
    }
    var body: some View {
        layout
        .onReceive(NotificationCenter.default.publisher(for:Shelf.catalogChanged)) { note in
            if let source = note.object as? Shelf, source !== shelf { shelf.reloadCatalog() }
        }
        .sheet(item:$shelf.renaming) { course in RenameCourseSheet(shelf:shelf, course:course) }
        .alert("本棚から科目を削除しますか？",
               isPresented:Binding(get:{shelf.removing != nil}, set:{if !$0 {shelf.removing = nil}}),
               presenting:shelf.removing) { course in
            Button("キャンセル", role:.cancel) {}
            Button("本棚から削除", role:.destructive) {
                withAnimation(rhythm) { shelf.removeCourse(course.id) }
            }
        } message: { course in
            Text("「\(course.title)」を一覧から取り除きます。保存済みの教材とZEN Studyの履修には影響しません。同じURLで再登録できます。")
        }
        .alert("変更を保存できませんでした。", isPresented:$shelf.catalogError) { Button("OK") {} }
        .sheet(isPresented:$shelf.adding){addSheet}
        .sheet(isPresented:$shelf.termSheet){termPanel}
        .sheet(isPresented:$shelf.settings){settingsSheet}
        .sheet(isPresented:$shelf.archiveSheet){archivePanel}
        .sheet(isPresented:$shelf.jobsSheet){jobHistory}
        .frame(minWidth:750,minHeight:540)
    }
    func folderRow(_ id:String,_ title:String,icon:String,count:Int)->some View {
        Button {withAnimation(rhythm){shelf.setFolder(id)}} label:{
            HStack(spacing:7){
                Image(systemName:icon).font(.system(size:12)).frame(width:15)
                Text(title).lineLimit(1)
                Spacer(minLength:0)
                Text(String(count)).font(.caption2.monospacedDigit()).foregroundStyle(muted)
            }.font(.system(size:12,weight:.medium)).padding(.horizontal,6).padding(.vertical,7)
                .background(shelf.folderView == id ? ink.opacity(0.09) : .clear,in:RoundedRectangle(cornerRadius:6))
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityValue("\(count)科目")
         .accessibilityAddTraits(shelf.folderView == id ? .isSelected : [])
    }
    func courseRow(_ c:Course)->some View {
        HStack(spacing:7) {
            Image(systemName:"book.closed").font(.system(size:12))
            Text(c.title).lineLimit(1).help(c.title)
            Spacer(minLength:0)
        }.font(.system(size:13,weight:.medium)).padding(7)
            .background(shelf.activeID == c.id ? ink.opacity(0.085) : .clear,in:RoundedRectangle(cornerRadius:7))
    }
    @ViewBuilder func courseActions(_ c:Course) -> some View {
        Button {
            shelf.renameDraft = c.title
            shelf.renameFailed = false
            shelf.renaming = c
        } label: { Label("科目名を変更…", systemImage:"pencil") }
        Menu { moveActions(c) } label: { Label("フォルダに移動", systemImage:"folder") }
        Divider()
        Button(role:.destructive) { shelf.removing = c } label: { Label("本棚から削除…", systemImage:"trash") }
            .disabled(shelf.loading || shelf.saving)
    }
    func courseMenu(_ c:Course) -> some View {
        Menu { courseActions(c) } label: {
            Image(systemName:"ellipsis.circle").font(.system(size:16)).frame(width:24,height:24)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .accessibilityLabel("「\(c.title)」の操作").help("科目名を変更・フォルダに移動・本棚から削除")
    }
    @ViewBuilder func moveActions(_ c:Course)->some View {
        ForEach(shelf.terms.numbers,id:\.self){term in
            Button(TermFolders.title(term)){withAnimation(rhythm){shelf.move(c.id,to:term)}}.disabled(shelf.terms.membership[c.id]==term)
        }
        Button("未分類"){withAnimation(rhythm){shelf.move(c.id,to:nil)}}.disabled(shelf.terms.membership[c.id]==nil)
    }
    var termPanel:some View {
        VStack(alignment:.leading,spacing:13){
            Text("学期フォルダを追加").font(.title2.weight(.semibold))
            HStack{
                TextField("年度",text:$shelf.termYear).textFieldStyle(.roundedBorder).frame(width:110)
                Picker("クオーター",selection:$shelf.termQuarter){ForEach(1...4,id:\.self){q in Text("\(q)Q").tag(q)}}
            }
            Text("保存済みの教材は、今の場所に残ります。").font(.caption).foregroundStyle(muted)
            HStack{Spacer();Button("キャンセル"){shelf.termSheet=false}.keyboardShortcut(.cancelAction)
                Button("作成"){shelf.createFolder()}.keyboardShortcut(.defaultAction)
                    .disabled(Int(shelf.termYear.trimmingCharacters(in:.whitespaces)).flatMap{TermFolders.key($0,shelf.termQuarter)} == nil)}
        }.padding(24).frame(width:345)
    }
    var catalog: some View {
        GeometryReader { g in
        ScrollView {
            VStack(alignment:.leading,spacing:26){
                HStack(alignment:.bottom) {
                    VStack(alignment:.leading,spacing:4) {
                        Text("授業の本棚").font(.system(size:13,weight:.medium))
                        Text("LECTURES").font(.system(size:63,weight:.regular,design:.serif)).tracking(-3).accessibilityHidden(true)
                    }
                    Spacer()
                    if shelf.courses.isEmpty { Button("ZEN Studyにログイン"){shelf.openLogin()} }
                    Button {shelf.openAdd()} label:{Label("科目を追加",systemImage:"plus").padding(.horizontal,18).padding(.vertical,11)}
                        .buttonStyle(.plain).foregroundStyle(.white).background(ink,in:Capsule())
                }
                Divider()
                if let c=shelf.current {
                    HStack {
                        VStack(alignment:.leading,spacing:4){
                            Text(c.title).font(.system(size:24,weight:.semibold)).lineLimit(2).help(c.title)
                            Text(shelf.terms.membership[c.id].map(TermFolders.title) ?? "未分類").font(.caption).foregroundStyle(muted)
                        }
                        Spacer()
                        courseMenu(c)
                        Text("\(c.chapters.filter{$0.display(1) != "付録"}.count) 回  /  保存済み \(shelf.present.count)").font(.caption.monospacedDigit()).foregroundStyle(muted)
                        Button {shelf.beginArchive([],multiple:true)} label:{Label("まとめて保存",systemImage:"tray.and.arrow.down")}.disabled(c.chapters.isEmpty)
                    }
                    let columns = max(3,min(8,Int((g.size.width-102)/112)))
                    let width = min(124,max(86,floor((g.size.width-124-Double((columns-1)*12))/Double(columns))))
                    catalogRows(c,columns:columns,width:width)
                } else {
                    VStack(alignment:.leading,spacing:14){
                        Text(shelf.folderTitle).font(.system(size:24,weight:.semibold))
                        if shelf.visibleCourses.isEmpty {
                            Text("このフォルダにはまだ科目がありません。").foregroundStyle(muted)
                            Text("科目を追加するか、科目の「…」から「フォルダに移動」を選べます。").font(.caption).foregroundStyle(muted)
                        } else {
                            ForEach(shelf.visibleCourses){ c in
                                Button {withAnimation(rhythm){shelf.choose(c.id)}} label:{
                                    HStack{Image(systemName:"book.closed"); Text(c.title).font(.headline);Spacer();Image(systemName:"chevron.right")}
                                        .padding(13).background(.white.opacity(0.42),in:RoundedRectangle(cornerRadius:8))
                                }.buttonStyle(.plain).contextMenu { courseActions(c) }
                            }
                        }
                        if !shelf.message.isEmpty {Text(shelf.message).foregroundStyle(muted)}
                    }
                }
            }.padding(.horizontal,39).padding(.vertical,29)
        }
        }
    }
    func catalogRows(_ c:Course,columns:Int,width:Double)->some View {
        let all = Array(c.chapters.enumerated())
        return VStack(alignment:.leading,spacing:24) {
            ForEach(Array(stride(from:0,to:all.count,by:columns)).enumerated().map{(r:$0.offset,start:$0.element)},id:\.start) {row in
                ZStack(alignment:.bottom) {
                    HStack(alignment:.bottom,spacing:12) {
                        ForEach(Array(all[row.start..<min(row.start+columns,all.count)]),id:\.element.id) { entry in
                            coverButton(entry.element,entry.offset,width:width)
                        }
                        Spacer(minLength:0)
                    }.padding(.horizontal,23).padding(.bottom,14)
                    RoundedRectangle(cornerRadius:9)
                        .fill(shelfColors[row.r % shelfColors.count].opacity(0.41))
                        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(shelfColors[row.r % shelfColors.count].opacity(0.58)))
                        .overlay(alignment:.top){Capsule().fill(.white.opacity(0.45)).frame(height:1).padding(.horizontal,5).padding(.top,2)}
                        .shadow(color:shelfColors[row.r % shelfColors.count].opacity(0.18),radius:7,x:0,y:5)
                        .overlay(alignment:.leading){stud.padding(.leading,7)}
                        .overlay(alignment:.trailing){stud.padding(.trailing,7)}
                        .frame(height:43).allowsHitTesting(false).accessibilityHidden(true)
                }.frame(height:163,alignment:.bottom)
            }
        }
    }
    func coverButton(_ c:Chapter,_ i:Int,width:Double)->some View {
        let label = c.display(i+1)+"、"+c.heading
        return Button {withAnimation(rhythm){shelf.chooseChapter(c.id)}} label:{cover(c,i,width:width)}
            .buttonStyle(ShelfPress(reduced:reduced))
            .accessibilityLabel(label)
            .onHover { on in
                if on {shelf.hovered=c.id}
                else if shelf.hovered == c.id {shelf.hovered=nil}
            }
    }
    var stud:some View {Circle().fill(.linearGradient(colors:[.white.opacity(0.91),.gray.opacity(0.72),.white],startPoint:.topLeading,endPoint:.bottomTrailing)).frame(width:6,height:6)}
    func cover(_ c:Chapter,_ i:Int,width:Double)->some View {
        let n=c.coverNumber(i+1)
        return VStack(alignment:.leading,spacing:6) {
            HStack{Text(c.display(i+1)).font(.system(size:11,weight:.semibold)).matchedGeometryEffect(id:"label-\(c.id)",in:coverMotion); Spacer(minLength:0)
                if shelf.present.contains(c.id){Image(systemName:"checkmark.circle.fill").font(.system(size:10)).accessibilityHidden(true)}}
            Text(c.heading).font(.system(size:13,weight:.semibold)).lineLimit(3).fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
            Text(n).font(.system(size:42,weight:.regular,design:.serif)).tracking(-2).opacity(0.67).accessibilityHidden(true)
        }.padding(9).frame(width:width,height:135,alignment:.topLeading)
            .background(alignment:.leading){Rectangle().fill(covers[i % covers.count].opacity(0.23)).frame(width:5)}
            .background(covers[i % covers.count])
            .overlay(Rectangle().strokeBorder(.black.opacity(0.12),lineWidth:1))
            .shadow(color:.black.opacity(shelf.hovered == c.id ? 0.21 : 0.12),radius:shelf.hovered == c.id ? 9 : 3,x:2,y:shelf.hovered == c.id ? 6 : 2)
            .offset(y:!reduced && shelf.hovered == c.id ? -5 : 0)
            .animation(rhythm,value:shelf.hovered == c.id)
    }
    func reader(_ c:Chapter)->some View {
        VStack(alignment:.leading,spacing:15) {
            HStack{
                Button {withAnimation(rhythm){shelf.chapterID = nil; shelf.refreshFiles()}} label:{Label("本棚",systemImage:"chevron.left")}.buttonStyle(.plain).keyboardShortcut(.escape,modifiers:[])
                Spacer()
                if let i=shelf.ordinal,let dir=shelf.checkedFolder(i) {
                    Button {shelf.exportStudy()} label:{Label("AI用に書き出す",systemImage:"square.and.arrow.up")}.disabled(shelf.isActive)
                    Button {NSWorkspace.shared.activateFileViewerSelecting([dir])} label:{Label("Finderで開く",systemImage:"folder")}
                }
            }
            Divider()
            HStack(spacing:8){
                Text(shelf.current?.title ?? "").lineLimit(1).help(shelf.current?.title ?? "")
                Text("/")
                Text(c.display(shelf.ordinal ?? 1)).fixedSize().matchedGeometryEffect(id:"label-\(c.id)",in:coverMotion)
                if let course = shelf.current { courseMenu(course) }
            }.font(.system(size:13,weight:.semibold)).foregroundStyle(muted)
            Text(c.heading).font(.system(size:40,weight:.regular,design:.serif)).fixedSize(horizontal:false,vertical:true)
            HStack(spacing:9){
                ForEach(ReadingTab.allCases,id:\.self){t in
                    Button {shelf.tab=t; shelf.readSelected()} label:{Text(t.rawValue).font(.system(size:13,weight:.medium)).padding(.vertical,7).padding(.horizontal,12)}
                        .buttonStyle(.plain).background(shelf.tab == t ? ink.opacity(0.1) : .clear,in:Capsule()).accessibilityAddTraits(shelf.tab == t ? .isSelected : [])
                }
                Spacer()
                if !shelf.isActive {
                    if shelf.tab == .files && shelf.files.contains(where:{$0.pathExtension.lowercased() == "pdf"}) {
                        Button("文字認識をやり直す"){Task{await shelf.reOCR()}}.disabled(shelf.saving)
                    }
                    Button {shelf.beginArchive([c.id],multiple:false)} label:{Label(c.display(shelf.ordinal ?? 1)+(shelf.present.contains(c.id) ? "の保存設定" : "を保存"),systemImage:"square.and.arrow.down").padding(.horizontal,10).padding(.vertical,8)}
                        .buttonStyle(.plain).foregroundStyle(.white).background(ink,in:Capsule()).disabled(shelf.saving)
                }
            }
            if shelf.isActive {
                VStack(alignment:.leading,spacing:6) {
                    Text(c.display(shelf.ordinal ?? 1)+"  ·  "+(shelf.progress.isEmpty ? "処理しています" : shelf.progress)).font(.caption)
                    if let j=shelf.selectedJob { meterView(j) }
                }
            }
            else if !shelf.progress.isEmpty {Text(shelf.progress).font(.caption)}
            if !shelf.message.isEmpty {Text(shelf.message).font(.caption).foregroundStyle(muted)}
            Divider()
            ScrollView {
                if shelf.tab == .files {
                    VStack(alignment:.leading,spacing:9) {
                        if shelf.files.isEmpty { Text("ファイルはまだありません。").foregroundStyle(muted) }
                        ForEach(shelf.files,id:\.path){f in
                            Button { NSWorkspace.shared.open(f) } label:{HStack{Image(systemName:f.pathExtension == "pdf" ? "doc.richtext" : "doc");Text(fileLabel(f)).lineLimit(1);Spacer();Image(systemName:"arrow.up.right").font(.caption)}}
                                .buttonStyle(.plain).padding(10).background(.white.opacity(0.45),in:RoundedRectangle(cornerRadius:6))
                        }
                    }.frame(maxWidth:680,alignment:.leading).padding(3)
                } else {
                    Text(shelf.readable.isEmpty ? (shelf.isActive ? "処理が終わるとここに表示されます。" : "まだ保存されていません。") : shelf.readable)
                        .font(.system(size:16)).lineSpacing(8).textSelection(.enabled).frame(maxWidth:630,alignment:.leading).padding(3)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.padding(.horizontal,39).padding(.vertical,27)
    }
    func fileLabel(_ f:URL)->String {
        let n=f.lastPathComponent
        if n.hasPrefix("chapter-") && n.hasSuffix("_transcription.md"){return "この回の文字起こし"}
        if n.hasPrefix("chapter-") && n.hasSuffix("_ocr.md"){return "この回の資料の文字"}
        if n.hasSuffix("_confirmation_tests.json"){return "確認テストの保存結果"}
        if n.hasSuffix("_report_assignments.md"){return "確認レポートの設問"}
        return n
    }
    var addSheet:some View {
        VStack(alignment:.leading,spacing:13){
            Text("科目を追加").font(.title2.weight(.semibold))
            Text("ZEN Studyの科目ページや授業ページのURLを貼ってください。")
            TextField("科目または授業のURL",text:$shelf.urlInput).textFieldStyle(.roundedBorder)
            TextField("科目名（任意）",text:$shelf.nameInput).textFieldStyle(.roundedBorder)
            Picker("追加先フォルダ",selection:$shelf.addTerm) {
                Text("未分類").tag("none")
                ForEach(shelf.terms.numbers,id:\.self){ term in Text(TermFolders.title(term)).tag(term) }
            }
            if !shelf.message.isEmpty {Text(shelf.message).font(.caption)}
            HStack{
                if shelf.loading {ProgressView().controlSize(.small)}
                Spacer()
                Button("キャンセル"){shelf.adding = false}.keyboardShortcut(.cancelAction)
                Button("追加"){Task {await shelf.addFromForm()}}.keyboardShortcut(.defaultAction).disabled(shelf.loading)
            }
        }.padding(24).frame(width:490)
    }
    var archivePanel: some View {
        VStack(alignment:.leading,spacing:13) {
            Text(shelf.archiveMultiple ? "まとめて保存" : "保存する内容").font(.title2.weight(.semibold))
            if let course=shelf.current {
                if shelf.archiveMultiple {
                    HStack {
                        Text(course.title).font(.headline)
                        Spacer()
                        Button("未保存を選択"){shelf.marked=Set(course.chapters.filter{!shelf.present.contains($0.id) && !shelf.isPending($0.id,course:course)}.map(\.id))}
                        Button("全て選択"){shelf.marked=Set(course.chapters.filter{!shelf.isPending($0.id,course:course)}.map(\.id))}
                        Button("解除"){shelf.marked=[]}
                    }
                    ScrollView {
                        VStack(alignment:.leading,spacing:6){
                            ForEach(Array(course.chapters.enumerated()),id:\.element.id){ i,ch in
                                Toggle(isOn:Binding(get:{shelf.marked.contains(ch.id)},set:{flag in if flag{shelf.marked.insert(ch.id)}else{shelf.marked.remove(ch.id)}})) {
                                    HStack{Text(ch.display(i+1)).frame(width:52,alignment:.leading);Text(ch.heading).lineLimit(1);Spacer();if shelf.present.contains(ch.id){Text("保存済み").font(.caption)}}
                                }.disabled(shelf.isPending(ch.id,course:course))
                            }
                        }.padding(5)
                    }.frame(height:183)
                } else if let ch=shelf.selected {
                    Text(ch.display(shelf.ordinal ?? 1)+"  /  "+ch.heading).font(.headline)
                    if shelf.present.contains(ch.id){Text("既存のファイルがある回です。必要な場合だけ保存し直してください。").font(.caption)}
                }
            }
            Divider()
            HStack(alignment:.top,spacing:32){
                VStack(alignment:.leading,spacing:8){Toggle("動画を残す",isOn:$shelf.keepVideo);Toggle("文字起こし",isOn:$shelf.withTranscript);Toggle("確認テスト",isOn:$shelf.withTests)}
                VStack(alignment:.leading,spacing:8){Toggle("PDF資料",isOn:$shelf.withMaterials).disabled(shelf.withOCR);Toggle("PDFの文字認識",isOn:$shelf.withOCR)}
            }
            Button(shelf.showAdvanced ? "詳細を閉じる" : "詳細オプション"){withAnimation(rhythm){shelf.showAdvanced.toggle()}}.buttonStyle(.borderless)
            if shelf.showAdvanced{
                HStack{
                    Picker("文字起こし形式",selection:$shelf.transcriptFormat){Text("テキスト").tag("txt");Text("字幕 SRT").tag("srt");Text("字幕 VTT").tag("vtt")}.disabled(!shelf.withTranscript)
                    Stepper("同時取得 \(shelf.concurrent)",value:$shelf.concurrent,in:1...12)
                }
            }
            if !shelf.archiveNotice.isEmpty {Text(shelf.archiveNotice).font(.caption)}
            HStack {
                Text("このMacに保存").font(.caption).foregroundStyle(muted)
                Spacer(); Button("キャンセル"){shelf.archiveSheet = false}.keyboardShortcut(.cancelAction)
                Button("\(shelf.choicesCount)件の保存を開始"){Task { await shelf.archiveSelection() }}
                    .keyboardShortcut(.defaultAction).disabled(shelf.marked.isEmpty || shelf.saving)
            }
        }.padding(23).frame(width:520)
    }
    @ViewBuilder func meterView(_ j:Job)->some View {
        if let m=shelf.meterByID[j.id],let value=m.progress {
            ProgressView(value:value).tint(shelfColors[1]).animation(rhythm,value:value)
                .accessibilityLabel("現在の動画の取得率")
            HStack{
                Text("\(Int(value*100))%").monospacedDigit()
                Spacer()
                if let estimate=m.remaining {Text(estimate)} else {Text("残り時間を計算中")}
            }.font(.caption).foregroundStyle(muted)
        } else if j.status == "running" {
            ProgressView().progressViewStyle(.linear).accessibilityLabel("処理中・残り時間は未確定")
        }
    }
    var jobHistory: some View {
        VStack(alignment:.leading,spacing:13){
            HStack{Text("保存状況").font(.title2.weight(.semibold));Spacer();Button("閉じる"){shelf.jobsSheet = false}.keyboardShortcut(.defaultAction)}
            if shelf.jobs.isEmpty{Text("まだ保存処理はありません。").foregroundStyle(muted)}
            ScrollView{
                VStack(alignment:.leading,spacing:9){
                    ForEach(shelf.jobs,id:\.id){j in
                        VStack(alignment:.leading,spacing:7){
                            HStack{
                                Text(shelf.jobLabel(j)).lineLimit(2)
                                Spacer()
                                Text(["running":"処理中","queued":"待機中","succeeded":"処理終了","failed":"失敗"][j.status] ?? j.status).font(.caption).foregroundStyle(muted)
                            }
                            if j.status == "running" {
                                Text(shelf.meterByID[j.id]?.phase ?? "処理しています").font(.caption).foregroundStyle(muted)
                                meterView(j)
                            }
                        }.padding(10).background(.thinMaterial,in:RoundedRectangle(cornerRadius:8))
                    }
                }
            }.frame(minHeight:145,maxHeight:285)
        }.padding(23).frame(width:470)
    }
    var settingsSheet:some View {
        VStack(alignment:.leading,spacing:12){
            Text("保存の設定").font(.title2.weight(.semibold))
            Button("ZEN Studyにログイン"){shelf.openLogin()}
            Divider()
            Toggle("文字起こし",isOn:$shelf.withTranscript)
            Toggle("PDFの文字認識",isOn:$shelf.withOCR)
            Toggle("動画も残す",isOn:$shelf.keepVideo)
            Toggle("確認テストも保存する",isOn:$shelf.withTests)
            Text("設定は次に保存する回から適用されます。").font(.caption)
            HStack{Button("元のZenbukkoを開く"){Task {if await shelf.ensureService(){NSWorkspace.shared.open(URL(string:"http://127.0.0.1:8787/")!)}}};Spacer();Button("閉じる"){shelf.settings = false}.keyboardShortcut(.defaultAction)}
        }.padding(24).frame(width:385)
    }
}
enum StudyExport {
    static func eligible(_ url:URL, chapterID:Int) -> Bool {
        let n=url.lastPathComponent.lowercased(), ext=url.pathExtension.lowercased()
        if ext == "pdf" {return true}
        return ["md","txt","srt","vtt"].contains(ext) && n.hasPrefix("chapter-\(chapterID)_") && (n.contains("transcription") || n.contains("_ocr"))
    }
    static func make(from source:URL, chapterID:Int, title:String, destination:URL) throws {
        let fm=FileManager.default
        let dir=source.standardizedFileURL.resolvingSymlinksInPath()
        let stage=fm.temporaryDirectory.appendingPathComponent("shelf-export-"+UUID().uuidString,isDirectory:true)
        try fm.createDirectory(at:stage,withIntermediateDirectories:true)
        defer {try? fm.removeItem(at:stage)}
        let dataDir=stage.appendingPathComponent("materials",isDirectory:true)
        try fm.createDirectory(at:dataDir,withIntermediateDirectories:true)
        let keys:[URLResourceKey]=[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]
        let iter=fm.enumerator(at:dir,includingPropertiesForKeys:keys,options:[.skipsHiddenFiles,.skipsPackageDescendants])
        var total=0, count=0
        var text="# "+title+"\n\nこの資料は個人の復習用です。保存やAIへの提供が許可された教材のみ使用してください。\n\nAIへの依頼例：下の文字起こし・資料を根拠に、要点を整理し、用語の説明、理解度チェックの問題を作ってください。不明な内容は推測せず区別してください。\n"
        while let f=iter?.nextObject() as? URL {
            let v=try f.resourceValues(forKeys:Set(keys))
            if v.isSymbolicLink==true {iter?.skipDescendants();continue}
            guard v.isRegularFile==true, eligible(f,chapterID:chapterID) else {continue}
            let real=f.standardizedFileURL.resolvingSymlinksInPath()
            guard real.path.hasPrefix(dir.path+"/"),real.path==f.standardizedFileURL.path else {continue}
            let sz=v.fileSize ?? 0
            guard sz>=0,sz<=100_000_000,total+sz<=200_000_000,count<300 else {throw NSError(domain:"StudyExport",code:1,userInfo:[NSLocalizedDescriptionKey:"ファイルが大きすぎます。"])}
            total+=sz;count+=1
            let ext=real.pathExtension.lowercased()
            let kind=ext=="pdf" ? "pdf":(real.lastPathComponent.contains("_ocr") ? "ocr":"transcript")
            let to=dataDir.appendingPathComponent(String(format:"%@-%03d.%@",kind,count,ext))
            text+="\n- "+to.lastPathComponent+" : "+real.lastPathComponent
            try fm.createDirectory(at:to.deletingLastPathComponent(),withIntermediateDirectories:true)
            try fm.copyItem(at:real,to:to)
            if ["md","txt","srt","vtt"].contains(real.pathExtension.lowercased()),sz<=7_000_000,text.utf8.count+sz<=14_000_000,let t=try? String(contentsOf:real,encoding:.utf8) {
                text+="\n\n## "+real.lastPathComponent+"\n\n"+t
            }
        }
        guard count>0 else {throw NSError(domain:"StudyExport",code:2,userInfo:[NSLocalizedDescriptionKey:"書き出せる文字起こしやPDFがありません。"])}
        try text.write(to:stage.appendingPathComponent("study.md"),atomically:true,encoding:.utf8)
        let zip=stage.deletingLastPathComponent().appendingPathComponent("shelf-export-"+UUID().uuidString+".zip")
        defer {try? fm.removeItem(at:zip)}
        let p=Process();p.executableURL=URL(fileURLWithPath:"/usr/bin/zip");p.currentDirectoryURL=stage;p.arguments=["-q","-X","-r",zip.path,"study.md","materials"];p.standardError=FileHandle.nullDevice
        try p.run();p.waitUntilExit()
        guard p.terminationStatus==0 else {throw NSError(domain:"StudyExport",code:3,userInfo:[NSLocalizedDescriptionKey:"ZIPを作成できませんでした。"])}
        if fm.fileExists(atPath:destination.path) { _ = try fm.replaceItemAt(destination,withItemAt:zip) }
        else { try fm.moveItem(at:zip,to:destination) }
    }
}

struct RenameCourseSheet: View {
    @ObservedObject var shelf: Shelf
    let course: Course
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    var body: some View {
        let problem = shelf.nameProblem(shelf.renameDraft, for:course.id)
        VStack(alignment:.leading, spacing:13) {
            Text("科目名を変更").font(.title2.weight(.semibold))
            TextField("科目名", text:$shelf.renameDraft).textFieldStyle(.roundedBorder).focused($focused)
            if let problem { Text(problem).foregroundStyle(.red).font(.caption) }
            else if shelf.renameFailed { Text("変更を保存できませんでした。").foregroundStyle(.red).font(.caption) }
            else { Text("本棚の表示名だけを変更します。").font(.caption).foregroundStyle(muted) }
            HStack {
                Spacer()
                Button("キャンセル") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("変更") {
                    if shelf.renameCourse(course.id, to:shelf.renameDraft) { dismiss() }
                    else { shelf.renameFailed = true }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(problem != nil || shelf.renameDraft.trimmingCharacters(in:.whitespacesAndNewlines) == course.title)
            }
        }.padding(24).frame(width:420).onAppear { focused = true }
    }
}
struct ShelfPress:ButtonStyle {
    let reduced:Bool
    func makeBody(configuration:Configuration)->some View {
        configuration.label.scaleEffect(!reduced && configuration.isPressed ? 0.974 : 1)
            .animation(reduced ? nil : .easeOut(duration:0.15),value:configuration.isPressed)
    }
}
struct ShelfApp: App {
    var body:some Scene {
        WindowGroup("Zenbukko Shelf"){Main()}
            .defaultSize(width:1030,height:736)
    }
}

@MainActor func testCourseEditing() throws {
    // Use a private, disposable suite and synthetic files, never the user's library.
    let suite = "ShelfTests." + UUID().uuidString
    let defaults = UserDefaults(suiteName:suite)!
    let base = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(suite, isDirectory:true)
    try FileManager.default.createDirectory(at:base, withIntermediateDirectories:false)
    defer {
        defaults.removePersistentDomain(forName:suite)
        try? FileManager.default.removeItem(at:base)
    }
    let chapter = Chapter(id:1, title:"01. はじめに", order:nil)
    let a = Course(courseId:10, title:"テストA", chapters:[chapter])
    let b = Course(courseId:20, title:"テストB", chapters:[chapter])
    let c = Course(courseId:30, title:"テストC", chapters:[chapter])
    let shelf = Shelf(defaults:defaults, base:base)
    precondition(shelf.storeCourse(a, name:"", term:"2026-4"))
    precondition(shelf.storeCourse(b, name:"", term:"2026-4"))
    precondition(shelf.storeCourse(c, name:"", term:"none"))
    shelf.setFolder("2026-4")
    shelf.choose(a.id)
    let folder = shelf.folder(1)!
    try FileManager.default.createDirectory(at:folder, withIntermediateDirectories:true)
    let file = folder.appendingPathComponent("chapter-1_transcription.md")
    try Data("テスト本文".utf8).write(to:file)
    shelf.chooseChapter(chapter.id)
    precondition(shelf.readable == "テスト本文")
    precondition(!shelf.renameCourse(a.id, to:" 　\n"))
    precondition(!shelf.renameCourse(a.id, to:"A\nB"))
    precondition(!shelf.renameCourse(a.id, to:" テストB "))
    precondition(!shelf.renameCourse(99, to:"存在しない科目"))
    precondition(shelf.current?.title == a.title)
    precondition(shelf.renameCourse(a.id, to:" 変更後の科目名　"))
    precondition(shelf.current?.title == "変更後の科目名" && shelf.selected == chapter)
    precondition(shelf.folder(1) == folder && shelf.terms.membership[a.id] == "2026-4")
    precondition(shelf.storeCourse(a, name:"", term:"none"))
    precondition(shelf.courses.count == 3 && shelf.current?.title == "変更後の科目名")
    let other = Shelf(defaults:defaults, base:base)
    precondition(other.current?.id == a.id && other.current?.title == "変更後の科目名")
    other.chooseChapter(chapter.id)
    shelf.removeCourse(a.id)
    other.reloadCatalog()
    for window in [shelf, other] {
        precondition(window.activeID == b.id && window.chapterID == nil)
        precondition(window.files.isEmpty && window.present.isEmpty && window.readable.isEmpty)
        precondition(window.terms.membership[a.id] == nil && window.terms.membership[b.id] == "2026-4")
    }
    let reloaded = Shelf(defaults:defaults, base:base)
    precondition(reloaded.visibleCourses.map(\.id) == [b.id] && reloaded.courses.count == 2)
    precondition(reloaded.activeID == b.id && reloaded.terms.membership[a.id] == nil)
    reloaded.removeCourse(b.id)
    reloaded.removeCourse(b.id)
    precondition(reloaded.activeID == nil && reloaded.visibleCourses.isEmpty)
    precondition(reloaded.courses.map(\.id) == [c.id])
    reloaded.setFolder("all")
    precondition(reloaded.storeCourse(a, name:"", term:"none"))
    reloaded.choose(a.id)
    reloaded.chooseChapter(chapter.id)
    reloaded.removeCourse(c.id)
    precondition(reloaded.current?.id == a.id && reloaded.selected == chapter)
    precondition(reloaded.folder(1) == folder && reloaded.readable == "テスト本文")
    reloaded.removeCourse(a.id)
    let empty = Shelf(defaults:defaults, base:base)
    precondition(empty.courses.isEmpty && empty.activeID == nil && empty.terms.membership.isEmpty)
    let actual = try Data(contentsOf:file)
    precondition(actual == Data("テスト本文".utf8))
    print("course rename, deletion, selection, persistence, archive preservation and re-add: OK")
}
if CommandLine.arguments.contains("--self-test") {
    let one = Chapter(id:1,title:"01. はじめに",order:nil)
    let eleven = Chapter(id:11,title:"11. テスト講義",order:nil)
    precondition(one.printedNumber == 1 && eleven.printedNumber == 11 && eleven.heading == "テスト講義")
    precondition(CourseRef.parse("https://www.nnn.ed.nico/courses/123456789/chapters/987654321/movie/1")?.chapterId == 987654321)
    precondition(CourseRef.parse("https://www.nnn.ed.nico.example.com/courses/1") == nil)
    precondition(Shelf.pretty("## 01 ハーバーマス",transcript:true) == "パート 1  ｜  ハーバーマス")
    precondition(Chapter(id:12,title:"補足資料",order:nil).display(16) == "付録")
    precondition(Shelf.inRange(11,"1-3,11") && !Shelf.inRange(4,"1-3,11"))
    let test = "[2026-12-14T09:02:32.840Z] info: HLS segments: 1/281\n[2026-12-14T09:02:49.100Z] info: HLS segments: 100/281"
    let meter = JobMeter.read(test)
    precondition(meter.progress == Double(100)/281 && meter.remaining?.contains("約30秒") == true)
    precondition(JobMeter.read(test+"\n[2026-12-14T09:03:19.846Z] info: Extracting audio").progress == nil)
    var termTest=TermFolders()
    precondition(termTest.create(2027,1)=="2027-1" && termTest.create(2027,1)=="2027-1" && termTest.numbers.count==2)
    precondition(termTest.create(2027,5)==nil)
    termTest.assign(123,"2027-1")
    precondition(termTest.includes(123,in:"2027-1") && !termTest.includes(123,in:"none"))
    let copy=try! JSONDecoder().decode(TermFolders.self,from:JSONEncoder().encode(termTest))
    precondition(copy.membership[123]=="2027-1")
    termTest.assign(123,nil)
    precondition(termTest.includes(123,in:"none"))
    print("labels, progress and ETA, term creation, moving and persistence: OK")
    try! MainActor.assumeIsolated { try testCourseEditing() }
    let fm=FileManager.default, sample=fm.temporaryDirectory.appendingPathComponent("shelf-export-test-"+UUID().uuidString)
    try! fm.createDirectory(at:sample,withIntermediateDirectories:true)
    try! "テスト本文".write(to:sample.appendingPathComponent("chapter-1_transcription.md"),atomically:true,encoding:.utf8)
    try! "秘密のテスト".write(to:sample.appendingPathComponent("session.json"),atomically:true,encoding:.utf8)
    let zip=sample.appendingPathComponent("out.zip")
    try! StudyExport.make(from:sample,chapterID:1,title:"架空の授業",destination:zip)
    let proc=Process();let pipe=Pipe();proc.executableURL=URL(fileURLWithPath:"/usr/bin/unzip");proc.arguments=["-Z1",zip.path];proc.standardOutput=pipe;try! proc.run();proc.waitUntilExit()
    let listing=String(data:pipe.fileHandleForReading.readDataToEndOfFile(),encoding:.utf8) ?? ""
    precondition(listing.contains("study.md") && listing.contains("transcript-001.md") && !listing.contains("session.json"))
    try! fm.removeItem(at:sample)
    print("AI study export allowlist: OK")
} else { ShelfApp.main() }
