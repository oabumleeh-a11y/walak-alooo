flutter create --platforms=android --org com.walakalooo --project-name walak_alooo app
for f in sounds/*.mpeg clips/*.mpeg; do if [ -f "$f" ]; then mv "$f" "${f%.mpeg}.mp3"; fi; done
for f in clips/*; do if [ -f "$f" ]; then n=$(basename "$f"); c="c$(printf %s "$n" | md5sum | cut -c1-8).${n##*.}"; mv "$f" "clips/$c"; echo "$c|${n%.*}" >> names.tmp; fi; done
if [ -f names.tmp ]; then mv names.tmp clips/names.txt; fi
ls sounds clips stickers || true
cp main.dart app/lib/main.dart
rm -rf app/test
sed -i 's/android:label="[^"]*"/android:label="ولك الووو"/' app/android/app/src/main/AndroidManifest.xml
sed -i '/<manifest/a <uses-permission android:name="android.permission.INTERNET"/>' app/android/app/src/main/AndroidManifest.xml
sed -i '/<manifest/a <uses-permission android:name="android.permission.RECORD_AUDIO"/>' app/android/app/src/main/AndroidManifest.xml
sed -i '/<manifest/a <uses-permission android:name="android.permission.READ_CONTACTS"/>' app/android/app/src/main/AndroidManifest.xml
for P in CAMERA MODIFY_AUDIO_SETTINGS USE_FULL_SCREEN_INTENT VIBRATE REQUEST_IGNORE_BATTERY_OPTIMIZATIONS ACCESS_NETWORK_STATE BLUETOOTH BLUETOOTH_CONNECT CHANGE_NETWORK_STATE; do
  sed -i "/<manifest/a <uses-permission android:name=\"android.permission.$P\"/>" app/android/app/src/main/AndroidManifest.xml
done
sed -i 's/<application/<application android:allowBackup="false" android:fullBackupContent="false"/' app/android/app/src/main/AndroidManifest.xml
sed -i '/<manifest/a <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>' app/android/app/src/main/AndroidManifest.xml
echo '<resources><string name="google_app_id">1:99013971560:android:1903e68456ee3da55c75dd</string><string name="gcm_defaultSenderId">99013971560</string><string name="google_api_key">AIzaSyCxTJ1yd2At-ZKW8Tx9i4bn8ykrwJpD8OM</string><string name="project_id">walak-alooo</string><string name="google_storage_bucket">walak-alooo.firebasestorage.app</string></resources>' > app/android/app/src/main/res/values/firebase.xml
RES=app/android/app/src/main/res
mkdir -p $RES/drawable $RES/raw
echo '<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24"><path android:fillColor="#FFFFFFFF" android:pathData="M20,2H4c-1.1,0 -1.99,0.9 -1.99,2L2,22l4,-4h14c1.1,0 2,-0.9 2,-2V4c0,-1.1 -0.9,-2 -2,-2zM6,9h12v2H6zM6,12h8v2H6zM6,6h12v2H6z"/></vector>' > $RES/drawable/ic_notify.xml
sed -i 's#</application>#<meta-data android:name="com.google.firebase.messaging.default_notification_icon" android:resource="@drawable/ic_notify"/><meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="walak"/><meta-data android:name="com.google.mlkit.vision.DEPENDENCIES" android:value="subject_segment"/></application>#' app/android/app/src/main/AndroidManifest.xml
echo '<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@raw/*,@drawable/ic_notify"/>' > $RES/raw/keep.xml
if [ -f sounds/notify.mp3 ]; then cp sounds/notify.mp3 $RES/raw/notify.mp3; fi
if [ -f sounds/call.mp3 ]; then cp sounds/call.mp3 $RES/raw/call.mp3; fi
cat > app/android/app/src/main/kotlin/com/walakalooo/walak_alooo/MainActivity.kt <<'KOTLIN'
package com.walakalooo.walak_alooo

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.media.AudioAttributes
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private var callExtras: Map<String, Any>? = null
    private var toneResult: MethodChannel.Result? = null
    private var tonePlayer: android.media.Ringtone? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 4412) return
        val pending = toneResult ?: return
        toneResult = null
        val picked: Uri? = if (resultCode == android.app.Activity.RESULT_OK && data != null)
            data.getParcelableExtra<Uri>(android.media.RingtoneManager.EXTRA_RINGTONE_PICKED_URI) else null
        if (picked == null) {
            pending.success(null)
            return
        }
        val title = try {
            android.media.RingtoneManager.getRingtone(this, picked)?.getTitle(this) ?: "نغمة الهاتف"
        } catch (e: Exception) { "نغمة الهاتف" }
        pending.success(mapOf("uri" to picked.toString(), "title" to title))
    }

    private fun takeCallExtras(intent: Intent?) {
        val id = intent?.getStringExtra("callId") ?: return
        val decline = intent.getBooleanExtra("decline", false)
        val locked = getSystemService(android.app.KeyguardManager::class.java).isKeyguardLocked
        callExtras = mapOf("callId" to id, "accept" to intent.getBooleanExtra("accept", false),
            "decline" to decline, "locked" to locked,
            "peer" to (intent.getStringExtra("peer") ?: ""),
            "name" to (intent.getStringExtra("name") ?: ""),
            "video" to intent.getBooleanExtra("video", false))
        Diag.add(this, "تم فتح الشاشة بسبب مكالمة (قفل=" + locked + ", رفض=" + decline + ")")
        intent.removeExtra("callId")
        intent.removeExtra("accept")
        intent.removeExtra("decline")
        intent.removeExtra("peer")
        intent.removeExtra("name")
        intent.removeExtra("video")
        if (decline) {
            getSystemService(NotificationManager::class.java).cancel(("call_" + id).hashCode())
            return
        }
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
    }

    private fun markVisible(on: Boolean) {
        getSharedPreferences("walak_notifications", MODE_PRIVATE).edit()
            .putBoolean("app_visible", on).apply()
    }

    override fun onStart() {
        super.onStart()
        markVisible(true)
    }

    override fun onStop() {
        markVisible(false)
        super.onStop()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        takeCallExtras(intent)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        takeCallExtras(intent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel("walak", "ولك الووو", NotificationManager.IMPORTANCE_HIGH)
            if (resources.getIdentifier("notify", "raw", packageName) != 0) {
                val usage = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).build()
                channel.setSound(Uri.parse("android.resource://$packageName/raw/notify"), usage)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "walak/media")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "info" -> info(call.argument<String>("path")!!, call.argument<Int>("at") ?: 0, result)
                        "compress" -> compress(
                            call.argument<String>("input")!!, call.argument<String>("output")!!,
                            call.argument<Int>("start"), call.argument<Int>("end"), result)
                        "save" -> result.success(save(
                            call.argument<String>("path")!!, call.argument<String>("name")!!,
                            call.argument<Boolean>("open") == true))
                        "contacts" -> {
                            if (androidx.core.content.ContextCompat.checkSelfPermission(
                                    this, android.Manifest.permission.READ_CONTACTS) ==
                                android.content.pm.PackageManager.PERMISSION_GRANTED) {
                                readContacts(result)
                            } else {
                                pendingContacts = result
                                androidx.core.app.ActivityCompat.requestPermissions(
                                    this, arrayOf(android.Manifest.permission.READ_CONTACTS), 4411)
                            }
                        }
                        "sms" -> {
                            val number = call.argument<String>("number") ?: ""
                            val sms = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:" + Uri.encode(number)))
                            sms.putExtra("sms_body", call.argument<String>("body") ?: "")
                            startActivity(sms)
                            result.success(null)
                        }
                        "hasPendingCall" -> result.success(callExtras != null)
                        "diag" -> {
                            Diag.add(this, call.argument<String>("text") ?: "")
                            result.success(null)
                        }
                        "getDiag" -> result.success(Diag.read(this))
                        "clearDiag" -> {
                            Diag.clear(this)
                            result.success(null)
                        }
                        "callReadiness" -> {
                            val nm = getSystemService(NotificationManager::class.java)
                            val pm = getSystemService(android.os.PowerManager::class.java)
                            val m = HashMap<String, Any>()
                            m["notifications"] = nm.areNotificationsEnabled()
                            m["fullScreen"] = if (Build.VERSION.SDK_INT >= 34) nm.canUseFullScreenIntent() else true
                            m["battery"] = pm.isIgnoringBatteryOptimizations(packageName)
                            m["mic"] = checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) ==
                                android.content.pm.PackageManager.PERMISSION_GRANTED
                            m["camera"] = checkSelfPermission(android.Manifest.permission.CAMERA) ==
                                android.content.pm.PackageManager.PERMISSION_GRANTED
                            result.success(m)
                        }
                        "openSettings" -> {
                            val kind = call.argument<String>("kind") ?: "app"
                            val pkg = Uri.parse("package:" + packageName)
                            try {
                                when (kind) {
                                    "notifications" -> startActivity(
                                        Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                            .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName))
                                    "fullscreen" -> startActivity(
                                        if (Build.VERSION.SDK_INT >= 34)
                                            Intent(android.provider.Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, pkg)
                                        else Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg))
                                    "battery" -> startActivity(
                                        Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, pkg))
                                    "permissions" -> requestPermissions(arrayOf(
                                        android.Manifest.permission.RECORD_AUDIO,
                                        android.Manifest.permission.CAMERA), 4413)
                                    else -> startActivity(
                                        Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg))
                                }
                            } catch (e: Exception) {
                                try {
                                    startActivity(Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg))
                                } catch (e2: Exception) {}
                            }
                            result.success(null)
                        }
                        "callEnded" -> {
                            if (Build.VERSION.SDK_INT >= 27) {
                                setShowWhenLocked(false)
                                setTurnScreenOn(false)
                            }
                            result.success(null)
                        }
                        "openCallPermissions" -> {
                            try {
                                val uri = Uri.parse("package:" + packageName)
                                val intent = if (Build.VERSION.SDK_INT >= 34)
                                    Intent(android.provider.Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, uri)
                                else Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, uri)
                                startActivity(intent)
                            } catch (e: Exception) {
                                try {
                                    startActivity(Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                        Uri.parse("package:" + packageName)))
                                } catch (e2: Exception) {}
                            }
                            result.success(null)
                        }
                        "pickTone" -> {
                            val intent = Intent(android.media.RingtoneManager.ACTION_RINGTONE_PICKER)
                            intent.putExtra(android.media.RingtoneManager.EXTRA_RINGTONE_TYPE,
                                android.media.RingtoneManager.TYPE_RINGTONE)
                            intent.putExtra(android.media.RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                            intent.putExtra(android.media.RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                            val current = call.argument<String>("current") ?: ""
                            if (current.isNotEmpty()) {
                                intent.putExtra(android.media.RingtoneManager.EXTRA_RINGTONE_EXISTING_URI,
                                    Uri.parse(current))
                            }
                            toneResult = result
                            startActivityForResult(intent, 4412)
                        }
                        "playTone" -> {
                            try {
                                tonePlayer?.stop()
                                val r = android.media.RingtoneManager.getRingtone(
                                    this, Uri.parse(call.argument<String>("uri") ?: ""))
                                if (Build.VERSION.SDK_INT >= 28) r.isLooping = true
                                r.play()
                                tonePlayer = r
                            } catch (e: Exception) {}
                            result.success(null)
                        }
                        "stopTone" -> {
                            try { tonePlayer?.stop() } catch (e: Exception) {}
                            tonePlayer = null
                            result.success(null)
                        }
                        "setCallTone" -> {
                            getSharedPreferences("walak_notifications", MODE_PRIVATE).edit()
                                .putString("call_tone_uri", call.argument<String>("uri") ?: "").apply()
                            result.success(null)
                        }
                        "addCustomTone" -> {
                            var made: String? = null
                            try {
                                if (Build.VERSION.SDK_INT >= 29) {
                                    val path = call.argument<String>("path") ?: ""
                                    val ext = path.substringAfterLast('.', "mp3").lowercase()
                                    val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "audio/mpeg"
                                    val prefs = getSharedPreferences("walak_notifications", MODE_PRIVATE)
                                    val old = prefs.getString("custom_tone_media", "") ?: ""
                                    if (old.isNotEmpty()) {
                                        try { contentResolver.delete(Uri.parse(old), null, null) } catch (e: Exception) {}
                                    }
                                    val values = ContentValues().apply {
                                        put(MediaStore.Audio.Media.DISPLAY_NAME, "walak_call_" + System.currentTimeMillis() + "." + ext)
                                        put(MediaStore.Audio.Media.MIME_TYPE, mime)
                                        put(MediaStore.Audio.Media.IS_RINGTONE, 1)
                                        put(MediaStore.Audio.Media.RELATIVE_PATH, "Ringtones/Walak")
                                    }
                                    val target = contentResolver.insert(
                                        MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY), values)
                                    if (target != null) {
                                        contentResolver.openOutputStream(target)?.use { out ->
                                            File(path).inputStream().use { it.copyTo(out) }
                                        }
                                        prefs.edit().putString("custom_tone_media", target.toString()).apply()
                                        made = target.toString()
                                    }
                                }
                            } catch (e: Exception) { made = null }
                            result.success(made)
                        }
                        "pendingCall" -> {
                            val x = callExtras
                            callExtras = null
                            result.success(x)
                        }
                        "wasDeclined" -> {
                            val id = call.argument<String>("callId") ?: ""
                            result.success(getSharedPreferences("walak_notifications", MODE_PRIVATE)
                                .getBoolean("declined_call_$id", false))
                        }
                        "cancelCall" -> {
                            val id = call.argument<String>("callId") ?: ""
                            getSystemService(NotificationManager::class.java)
                                .cancel(("call_" + id).hashCode())
                            result.success(null)
                        }
                        "shareText" -> {
                            val send = Intent(Intent.ACTION_SEND)
                            send.type = "text/plain"
                            send.putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: "")
                            startActivity(Intent.createChooser(send, null))
                            result.success(null)
                        }
                        "clearNotification" -> {
                            val sender = call.argument<String>("sender") ?: ""
                            getSystemService(android.app.NotificationManager::class.java)
                                .cancel(sender.hashCode())
                            getSharedPreferences("walak_notifications", MODE_PRIVATE)
                                .edit().remove("pending_$sender").apply()
                            result.success(null)
                        }
                        "getDeletedMessageIds" -> {
                            val sender = call.argument<String>("sender") ?: ""
                            if (!sender.matches(Regex("[A-Za-z0-9]+"))) {
                                result.success(emptyList<String>())
                            } else {
                                val prefix = "deleted_message_${sender}_"
                                val prefs = getSharedPreferences("walak_notifications", MODE_PRIVATE)
                                val ids = prefs.all.keys
                                    .filter { it.startsWith(prefix) }
                                    .map { it.removePrefix(prefix) }
                                result.success(ids)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("media", e.message, null)
                }
            }
    }

    private var pendingContacts: MethodChannel.Result? = null

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 4411) {
            val waiting = pendingContacts
            pendingContacts = null
            if (waiting != null) {
                if (grantResults.isNotEmpty() &&
                    grantResults[0] == android.content.pm.PackageManager.PERMISSION_GRANTED) {
                    readContacts(waiting)
                } else {
                    waiting.success(null)
                }
            }
        }
    }

    // Names and numbers from the phone's contacts. They never leave the phone as they are.
    private fun readContacts(result: MethodChannel.Result) {
        thread {
            val list = ArrayList<HashMap<String, String>>()
            try {
                val cursor = contentResolver.query(
                    android.provider.ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                    arrayOf(
                        android.provider.ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                        android.provider.ContactsContract.CommonDataKinds.Phone.NUMBER),
                    null, null, null)
                cursor?.use {
                    while (it.moveToNext()) {
                        val item = HashMap<String, String>()
                        item["name"] = it.getString(0) ?: ""
                        item["phone"] = it.getString(1) ?: ""
                        list.add(item)
                    }
                }
            } catch (e: Exception) {
            }
            runOnUiThread { result.success(list) }
        }
    }

    // Length of a video and a small picture of it.
    private fun info(path: String, at: Int, result: MethodChannel.Result) {
        thread {
            val reader = MediaMetadataRetriever()
            var ms = 0
            var thumb: ByteArray? = null
            try {
                reader.setDataSource(path)
                ms = reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toIntOrNull() ?: 0
                val frame = reader.getFrameAtTime(at * 1000L)
                if (frame != null) {
                    val scale = minOf(1f, 320f / maxOf(frame.width, frame.height))
                    val small = Bitmap.createScaledBitmap(
                        frame, (frame.width * scale).toInt(), (frame.height * scale).toInt(), true)
                    val out = ByteArrayOutputStream()
                    small.compress(Bitmap.CompressFormat.JPEG, 60, out)
                    thumb = out.toByteArray()
                }
            } catch (e: Exception) {
            } finally {
                reader.release()
            }
            runOnUiThread { result.success(mapOf("ms" to ms, "thumb" to thumb)) }
        }
    }

    private fun compress(input: String, output: String, start: Int?, end: Int?, result: MethodChannel.Result) {
        val reader = MediaMetadataRetriever()
        reader.setDataSource(input)
        var width = reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 0
        var height = reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 0
        val turn = reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
        reader.release()
        if (turn == 90 || turn == 270) width = height.also { height = width }

        // Make the short side 480, never bigger than the original.
        val short = minOf(width, height)
        val target = if (short > 480) (height * 480 / short) / 2 * 2 else height / 2 * 2
        val trim = start != null && end != null
        // A trimmed video is always re-encoded so that its size comes down.
        val effects = if ((short > 480 || trim) && target > 0)
            Effects(listOf(), listOf(Presentation.createForHeight(target))) else Effects.EMPTY
        val source = MediaItem.Builder().setUri(Uri.fromFile(File(input)))
        if (start != null && end != null) {
            source.setClippingConfiguration(
                MediaItem.ClippingConfiguration.Builder()
                    .setStartPositionMs(start.toLong())
                    .setEndPositionMs(end.toLong())
                    .build())
        }
        val item = EditedMediaItem.Builder(source.build())
            .setEffects(effects)
            .build()
        val encoder = DefaultEncoderFactory.Builder(this)
            .setRequestedVideoEncoderSettings(VideoEncoderSettings.Builder().setBitrate(800_000).build())
            .build()
        Transformer.Builder(this)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .setEncoderFactory(encoder)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    result.success(true)
                }

                override fun onError(
                    composition: Composition,
                    exportResult: ExportResult,
                    exportException: ExportException
                ) {
                    result.error("compress", exportException.message, null)
                }
            })
            .build()
            .start(item, output)
    }

    // Copies a received file to Downloads and, if asked, opens it.
    private fun save(path: String, name: String, open: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < 29) throw Exception("needs Android 10")
        val ending = name.substringAfterLast('.', "").lowercase()
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ending) ?: "application/octet-stream"
        val values = ContentValues()
        values.put(MediaStore.MediaColumns.DISPLAY_NAME, name)
        values.put(MediaStore.MediaColumns.MIME_TYPE, mime)
        val target = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw Exception("no place to save")
        contentResolver.openOutputStream(target)!!.use { out ->
            File(path).inputStream().use { it.copyTo(out) }
        }
        if (!open) return false
        return try {
            startActivity(Intent(Intent.ACTION_VIEW)
                .setDataAndType(target, mime)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
            true
        } catch (e: Exception) {
            false
        }
    }
}
KOTLIN
cat > app/android/app/src/main/kotlin/com/walakalooo/walak_alooo/Notify.kt <<'KOTLIN'
package com.walakalooo.walak_alooo

import android.app.ActivityManager
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.drawable.Icon
import android.os.Build
import java.io.File
import org.json.JSONArray
import org.json.JSONObject

class Notify : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val notificationPrefs = context.getSharedPreferences(
            "walak_notifications", Context.MODE_PRIVATE
        )
        val action = intent.getStringExtra("action")

        if (action == "call") {
            Diag.add(context, "وصل إشعار مكالمة من السيرفر")
            showCall(context, intent, notificationPrefs)
            ackCall(context, intent)
            return
        }
        if (action == "call_cancel") {
            val id = intent.getStringExtra("callId") ?: return
            Diag.add(context, "وصل إلغاء المكالمة")
            // Remembered, so a call push that arrives after its cancellation is never shown.
            notificationPrefs.edit().putLong("cancelled_call_$id", System.currentTimeMillis()).apply()
            context.getSystemService(NotificationManager::class.java)
                .cancel(("call_" + id).hashCode())
            return
        }

        // Store the cancellation marker as well as removing a visible notification.
        // This covers the race where the cancel push arrives before the original push.
        if (action == "cancel_notification" || action == "delete_notification") {
            val senderToCancel = intent.getStringExtra("sender")
                ?: intent.getStringExtra("from")
                ?: return
            val messageIdToCancel = intent.getStringExtra("messageId") ?: return
            if (!senderToCancel.all { it.isLetterOrDigit() } ||
                messageIdToCancel.isBlank()) return

            val now = System.currentTimeMillis()
            val editor = notificationPrefs.edit()
                .putLong("cancelled_at_$messageIdToCancel", now)
                .putLong("deleted_message_${senderToCancel}_$messageIdToCancel", now)

            // Take out only the removed message; the others stay on the screen.
            val waiting = load(notificationPrefs, senderToCancel)
            if (waiting.removeAll { it.first == messageIdToCancel }) {
                save(notificationPrefs, senderToCancel, waiting)
                if (isShowing(context, senderToCancel)) {
                    if (waiting.isEmpty()) {
                        context.getSystemService(NotificationManager::class.java)
                            .cancel(senderToCancel.hashCode())
                    } else {
                        val name = notificationPrefs.getString("title_$senderToCancel", null)
                            ?: "رسالة جديدة"
                        post(context, senderToCancel, name, waiting.map { it.second }, true)
                    }
                }
            }

            // Expire old notification cancellation markers and deletion tombstones after 30 days.
            for ((key, value) in notificationPrefs.all) {
                if ((key.startsWith("cancelled_at_") ||
                        key.startsWith("deleted_message_")) &&
                    value is Long && now - value > 30L * 24 * 60 * 60 * 1000) {
                    editor.remove(key)
                }
            }
            editor.apply()
            return
        }

        val sender = intent.getStringExtra("sender") ?: return
        val rawTitle = intent.getStringExtra("title") ?: return
        // A message notification must look like a message, not a phone call.
        // Some sender titles arrive with a phone symbol; keep the person's name only.
        val title = rawTitle.replace("📞", "").replace("☎️", "").replace("☎", "")
            .trim().ifBlank { "رسالة جديدة" }
        val rawBody = intent.getStringExtra("body") ?: ""
        val body = when (rawBody.trim()) {
            "صورة", "صورة 📷", "📷 صورة" -> "أرسل لك صورة 📷"
            "فيديو", "فيديو 🎬", "🎬 فيديو" -> "أرسل لك فيديو 🎬"
            "رسالة صوتية", "🎤 رسالة صوتية" -> "أرسل لك رسالة صوتية 🎤"
            "ملصق", "🤪 ملصق" -> "أرسل لك ملصق 🤪"
            else -> rawBody.trim().ifBlank { "أرسل لك رسالة" }
        }
        if (!sender.all { it.isLetterOrDigit() }) return
        if (isOpen(context)) {
            save(notificationPrefs, sender, mutableListOf())
            return
        }

        val messageId = intent.getStringExtra("messageId") ?: ""
        if (messageId.isNotBlank() &&
            notificationPrefs.getLong("cancelled_at_$messageId", 0L) > 0L) {
            return
        }

        // A notification that was swiped away or opened starts a new list.
        val waiting = if (isShowing(context, sender)) load(notificationPrefs, sender)
            else mutableListOf()
        if (messageId.isNotBlank()) waiting.removeAll { it.first == messageId }
        waiting.add(messageId to body)
        while (waiting.size > 7) waiting.removeAt(0)
        save(notificationPrefs, sender, waiting)
        notificationPrefs.edit().putString("title_$sender", title).apply()
        post(context, sender, title, waiting.map { it.second }, false)
    }

    private fun isShowing(context: Context, sender: String): Boolean =
        Build.VERSION.SDK_INT >= 23 &&
            context.getSystemService(NotificationManager::class.java)
                .activeNotifications.any { it.id == sender.hashCode() }

    private fun load(prefs: SharedPreferences, sender: String): MutableList<Pair<String, String>> {
        val list = mutableListOf<Pair<String, String>>()
        try {
            val saved = JSONArray(prefs.getString("pending_$sender", "[]") ?: "[]")
            for (i in 0 until saved.length()) {
                val item = saved.getJSONObject(i)
                list.add(item.getString("id") to item.getString("body"))
            }
        } catch (e: Exception) {
        }
        return list
    }

    private fun save(
        prefs: SharedPreferences, sender: String, list: List<Pair<String, String>>
    ) {
        val saved = JSONArray()
        for ((id, body) in list) saved.put(JSONObject().put("id", id).put("body", body))
        prefs.edit().putString("pending_$sender", saved.toString()).apply()
    }

    private fun post(
        context: Context, sender: String, title: String, lines: List<String>, quiet: Boolean
    ) {
        val body = lines.last()
        val all = lines.joinToString("\n")
        val file = File(context.filesDir, "avatar_$sender")
        val photo = (if (file.exists()) BitmapFactory.decodeFile(file.path) else null)
            ?: BitmapFactory.decodeResource(context.resources, R.drawable.ic_face)
        val face = circle(photo)
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return
        val tap = PendingIntent.getActivity(context, sender.hashCode(), open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, "walak")
            else Notification.Builder(context)
        builder.setSmallIcon(R.drawable.ic_notify)
            .setColor(0xFF0084FF.toInt())
            .setCategory(Notification.CATEGORY_MESSAGE)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setShowWhen(true)
            .setWhen(System.currentTimeMillis())
            .setContentTitle(title)
            .setContentText(body)
            .setLargeIcon(face)
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setOnlyAlertOnce(quiet)
            .setNumber(lines.size)

        if (Build.VERSION.SDK_INT >= 30) {
            try {
                val person = Person.Builder().setName(title).setKey(sender)
                    .setIcon(Icon.createWithBitmap(face)).build()
                val shortcut = ShortcutInfo.Builder(context, sender)
                    .setShortLabel(title)
                    .setIcon(Icon.createWithBitmap(face))
                    .setIntent(Intent(open).setAction(Intent.ACTION_VIEW))
                    .setPerson(person)
                    .setLongLived(true)
                    .build()
                context.getSystemService(ShortcutManager::class.java).pushDynamicShortcut(shortcut)
                val style = Notification.MessagingStyle(Person.Builder().setName("أنا").build())
                for (line in lines) style.addMessage(line, System.currentTimeMillis(), person)
                builder.setStyle(style).setShortcutId(sender)
            } catch (e: Exception) {
                builder.setStyle(Notification.BigTextStyle().bigText(all))
            }
        } else {
            builder.setStyle(Notification.BigTextStyle().bigText(all))
        }
        context.getSystemService(NotificationManager::class.java)
            .notify(sender.hashCode(), builder.build())
    }

    // Tells the caller "the call reached this phone", even when the app is closed.
    // [ackKey] is a secret that only this phone got in the push.
    private fun ackCall(context: Context, intent: Intent) {
        val callId = intent.getStringExtra("callId") ?: return
        val ackKey = intent.getStringExtra("ackKey") ?: return
        if (ackKey.isBlank()) return
        val pending = goAsync()
        Thread {
            try {
                val code = Rest.create(context, "callacks", callId, ackKey)
                Diag.add(context, "تأكيد وصول المكالمة للمتصل: " + code)
            } catch (e: Exception) {
                Diag.add(context, "تعذر تأكيد وصول المكالمة: " + e.javaClass.simpleName)
            } finally {
                pending.finish()
            }
        }.start()
    }

    private fun showCall(context: Context, intent: Intent, prefs: SharedPreferences) {
        val callId = intent.getStringExtra("callId") ?: return
        if (!callId.all { it.isLetterOrDigit() || it == '_' || it == '-' }) return
        if (prefs.getBoolean("declined_call_$callId", false)) {
            Diag.add(context, "تجاهل: المكالمة مرفوضة سابقاً")
            return
        }
        if (prefs.getLong("cancelled_call_$callId", 0L) > 0L) {
            Diag.add(context, "تجاهل: المكالمة أُلغيت قبل وصول إشعارها")
            return
        }
        // The app is open: it shows the call screen by itself.
        if (isOpen(context)) {
            Diag.add(context, "تجاهل: التطبيق مفتوح وهو يعرض المكالمة")
            return
        }
        val manager = context.getSystemService(NotificationManager::class.java)
        val chosen = prefs.getString("call_tone_uri", "") ?: ""
        val channelId = if (chosen.isEmpty()) "walak_call2"
            else "walak_call_" + Math.abs(chosen.hashCode()).toString()
        if (Build.VERSION.SDK_INT >= 26) {
            // A channel keeps its sound for ever, so each ringtone gets its own channel.
            manager.notificationChannels.filter { it.id.startsWith("walak_call") && it.id != channelId }
                .forEach { manager.deleteNotificationChannel(it.id) }
            val channel = android.app.NotificationChannel(
                channelId, "المكالمات", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "المكالمات الواردة"
            channel.enableVibration(true)
            channel.vibrationPattern = longArrayOf(0, 700, 500, 700, 500, 700)
            channel.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            val ring = if (chosen.isNotEmpty()) android.net.Uri.parse(chosen)
            else if (context.resources.getIdentifier("call", "raw", context.packageName) != 0)
                android.net.Uri.parse("android.resource://" + context.packageName + "/raw/call")
            else android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_RINGTONE)
            channel.setSound(ring, android.media.AudioAttributes.Builder()
                .setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            manager.createNotificationChannel(channel)
        }
        val id = ("call_" + callId).hashCode()
        val title = intent.getStringExtra("title") ?: "ولك الووو"
        val body = intent.getStringExtra("body") ?: "مكالمة واردة"
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)

        fun open(accept: Boolean, code: Int, decline: Boolean = false): PendingIntent {
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)!!
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            launch.putExtra("callId", callId)
            launch.putExtra("accept", accept)
            launch.putExtra("decline", decline)
            launch.putExtra("peer", intent.getStringExtra("sender") ?: "")
            launch.putExtra("name", intent.getStringExtra("title") ?: "")
            launch.putExtra("video", intent.getStringExtra("video") == "1")
            return PendingIntent.getActivity(context, id + code, launch, flags)
        }
        val declineIntent = Intent(context, CallAction::class.java)
        declineIntent.putExtra("callId", callId)
        declineIntent.putExtra("ackKey", intent.getStringExtra("ackKey") ?: "")
        val decline = PendingIntent.getBroadcast(context, id + 3, declineIntent, flags)

        val builder = if (Build.VERSION.SDK_INT >= 26)
            Notification.Builder(context, channelId) else Notification.Builder(context)
        builder.setSmallIcon(context.resources.getIdentifier("ic_notify", "drawable", context.packageName))
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(Notification.CATEGORY_CALL)
            .setOngoing(true)
            .setAutoCancel(true)
            .setPriority(Notification.PRIORITY_MAX)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(open(false, 1))
            .setFullScreenIntent(open(false, 2), true)
            .addAction(Notification.Action.Builder(null, "رفض", decline).build())
            .addAction(Notification.Action.Builder(null, "رد", open(true, 4)).build())
        if (Build.VERSION.SDK_INT >= 26) builder.setTimeoutAfter(40000)
        val notification = builder.build()
        notification.flags = notification.flags or Notification.FLAG_INSISTENT
        manager.notify(id, notification)
        val fsi = if (Build.VERSION.SDK_INT >= 34) manager.canUseFullScreenIntent() else true
        val importance = if (Build.VERSION.SDK_INT >= 26) manager.getNotificationChannel(channelId)?.importance else -1
        Diag.add(context, "ظهر إشعار المكالمة (الإشعارات=" + manager.areNotificationsEnabled() +
            ", شاشة كاملة=" + fsi + ", أهمية القناة=" + importance + ")")
    }

    private fun isOpen(context: Context): Boolean {
        if (context.getSystemService(KeyguardManager::class.java).isKeyguardLocked) return false
        // Set by the screen itself: true only between onStart and onStop.
        return context.getSharedPreferences("walak_notifications", Context.MODE_PRIVATE)
            .getBoolean("app_visible", false)
    }

    private fun circle(source: Bitmap): Bitmap {
        val size = 192
        val result = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(result)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        canvas.drawCircle(size / 2f, size / 2f, size / 2f, paint)
        paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        val side = minOf(source.width, source.height)
        val left = (source.width - side) / 2
        val top = (source.height - side) / 2
        canvas.drawBitmap(source, Rect(left, top, left + side, top + side),
            Rect(0, 0, size, size), paint)
        return result
    }
}

// A short list of what happened to each call, shown inside the app for troubleshooting.
object Diag {
    fun add(context: Context, text: String) {
        try {
            val prefs = context.getSharedPreferences("walak_diag", Context.MODE_PRIVATE)
            val old = try { JSONArray(prefs.getString("log", "[]")) } catch (e: Exception) { JSONArray() }
            val line = java.text.SimpleDateFormat("MM-dd HH:mm:ss", java.util.Locale.US)
                .format(java.util.Date()) + "  " + text
            val out = JSONArray()
            for (i in maxOf(0, old.length() - 59) until old.length()) out.put(old.get(i))
            out.put(line)
            prefs.edit().putString("log", out.toString()).apply()
        } catch (e: Exception) {}
    }

    fun read(context: Context): List<String> {
        val list = ArrayList<String>()
        try {
            val prefs = context.getSharedPreferences("walak_diag", Context.MODE_PRIVATE)
            val arr = JSONArray(prefs.getString("log", "[]"))
            for (i in arr.length() - 1 downTo 0) list.add(arr.getString(i))
        } catch (e: Exception) {}
        return list
    }

    fun clear(context: Context) {
        context.getSharedPreferences("walak_diag", Context.MODE_PRIVATE).edit().clear().apply()
    }
}

// Writes one small note to the database without the user being signed in here:
// the database rules accept it only when [secret] matches the one the server made for this call.
object Rest {
    private fun certSha1(context: Context): String? {
        return try {
            val pm = context.packageManager
            val sig = if (Build.VERSION.SDK_INT >= 28)
                pm.getPackageInfo(context.packageName,
                    android.content.pm.PackageManager.GET_SIGNING_CERTIFICATES)
                    .signingInfo?.apkContentsSigners?.get(0) ?: return null
            else
                @Suppress("DEPRECATION")
                pm.getPackageInfo(context.packageName,
                    android.content.pm.PackageManager.GET_SIGNATURES).signatures?.get(0) ?: return null
            java.security.MessageDigest.getInstance("SHA-1").digest(sig.toByteArray())
                .joinToString("") { "%02X".format(it) }
        } catch (e: Exception) { null }
    }

    fun create(context: Context, collection: String, docId: String, secret: String): Int {
        if (!docId.all { it.isLetterOrDigit() || it == '_' || it == '-' }) return -1
        val pkg = context.packageName
        val apiKey = context.getString(context.resources.getIdentifier("google_api_key", "string", pkg))
        val project = context.getString(context.resources.getIdentifier("project_id", "string", pkg))
        val url = java.net.URL("https://firestore.googleapis.com/v1/projects/" + project +
            "/databases/(default)/documents/" + collection + "?documentId=" + docId + "&key=" + apiKey)
        val conn = url.openConnection() as java.net.HttpURLConnection
        conn.requestMethod = "POST"
        conn.connectTimeout = 6000
        conn.readTimeout = 6000
        conn.doOutput = true
        conn.setRequestProperty("Content-Type", "application/json")
        conn.setRequestProperty("X-Android-Package", pkg)
        certSha1(context)?.let { conn.setRequestProperty("X-Android-Cert", it) }
        val body = "{\"fields\":{\"at\":{\"integerValue\":\"" + System.currentTimeMillis() +
            "\"},\"key\":{\"stringValue\":\"" + secret + "\"}}}"
        conn.outputStream.use { it.write(body.toByteArray()) }
        return conn.responseCode
    }
}
KOTLIN
cat > app/android/app/src/main/kotlin/com/walakalooo/walak_alooo/CallAction.kt <<'KOTLIN'
package com.walakalooo.walak_alooo

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class CallAction : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getStringExtra("callId") ?: return
        val key = intent.getStringExtra("ackKey") ?: ""
        context.getSharedPreferences("walak_notifications", Context.MODE_PRIVATE)
            .edit().putBoolean("declined_call_$id", true).apply()
        context.getSystemService(NotificationManager::class.java)
            .cancel(("call_" + id).hashCode())
        Diag.add(context, "ضغط رفض من الإشعار")
        if (key.isBlank()) return
        // Tell the caller at once, even though the app is closed.
        val pending = goAsync()
        Thread {
            try {
                Diag.add(context, "إرسال الرفض للمتصل: " + Rest.create(context, "calldeclines", id, key))
            } catch (e: Exception) {
                Diag.add(context, "تعذر إرسال الرفض: " + e.javaClass.simpleName)
            } finally {
                pending.finish()
            }
        }.start()
    }
}
KOTLIN
sed -i 's#</application>#<receiver android:name=".CallAction" android:exported="false"/></application>#' app/android/app/src/main/AndroidManifest.xml
sed -i 's#</application>#<receiver android:name=".Notify" android:exported="true" android:permission="com.google.android.c2dm.permission.SEND"><intent-filter><action android:name="com.google.android.c2dm.intent.RECEIVE"/></intent-filter></receiver></application>#' app/android/app/src/main/AndroidManifest.xml
if [ -f icon.png ]; then
  for d in app/android/app/src/main/res/mipmap-*; do
    cp icon.png "$d/ic_launcher.png"
  done
fi
RES=app/android/app/src/main/res
# The picture used inside a notification when a friend has no photo.
mkdir -p $RES/drawable-nodpi $RES/drawable-xxxhdpi
cp icon.png $RES/drawable-nodpi/ic_face.png
# The launcher icon fills whatever shape the phone uses.
if [ -f icon_front.png ]; then
  cp icon_front.png $RES/drawable-nodpi/ic_front.png
  mkdir -p $RES/mipmap-anydpi-v26
  echo '<resources><color name="ic_back">#FED600</color></resources>' > $RES/values/ic_back.xml
  echo '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android"><background android:drawable="@color/ic_back"/><foreground android:drawable="@drawable/ic_front"/></adaptive-icon>' > $RES/mipmap-anydpi-v26/ic_launcher.xml
fi
# The small white icon in the status bar.
if [ -f ic_notify.png ]; then
  rm -f $RES/drawable/ic_notify.xml
  cp ic_notify.png $RES/drawable-xxxhdpi/ic_notify.png
fi
cd app
flutter pub add firebase_core firebase_auth cloud_firestore record audioplayers path_provider image_picker firebase_messaging http file_selector google_mlkit_subject_segmentation video_player just_waveform crypto flutter_webrtc
cp ../icon.png icon.png
for d in sounds clips stickers; do
  mkdir -p $d
  if [ -d ../$d ]; then cp -r ../$d/. $d/; fi
  echo ok > $d/readme.txt
done
sed -i 's/^flutter:$/flutter:\n  assets:\n    - icon.png\n    - sounds\/\n    - clips\/\n    - stickers\//' pubspec.yaml
if [ -z "$SIGNING_KEY" ]; then echo "::error::SIGNING_KEY secret is missing"; exit 1; fi
printf %s "$SIGNING_KEY" | tr -d ' \r\n' | base64 -d > android/app/walak.keystore
keytool -list -keystore android/app/walak.keystore -storepass android -alias androiddebugkey
printf '\nandroid {\n    signingConfigs {\n        getByName("debug") {\n            storeFile = file("walak.keystore")\n            storePassword = "android"\n            keyAlias = "androiddebugkey"\n            keyPassword = "android"\n        }\n    }\n}\n' >> android/app/build.gradle.kts
printf '\ndependencies {\n    implementation("androidx.media3:media3-transformer:1.9.2")\n    implementation("androidx.media3:media3-effect:1.9.2")\n    implementation("androidx.media3:media3-common:1.9.2")\n}\n' >> android/app/build.gradle.kts
flutter build apk --release --build-number=$GITHUB_RUN_NUMBER
cp build/app/outputs/flutter-apk/app-release.apk ../walak-alooo.apk
