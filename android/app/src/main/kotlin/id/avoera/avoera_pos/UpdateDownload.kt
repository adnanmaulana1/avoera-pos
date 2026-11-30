package id.avoera.avoera_pos

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLongArray

/// Mesin unduh pembaruan BARU (v0.28.0, diminta Adnan
/// 2026-11-30: "harus parallel download, menggunakan
/// notifikasi, dan bisa berjalan di latar belakang —
/// pokoknya optimasi"). Unduhan tidak lagi hidup di dalam
/// dialog Dart (yang mati begitu aplikasi ditutup), tapi di
/// LAYANAN LATAR DEPAN Android ini:
///
/// - PARALEL: berkas dipecah 4 bagian, diunduh bersamaan
///   lewat permintaan Range (server GitHub mendukungnya —
///   terverifikasi 206 Partial Content). Tiap bagian bisa
///   DILANJUTKAN dari potongan yang sudah ada (berkas .part
///   tidak dibuang saat gagal/batal), dan tiap bagian mencoba
///   ulang sampai 3x sebelum menyerah. Server tanpa Range →
///   jatuh ke unduhan satu aliran (tetap di layanan ini).
/// - NOTIFIKASI: progres hidup di notifikasi sistem (persen,
///   MB, kecepatan) dengan tombol Batalkan; selesai →
///   notifikasi "siap dipasang" yang membuka pemasang saat
///   diketuk; gagal → notifikasi pemberitahuan.
/// - LATAR BELAKANG: layanan latar depan tidak dibunuh
///   sistem saat aplikasi ditutup / layar mati.
///
/// Progres juga disiarkan ke Dart lewat [StatusUnduhUpdate]
/// (kanal peristiwa 'avoera/update-events' di MainActivity)
/// supaya dialog di dalam aplikasi menampilkan angka yang
/// sama: persen, ukuran, kecepatan, sisa waktu.

/// Keadaan unduhan terakhir — dibaca Dart (metode 'status')
/// dan disiarkan ke pendengar setiap berubah.
object StatusUnduhUpdate {
    @Volatile var fase: String = "menganggur" // mengunduh | selesai | gagal | batal
    @Volatile var diterima: Long = 0
    @Volatile var total: Long = -1
    @Volatile var kecepatan: Long = 0
    @Volatile var path: String? = null
    @Volatile var pesan: String? = null
    @Volatile var kode: Int = -1
    @Volatile var batalDiminta: Boolean = false

    val pendengar = CopyOnWriteArrayList<(Map<String, Any?>) -> Unit>()
    private val handlerUtama = Handler(Looper.getMainLooper())

    fun peta(): Map<String, Any?> = mapOf(
        "fase" to fase,
        "diterima" to diterima,
        "total" to total,
        "kecepatan" to kecepatan,
        "path" to path,
        "pesan" to pesan,
        "kode" to kode,
    )

    fun siarkan() {
        val p = peta()
        handlerUtama.post { for (l in pendengar) l(p) }
    }
}

private const val ID_NOTIF_PROGRES = 7001
private const val ID_NOTIF_SELESAI = 7002
private const val KANAL_NOTIF = "avoera_update"
private const val AKSI_BATAL = "id.avoera.avoera_pos.BATAL_UNDUH"
const val EKSTRA_PASANG_PATH = "pasang_apk_path"

class LayananUnduhUpdate : Service() {
    @Volatile private var sedangJalan = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == AKSI_BATAL) {
            StatusUnduhUpdate.batalDiminta = true
            return START_STICKY
        }
        val url = intent?.getStringExtra("url")
        val kode = intent?.getIntExtra("kode", -1) ?: -1
        if (url.isNullOrEmpty() || kode < 0) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (sedangJalan && StatusUnduhUpdate.kode == kode && StatusUnduhUpdate.fase == "mengunduh") {
            return START_STICKY // unduhan yang sama sudah berjalan
        }
        buatKanalNotifikasi()
        startForeground(ID_NOTIF_PROGRES, notifProgres(0, -1, 0))
        sedangJalan = true
        StatusUnduhUpdate.apply {
            fase = "mengunduh"; diterima = 0; total = -1; kecepatan = 0
            path = null; pesan = null; this.kode = kode; batalDiminta = false
        }
        StatusUnduhUpdate.siarkan()
        Thread { jalankan(url, kode) }.start()
        return START_STICKY
    }

    // ---------- mesin unduh ----------

    private fun jalankan(url: String, kode: Int) {
        val berkasFinal = File(cacheDir, "avoera-$kode.apk")
        try {
            val (total, rangeOk) = probe(url)
            if (total > 0) {
                StatusUnduhUpdate.total = total
                StatusUnduhUpdate.siarkan()
            }
            var sukses = if (rangeOk && total > 1_000_000) {
                unduhParalel(url, kode, total, berkasFinal)
            } else {
                unduhSatuAliran(url, berkasFinal)
            }
            // Jalur paralel bisa gagal di tengah (server /
            // jaringan menolak potongan) — sebelum menyerah,
            // coba sekali lagi dengan satu aliran penuh.
            if (!sukses && !StatusUnduhUpdate.batalDiminta) {
                sukses = unduhSatuAliran(url, berkasFinal)
            }
            when {
                StatusUnduhUpdate.batalDiminta -> {
                    StatusUnduhUpdate.fase = "batal"
                    StatusUnduhUpdate.siarkan()
                    manajerNotif().cancel(ID_NOTIF_PROGRES)
                }
                sukses && periksaUtuh(berkasFinal, total) -> {
                    StatusUnduhUpdate.fase = "selesai"
                    StatusUnduhUpdate.path = berkasFinal.absolutePath
                    StatusUnduhUpdate.diterima = berkasFinal.length()
                    StatusUnduhUpdate.siarkan()
                    manajerNotif().cancel(ID_NOTIF_PROGRES)
                    manajerNotif().notify(ID_NOTIF_SELESAI, notifSelesai(berkasFinal))
                }
                else -> {
                    StatusUnduhUpdate.fase = "gagal"
                    StatusUnduhUpdate.pesan = "Unduhan terputus atau berkas tidak utuh."
                    StatusUnduhUpdate.siarkan()
                    manajerNotif().cancel(ID_NOTIF_PROGRES)
                    manajerNotif().notify(ID_NOTIF_SELESAI, notifGagal())
                }
            }
        } catch (e: Exception) {
            StatusUnduhUpdate.fase = "gagal"
            StatusUnduhUpdate.pesan = "${e.javaClass.simpleName}: ${e.message ?: "(tanpa pesan)"}"
            StatusUnduhUpdate.siarkan()
            try {
                manajerNotif().cancel(ID_NOTIF_PROGRES)
                manajerNotif().notify(ID_NOTIF_SELESAI, notifGagal())
            } catch (_: Exception) {
            }
        } finally {
            sedangJalan = false
            @Suppress("DEPRECATION")
            stopForeground(true)
            stopSelf()
        }
    }

    /// Coba Range 1 byte: (total, true) bila server mendukung
    /// unduhan sebagian; (contentLength, false) bila tidak.
    private fun probe(url: String): Pair<Long, Boolean> {
        val conn = buka(url)
        conn.setRequestProperty("Range", "bytes=0-0")
        val kodeHttp = conn.responseCode
        return if (kodeHttp == 206) {
            val rentang = conn.getHeaderField("Content-Range") ?: ""
            val total = rentang.substringAfterLast('/').toLongOrNull() ?: -1L
            conn.disconnect()
            Pair(total, total > 0)
        } else {
            val total = conn.contentLengthLong
            conn.disconnect()
            Pair(total, false)
        }
    }

    private fun buka(url: String): HttpURLConnection {
        val c = URL(url).openConnection() as HttpURLConnection
        c.connectTimeout = 20_000
        c.readTimeout = 30_000
        c.instanceFollowRedirects = true
        return c
    }

    private fun unduhParalel(url: String, kode: Int, total: Long, berkasFinal: File): Boolean {
        val jumlahJalur = 4
        val ukuranBagian = (total + jumlahJalur - 1) / jumlahJalur
        val folder = File(cacheDir, "update").apply { mkdirs() }
        val bagian = Array(jumlahJalur) { i ->
            val mulai = i * ukuranBagian
            val akhir = minOf(mulai + ukuranBagian, total) - 1
            Triple(mulai, akhir, File(folder, "avoera-$kode.part$i"))
        }
        val terunduh = AtomicLongArray(jumlahJalur)
        val gagal = AtomicBoolean(false)
        // Potongan lama dipakai lagi (lanjutkan, bukan ulang).
        for (i in bagian.indices) {
            val (mulai, akhir, f) = bagian[i]
            val seharusnya = akhir - mulai + 1
            var ada = if (f.exists()) f.length() else 0L
            if (ada > seharusnya) {
                f.delete()
                ada = 0
            }
            terunduh.set(i, ada)
        }
        val benang = bagian.mapIndexed { i, (mulai, akhir, f) ->
            Thread {
                val seharusnya = akhir - mulai + 1
                var percobaan = 0
                while (terunduh.get(i) < seharusnya && percobaan < 3 && !gagal.get() && !StatusUnduhUpdate.batalDiminta) {
                    percobaan++
                    var conn: HttpURLConnection? = null
                    try {
                        conn = buka(url)
                        val dari = mulai + terunduh.get(i)
                        conn.setRequestProperty("Range", "bytes=$dari-$akhir")
                        if (conn.responseCode != 206) {
                            gagal.set(true)
                            break
                        }
                        val raf = RandomAccessFile(f, "rw")
                        raf.seek(terunduh.get(i))
                        val buf = ByteArray(64 * 1024)
                        val aliran = conn.inputStream
                        while (true) {
                            if (StatusUnduhUpdate.batalDiminta) break
                            val n = aliran.read(buf)
                            if (n <= 0) break
                            raf.write(buf, 0, n)
                            terunduh.addAndGet(i, n.toLong())
                        }
                        raf.close()
                    } catch (e: Exception) {
                        // Putus di tengah: posisi terakhir dibaca
                        // ulang dari panjang berkas saat mencoba lagi.
                        try {
                            terunduh.set(i, if (f.exists()) f.length() else 0L)
                        } catch (_: Exception) {
                        }
                    } finally {
                        try {
                            conn?.disconnect()
                        } catch (_: Exception) {
                        }
                    }
                }
                if (terunduh.get(i) < seharusnya && !StatusUnduhUpdate.batalDiminta) gagal.set(true)
            }
        }
        // Pelapor progres: total terunduh + kecepatan (diratakan).
        fun jumlahTerunduh(): Long = (0 until jumlahJalur).sumOf { terunduh.get(it) }
        val pelapor = Thread {
            var sebelumnya = jumlahTerunduh()
            var waktuSebelumnya = System.currentTimeMillis()
            var kecepatanHalus = 0L
            while (benang.any { it.isAlive }) {
                Thread.sleep(500)
                val kini = jumlahTerunduh()
                val waktuKini = System.currentTimeMillis()
                val selisihWaktu = (waktuKini - waktuSebelumnya).coerceAtLeast(1)
                val instan = (kini - sebelumnya) * 1000 / selisihWaktu
                kecepatanHalus = if (kecepatanHalus == 0L) instan else (kecepatanHalus * 6 + instan * 4) / 10
                sebelumnya = kini
                waktuSebelumnya = waktuKini
                StatusUnduhUpdate.diterima = kini
                StatusUnduhUpdate.kecepatan = kecepatanHalus
                StatusUnduhUpdate.siarkan()
                perbaruiNotifProgres(kini, total, kecepatanHalus)
            }
        }
        benang.forEach { it.start() }
        pelapor.start()
        benang.forEach { it.join() }
        pelapor.join(2000)
        if (gagal.get() || StatusUnduhUpdate.batalDiminta) return false
        // Gabungkan potongan-potongan menjadi APK utuh.
        val keluaran = FileOutputStream(berkasFinal)
        val buf = ByteArray(256 * 1024)
        for ((_, _, f) in bagian) {
            val masukan = FileInputStream(f)
            while (true) {
                val n = masukan.read(buf)
                if (n <= 0) break
                keluaran.write(buf, 0, n)
            }
            masukan.close()
        }
        keluaran.close()
        for ((_, _, f) in bagian) f.delete()
        StatusUnduhUpdate.diterima = berkasFinal.length()
        StatusUnduhUpdate.siarkan()
        return true
    }

    private fun unduhSatuAliran(url: String, berkasFinal: File): Boolean {
        val conn = buka(url)
        if (conn.responseCode != 200) {
            conn.disconnect()
            return false
        }
        val total = conn.contentLengthLong
        if (total > 0) StatusUnduhUpdate.total = total
        val keluaran = FileOutputStream(berkasFinal)
        val buf = ByteArray(64 * 1024)
        var diterima = 0L
        var waktuSebelumnya = System.currentTimeMillis()
        var diterimaSebelumnya = 0L
        var kecepatanHalus = 0L
        var notifTerakhir = 0L
        val aliran = conn.inputStream
        while (true) {
            if (StatusUnduhUpdate.batalDiminta) break
            val n = aliran.read(buf)
            if (n <= 0) break
            keluaran.write(buf, 0, n)
            diterima += n
            val kini = System.currentTimeMillis()
            if (kini - notifTerakhir >= 500) {
                val selisihWaktu = (kini - waktuSebelumnya).coerceAtLeast(1)
                val instan = (diterima - diterimaSebelumnya) * 1000 / selisihWaktu
                kecepatanHalus = if (kecepatanHalus == 0L) instan else (kecepatanHalus * 6 + instan * 4) / 10
                waktuSebelumnya = kini
                diterimaSebelumnya = diterima
                notifTerakhir = kini
                StatusUnduhUpdate.diterima = diterima
                StatusUnduhUpdate.kecepatan = kecepatanHalus
                StatusUnduhUpdate.siarkan()
                perbaruiNotifProgres(diterima, StatusUnduhUpdate.total, kecepatanHalus)
            }
        }
        keluaran.close()
        conn.disconnect()
        return !StatusUnduhUpdate.batalDiminta
    }

    private fun periksaUtuh(berkas: File, total: Long): Boolean {
        if (!berkas.exists() || berkas.length() <= 0) return false
        if (total > 0 && berkas.length() != total) return false
        val masukan = FileInputStream(berkas)
        val kepala = ByteArray(2)
        val n = masukan.read(kepala)
        masukan.close()
        // APK = ZIP: wajib diawali 'PK'.
        return n == 2 && kepala[0] == 0x50.toByte() && kepala[1] == 0x4B.toByte()
    }

    // ---------- notifikasi ----------

    private fun manajerNotif(): NotificationManager =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun buatKanalNotifikasi() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val kanal = NotificationChannel(KANAL_NOTIF, "Pembaruan aplikasi", NotificationManager.IMPORTANCE_LOW)
            kanal.description = "Progres unduhan pembaruan Avorea POS"
            manajerNotif().createNotificationChannel(kanal)
        }
    }

    private fun intentBatal(): PendingIntent {
        val intent = Intent(this, LayananUnduhUpdate::class.java).setAction(AKSI_BATAL)
        val bendera = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getService(this, 3, intent, bendera)
    }

    private fun notifProgres(diterima: Long, total: Long, kecepatan: Long): Notification {
        val persen = if (total > 0) (diterima * 100 / total).toInt() else 0
        val teks = if (total > 0) {
            "${formatMb(diterima)} dari ${formatMb(total)}" + if (kecepatan > 0) " · ${formatMb(kecepatan)}/dtk" else ""
        } else {
            "Menyiapkan…"
        }
        return NotificationCompat.Builder(this, KANAL_NOTIF)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle("Mengunduh pembaruan Avorea")
            .setContentText(teks)
            .setProgress(100, persen, total <= 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Batalkan", intentBatal())
            .build()
    }

    private fun perbaruiNotifProgres(diterima: Long, total: Long, kecepatan: Long) {
        try {
            manajerNotif().notify(ID_NOTIF_PROGRES, notifProgres(diterima, total, kecepatan))
        } catch (_: Exception) {
        }
    }

    private fun notifSelesai(berkas: File): Notification {
        val intent = Intent(this, MainActivity::class.java).apply {
            putExtra(EKSTRA_PASANG_PATH, berkas.absolutePath)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val bendera = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val ketuk = PendingIntent.getActivity(this, 4, intent, bendera)
        return NotificationCompat.Builder(this, KANAL_NOTIF)
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle("Pembaruan siap dipasang")
            .setContentText("Ketuk untuk memasang versi baru Avorea.")
            .setAutoCancel(true)
            .setContentIntent(ketuk)
            .build()
    }

    private fun notifGagal(): Notification {
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val bendera = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val ketuk = PendingIntent.getActivity(this, 5, intent, bendera)
        return NotificationCompat.Builder(this, KANAL_NOTIF)
            .setSmallIcon(android.R.drawable.stat_notify_error)
            .setContentTitle("Unduhan pembaruan gagal")
            .setContentText("Buka Avorea untuk mencoba lagi — unduhan dilanjutkan dari posisi terakhir.")
            .setAutoCancel(true)
            .setContentIntent(ketuk)
            .build()
    }

    private fun formatMb(b: Long): String {
        if (b < 0) return "…"
        val mb = b / 1_000_000.0
        return if (mb >= 1) String.format("%.1f MB", mb).replace('.', ',') else "${(b / 1000)} KB"
    }
}

/// Buka pemasang Android untuk APK hasil unduhan — dipakai
/// jalur ketuk notifikasi "siap dipasang" (MainActivity
/// meneruskan path dari intent). Langkahnya meniru kanal
/// 'avoera/installer' yang sudah teruji (cek izin → halaman
/// izin; FileProvider dengan cadangan salin ke cacheDir;
/// ACTION_VIEW lalu ACTION_INSTALL_PACKAGE), tanpa pelaporan
/// galat bertingkat karena di jalur ini tidak ada dialog yang
/// menampilkannya.
fun bukaPemasangDariNotifikasi(context: Context, path: String) {
    try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !context.packageManager.canRequestPackageInstalls()) {
            context.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${context.packageName}"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            return
        }
        val otoritas = "${context.packageName}.fileprovider"
        val uri = try {
            FileProvider.getUriForFile(context, otoritas, File(path))
        } catch (e: Exception) {
            val asal = File(path)
            val salinan = File(context.cacheDir, asal.name)
            asal.copyTo(salinan, overwrite = true)
            FileProvider.getUriForFile(context, otoritas, salinan)
        }
        try {
            context.startActivity(
                Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, "application/vnd.android.package-archive")
                    addCategory(Intent.CATEGORY_DEFAULT)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            )
        } catch (e: Exception) {
            context.startActivity(
                Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                    setDataAndType(uri, "application/vnd.android.package-archive")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            )
        }
    } catch (_: Exception) {
        // Jalur notifikasi bersifat tambahan — kegagalan di
        // sini tidak boleh menjatuhkan aplikasi; pengguna
        // masih bisa memasang dari dialog di dalam aplikasi.
    }
}
