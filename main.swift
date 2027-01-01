// Android Polos: memasang (sekali) lalu membuka Android resmi dari Google, dan memperbarui dirinya dari GitHub.
import AppKit
import CryptoKit

let env = ProcessInfo.processInfo.environment
let uji = env["ANDROIDPOLOS_UJI"]  // folder catatan, hanya dipakai pengujian otomatis
let fm = FileManager.default
let rumah = NSHomeDirectory()
let root = rumah + "/AndroidPolos", sdk = root + "/sdk", avd = root + "/avd", tmp = root + "/unduhan"
let situs = "https://dl.google.com/android/repository/"
let citra = "system-images/android-36/google_apis_playstore"
let repo = "https://github.com/hamuzasasuke/android-polos/releases/"
let manifes = (uji != nil ? env["ANDROIDPOLOS_MANIFES"] : nil)
  ?? "https://raw.githubusercontent.com/hamuzasasuke/android-polos/main/versi.json"
let versi = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
let kode = Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0") ?? 0

struct Galat: Error { let pesan: String }
struct Batal: Error {}
struct Paket { let alamat, sha1: String; let ukuran: Int; let tujuan, penanda, nama: String }
struct Rilis: Decodable { let kode: Int; let versi, url, sha256: String; let ukuran: Int; let catatan: [String] }

let paket = [
  Paket(alamat: "platform-tools_r37.0.3-darwin.zip", sha1: "d48920e2650321710b4d15d3acd9e277d59cd55b", ukuran: 16_597_626,
        tujuan: sdk, penanda: sdk + "/platform-tools/adb", nama: "alat bantu"),
  Paket(alamat: "emulator-darwin_aarch64-16970787.zip", sha1: "3ec739595d44092e835f006d806dd380bc8d6dd7", ukuran: 420_629_851,
        tujuan: sdk, penanda: sdk + "/emulator/emulator", nama: "mesin Android"),
  Paket(alamat: "sys-img/google_apis_playstore/arm64-v8a-36_r07.zip", sha1: "5b91ef80a5eb60d7b7167528db259c2a12d20e9c", ukuran: 1_886_527_965,
        tujuan: sdk + "/" + citra, penanda: sdk + "/" + citra + "/arm64-v8a/system.img", nama: "sistem Android"),
]

func catat(_ s: String) {
  guard let uji else { return }
  let f = uji + "/catatan.txt"
  let lama = (try? String(contentsOfFile: f, encoding: .utf8)) ?? ""
  try? (lama + s + "\n").write(toFile: f, atomically: true, encoding: .utf8)
}
func potret(_ nama: String, _ w: NSWindow?) {  // menggambar jendela sendiri, tanpa izin perekaman layar
  guard let uji, let v = w?.contentView?.superview ?? w?.contentView, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
  v.cacheDisplay(in: v.bounds, to: r)
  try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: uji + "/" + nama + ".png"))
}
func ukuranBerkas(_ p: String) -> Int { ((try? fm.attributesOfItem(atPath: p))?[.size] as? Int) ?? 0 }
func sysctl(_ n: String) -> Int {
  var v: Int64 = 0; var s = MemoryLayout<Int64>.size
  return sysctlbyname(n, &v, &s, nil, 0) == 0 ? Int(v) : 0
}
@discardableResult
func jalankan(_ p: String, _ a: [String]) throws -> Int32 {
  let t = Process(); t.executableURL = URL(fileURLWithPath: p); t.arguments = a
  t.standardOutput = FileHandle.nullDevice; t.standardError = FileHandle.nullDevice
  try t.run(); t.waitUntilExit(); return t.terminationStatus
}
func sidik<H: HashFunction>(_ p: String, _ jenis: H.Type) -> String {
  guard let f = FileHandle(forReadingAtPath: p) else { return "" }
  defer { try? f.close() }
  var h = H()
  while autoreleasepool(invoking: {
    guard let d = try? f.read(upToCount: 4 << 20), !d.isEmpty else { return false }
    h.update(data: d); return true
  }) {}
  return h.finalize().map { String(format: "%02x", $0) }.joined()
}

final class Aplikasi: NSObject, NSApplicationDelegate, NSWindowDelegate {
  var ikonMenu: NSStatusItem?
  var jendela: NSWindow?
  let label = NSTextField(labelWithString: "Menyiapkan")
  let bar = NSProgressIndicator()
  var dibatalkan = false
  var sibuk = false        // sedang memasang atau memperbarui
  var android: Process?
  var menungguUpdate = false
  var pakaiTombol = true   // dimatikan bila emulator menolak pustaka jendela

  // ---------- tampilan
  func tanya(_ judul: String, _ isi: String, _ tombol: [String]) -> Int {
    NSApp.activate(ignoringOtherApps: true)
    let a = NSAlert(); a.messageText = judul; a.informativeText = isi
    tombol.forEach { a.addButton(withTitle: $0) }
    catat("TANYA \(judul) | \(isi.replacingOccurrences(of: "\n", with: " / ")) | \(tombol)")
    if uji != nil {
      let t = Timer(timeInterval: 2, repeats: false) { _ in
        potret("tanya-" + judul.filter { $0.isLetter || $0.isNumber }.prefix(24), a.window)
        NSApp.stopModal(withCode: .alertFirstButtonReturn)
      }
      RunLoop.main.add(t, forMode: .modalPanel)
    }
    return a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
  }
  func bukaJendela() {
    dibatalkan = false
    NSApp.setActivationPolicy(.regular)
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 104), styleMask: [.titled, .closable], backing: .buffered, defer: false)
    w.title = "Android Polos"; w.isReleasedWhenClosed = false; w.delegate = self
    label.frame = NSRect(x: 24, y: 58, width: 392, height: 20)
    bar.frame = NSRect(x: 24, y: 28, width: 392, height: 20)
    bar.isIndeterminate = false; bar.minValue = 0; bar.maxValue = 1; bar.doubleValue = 0
    w.contentView?.addSubview(label); w.contentView?.addSubview(bar)
    w.center(); w.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    jendela = w
  }
  func tutupJendela() {
    jendela?.delegate = nil; jendela?.close(); jendela = nil
    NSApp.setActivationPolicy(.accessory)
  }
  func windowWillClose(_ n: Notification) { dibatalkan = true }
  func maju(_ nilai: Double, _ teks: String) {
    DispatchQueue.main.async { self.bar.doubleValue = nilai; self.label.stringValue = teks; if uji != nil { potret("jendela-" + teks.prefix { $0 != ":" }.filter(\.isLetter), self.jendela) } }
  }
  func pasangMenu() {
    let s = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    s.button?.image = NSImage(systemSymbolName: "play.rectangle", accessibilityDescription: "Android Polos")
    let m = NSMenu()
    m.addItem(withTitle: "Tampilkan Android", action: #selector(tampilkan), keyEquivalent: "").target = self
    m.addItem(withTitle: "Get Update", action: #selector(getUpdate), keyEquivalent: "").target = self
    m.addItem(withTitle: "Daftar Pintasan dan Gestur", action: #selector(daftarPintasan), keyEquivalent: "").target = self
    m.addItem(withTitle: "Pengaturan Trackpad", action: #selector(pengaturanTrackpad), keyEquivalent: "").target = self
    m.addItem(.separator())
    m.addItem(withTitle: "Versi \(versi)", action: nil, keyEquivalent: "")
    s.menu = m; ikonMenu = s
  }

  // ---------- trackpad dan pintasan
  @objc func daftarPintasan() { if let u = Bundle.main.url(forResource: "PINTASAN", withExtension: "txt") { NSWorkspace.shared.open(u) } }
  @objc func pengaturanTrackpad() { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Trackpad-Settings.extension")!) }
  /// Gestur tiga jari milik macOS berebut dengan gestur Android. Ditanyakan sekali saja; pengaturannya diubah sendiri oleh pengguna.
  func cekTrackpad() {
    guard !UserDefaults.standard.bool(forKey: "trackpadDitanya") else { return }
    func nyala(_ k: String) -> Bool {
      ["com.apple.AppleMultitouchTrackpad", "com.apple.driver.AppleBluetoothMultitouch.trackpad"].contains {
        ((CFPreferencesCopyAppValue(k as CFString, $0 as CFString) as? NSNumber)?.intValue ?? 2) != 0
      }
    }
    guard nyala("TrackpadThreeFingerVertSwipeGesture") || nyala("TrackpadThreeFingerHorizSwipeGesture") else { return }
    UserDefaults.standard.set(true, forKey: "trackpadDitanya")
    if tanya("Gestur tiga jari dipakai macOS", "Supaya usapan tiga jari hanya mengendalikan Android, ubah dua pilihan ini di Trackpad > More Gestures menjadi empat jari:\n\n• Swipe between full-screen applications\n• Mission Control", ["Buka Pengaturan", "Nanti"]) == 0 { pengaturanTrackpad() }
  }

  // ---------- mulai
  func applicationDidFinishLaunching(_ n: Notification) {
    catat("MULAI \(versi) (\(kode))")
    guard sysctl("hw.optional.arm64") == 1 || uji != nil else {
      _ = tanya("Mac ini memakai chip Intel", "Android Polos butuh Mac dengan chip M-series.", ["OK"]); NSApp.terminate(nil); return
    }
    pasangMenu()
    if fm.fileExists(atPath: root + "/.terpasang-1"), paket.allSatisfy({ fm.fileExists(atPath: $0.penanda) }) { bukaAndroid(); cekUpdate(manual: false) }
    else { mulaiPasang() }
  }
  func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool {
    if !sibuk { tampilkan() }
    return true
  }
  func prosesAndroid() -> NSRunningApplication? {
    NSWorkspace.shared.runningApplications.first { $0.executableURL?.path.hasPrefix(sdk + "/emulator/") == true }
  }
  @objc func tampilkan() {
    if sibuk { jendela?.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
    if let a = prosesAndroid() { a.activate(options: [.activateIgnoringOtherApps]) } else if android == nil { bukaAndroid() }
  }

  // ---------- pemasangan Android
  func mulaiPasang() {
    let sisa = ((try? URL(fileURLWithPath: rumah).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?
      .volumeAvailableCapacityForImportantUsage ?? 0) / 1_000_000_000
    if sisa < 25 && uji == nil {
      _ = tanya("Ruang kosong kurang", "Tersedia \(sisa) GB. Sediakan minimal 25 GB, lalu buka Android Polos lagi.", ["OK"]); NSApp.terminate(nil); return
    }
    sibuk = true
    DispatchQueue.global().async {
      do {
        try self.siapkanLisensi()
        let setuju = DispatchQueue.main.sync { self.mintaPersetujuan() }
        guard setuju else { throw Batal() }
        DispatchQueue.main.sync { self.bukaJendela() }
        try self.pasang()
        DispatchQueue.main.async { self.sibuk = false; self.tutupJendela(); self.bukaAndroid(); self.cekUpdate(manual: false) }
      } catch {
        DispatchQueue.main.async {
          self.tutupJendela()
          if let g = error as? Galat { _ = self.tanya("Pemasangan belum selesai", g.pesan, ["OK"]) }
          else if !(error is Batal) { _ = self.tanya("Pemasangan belum selesai", error.localizedDescription, ["OK"]) }
          NSApp.terminate(nil)
        }
      }
    }
  }
  func siapkanLisensi() throws {
    try fm.createDirectory(atPath: tmp, withIntermediateDirectories: true)
    if fm.fileExists(atPath: root + "/.lisensi-disetujui") { return }
    var teks: [String] = []
    for (alamat, id) in [("repository2-3.xml", "android-sdk-license"), ("sys-img/google_apis_playstore/sys-img2-3.xml", "android-sdk-arm-dbt-license")] {
      guard let d = try? Data(contentsOf: URL(string: situs + alamat)!) else { throw Galat(pesan: "Server Google tidak bisa dihubungi. Periksa internet, lalu buka Android Polos lagi.") }
      guard let x = try? XMLDocument(data: d), let l = try? x.nodes(forXPath: "//license[@id='\(id)']").first?.stringValue, l.count > 1000
      else { throw Galat(pesan: "Teks lisensi Google tidak bisa dibaca.") }
      teks.append(l)
    }
    try teks.joined(separator: "\n\n==================================================\n\n").write(toFile: root + "/LISENSI-GOOGLE.txt", atomically: true, encoding: .utf8)
  }
  func mintaPersetujuan() -> Bool {
    if fm.fileExists(atPath: root + "/.lisensi-disetujui") { return true }
    while true {
      switch tanya("Pasang Android?", "Android 16 dengan Play Store akan diunduh dari Google, sekitar 2,3 GB dan sekali saja.\n\nDengan memilih Setuju, Anda menerima lisensi Google.", ["Setuju", "Baca Lisensi", "Batal"]) {
      case 0: return fm.createFile(atPath: root + "/.lisensi-disetujui", contents: nil)
      case 1: NSWorkspace.shared.open(URL(fileURLWithPath: root + "/LISENSI-GOOGLE.txt"))
      default: return false
      }
    }
  }
  /// Mengunduh dengan curl supaya unduhan besar bisa dilanjutkan setelah terputus.
  func unduh(_ alamat: String, ke berkas: String, _ kemajuan: (Int) -> Void) throws {
    let t = Process(); t.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
    t.arguments = ["-fsSL", "--proto", "=https", "--proto-redir", "=https", "--retry", "5", "-C", "-", "-o", berkas, alamat]
    t.standardError = FileHandle.nullDevice
    try t.run()
    while t.isRunning {
      kemajuan(ukuranBerkas(berkas))
      if dibatalkan { t.terminate(); throw Batal() }
      Thread.sleep(forTimeInterval: 0.3)
    }
    if t.terminationStatus != 0 { throw Galat(pesan: "Unduhan terputus. Periksa internet, lalu coba lagi. Unduhan akan dilanjutkan dari posisi terakhir.") }
  }
  func pasang() throws {
    let jaga = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "Memasang Android")
    defer { ProcessInfo.processInfo.endActivity(jaga) }
    for d in [sdk + "/platforms", sdk + "/" + citra, avd + "/polos.avd", tmp] { try fm.createDirectory(atPath: d, withIntermediateDirectories: true) }
    let total = Double(paket.reduce(0) { $0 + $1.ukuran }); var sudah = 0
    for p in paket {
      let nama = (p.alamat as NSString).lastPathComponent, berkas = tmp + "/" + nama, tanda = root + "/." + nama + ".ok"
      if !(fm.fileExists(atPath: tanda) && fm.fileExists(atPath: p.penanda)) {
        if sidik(berkas, Insecure.SHA1.self) != p.sha1 {
          try unduh(situs + p.alamat, ke: berkas) { n in
            self.maju(Double(sudah + n) / total * 0.95, "Mengunduh \(p.nama): \(n / 1_000_000) dari \(p.ukuran / 1_000_000) MB")
          }
          maju(Double(sudah + p.ukuran) / total * 0.95, "Memeriksa \(p.nama)")
          if sidik(berkas, Insecure.SHA1.self) != p.sha1 { try? fm.removeItem(atPath: berkas); throw Galat(pesan: "Berkas yang diunduh rusak dan sudah dibuang. Buka Android Polos lagi untuk mengulang.") }
        }
        maju(Double(sudah + p.ukuran) / total * 0.95, "Memasang \(p.nama)")
        guard try jalankan("/usr/bin/ditto", ["-x", "-k", berkas, p.tujuan]) == 0, fm.fileExists(atPath: p.penanda)
        else { throw Galat(pesan: "Gagal memasang \(p.nama). Pastikan ruang penyimpanan cukup, lalu coba lagi.") }
        fm.createFile(atPath: tanda, contents: nil); try? fm.removeItem(atPath: berkas)
        catat("TERPASANG \(p.nama)")
        if dibatalkan { throw Batal() }
      }
      sudah += p.ukuran
    }
    try "avd.ini.encoding=UTF-8\npath=\(avd)/polos.avd\ntarget=android-36\n".write(toFile: avd + "/polos.ini", atomically: true, encoding: .utf8)
    let ini = avd + "/polos.avd/config.ini"
    if !fm.fileExists(atPath: ini) {
      let gb = sysctl("hw.memsize") >> 30, core = min(8, max(4, sysctl("hw.perflevel0.physicalcpu")))
      let isi = try String(contentsOf: Bundle.main.url(forResource: "perangkat", withExtension: "ini")!, encoding: .utf8)
      try isi.replacingOccurrences(of: "@CORE@", with: "\(core)").replacingOccurrences(of: "@RAM@", with: gb >= 24 ? "8192" : gb >= 16 ? "6144" : "3072")
        .write(toFile: ini, atomically: true, encoding: .utf8)
    }
    try? fm.removeItem(atPath: tmp)
    fm.createFile(atPath: root + "/.terpasang-1", contents: nil)
    maju(1, "Selesai")
  }

  // ---------- menjalankan Android
  /// Menyamakan perbandingan layar Android dengan ruang jendela di layar Mac, supaya jendela yang diperbesar tidak menyisakan celah.
  /// Mengembalikan true bila ukurannya berubah, sehingga Android harus menyala dari awal (data tetap ada).
  func sesuaikanLayar() -> Bool {
    let ini = avd + "/polos.avd/config.ini"
    guard let layar = NSScreen.main ?? NSScreen.screens.first, var isi = try? String(contentsOfFile: ini, encoding: .utf8) else { return false }
    let judul = NSWindow.frameRect(forContentRect: NSRect(x: 0, y: 0, width: 800, height: 500), styleMask: [.titled, .closable, .miniaturizable, .resizable]).height - 500
    let ruang = layar.visibleFrame, rasio = min(2.4, max(1.2, ruang.width / (ruang.height - judul)))
    let tinggi = 1200, lebar = Int((CGFloat(tinggi) * rasio / 2).rounded()) * 2
    func nilai(_ k: String) -> String? { isi.split(separator: "\n").first { $0.hasPrefix(k + "=") }.map { String($0.dropFirst(k.count + 1)) } }
    guard let l = nilai("hw.lcd.width").flatMap({ Int($0) }), let t = nilai("hw.lcd.height").flatMap({ Int($0) }), t > 0 else { return false }
    if abs(CGFloat(l) / CGFloat(t) / rasio - 1) < 0.006 { return false }
    for (k, v) in [("hw.lcd.width", "\(lebar)"), ("hw.lcd.height", "\(tinggi)"), ("skin.name", "\(lebar)x\(tinggi)")] {
      if let lama = nilai(k) { isi = isi.replacingOccurrences(of: "\(k)=\(lama)", with: "\(k)=\(v)") }
    }
    catat("LAYAR \(lebar)x\(tinggi) untuk ruang \(Int(ruang.width))x\(Int(ruang.height - judul))")
    return (try? isi.write(toFile: ini, atomically: true, encoding: .utf8)) != nil
  }
  func bukaAndroid() {
    if let a = prosesAndroid() {   // sudah terbuka dari sesi sebelumnya
      a.activate(options: [.activateIgnoringOtherApps]); pantau(a); return
    }
    let t = Process(); t.executableURL = URL(fileURLWithPath: sdk + "/emulator/emulator")
    t.arguments = ["-avd", "polos", "-gpu", "host", "-no-metrics", "-feature", "QtRawKeyboardInput"] + (uji != nil ? (env["ANDROIDPOLOS_ARG"] ?? "").split(separator: " ").map(String.init) : [])
    if sesuaikanLayar() { t.arguments?.append("-no-snapshot-load") }
    t.currentDirectoryURL = URL(fileURLWithPath: rumah)
    var e = env
    e["ANDROID_HOME"] = sdk; e["ANDROID_SDK_ROOT"] = sdk; e["ANDROID_AVD_HOME"] = avd
    e["PATH"] = sdk + "/platform-tools:" + (e["PATH"] ?? "/usr/bin:/bin")
    e["ANDROID_EMULATOR_WAIT_TIME_BEFORE_KILL"] = "60"   // cukup waktu untuk menyimpan keadaan saat ditutup
    // Tombol merah, kuning, hijau. Disalin keluar dari .app supaya tetap ada saat aplikasi diperbarui.
    if pakaiTombol, let u = Bundle.main.url(forResource: "jendela", withExtension: "dylib"), let d = try? Data(contentsOf: u),
       (try? d.write(to: URL(fileURLWithPath: root + "/jendela.dylib"), options: .atomic)) != nil {
      e["DYLD_INSERT_LIBRARIES"] = root + "/jendela.dylib"
    }
    t.environment = e
    let log = root + "/log.txt"; fm.createFile(atPath: log, contents: nil)
    let h = FileHandle(forWritingAtPath: log); t.standardOutput = h; t.standardError = h
    let mulai = Date()
    t.terminationHandler = { p in DispatchQueue.main.async {
      self.android = nil; catat("ANDROID BERHENTI \(p.terminationStatus)")
      if p.terminationStatus != 0 && self.pakaiTombol && Date().timeIntervalSince(mulai) < 10 {
        self.pakaiTombol = false; self.bukaAndroid(); return
      }
      if p.terminationStatus != 0 && Date().timeIntervalSince(mulai) < 60 {
        let sebab = ((try? String(contentsOfFile: log, encoding: .utf8)) ?? "").split(separator: "\n").filter { $0.contains("FATAL") || $0.contains("ERROR") }.suffix(2).joined(separator: "\n")
        _ = self.tanya("Android gagal dibuka", "\(sebab.prefix(400))\n\nCatatan lengkap: \(log)", ["OK"])
      }
      self.selesai()
    } }
    do { try t.run(); android = t; catat("ANDROID DIJALANKAN"); DispatchQueue.main.asyncAfter(deadline: .now() + 20) { if self.android != nil && !self.sibuk { self.cekTrackpad() } } }
    catch { _ = tanya("Android gagal dibuka", error.localizedDescription, ["OK"]); selesai() }
  }
  func pantau(_ a: NSRunningApplication) {
    Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { t in if a.isTerminated { t.invalidate(); self.selesai() } }
  }
  /// Aplikasi ikut tertutup bersama Android, kecuali sedang memperbarui diri.
  func selesai() { if sibuk { menungguUpdate = true } else { NSApp.terminate(nil) } }

  // ---------- Get Update
  @objc func getUpdate() { cekUpdate(manual: true) }
  func cekUpdate(manual: Bool) {
    if sibuk { return }
    var r = URLRequest(url: URL(string: manifes)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
    r.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
    URLSession.shared.dataTask(with: r) { d, jawab, _ in
      let http = jawab as? HTTPURLResponse
      let k = (http == nil || http!.statusCode == 200) ? d.flatMap { try? JSONDecoder().decode(Rilis.self, from: $0) } : nil
      DispatchQueue.main.async { self.tawarkan(k, manual) }
    }.resume()
  }
  func tawarkan(_ k: Rilis?, _ manual: Bool) {
    catat("CEK \(k.map { "\($0.versi) (\($0.kode))" } ?? "gagal")")
    guard !sibuk else { return }
    guard let k else {
      if manual { _ = tanya("Update tidak bisa diperiksa", "Periksa internet, lalu coba Get Update lagi.", ["OK"]) }
      return
    }
    guard k.kode > kode else {
      if manual { _ = tanya("Sudah versi terbaru", "Android Polos \(versi) adalah versi terbaru.", ["OK"]) }
      return
    }
    guard k.url.hasPrefix(repo + "download/v"), k.ukuran < 200_000_000 else { return }
    let d = UserDefaults.standard
    if !manual && d.integer(forKey: "nantiKode") == k.kode && Date().timeIntervalSince1970 - d.double(forKey: "nantiWaktu") < 86400 { return }
    let baru = k.catatan.map { "• " + $0 }.joined(separator: "\n")
    guard tanya("Android Polos \(k.versi) tersedia", "Yang baru:\n\(baru)\n\nGame dan data Android Anda tetap aman.", ["Get Update", "Nanti"]) == 0 else {
      d.set(k.kode, forKey: "nantiKode"); d.set(Date().timeIntervalSince1970, forKey: "nantiWaktu"); return
    }
    sibuk = true; bukaJendela()
    DispatchQueue.global().async {
      var pesan: (String, String)?
      do {
        try self.perbarui(k)
        pesan = ("Update \(k.versi) terpasang", "Versi baru dipakai saat Android Polos dibuka lagi. Android yang sedang berjalan tidak terganggu.")
      } catch is Batal {} catch { pesan = ("Update gagal", (error as? Galat)?.pesan ?? error.localizedDescription) }
      DispatchQueue.main.async {
        self.sibuk = false; self.tutupJendela()
        if let (j, i) = pesan { _ = self.tanya(j, i, ["OK"]) }
        if self.menungguUpdate { NSApp.terminate(nil) }
      }
    }
  }
  func perbarui(_ k: Rilis) throws {
    let lama = Bundle.main.bundleURL, induk = lama.deletingLastPathComponent()
    if lama.path.contains("/AppTranslocation/") || lama.path.hasPrefix("/Volumes/") {
      throw Galat(pesan: "Pindahkan Android Polos ke folder Applications dulu, buka dari sana, lalu coba Get Update lagi.")
    }
    // Folder kerja di disk yang sama, supaya penggantian aplikasi berlangsung dalam satu langkah.
    let kerja = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: lama, create: true)
    defer { try? fm.removeItem(at: kerja) }
    let zip = kerja.appendingPathComponent("a.zip").path, isi = kerja.appendingPathComponent("isi")
    try unduh(k.url, ke: zip) { n in self.maju(Double(n) / Double(max(1, k.ukuran)), "Mengunduh versi \(k.versi)") }
    guard ukuranBerkas(zip) == k.ukuran, sidik(zip, SHA256.self) == k.sha256 else { throw Galat(pesan: "Berkas update tidak cocok dengan yang diterbitkan, jadi tidak dipasang.") }
    maju(1, "Memasang versi \(k.versi)")
    guard try jalankan("/usr/bin/ditto", ["-x", "-k", zip, isi.path]) == 0 else { throw Galat(pesan: "Berkas update tidak bisa dibuka.") }
    let baru = isi.appendingPathComponent("Android Polos.app")
    guard let b = Bundle(url: baru), b.bundleIdentifier == Bundle.main.bundleIdentifier, Int(b.infoDictionary?["CFBundleVersion"] as? String ?? "") == k.kode,
          try jalankan("/usr/bin/codesign", ["--verify", "--deep", "--strict", baru.path]) == 0
    else { throw Galat(pesan: "Isi update tidak sah, jadi tidak dipasang.") }
    guard fm.isWritableFile(atPath: induk.path) else { throw Galat(pesan: "Folder \(induk.path) tidak bisa ditulis oleh akun Mac ini.") }
    _ = try fm.replaceItemAt(lama, withItemAt: baru)
    catat("DIPERBARUI KE \(k.versi)")
  }
}

let app = NSApplication.shared
let delegasi = Aplikasi()
app.delegate = delegasi
app.setActivationPolicy(.accessory)
app.run()
