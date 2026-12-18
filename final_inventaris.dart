import 'dart:convert';
import 'dart:io';

const String berkasData = 'inventaris_final.jsonl';

class Barang {
  final String nama;
  final int jumlah;
  final double harga;
  final String lokasi;

  Barang(this.nama, this.jumlah, this.harga, this.lokasi);

  double hitungNilai() => jumlah * harga;
  Map<String, dynamic> ubahKeJson() => {
    'nama': nama,
    'jumlah': jumlah,
    'harga': harga,
    'lokasi': lokasi,
  };
  @override
  String toString() =>
      '${nama.padRight(18).substring(0, 18)} '
      '${jumlah.toString().padLeft(7)} '
      '${harga.toStringAsFixed(2).padLeft(13)} '
      '${lokasi.padRight(14).substring(0, 14)} '
      '${hitungNilai().toStringAsFixed(2).padLeft(15)}';
}

String bacaTeks(String label) {
  while (true) {
    stdout.write(label);
    final input = stdin.readLineSync();
    if (input == null) {
      print('\nInput berakhir.');
      exit(0);
    }
    final teks = input.trim();
    if (teks.isNotEmpty && teks.length <= 80) return teks;
    print('Isi harus 1 sampai 80 karakter.');
  }
}

int bacaBilangan(String label) {
  while (true) {
    final hasil = int.tryParse(bacaTeks(label));
    if (hasil != null && hasil > 0 && hasil <= 1000000) return hasil;
    print('Masukkan bilangan bulat 1 sampai 1000000.');
  }
}

double bacaHarga(String label) {
  while (true) {
    final hasil = double.tryParse(bacaTeks(label));
    if (hasil != null && hasil.isFinite && hasil > 0 && hasil <= 1e12) {
      return hasil;
    }
    print('Harga harus angka positif maksimal 1000000000000.');
  }
}

List<Barang> muatBarang() {
  final hasil = <Barang>[];
  final utama = File(berkasData);
  final cadangan = File('$berkasData.bak');
  // Cadangan dipakai jika terjadi kegagalan sesudah berkas lama dipindahkan.
  if (!utama.existsSync() && cadangan.existsSync()) {
    try {
      cadangan.copySync(berkasData);
      print('Memulihkan data dari cadangan.');
    } on FileSystemException catch (e) {
      print('Gagal memulihkan cadangan: $e');
    }
  }
  if (!utama.existsSync()) {
    print('Belum ada berkas data. Mulai dari daftar kosong.');
    return hasil;
  }
  try {
    var nomor = 0;
    final namaDipakai = <String>{};
    for (final baris in utama.readAsLinesSync()) {
      nomor++;
      if (baris.trim().isEmpty) continue;
      try {
        final obj = jsonDecode(baris);
        if (obj is! Map<String, dynamic>) throw const FormatException();
        final nama = obj['nama'];
        final jumlah = obj['jumlah'];
        final harga = obj['harga'];
        final lokasi = obj['lokasi'];
        if (nama is! String ||
            nama.trim().isEmpty ||
            nama.length > 80 ||
            jumlah is! int ||
            jumlah <= 0 ||
            jumlah > 1000000 ||
            harga is! num ||
            !harga.toDouble().isFinite ||
            harga <= 0 ||
            harga > 1e12 ||
            lokasi is! String ||
            lokasi.trim().isEmpty ||
            lokasi.length > 80 ||
            !namaDipakai.add(nama.trim().toLowerCase())) {
          throw const FormatException();
        }
        hasil.add(Barang(nama.trim(), jumlah, harga.toDouble(), lokasi.trim()));
      } catch (_) {
        print('Peringatan: baris $nomor rusak/duplikat, dilewati.');
      }
    }
  } on FileSystemException catch (e) {
    print('Berkas tidak dapat dibaca: $e');
  }
  return hasil;
}

// Menulis data lengkap ke file sementara, lalu mempertahankan salinan lama.
// Jika proses pergantian gagal, file .bak dapat dipakai pada startup berikutnya.
bool simpanBarang(List<Barang> daftar) {
  final utama = File(berkasData);
  final temp = File('$berkasData.tmp');
  final bak = File('$berkasData.bak');
  try {
    final teks = daftar.map((b) => jsonEncode(b.ubahKeJson())).join('\n');
    temp.writeAsStringSync(teks.isEmpty ? '' : '$teks\n', flush: true);
    if (utama.existsSync()) {
      // Copy tidak menghapus berkas utama sebelum versi baru siap.
      utama.copySync(bak.path);
    }
    // Pada beberapa sistem rename tidak dapat mengganti tujuan yang ada.
    // Jika perlu, hapus tujuan setelah cadangan berhasil dibuat.
    if (utama.existsSync()) utama.deleteSync();
    temp.renameSync(utama.path);
    return true;
  } on FileSystemException catch (e) {
    print('Gagal menyimpan: $e');
    if (!utama.existsSync() && bak.existsSync()) {
      try {
        bak.copySync(utama.path);
      } on FileSystemException {
        print('Pemulihan gagal. Simpan berkas .bak untuk pemulihan manual.');
      }
    }
    return false;
  }
}

void tampilkanBarang(List<Barang> daftar) {
  if (daftar.isEmpty) {
    print('Daftar masih kosong.');
    return;
  }
  print(
    'No  ${'NAMA'.padRight(18)} ${'JUMLAH'.padLeft(7)} '
    '${'HARGA'.padLeft(13)} ${'LOKASI'.padRight(14)} ${'TOTAL'.padLeft(15)}',
  );
  print('-' * 77);
  for (var i = 0; i < daftar.length; i++) {
    print('${(i + 1).toString().padRight(4)}${daftar[i]}');
  }
}

void tambahBarang(List<Barang> daftar) {
  final nama = bacaTeks('Nama barang: ');
  if (daftar.any((b) => b.nama.toLowerCase() == nama.toLowerCase())) {
    print('Nama sudah terdaftar.');
    return;
  }
  final jumlah = bacaBilangan('Jumlah: ');
  final harga = bacaHarga('Harga satuan: ');
  final lokasi = bacaTeks('Lokasi: ');
  final baru = List<Barang>.from(daftar)
    ..add(Barang(nama, jumlah, harga, lokasi));
  if (simpanBarang(baru)) {
    daftar.add(baru.last);
    print('Barang berhasil ditambah dan disimpan.');
  } else {
    print('Penambahan dibatalkan karena penyimpanan gagal.');
  }
}

void hapusBarang(List<Barang> daftar) {
  final nama = bacaTeks('Nama barang yang dihapus: ');
  final index = daftar.indexWhere(
    (b) => b.nama.toLowerCase() == nama.toLowerCase(),
  );
  if (index == -1) {
    print('Barang tidak ditemukan.');
    return;
  }
  final konfirmasi = bacaTeks('Ketik YA untuk menghapus: ');
  if (konfirmasi.toUpperCase() != 'YA') {
    print('Penghapusan dibatalkan.');
    return;
  }
  final baru = List<Barang>.from(daftar)..removeAt(index);
  if (simpanBarang(baru)) {
    daftar.removeAt(index);
    print('Barang telah dihapus dan disimpan.');
  } else {
    print('Penghapusan dibatalkan karena penyimpanan gagal.');
  }
}

({int posisi, int langkah}) cariSequential(List<Barang> daftar, String nama) {
  var langkah = 0;
  for (var i = 0; i < daftar.length; i++) {
    langkah++;
    if (daftar[i].nama.toLowerCase() == nama.toLowerCase()) {
      return (posisi: i, langkah: langkah);
    }
  }
  return (posisi: -1, langkah: langkah);
}

({int posisi, int langkah}) cariBinary(List<Barang> urutNama, String nama) {
  var kiri = 0;
  var kanan = urutNama.length - 1;
  var langkah = 0;
  while (kiri <= kanan) {
    final tengah = (kiri + kanan) ~/ 2;
    langkah++;
    final hasil = urutNama[tengah].nama.toLowerCase().compareTo(
      nama.toLowerCase(),
    );
    if (hasil == 0) return (posisi: tengah, langkah: langkah);
    if (hasil < 0) {
      kiri = tengah + 1;
    } else {
      kanan = tengah - 1;
    }
  }
  return (posisi: -1, langkah: langkah);
}

void cariBarang(List<Barang> daftar) {
  final nama = bacaTeks('Cari nama barang (tepat): ');
  final sequential = cariSequential(daftar, nama);
  // Binary search selalu pada salinan yang diurutkan menurut nama.
  final urut = List<Barang>.from(daftar)
    ..sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));
  final binary = cariBinary(urut, nama);
  if (sequential.posisi < 0) {
    print('Barang tidak ditemukan.');
  } else {
    print('Ditemukan: ${daftar[sequential.posisi]}');
  }
  print('Sequential: ${sequential.langkah} langkah');
  print('Binary    : ${binary.langkah} langkah (setelah pengurutan salinan)');
}

void urutkanBarang(List<Barang> daftar, bool berdasarkanNama) {
  final salinan = List<Barang>.from(daftar);
  if (berdasarkanNama) {
    salinan.sort(
      (a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()),
    );
    print('Urutan nama A-Z:');
  } else {
    salinan.sort((a, b) => a.hitungNilai().compareTo(b.hitungNilai()));
    print('Urutan nilai persediaan terkecil ke terbesar:');
  }
  tampilkanBarang(salinan);
}

({int jenis, int unit, double total}) hitungRekap(List<Barang> daftar) {
  var unit = 0;
  var total = 0.0;
  for (final b in daftar) {
    unit += b.jumlah;
    total += b.hitungNilai();
  }
  return (jenis: daftar.length, unit: unit, total: total);
}

void tampilkanRekap(List<Barang> daftar) {
  final rekap = hitungRekap(daftar);
  final perLokasi = <String, int>{};
  for (final b in daftar) {
    perLokasi[b.lokasi] = (perLokasi[b.lokasi] ?? 0) + b.jumlah;
  }
  print('Jenis barang : ${rekap.jenis}');
  print('Total unit   : ${rekap.unit}');
  print('Total nilai  : Rp ${rekap.total.toStringAsFixed(2)}');
  print('Jumlah lokasi: ${perLokasi.length}');
  for (final item in perLokasi.entries) {
    print('  ${item.key}: ${item.value} unit');
  }
}

void tampilkanMenu() {
  print('\n=== FINAL PROJECT: INVENTARIS BARANG ===');
  print('1. Tambah barang');
  print('2. Tampilkan seluruh barang');
  print('3. Cari barang (sequential & binary)');
  print('4. Hapus barang');
  print('5. Rekap persediaan');
  print('6. Urutkan berdasarkan nama');
  print('7. Urutkan berdasarkan nilai persediaan');
  print('0. Keluar');
}

void jalankanAplikasi() {
  final daftar = muatBarang();
  print('Berhasil memuat ${daftar.length} barang.');
  String pilihan;
  do {
    tampilkanMenu();
    pilihan = bacaTeks('Pilihan: ');
    switch (pilihan) {
      case '1':
        tambahBarang(daftar);
        break;
      case '2':
        tampilkanBarang(daftar);
        break;
      case '3':
        cariBarang(daftar);
        break;
      case '4':
        hapusBarang(daftar);
        break;
      case '5':
        tampilkanRekap(daftar);
        break;
      case '6':
        urutkanBarang(daftar, true);
        break;
      case '7':
        urutkanBarang(daftar, false);
        break;
      case '0':
        print('Selesai.');
        break;
      default:
        print('Pilihan harus 0 sampai 7.');
    }
  } while (pilihan != '0');
}

void main() {
  jalankanAplikasi();
}
