class Member {
  final String id, nama;
  final String? generasi, tim, status, fotoUrl, bio;
  final DateTime? ulangTahun;
  final Map<String, dynamic> sosmed;

  Member.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        nama = j['nama'],
        generasi = j['generasi'],
        tim = j['tim'],
        status = j['status'],
        fotoUrl = j['foto_url'],
        bio = j['bio'],
        ulangTahun = j['ulang_tahun'] == null ? null : DateTime.tryParse(j['ulang_tahun']),
        sosmed = Map<String, dynamic>.from(j['sosmed'] ?? {});
}

class Schedule {
  final String id, judul, jenis;
  final DateTime mulai;
  final String? lokasi, status, gambarUrl, deskripsi, anggota;

  Schedule.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        judul = j['judul'],
        jenis = j['jenis'],
        mulai = DateTime.parse(j['tanggal_mulai']).toLocal(),
        lokasi = j['lokasi'],
        status = j['status'],
        gambarUrl = j['gambar_url'],
        deskripsi = j['deskripsi'],
        anggota = j['anggota'];
}

class NewsItem {
  final String id, judul, sumber;
  final String? slug, konten, sumberUrl, gambarUrl;
  final DateTime tanggal;

  NewsItem.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        slug = j['slug'],
        judul = j['judul'],
        sumber = j['sumber'],
        konten = j['konten'],
        sumberUrl = j['sumber_url'],
        gambarUrl = j['gambar_url'],
        tanggal = DateTime.parse(j['tanggal']).toLocal();
}
