double _toDouble(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}

int _toInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

class UserModel {
  final int id;
  final String nama;
  final String email;
  final String role;
  final TeknisiProfile? teknisi;
  final PelangganProfile? pelanggan;

  const UserModel({
    required this.id,
    required this.nama,
    required this.email,
    required this.role,
    this.teknisi,
    this.pelanggan,
  });

  bool get isSuperadmin => role == 'superadmin';
  bool get isAdmin => role == 'superadmin' || role == 'admin_operasional';
  bool get isTeknisi => role == 'teknisi';
  bool get isPelanggan => role == 'pelanggan';

  String get firstName => nama.trim().split(' ').first;

  String get roleDisplay {
    switch (role) {
      case 'superadmin':
        return 'Superadmin';
      case 'admin_operasional':
        return 'Admin Operasional';
      case 'teknisi':
        return 'Teknisi Lapangan';
      case 'pelanggan':
        return 'Pelanggan';
      default:
        return role;
    }
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: _toInt(json['id']),
      nama: (json['nama'] ?? json['name'] ?? '-').toString(),
      email: (json['email'] ?? '-').toString(),
      role: (json['role'] ?? 'pelanggan').toString(),
      teknisi: json['teknisi'] is Map<String, dynamic>
          ? TeknisiProfile.fromJson(json['teknisi'] as Map<String, dynamic>)
          : null,
      pelanggan: json['pelanggan'] is Map<String, dynamic>
          ? PelangganProfile.fromJson(json['pelanggan'] as Map<String, dynamic>)
          : null,
    );
  }
}

class TeknisiProfile {
  final int id;
  final int idUser;
  final String kodeTeknisi;
  final String noHp;
  final String statusDuty;
  final int kuotaIzinTahunan;
  final WilayahModel? wilayahDefault;

  const TeknisiProfile({
    required this.id,
    required this.idUser,
    required this.kodeTeknisi,
    required this.noHp,
    required this.statusDuty,
    this.kuotaIzinTahunan = 12,
    this.wilayahDefault,
  });

  factory TeknisiProfile.fromJson(Map<String, dynamic> json) {
    final id = _toInt(json['id']);
    return TeknisiProfile(
      id: id,
      idUser: _toInt(json['id_user']),
      kodeTeknisi: (json['kode_teknisi'] ?? 'TK-${id.toString().padLeft(3, '0')}').toString(),
      noHp: (json['no_hp'] ?? '-').toString(),
      statusDuty: (json['status_duty'] ?? 'off_duty').toString(),
      kuotaIzinTahunan: _toInt(json['kuota_izin_tahunan'], 12),
      wilayahDefault: json['wilayah_default'] is Map<String, dynamic>
          ? WilayahModel.fromJson(json['wilayah_default'] as Map<String, dynamic>)
          : null,
    );
  }
}

class PelangganProfile {
  final int id;
  final int idUser;
  final String alamat;
  final double? latitude;
  final double? longitude;
  final int idWilayah;
  final int idPaket;
  final String statusLangganan;
  final WilayahModel? wilayah;
  final PaketModel? paket;

  const PelangganProfile({
    required this.id,
    required this.idUser,
    required this.alamat,
    this.latitude,
    this.longitude,
    required this.idWilayah,
    required this.idPaket,
    required this.statusLangganan,
    this.wilayah,
    this.paket,
  });

  factory PelangganProfile.fromJson(Map<String, dynamic> json) {
    return PelangganProfile(
      id: _toInt(json['id']),
      idUser: _toInt(json['id_user']),
      alamat: (json['alamat'] ?? '-').toString(),
      latitude: json['latitude'] != null ? _toDouble(json['latitude']) : null,
      longitude: json['longitude'] != null ? _toDouble(json['longitude']) : null,
      idWilayah: _toInt(json['id_wilayah']),
      idPaket: _toInt(json['id_paket']),
      statusLangganan: (json['status_langganan'] ?? 'aktif').toString(),
      wilayah: json['wilayah'] is Map<String, dynamic>
          ? WilayahModel.fromJson(json['wilayah'] as Map<String, dynamic>)
          : null,
      paket: json['paket'] is Map<String, dynamic>
          ? PaketModel.fromJson(json['paket'] as Map<String, dynamic>)
          : null,
    );
  }
}

class CustomerOptionModel {
  final int id;
  final String nama;
  final String alamat;
  final String wilayah;
  final String paket;

  const CustomerOptionModel({
    required this.id,
    required this.nama,
    required this.alamat,
    required this.wilayah,
    required this.paket,
  });

  factory CustomerOptionModel.fromJson(Map<String, dynamic> json) {
    return CustomerOptionModel(
      id: _toInt(json['id']),
      nama: (json['nama'] ?? '-').toString(),
      alamat: (json['alamat'] ?? '-').toString(),
      wilayah: (json['wilayah'] ?? '-').toString(),
      paket: (json['paket'] ?? '-').toString(),
    );
  }
}

class WilayahModel {
  final int id;
  final String namaWilayah;
  final double latitude;
  final double longitude;
  final int radiusMeter;

  const WilayahModel({
    required this.id,
    required this.namaWilayah,
    required this.latitude,
    required this.longitude,
    required this.radiusMeter,
  });

  factory WilayahModel.fromJson(Map<String, dynamic> json) {
    return WilayahModel(
      id: _toInt(json['id']),
      namaWilayah: (json['nama_wilayah'] ?? '-').toString(),
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      radiusMeter: _toInt(json['radius_meter'], 500),
    );
  }
}

class PaketModel {
  final int id;
  final String namaPaket;
  final int kecepatanMbps;
  final double harga;

  const PaketModel({
    required this.id,
    required this.namaPaket,
    required this.kecepatanMbps,
    required this.harga,
  });

  factory PaketModel.fromJson(Map<String, dynamic> json) {
    return PaketModel(
      id: _toInt(json['id']),
      namaPaket: (json['nama_paket'] ?? '-').toString(),
      kecepatanMbps: _toInt(json['kecepatan_mbps']),
      harga: _toDouble(json['harga']),
    );
  }
}

class ShiftModel {
  final int id;
  final String namaShift;
  final String jamMulai;
  final String jamSelesai;

  const ShiftModel({
    required this.id,
    required this.namaShift,
    required this.jamMulai,
    required this.jamSelesai,
  });

  String get jamMulaiShort => jamMulai.length >= 5 ? jamMulai.substring(0, 5) : jamMulai;
  String get jamSelesaiShort => jamSelesai.length >= 5 ? jamSelesai.substring(0, 5) : jamSelesai;
  String get shortLabel => namaShift.replaceAll('Shift ', '');

  factory ShiftModel.fromJson(Map<String, dynamic> json) {
    return ShiftModel(
      id: _toInt(json['id']),
      namaShift: (json['nama_shift'] ?? '-').toString(),
      jamMulai: (json['jam_mulai'] ?? '07:00').toString(),
      jamSelesai: (json['jam_selesai'] ?? '15:00').toString(),
    );
  }
}

class ScheduleModel {
  final int id;
  final int idTeknisi;
  final int idShift;
  final int idWilayah;
  final String tanggal;
  final String namaTeknisi;
  final ShiftModel? shift;
  final WilayahModel? wilayah;

  const ScheduleModel({
    required this.id,
    required this.idTeknisi,
    required this.idShift,
    required this.idWilayah,
    required this.tanggal,
    required this.namaTeknisi,
    this.shift,
    this.wilayah,
  });

  factory ScheduleModel.fromJson(Map<String, dynamic> json) {
    final tek = json['teknisi'] as Map<String, dynamic>?;
    final usr = tek?['user'] as Map<String, dynamic>?;
    return ScheduleModel(
      id: _toInt(json['id']),
      idTeknisi: _toInt(json['id_teknisi']),
      idShift: _toInt(json['id_shift']),
      idWilayah: _toInt(json['id_wilayah']),
      tanggal: (json['tanggal'] ?? '').toString(),
      namaTeknisi: (usr?['nama'] ?? 'Teknisi #${json['id_teknisi']}').toString(),
      shift: json['shift'] is Map<String, dynamic>
          ? ShiftModel.fromJson(json['shift'] as Map<String, dynamic>)
          : null,
      wilayah: json['wilayah'] is Map<String, dynamic>
          ? WilayahModel.fromJson(json['wilayah'] as Map<String, dynamic>)
          : null,
    );
  }
}

class ScheduleConflictModel {
  final int idTeknisi;
  final String namaTeknisi;
  final String tanggal;
  final String shifts;
  final List<int> scheduleIds;

  const ScheduleConflictModel({
    required this.idTeknisi,
    required this.namaTeknisi,
    required this.tanggal,
    required this.shifts,
    required this.scheduleIds,
  });

  factory ScheduleConflictModel.fromJson(Map<String, dynamic> json) {
    return ScheduleConflictModel(
      idTeknisi: _toInt(json['id_teknisi']),
      namaTeknisi: (json['nama_teknisi'] ?? '-').toString(),
      tanggal: (json['tanggal'] ?? '').toString(),
      shifts: (json['shifts'] ?? '-').toString(),
      scheduleIds: (json['schedule_ids'] as List? ?? []).map((e) => _toInt(e)).toList(),
    );
  }
}

class AttendanceModel {
  final int id;
  final int idTeknisi;
  final String kodeTeknisi;
  final String namaTeknisi;
  final String noHpTeknisi;
  final String tanggal;
  final String? jamMasuk;
  final String? jamKeluar;
  final double? latMasuk;
  final double? longMasuk;
  final double? akurasiGpsMasuk;
  final int? jarakMasukMeter;
  final String? fotoMasukUrl;
  final double? latKeluar;
  final double? longKeluar;
  final double? akurasiGpsKeluar;
  final int? jarakKeluarMeter;
  final String? fotoKeluarUrl;
  final int batasRadiusMeter;
  final bool? dalamRadius;
  final bool terindikasiFakeGps;
  final int terlambatMenit;
  final String infoPerangkat;
  final String statusKehadiran;
  final String statusVerifikasi;
  final String? alasanPenolakan;
  final String? namaVerifikator;
  final String? alasanKoreksi;
  final String? namaPengubah;
  final String? waktuPerubahan;
  final WilayahModel? wilayahTugas;
  final ShiftModel? shiftTugas;

  const AttendanceModel({
    required this.id,
    required this.idTeknisi,
    required this.kodeTeknisi,
    required this.namaTeknisi,
    required this.noHpTeknisi,
    required this.tanggal,
    this.jamMasuk,
    this.jamKeluar,
    this.latMasuk,
    this.longMasuk,
    this.akurasiGpsMasuk,
    this.jarakMasukMeter,
    this.fotoMasukUrl,
    this.latKeluar,
    this.longKeluar,
    this.akurasiGpsKeluar,
    this.jarakKeluarMeter,
    this.fotoKeluarUrl,
    this.batasRadiusMeter = 500,
    this.dalamRadius,
    this.terindikasiFakeGps = false,
    this.terlambatMenit = 0,
    this.infoPerangkat = 'Android 14 · v2.3.0',
    required this.statusKehadiran,
    required this.statusVerifikasi,
    this.alasanPenolakan,
    this.namaVerifikator,
    this.alasanKoreksi,
    this.namaPengubah,
    this.waktuPerubahan,
    this.wilayahTugas,
    this.shiftTugas,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    final tek = json['teknisi'] as Map<String, dynamic>?;
    final usr = tek?['user'] as Map<String, dynamic>?;
    final verif = json['verifikator'] as Map<String, dynamic>?;
    final editor = json['pengubah'] as Map<String, dynamic>?;
    final jadwal = json['jadwal_hari_ini'] as Map<String, dynamic>?;
    final defaultWil = tek?['wilayah_default'] as Map<String, dynamic>?;
    final idTek = _toInt(json['id_teknisi']);

    return AttendanceModel(
      id: _toInt(json['id']),
      idTeknisi: idTek,
      kodeTeknisi: (tek?['kode_teknisi'] ?? 'TK-${idTek.toString().padLeft(3, '0')}').toString(),
      namaTeknisi: (usr?['nama'] ?? 'Teknisi #$idTek').toString(),
      noHpTeknisi: (tek?['no_hp'] ?? '-').toString(),
      tanggal: (json['tanggal'] ?? '').toString(),
      jamMasuk: json['jam_masuk']?.toString(),
      jamKeluar: json['jam_keluar']?.toString(),
      latMasuk: json['lat_masuk'] != null ? _toDouble(json['lat_masuk']) : null,
      longMasuk: json['long_masuk'] != null ? _toDouble(json['long_masuk']) : null,
      akurasiGpsMasuk: json['akurasi_gps_masuk'] != null ? _toDouble(json['akurasi_gps_masuk']) : null,
      jarakMasukMeter: json['jarak_masuk_meter'] != null ? _toInt(json['jarak_masuk_meter']) : null,
      fotoMasukUrl: json['foto_masuk_url']?.toString(),
      latKeluar: json['lat_keluar'] != null ? _toDouble(json['lat_keluar']) : null,
      longKeluar: json['long_keluar'] != null ? _toDouble(json['long_keluar']) : null,
      akurasiGpsKeluar: json['akurasi_gps_keluar'] != null ? _toDouble(json['akurasi_gps_keluar']) : null,
      jarakKeluarMeter: json['jarak_keluar_meter'] != null ? _toInt(json['jarak_keluar_meter']) : null,
      fotoKeluarUrl: json['foto_keluar_url']?.toString(),
      batasRadiusMeter: _toInt(json['batas_radius_meter'], 500),
      dalamRadius: json['dalam_radius'] is bool ? json['dalam_radius'] as bool : null,
      terindikasiFakeGps: json['terindikasi_fake_gps'] == true || json['terindikasi_fake_gps'] == 1,
      terlambatMenit: _toInt(json['terlambat_menit']),
      infoPerangkat: (json['info_perangkat'] ?? 'Android 14 · v2.3.0').toString(),
      statusKehadiran: (json['status_kehadiran'] ?? 'hadir').toString(),
      statusVerifikasi: (json['status_verifikasi'] ?? 'menunggu').toString(),
      alasanPenolakan: json['alasan_penolakan']?.toString(),
      namaVerifikator: verif?['nama']?.toString(),
      alasanKoreksi: json['alasan_koreksi']?.toString(),
      namaPengubah: editor?['nama']?.toString(),
      waktuPerubahan: json['waktu_perubahan']?.toString(),
      wilayahTugas: jadwal?['wilayah'] is Map<String, dynamic>
          ? WilayahModel.fromJson(jadwal!['wilayah'] as Map<String, dynamic>)
          : (defaultWil != null ? WilayahModel.fromJson(defaultWil) : null),
      shiftTugas: jadwal?['shift'] is Map<String, dynamic>
          ? ShiftModel.fromJson(jadwal!['shift'] as Map<String, dynamic>)
          : null,
    );
  }
}

class UnrecordedTechnicianRow {
  final int idTeknisi;
  final String kodeTeknisi;
  final String namaTeknisi;
  final WilayahModel? wilayah;
  final ShiftModel? shift;

  const UnrecordedTechnicianRow({
    required this.idTeknisi,
    required this.kodeTeknisi,
    required this.namaTeknisi,
    this.wilayah,
    this.shift,
  });

  factory UnrecordedTechnicianRow.fromJson(Map<String, dynamic> json) {
    return UnrecordedTechnicianRow(
      idTeknisi: _toInt(json['id_teknisi']),
      kodeTeknisi: (json['kode_teknisi'] ?? '-').toString(),
      namaTeknisi: (json['nama_teknisi'] ?? '-').toString(),
      wilayah: json['wilayah'] is Map<String, dynamic>
          ? WilayahModel.fromJson(json['wilayah'] as Map<String, dynamic>)
          : null,
      shift: json['shift'] is Map<String, dynamic>
          ? ShiftModel.fromJson(json['shift'] as Map<String, dynamic>)
          : null,
    );
  }
}

class LeaveRequestModel {
  final int id;
  final int idTeknisi;
  final String kodeTeknisi;
  final String namaTeknisi;
  final String jenis;
  final String tglMulai;
  final String tglSelesai;
  final int durasiHari;
  final int kuotaTotal;
  final int sisaKuotaIzin;
  final String wilayahNama;
  final String shiftNama;
  final String dampakJadwal;
  final String alasan;
  final String? lampiranUrl;
  final String? lampiranNama;
  final int? lampiranUkuran;
  final String status;
  final String? alasanPenolakan;
  final bool izinkanAjukanUlang;
  final String? namaPemroses;
  final String? createdAt;

  const LeaveRequestModel({
    required this.id,
    required this.idTeknisi,
    required this.kodeTeknisi,
    required this.namaTeknisi,
    required this.jenis,
    required this.tglMulai,
    required this.tglSelesai,
    this.durasiHari = 1,
    this.kuotaTotal = 12,
    this.sisaKuotaIzin = 10,
    this.wilayahNama = '-',
    this.shiftNama = 'Shift Pagi',
    this.dampakJadwal = '',
    required this.alasan,
    this.lampiranUrl,
    this.lampiranNama,
    this.lampiranUkuran,
    required this.status,
    this.alasanPenolakan,
    this.izinkanAjukanUlang = true,
    this.namaPemroses,
    this.createdAt,
  });

  factory LeaveRequestModel.fromJson(Map<String, dynamic> json) {
    final tek = json['teknisi'] as Map<String, dynamic>?;
    final usr = tek?['user'] as Map<String, dynamic>?;
    final proc = json['pemroses'] as Map<String, dynamic>?;
    final idTek = _toInt(json['id_teknisi']);
    return LeaveRequestModel(
      id: _toInt(json['id']),
      idTeknisi: idTek,
      kodeTeknisi: (tek?['kode_teknisi'] ?? 'TK-${idTek.toString().padLeft(3, '0')}').toString(),
      namaTeknisi: (usr?['nama'] ?? 'Teknisi #$idTek').toString(),
      jenis: (json['jenis'] ?? 'izin').toString(),
      tglMulai: (json['tgl_mulai'] ?? '').toString(),
      tglSelesai: (json['tgl_selesai'] ?? '').toString(),
      durasiHari: _toInt(json['durasi_hari'], 1),
      kuotaTotal: _toInt(json['kuota_total'], 12),
      sisaKuotaIzin: _toInt(json['sisa_kuota_izin'], 10),
      wilayahNama: (json['wilayah_nama'] ?? '-').toString(),
      shiftNama: (json['shift_nama'] ?? 'Shift Pagi').toString(),
      dampakJadwal: (json['dampak_jadwal'] ?? '').toString(),
      alasan: (json['alasan'] ?? '').toString(),
      lampiranUrl: json['lampiran_url']?.toString(),
      lampiranNama: json['lampiran_nama']?.toString(),
      lampiranUkuran: json['lampiran_ukuran'] != null ? _toInt(json['lampiran_ukuran']) : null,
      status: (json['status'] ?? 'menunggu').toString(),
      alasanPenolakan: json['alasan_penolakan']?.toString(),
      izinkanAjukanUlang: json['izinkan_ajukan_ulang'] != false,
      namaPemroses: proc?['nama']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}

class TechnicianAvailableModel {
  final int id;
  final String kodeTeknisi;
  final String nama;
  final String email;
  final String noHp;
  final String statusDuty;
  final bool isOnDutyToday;
  final int tiketAktifCount;
  final double? jarakKm;
  final bool terdekat;
  final String? alasanTidakTersedia;
  final double? latitude;
  final double? longitude;
  final double? akurasiGps;
  final String? statusKehadiranHariIni;
  final String? wilayahHariIni;
  final int? wilayahDefaultId;

  const TechnicianAvailableModel({
    required this.id,
    required this.kodeTeknisi,
    required this.nama,
    required this.email,
    required this.noHp,
    required this.statusDuty,
    required this.isOnDutyToday,
    this.tiketAktifCount = 0,
    this.jarakKm,
    this.terdekat = false,
    this.alasanTidakTersedia,
    this.latitude,
    this.longitude,
    this.akurasiGps,
    this.statusKehadiranHariIni,
    this.wilayahHariIni,
    this.wilayahDefaultId,
  });

  factory TechnicianAvailableModel.fromJson(Map<String, dynamic> json) {
    final coord = json['koordinat_terakhir'] as Map<String, dynamic>?;
    final abs = json['absensi_hari_ini'] as Map<String, dynamic>?;
    final jadwal = json['jadwal_hari_ini'] as Map<String, dynamic>?;
    final wil = (jadwal?['wilayah'] ?? json['wilayah_default']) as Map<String, dynamic>?;
    final defWil = json['wilayah_default'] as Map<String, dynamic>?;
    final id = _toInt(json['id']);
    return TechnicianAvailableModel(
      id: id,
      kodeTeknisi: (json['kode_teknisi'] ?? 'TK-${id.toString().padLeft(3, '0')}').toString(),
      nama: (json['nama'] ?? '-').toString(),
      email: (json['email'] ?? '-').toString(),
      noHp: (json['no_hp'] ?? '-').toString(),
      statusDuty: (json['status_duty'] ?? 'off_duty').toString(),
      isOnDutyToday: json['is_on_duty_today'] == true,
      tiketAktifCount: _toInt(json['tiket_aktif_count']),
      jarakKm: json['jarak_km'] != null ? _toDouble(json['jarak_km']) : null,
      terdekat: json['terdekat'] == true,
      alasanTidakTersedia: json['alasan_tidak_tersedia']?.toString(),
      latitude: coord != null ? _toDouble(coord['latitude']) : null,
      longitude: coord != null ? _toDouble(coord['longitude']) : null,
      akurasiGps: coord?['akurasi_gps'] != null ? _toDouble(coord!['akurasi_gps']) : null,
      statusKehadiranHariIni: abs?['status_kehadiran']?.toString(),
      wilayahHariIni: wil?['nama_wilayah']?.toString(),
      wilayahDefaultId: defWil != null ? _toInt(defWil['id']) : null,
    );
  }
}

class TicketTimelineItem {
  final String tahap;
  final String? waktu;
  final String aktor;

  const TicketTimelineItem({
    required this.tahap,
    this.waktu,
    required this.aktor,
  });

  factory TicketTimelineItem.fromJson(Map<String, dynamic> json) {
    return TicketTimelineItem(
      tahap: (json['tahap'] ?? '-').toString(),
      waktu: json['waktu']?.toString(),
      aktor: (json['aktor'] ?? '-').toString(),
    );
  }
}

class TicketModel {
  final int id;
  final String nomorTiket;
  final int idPelanggan;
  final int? idTeknisi;
  final String namaPelanggan;
  final String alamatPelanggan;
  final String wilayahPelanggan;
  final String paketPelanggan;
  final String? namaTeknisi;
  final String jenis;
  final String judul;
  final String prioritas;
  final int slaTargetMenit;
  final String deskripsi;
  final String status;
  final int menungguMenit;
  final int? responseTimeMenit;
  final int? resolutionTimeMenit;
  final bool slaBreached;
  final String? waktuDibuat;
  final String? waktuDitugaskan;
  final String? waktuMulai;
  final String? waktuSelesai;
  final String? fotoBuktiUrl;
  final String? catatanPenyelesaian;
  final List<TicketTimelineItem> riwayat;

  const TicketModel({
    required this.id,
    required this.nomorTiket,
    required this.idPelanggan,
    this.idTeknisi,
    required this.namaPelanggan,
    required this.alamatPelanggan,
    required this.wilayahPelanggan,
    this.paketPelanggan = '-',
    this.namaTeknisi,
    required this.jenis,
    required this.judul,
    this.prioritas = 'sedang',
    this.slaTargetMenit = 45,
    required this.deskripsi,
    required this.status,
    this.menungguMenit = 0,
    this.responseTimeMenit,
    this.resolutionTimeMenit,
    this.slaBreached = false,
    this.waktuDibuat,
    this.waktuDitugaskan,
    this.waktuMulai,
    this.waktuSelesai,
    this.fotoBuktiUrl,
    this.catatanPenyelesaian,
    this.riwayat = const [],
  });

  factory TicketModel.fromJson(Map<String, dynamic> json) {
    final pel = json['pelanggan'] as Map<String, dynamic>?;
    final pelUsr = pel?['user'] as Map<String, dynamic>?;
    final pelWil = pel?['wilayah'] as Map<String, dynamic>?;
    final pelPkg = pel?['paket'] as Map<String, dynamic>?;
    final tek = json['teknisi'] as Map<String, dynamic>?;
    final tekUsr = tek?['user'] as Map<String, dynamic>?;

    final jenis = (json['jenis'] ?? 'gangguan').toString();
    final judulRaw = json['judul']?.toString();
    final fallbackTitle = jenis == 'gangguan'
        ? 'Gangguan koneksi'
        : jenis[0].toUpperCase() + jenis.substring(1);

    return TicketModel(
      id: _toInt(json['id']),
      nomorTiket: (json['nomor_tiket'] ?? '-').toString(),
      idPelanggan: _toInt(json['id_pelanggan']),
      idTeknisi: json['id_teknisi'] != null ? _toInt(json['id_teknisi']) : null,
      namaPelanggan: (pelUsr?['nama'] ?? 'Pelanggan #${json['id_pelanggan']}').toString(),
      alamatPelanggan: (pel?['alamat'] ?? '-').toString(),
      wilayahPelanggan: (pelWil?['nama_wilayah'] ?? '-').toString(),
      paketPelanggan: (pelPkg?['nama_paket'] ?? '-').toString(),
      namaTeknisi: tekUsr?['nama']?.toString(),
      jenis: jenis,
      judul: (judulRaw != null && judulRaw.isNotEmpty) ? judulRaw : fallbackTitle,
      prioritas: (json['prioritas'] ?? 'sedang').toString(),
      slaTargetMenit: _toInt(json['sla_target_menit'], 45),
      deskripsi: (json['deskripsi'] ?? '').toString(),
      status: (json['status'] ?? 'baru').toString(),
      menungguMenit: _toInt(json['menunggu_menit']),
      responseTimeMenit: json['response_time_menit'] != null ? _toInt(json['response_time_menit']) : null,
      resolutionTimeMenit: json['resolution_time_menit'] != null ? _toInt(json['resolution_time_menit']) : null,
      slaBreached: json['sla_breached'] == true,
      waktuDibuat: json['waktu_dibuat']?.toString(),
      waktuDitugaskan: json['waktu_ditugaskan']?.toString(),
      waktuMulai: json['waktu_mulai']?.toString(),
      waktuSelesai: json['waktu_selesai']?.toString(),
      fotoBuktiUrl: json['foto_bukti_url']?.toString(),
      catatanPenyelesaian: json['catatan_penyelesaian']?.toString(),
      riwayat: (json['riwayat'] as List? ?? [])
          .map((e) => TicketTimelineItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class BillModel {
  final int id;
  final int idPelanggan;
  final String namaPelanggan;
  final String namaPaket;
  final String namaWilayah;
  final String periode;
  final double jumlah;
  final String jatuhTempo;
  final String status;
  final String? metodeBayarTerakhir;
  final String? waktuBayarTerakhir;

  const BillModel({
    required this.id,
    required this.idPelanggan,
    required this.namaPelanggan,
    required this.namaPaket,
    required this.namaWilayah,
    required this.periode,
    required this.jumlah,
    required this.jatuhTempo,
    required this.status,
    this.metodeBayarTerakhir,
    this.waktuBayarTerakhir,
  });

  factory BillModel.fromJson(Map<String, dynamic> json) {
    final pel = json['pelanggan'] as Map<String, dynamic>?;
    final pelUsr = pel?['user'] as Map<String, dynamic>?;
    final paket = pel?['paket'] as Map<String, dynamic>?;
    final wil = pel?['wilayah'] as Map<String, dynamic>?;
    final txList = json['transaksi'] as List?;
    final lastTx = (txList != null && txList.isNotEmpty)
        ? txList.last as Map<String, dynamic>
        : null;

    return BillModel(
      id: _toInt(json['id']),
      idPelanggan: _toInt(json['id_pelanggan']),
      namaPelanggan: (pelUsr?['nama'] ?? 'Pelanggan #${json['id_pelanggan']}').toString(),
      namaPaket: (paket?['nama_paket'] ?? '-').toString(),
      namaWilayah: (wil?['nama_wilayah'] ?? '-').toString(),
      periode: (json['periode'] ?? '-').toString(),
      jumlah: _toDouble(json['jumlah']),
      jatuhTempo: (json['jatuh_tempo'] ?? '-').toString(),
      status: (json['status'] ?? 'belum_bayar').toString(),
      metodeBayarTerakhir: lastTx?['metode_bayar']?.toString(),
      waktuBayarTerakhir: lastTx?['waktu_bayar']?.toString(),
    );
  }
}

class DashboardNotificationItem {
  final String tipe;
  final String judul;
  final String subjudul;
  final String route;

  const DashboardNotificationItem({
    required this.tipe,
    required this.judul,
    required this.subjudul,
    required this.route,
  });

  factory DashboardNotificationItem.fromJson(Map<String, dynamic> json) {
    return DashboardNotificationItem(
      tipe: (json['tipe'] ?? '').toString(),
      judul: (json['judul'] ?? '').toString(),
      subjudul: (json['subjudul'] ?? '').toString(),
      route: (json['route'] ?? '/admin/home').toString(),
    );
  }
}

class DashboardSummaryModel {
  final String serverTimeWib;
  final String serverDate;
  final int teknisiHadir;
  final int totalTeknisi;
  final int tidakHadir;
  final int persenHadir;
  final int hadir;
  final int izin;
  final int sakit;
  final int alpha;
  final int belumMulai;
  final double? pembayaranMasuk;
  final double? totalTagihanBulanIni;
  final int? persenPembayaran;
  final int tiketBaru;
  final int tiketDikerjakan;
  final int tiketSelesaiBulanIni;
  final int menungguVerifikasi;
  final int menungguTerlamaMenit;
  final int lokasiPalsuCount;
  final String? lokasiPalsuNama;
  final String? lokasiPalsuJam;
  final int pengajuanIzinCount;
  final int pengajuanSakitCount;
  final int pengajuanIzinBiasaCount;
  final int tiketBelumDitugaskan;
  final int tiketMelewatiRespons;
  final int pengajuanPaketCount;
  final List<DashboardNotificationItem> notifications;

  const DashboardSummaryModel({
    this.serverTimeWib = '--:-- WIB',
    this.serverDate = '',
    this.teknisiHadir = 0,
    this.totalTeknisi = 0,
    this.tidakHadir = 0,
    this.persenHadir = 0,
    this.hadir = 0,
    this.izin = 0,
    this.sakit = 0,
    this.alpha = 0,
    this.belumMulai = 0,
    this.pembayaranMasuk,
    this.totalTagihanBulanIni,
    this.persenPembayaran,
    this.tiketBaru = 0,
    this.tiketDikerjakan = 0,
    this.tiketSelesaiBulanIni = 0,
    this.menungguVerifikasi = 0,
    this.menungguTerlamaMenit = 0,
    this.lokasiPalsuCount = 0,
    this.lokasiPalsuNama,
    this.lokasiPalsuJam,
    this.pengajuanIzinCount = 0,
    this.pengajuanSakitCount = 0,
    this.pengajuanIzinBiasaCount = 0,
    this.tiketBelumDitugaskan = 0,
    this.tiketMelewatiRespons = 0,
    this.pengajuanPaketCount = 0,
    this.notifications = const [],
  });

  factory DashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    final keh = json['kehadiran_hari_ini'] as Map<String, dynamic>? ?? {};
    final bay = json['pembayaran_bulan_ini'] as Map<String, dynamic>?;
    final tik = json['tiket_ringkasan'] as Map<String, dynamic>? ?? {};
    final tind = json['perlu_tindakan'] as Map<String, dynamic>? ?? {};
    final fakeLatest = tind['lokasi_palsu_terbaru'] as Map<String, dynamic>?;

    return DashboardSummaryModel(
      serverTimeWib: (json['server_time_wib'] ?? '--:-- WIB').toString(),
      serverDate: (json['server_date'] ?? '').toString(),
      teknisiHadir: _toInt(json['teknisi_hadir']),
      totalTeknisi: _toInt(json['total_teknisi']),
      tidakHadir: _toInt(json['tidak_hadir']),
      persenHadir: _toInt(json['persen_hadir']),
      hadir: _toInt(keh['hadir']),
      izin: _toInt(keh['izin']),
      sakit: _toInt(keh['sakit']),
      alpha: _toInt(keh['alpha']),
      belumMulai: _toInt(keh['belum_mulai']),
      pembayaranMasuk: bay != null ? _toDouble(bay['masuk']) : null,
      totalTagihanBulanIni: bay != null ? _toDouble(bay['total_tagihan']) : null,
      persenPembayaran: bay != null ? _toInt(bay['persen']) : null,
      tiketBaru: _toInt(tik['baru']),
      tiketDikerjakan: _toInt(tik['dikerjakan']),
      tiketSelesaiBulanIni: _toInt(tik['selesai_bulan_ini']),
      menungguVerifikasi: _toInt(tind['menunggu_verifikasi']),
      menungguTerlamaMenit: _toInt(tind['menunggu_terlama_menit']),
      lokasiPalsuCount: _toInt(tind['lokasi_terindikasi_palsu']),
      lokasiPalsuNama: fakeLatest?['nama']?.toString(),
      lokasiPalsuJam: fakeLatest?['jam']?.toString(),
      pengajuanIzinCount: _toInt(tind['pengajuan_izin']),
      pengajuanSakitCount: _toInt(tind['pengajuan_sakit']),
      pengajuanIzinBiasaCount: _toInt(tind['pengajuan_izin_biasa']),
      tiketBelumDitugaskan: _toInt(tind['tiket_belum_ditugaskan']),
      tiketMelewatiRespons: _toInt(tind['tiket_melewati_respons']),
      pengajuanPaketCount: _toInt(tind['pengajuan_paket']),
      notifications: (json['notifications'] as List? ?? [])
          .map((e) => DashboardNotificationItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class TechnicianPerformanceModel {
  final int idTeknisi;
  final String kodeTeknisi;
  final String namaTeknisi;
  final String wilayah;
  final String statusDuty;
  final int totalTiket;
  final int tiketSelesai;
  final double avgResponseMinutes;
  final double avgResolutionMinutes;
  final double dalamSlaPersen;
  final double kehadiranPersen;
  final int terlambatKali;

  const TechnicianPerformanceModel({
    required this.idTeknisi,
    this.kodeTeknisi = '-',
    required this.namaTeknisi,
    this.wilayah = '-',
    required this.statusDuty,
    required this.totalTiket,
    required this.tiketSelesai,
    required this.avgResponseMinutes,
    required this.avgResolutionMinutes,
    this.dalamSlaPersen = 100,
    this.kehadiranPersen = 100,
    this.terlambatKali = 0,
  });

  factory TechnicianPerformanceModel.fromJson(Map<String, dynamic> json) {
    return TechnicianPerformanceModel(
      idTeknisi: _toInt(json['id_teknisi']),
      kodeTeknisi: (json['kode_teknisi'] ?? '-').toString(),
      namaTeknisi: (json['nama_teknisi'] ?? '-').toString(),
      wilayah: (json['wilayah'] ?? '-').toString(),
      statusDuty: (json['status_duty'] ?? 'off_duty').toString(),
      totalTiket: _toInt(json['total_tiket']),
      tiketSelesai: _toInt(json['tiket_selesai']),
      avgResponseMinutes: _toDouble(json['avg_response_time_minutes']),
      avgResolutionMinutes: _toDouble(json['avg_resolution_time_minutes']),
      dalamSlaPersen: _toDouble(json['dalam_sla_persen'], 100),
      kehadiranPersen: _toDouble(json['kehadiran_persen'], 100),
      terlambatKali: _toInt(json['terlambat_kali']),
    );
  }
}

class WeeklyResponsePoint {
  final String label;
  final double avgMinutes;

  const WeeklyResponsePoint({required this.label, required this.avgMinutes});

  factory WeeklyResponsePoint.fromJson(Map<String, dynamic> json) {
    return WeeklyResponsePoint(
      label: (json['label'] ?? '').toString(),
      avgMinutes: _toDouble(json['avg_minutes']),
    );
  }
}

class TicketCategoryCompare {
  final String kategori;
  final int sebelumnya;
  final int saatIni;

  const TicketCategoryCompare({
    required this.kategori,
    required this.sebelumnya,
    required this.saatIni,
  });

  factory TicketCategoryCompare.fromJson(Map<String, dynamic> json) {
    return TicketCategoryCompare(
      kategori: (json['kategori'] ?? '').toString(),
      sebelumnya: _toInt(json['sebelumnya']),
      saatIni: _toInt(json['saat_ini']),
    );
  }
}

class PaymentMethodStat {
  final String metode;
  final int jumlahTransaksi;
  final int persentase;
  final double totalNominal;
  final double rataRataHariLunas;

  const PaymentMethodStat({
    required this.metode,
    required this.jumlahTransaksi,
    required this.persentase,
    required this.totalNominal,
    required this.rataRataHariLunas,
  });

  factory PaymentMethodStat.fromJson(Map<String, dynamic> json) {
    return PaymentMethodStat(
      metode: (json['metode'] ?? '-').toString(),
      jumlahTransaksi: _toInt(json['jumlah_transaksi']),
      persentase: _toInt(json['persentase']),
      totalNominal: _toDouble(json['total_nominal']),
      rataRataHariLunas: _toDouble(json['rata_rata_hari_lunas']),
    );
  }
}

class PackageRevenueStat {
  final int idPaket;
  final String namaPaket;
  final int jumlahPelanggan;
  final double tarifBulan;
  final double totalTagihan;
  final double totalTerbayar;
  final double persenLunas;

  const PackageRevenueStat({
    required this.idPaket,
    required this.namaPaket,
    required this.jumlahPelanggan,
    required this.tarifBulan,
    required this.totalTagihan,
    required this.totalTerbayar,
    required this.persenLunas,
  });

  factory PackageRevenueStat.fromJson(Map<String, dynamic> json) {
    return PackageRevenueStat(
      idPaket: _toInt(json['id_paket']),
      namaPaket: (json['nama_paket'] ?? '-').toString(),
      jumlahPelanggan: _toInt(json['jumlah_pelanggan']),
      tarifBulan: _toDouble(json['tarif_bulan']),
      totalTagihan: _toDouble(json['total_tagihan']),
      totalTerbayar: _toDouble(json['total_terbayar']),
      persenLunas: _toDouble(json['persen_lunas']),
    );
  }
}

class MonthlyFinanceModel {
  final String periode;
  final double pendapatanLunas;
  final double piutangBelumBayar;
  final int totalTagihan;
  final int jumlahLunas;

  const MonthlyFinanceModel({
    required this.periode,
    required this.pendapatanLunas,
    required this.piutangBelumBayar,
    required this.totalTagihan,
    required this.jumlahLunas,
  });

  factory MonthlyFinanceModel.fromJson(Map<String, dynamic> json) {
    return MonthlyFinanceModel(
      periode: (json['periode'] ?? '-').toString(),
      pendapatanLunas: _toDouble(json['pendapatan_lunas']),
      piutangBelumBayar: _toDouble(json['piutang_belum_bayar']),
      totalTagihan: _toInt(json['total_tagihan']),
      jumlahLunas: _toInt(json['jumlah_lunas']),
    );
  }
}

class RegionalAnalysisItem {
  final int idWilayah;
  final String namaWilayah;
  final double latitude;
  final double longitude;
  final int totalPelanggan;
  final int pelangganAktif;
  final int pelangganTunggakan;
  final int pelangganBerhenti;
  final int jumlahGangguan;
  final double gangguanPer100;
  final int avgResponseTimeMinutes;
  final double totalTunggakan;
  final int jumlahTagihanTunggakan;
  final double churnRate;
  final int jumlahTeknisi;
  final int rasioTeknisi;
  final String levelPeringatan;
  final String? pesanPeringatan;

  const RegionalAnalysisItem({
    required this.idWilayah,
    required this.namaWilayah,
    this.latitude = -7.31,
    this.longitude = 112.78,
    required this.totalPelanggan,
    required this.pelangganAktif,
    required this.pelangganTunggakan,
    required this.pelangganBerhenti,
    required this.jumlahGangguan,
    this.gangguanPer100 = 0,
    this.avgResponseTimeMinutes = 40,
    required this.totalTunggakan,
    required this.jumlahTagihanTunggakan,
    required this.churnRate,
    this.jumlahTeknisi = 1,
    this.rasioTeknisi = 10,
    required this.levelPeringatan,
    this.pesanPeringatan,
  });

  factory RegionalAnalysisItem.fromJson(Map<String, dynamic> json) {
    return RegionalAnalysisItem(
      idWilayah: _toInt(json['id_wilayah']),
      namaWilayah: (json['nama_wilayah'] ?? '-').toString(),
      latitude: _toDouble(json['latitude'], -7.31),
      longitude: _toDouble(json['longitude'], 112.78),
      totalPelanggan: _toInt(json['total_pelanggan']),
      pelangganAktif: _toInt(json['pelanggan_aktif']),
      pelangganTunggakan: _toInt(json['pelanggan_tunggakan']),
      pelangganBerhenti: _toInt(json['pelanggan_berhenti']),
      jumlahGangguan: _toInt(json['jumlah_gangguan']),
      gangguanPer100: _toDouble(json['gangguan_per_100']),
      avgResponseTimeMinutes: _toInt(json['avg_response_time_minutes'], 40),
      totalTunggakan: _toDouble(json['total_tunggakan']),
      jumlahTagihanTunggakan: _toInt(json['jumlah_tagihan_tunggakan']),
      churnRate: _toDouble(json['churn_rate']),
      jumlahTeknisi: _toInt(json['jumlah_teknisi'], 1),
      rasioTeknisi: _toInt(json['rasio_teknisi'], 10),
      levelPeringatan: (json['level_peringatan'] ?? 'normal').toString(),
      pesanPeringatan: json['pesan_peringatan']?.toString(),
    );
  }
}

class RegionalInsightItem {
  final String tipe; // danger, warning, success
  final String judul;
  final String deskripsi;

  const RegionalInsightItem({
    required this.tipe,
    required this.judul,
    required this.deskripsi,
  });

  factory RegionalInsightItem.fromJson(Map<String, dynamic> json) {
    return RegionalInsightItem(
      tipe: (json['tipe'] ?? 'warning').toString(),
      judul: (json['judul'] ?? '').toString(),
      deskripsi: (json['deskripsi'] ?? '').toString(),
    );
  }
}

class PackageRequestModel {
  final int id;
  final int idPelanggan;
  final String namaPelanggan;
  final String wilayahPelanggan;
  final String alamatPelanggan;
  final PaketModel? paketLama;
  final PaketModel? paketBaru;
  final String tipe;
  final String? catatan;
  final String status;
  final String? alasanPenolakan;
  final String? namaPemroses;
  final int? idTiketInstalasi;
  final String? nomorTiketInstalasi;
  final String? createdAt;

  const PackageRequestModel({
    required this.id,
    required this.idPelanggan,
    required this.namaPelanggan,
    required this.wilayahPelanggan,
    required this.alamatPelanggan,
    this.paketLama,
    this.paketBaru,
    required this.tipe,
    this.catatan,
    required this.status,
    this.alasanPenolakan,
    this.namaPemroses,
    this.idTiketInstalasi,
    this.nomorTiketInstalasi,
    this.createdAt,
  });

  factory PackageRequestModel.fromJson(Map<String, dynamic> json) {
    final pel = json['pelanggan'] as Map<String, dynamic>?;
    final usr = pel?['user'] as Map<String, dynamic>?;
    final wil = pel?['wilayah'] as Map<String, dynamic>?;
    final proc = json['pemroses'] as Map<String, dynamic>?;
    final tiket = json['tiket_instalasi'] as Map<String, dynamic>?;
    return PackageRequestModel(
      id: _toInt(json['id']),
      idPelanggan: _toInt(json['id_pelanggan']),
      namaPelanggan: (usr?['nama'] ?? 'Pelanggan #${json['id_pelanggan']}').toString(),
      wilayahPelanggan: (wil?['nama_wilayah'] ?? '-').toString(),
      alamatPelanggan: (pel?['alamat'] ?? '-').toString(),
      paketLama: json['paket_lama'] is Map<String, dynamic>
          ? PaketModel.fromJson(json['paket_lama'] as Map<String, dynamic>)
          : null,
      paketBaru: json['paket_baru'] is Map<String, dynamic>
          ? PaketModel.fromJson(json['paket_baru'] as Map<String, dynamic>)
          : null,
      tipe: (json['tipe'] ?? 'upgrade').toString(),
      catatan: json['catatan']?.toString(),
      status: (json['status'] ?? 'menunggu').toString(),
      alasanPenolakan: json['alasan_penolakan']?.toString(),
      namaPemroses: proc?['nama']?.toString(),
      idTiketInstalasi: json['id_tiket_instalasi'] != null ? _toInt(json['id_tiket_instalasi']) : null,
      nomorTiketInstalasi: tiket?['nomor_tiket']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}

class AppNotificationModel {
  final int id;
  final String tipe;
  final String judul;
  final String pesan;
  final String? routeTujuan;
  final String? namaPengirim;
  final String? dibacaPada;
  final String? createdAt;

  const AppNotificationModel({
    required this.id,
    required this.tipe,
    required this.judul,
    required this.pesan,
    this.routeTujuan,
    this.namaPengirim,
    this.dibacaPada,
    this.createdAt,
  });

  bool get isUnread => dibacaPada == null || dibacaPada!.isEmpty;

  factory AppNotificationModel.fromJson(Map<String, dynamic> json) {
    final sender = json['pengirim'] as Map<String, dynamic>?;
    return AppNotificationModel(
      id: _toInt(json['id']),
      tipe: (json['tipe'] ?? 'instruksi').toString(),
      judul: (json['judul'] ?? '').toString(),
      pesan: (json['pesan'] ?? '').toString(),
      routeTujuan: json['route_tujuan']?.toString(),
      namaPengirim: sender?['nama']?.toString(),
      dibacaPada: json['dibaca_pada']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}

class RecipientUserModel {
  final int id;
  final String nama;
  final String email;
  final String role;
  final String subtitle;

  const RecipientUserModel({
    required this.id,
    required this.nama,
    required this.email,
    required this.role,
    required this.subtitle,
  });

  factory RecipientUserModel.fromJson(Map<String, dynamic> json) {
    return RecipientUserModel(
      id: _toInt(json['id']),
      nama: (json['nama'] ?? '-').toString(),
      email: (json['email'] ?? '-').toString(),
      role: (json['role'] ?? '-').toString(),
      subtitle: (json['subtitle'] ?? '-').toString(),
    );
  }
}
