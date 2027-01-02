// Kunci lokasi: Android selalu melihat titik yang dipilih, sampai kuncinya dibuka.
import AppKit
import MapKit

final class Lokasi: NSObject, MKMapViewDelegate, NSWindowDelegate, NSSearchFieldDelegate {
  private var jendela: NSWindow?
  private let peta = MKMapView(), cari = NSSearchField(), info = NSTextField(labelWithString: ""), tombol = NSButton(title: "", target: nil, action: nil)
  private let jarum = MKPointAnnotation()
  private let d = UserDefaults.standard
  private var titik = CLLocationCoordinate2D(latitude: -6.1754, longitude: 106.8272)  // Monas, sebelum ada pilihan
  private var terkunci: Bool { d.bool(forKey: "lokasiTerkunci") }

  func mulai() {
    if d.object(forKey: "lokasiLintang") != nil { titik = .init(latitude: d.double(forKey: "lokasiLintang"), longitude: d.double(forKey: "lokasiBujur")) }
    // Dikirim berkala, supaya tetap berlaku setelah Android dibuka ulang atau lokasinya diubah dari tempat lain.
    Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in if self.terkunci { self.kirim() } }
  }
  private func kirim() {
    let t = CLLocationCoordinate2D(latitude: d.double(forKey: "lokasiLintang"), longitude: d.double(forKey: "lokasiBujur"))
    DispatchQueue.global(qos: .utility).async { _ = adb(["emu", "geo", "fix", String(format: "%.6f", t.longitude), String(format: "%.6f", t.latitude), "20", "8"], batas: 8) }
  }

  func tampilkan() {
    if jendela == nil { susun() }
    perbarui(); pusatkan()
    jendela?.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    catat("LOKASI DIBUKA")
    if uji != nil {
      DispatchQueue.main.asyncAfter(deadline: .now() + 8) { self.kunci() }
      DispatchQueue.main.asyncAfter(deadline: .now() + 30) { self.jendela?.close() }
    }
  }
  private func susun() {
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 520), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    w.title = "Lokasi Android"; w.isReleasedWhenClosed = false; w.minSize = NSSize(width: 460, height: 360)
    cari.placeholderString = "Cari tempat, atau ketik koordinat: -6.1754, 106.8272"; cari.target = self; cari.action = #selector(mencari); cari.sendsWholeSearchString = true
    peta.delegate = self; peta.addAnnotation(jarum); peta.showsZoomControls = true
    peta.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(klikPeta(_:))))
    tombol.target = self; tombol.action = #selector(gantiKunci); tombol.bezelStyle = .rounded; tombol.keyEquivalent = ""
    info.lineBreakMode = .byTruncatingTail; info.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    let v = w.contentView!
    for x in [cari, peta, info, tombol] { x.translatesAutoresizingMaskIntoConstraints = false; v.addSubview(x) }
    NSLayoutConstraint.activate([
      cari.topAnchor.constraint(equalTo: v.topAnchor, constant: 12), cari.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 12), cari.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -12),
      peta.topAnchor.constraint(equalTo: cari.bottomAnchor, constant: 12), peta.leadingAnchor.constraint(equalTo: v.leadingAnchor), peta.trailingAnchor.constraint(equalTo: v.trailingAnchor),
      peta.bottomAnchor.constraint(equalTo: tombol.topAnchor, constant: -12),
      tombol.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -12), tombol.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -12),
      info.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 14), info.centerYAnchor.constraint(equalTo: tombol.centerYAnchor), info.trailingAnchor.constraint(lessThanOrEqualTo: tombol.leadingAnchor, constant: -12),
    ])
    w.center(); jendela = w
    if NSApp.mainMenu == nil {  // supaya salin dan tempel berfungsi di kolom cari
      let m = NSMenu(), i = NSMenuItem(), e = NSMenu(title: "Edit"); m.addItem(NSMenuItem()); m.addItem(i); i.submenu = e
      e.addItem(withTitle: "Potong", action: #selector(NSText.cut(_:)), keyEquivalent: "x"); e.addItem(withTitle: "Salin", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
      e.addItem(withTitle: "Tempel", action: #selector(NSText.paste(_:)), keyEquivalent: "v"); e.addItem(withTitle: "Pilih Semua", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
      NSApp.mainMenu = m
    }
  }
  private func pusatkan() { peta.setRegion(MKCoordinateRegion(center: titik, latitudinalMeters: 4000, longitudinalMeters: 4000), animated: false) }
  private func perbarui(_ pesan: String? = nil) {
    jarum.coordinate = titik; jarum.title = terkunci ? "Terkunci" : nil
    let k = String(format: "%.5f, %.5f", titik.latitude, titik.longitude)
    info.stringValue = pesan ?? (terkunci ? "Terkunci di \(k)" : "Klik peta untuk memilih titik. \(k)")
    tombol.title = terkunci ? "Buka Kunci" : "Kunci di Sini"; cari.isEnabled = !terkunci
  }
  @objc private func klikPeta(_ g: NSClickGestureRecognizer) {
    guard !terkunci else { perbarui("Buka kuncinya dulu untuk memindahkan titik."); return }
    titik = peta.convert(g.location(in: peta), toCoordinateFrom: peta); perbarui()
  }
  @objc private func mencari() {
    let q = cari.stringValue.trimmingCharacters(in: .whitespaces); guard !q.isEmpty, !terkunci else { return }
    let angka = q.split(whereSeparator: { ", ;".contains($0) }).compactMap { Double($0) }
    if angka.count == 2, abs(angka[0]) <= 90, abs(angka[1]) <= 180 { titik = .init(latitude: angka[0], longitude: angka[1]); perbarui(); pusatkan(); return }
    let r = MKLocalSearch.Request(); r.naturalLanguageQuery = q; r.region = peta.region
    MKLocalSearch(request: r).start { h, _ in
      guard let i = h?.mapItems.first else { self.perbarui("\u{201C}\(q)\u{201D} tidak ditemukan."); return }
      self.titik = i.placemark.coordinate; self.perbarui(); self.pusatkan()
    }
  }
  @objc private func gantiKunci() { if terkunci { d.set(false, forKey: "lokasiTerkunci"); catat("LOKASI DIBUKA KUNCINYA"); perbarui() } else { kunci() } }
  private func kunci() {
    d.set(titik.latitude, forKey: "lokasiLintang"); d.set(titik.longitude, forKey: "lokasiBujur"); d.set(true, forKey: "lokasiTerkunci")
    DispatchQueue.global(qos: .utility).async { _ = adb(["shell", "cmd", "location", "set-location-enabled", "true"], batas: 8) }
    kirim(); perbarui(); catat("LOKASI DIKUNCI \(titik.latitude),\(titik.longitude)")
  }
}
