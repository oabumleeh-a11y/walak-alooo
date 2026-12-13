import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:audioplayers/audioplayers.dart' hide Source;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_subject_segmentation/google_mlkit_subject_segmentation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyCxTJ1yd2At-ZKW8Tx9i4bn8ykrwJpD8OM',
      appId: '1:99013971560:android:1903e68456ee3da55c75dd',
      messagingSenderId: '99013971560',
      projectId: 'walak-alooo',
      storageBucket: 'walak-alooo.firebasestorage.app',
    ),
  );
  await Media.load();
  runApp(const WalakApp());
}

const bg = Colors.white;
const surface = Color(0xFFF0F2F5);
const blue = Color(0xFF1890FF);
const navy = Color(0xFF0E1C38);
const navy2 = Color(0xFF1C2F55);
const paper = Color(0xFFE9EFF9);
const lightNavy = Color(0xFF3D5E99);
const orange = Color(0xFFFF5722);
const yellow = Color(0xFFFFB700);
const ink = Color(0xFF122345);
const grey = Color(0xFF65676B);
const brand = LinearGradient(
  colors: [orange, yellow],
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
);

class Contact {
  const Contact(this.name, this.last, this.time, this.unread, this.color, this.online, {this.uid});
  final String? uid;
  final String name;
  final String last;
  final String time;
  final int unread;
  final Color color;
  final bool online;
}

const contacts = [
  Contact('أحمد', 'ولك وينك؟ 😂', '4:30 م', 2, Color(0xFF26A69A), true),
  Contact('سارة', 'شفت الريل الجديد؟', '3:12 م', 1, Color(0xFFEC407A), true),
  Contact('محمد', 'تمام، بحكيك بعدين', 'أمس', 0, Color(0xFF42A5F5), false),
  Contact('ليان', '🎤 رسالة صوتية', 'أمس', 0, Color(0xFFFFA726), true),
];

class WalakApp extends StatelessWidget {
  const WalakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ولك الووو',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: blue, primary: blue, surface: bg),
        scaffoldBackgroundColor: bg,
        appBarTheme: const AppBarTheme(
            backgroundColor: navy, foregroundColor: Colors.white, surfaceTintColor: navy),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: navy,
          indicatorColor: orange,
          height: 72,
          labelTextStyle: WidgetStatePropertyAll(
              TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: Logo()));
          }
          final user = snap.data;
          return user == null ? const AuthPage() : Gate(key: ValueKey(user.uid));
        },
      ),
    );
  }
}

class Avatar extends StatefulWidget {
  const Avatar(this.contact, {super.key, this.radius = 28});
  final Contact contact;
  final double radius;

  @override
  State<Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<Avatar> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? stream;

  void listen() {
    final uid = widget.contact.uid;
    stream = uid == null ? null : db.collection('users').doc(uid).snapshots();
  }

  @override
  void initState() {
    super.initState();
    listen();
  }

  @override
  void didUpdateWidget(Avatar old) {
    super.didUpdateWidget(old);
    if (old.contact.uid != widget.contact.uid) listen();
  }

  @override
  Widget build(BuildContext context) {
    final contact = widget.contact;
    final radius = widget.radius;
    return Stack(
      children: [
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: stream,
          builder: (context, snap) {
            final photo = snap.data?.data()?['photo'] as Blob?;
            return CircleAvatar(
              radius: radius,
              backgroundColor: contact.color,
              backgroundImage: photo == null ? null : MemoryImage(photo.bytes),
              child: photo != null
                  ? null
                  : Text(
                      contact.name.substring(0, 1),
                      style: TextStyle(
                          fontSize: radius * 0.8,
                          color: Colors.white,
                          fontWeight: FontWeight.bold),
                    ),
            );
          },
        ),
        if (contact.online)
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: Container(
              width: radius * 0.5,
              height: radius * 0.5,
              decoration: BoxDecoration(
                color: Colors.greenAccent,
                shape: BoxShape.circle,
                border: Border.all(color: bg, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class Media {
  static List<String> all = [];
  static final names = <String, String>{};

  static Future<void> load() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      all = manifest.listAssets();
    } catch (_) {}
    // The build renames clips; this file keeps the names the files had.
    try {
      for (final line in const LineSplitter().convert(await rootBundle.loadString('clips/names.txt'))) {
        final cut = line.indexOf('|');
        if (cut > 0) names['clips/${line.substring(0, cut)}'] = line.substring(cut + 1).trim();
      }
    } catch (_) {}
  }

  static List<String> inside(String folder, List<String> types) => all
      .where((a) => a.startsWith('$folder/') && types.any((t) => a.toLowerCase().endsWith(t)))
      .toList();

  static const audio = ['.mp3', '.m4a', '.wav', '.ogg', '.opus', '.aac'];
  static const pictures = ['.png', '.jpg', '.jpeg', '.webp', '.gif'];

  static String title(String path) {
    final file = Uri.decodeFull(path).split('/').last;
    final dot = file.lastIndexOf('.');
    return dot > 0 ? file.substring(0, dot) : file;
  }
}

const soundFor = {'👍': 'like', '❤️': 'heart', '😂': 'laugh', '😘': 'kiss'};

class Sfx {
  static final player = AudioPlayer();

  // A file in sounds/ wins; otherwise the sound is generated here.
  static Future<void> play(String name) async {
    final wanted = {'receive': 'notify', 'chat_in': 'receive', 'ring': 'call'}[name] ?? name;
    var asset = '';
    if (name.startsWith('clips/')) {
      asset = name;
    } else {
      for (final a in Media.inside('sounds', Media.audio)) {
        if (Media.title(a).toLowerCase() == wanted) asset = a;
      }
    }
    try {
      final dir = await getTemporaryDirectory();
      final File file;
      if (asset.isEmpty) {
        file = File('${dir.path}/sfx3_$name.wav');
        await file.writeAsBytes(wav(name));
      } else {
        final ending = asset.substring(asset.lastIndexOf('.'));
        file = File('${dir.path}/asset_${asset.hashCode}$ending');
        final data = await rootBundle.load(asset);
        await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      }
      await player.stop();
      await player.play(DeviceFileSource(file.path));
    } catch (_) {}
  }

  static Uint8List wav(String name) {
    const rate = 22050;
    if (name == 'send') {
      // A short, soft bubble pop.
      var turn = 0.0;
      return wrap([
        for (var i = 0; i < rate * 0.11; i++)
          () {
            final t = i / rate;
            turn += 2 * math.pi * (480 + 420 * math.min(1.0, t / 0.05)) / rate;
            final level = math.min(1.0, t / 0.006) * math.exp(-t * 38);
            return (math.sin(turn) * level * 11000).round();
          }()
      ]);
    }
    // (start pitch, end pitch, seconds, noise amount)
    const ha = (520.0, 360.0, 0.11, 0.12);
    const gap = (0.0, 0.0, 0.06, 0.0);
    const thump = (150.0, 70.0, 0.11, 0.0);
    const beat = [thump, (0.0, 0.0, 0.07, 0.0), thump, (0.0, 0.0, 0.32, 0.0)];
    final List<(double, double, double, double)> notes = switch (name) {
      'receive' => [(660.0, 660.0, 0.12, 0.0), (880.0, 880.0, 0.12, 0.0), (660.0, 1100.0, 0.22, 0.0)],
      'like' => [(420.0, 700.0, 0.07, 0.0), (800.0, 1500.0, 0.1, 0.0)],
      'heart' => [...beat, ...beat],
      'laugh' => [ha, gap, ha, gap, ha, gap, (480.0, 330.0, 0.11, 0.12), gap, (430.0, 280.0, 0.2, 0.12)],
      'kiss' => [(700.0, 2600.0, 0.16, 0.25), (0.0, 0.0, 0.03, 0.0), (1800.0, 500.0, 0.05, 0.8)],
      _ => [(520.0, 560.0, 0.35, 0.0), (0.0, 0.0, 0.12, 0.0), (520.0, 560.0, 0.35, 0.0)],
    };
    if (name == 'tick') {
      return wrap([
        for (var i = 0; i < rate * 0.035; i++)
          (math.sin(2 * math.pi * 1500 * i / rate) * math.exp(-i / rate * 160) * 6000).round()
      ]);
    }
    if (name == 'chat_in') {
      // Two quiet, round notes.
      return wrap([
        for (var i = 0; i < rate * 0.34; i++)
          () {
            final t = i / rate;
            final second = t > 0.09;
            final local = second ? t - 0.09 : t;
            final pitch = second ? 880.0 : 659.0;
            final level = math.min(1.0, local / 0.01) * math.exp(-local * 16);
            return (math.sin(2 * math.pi * pitch * local) * level * 7000).round();
          }()
      ]);
    }
    final random = math.Random(7);
    final samples = <int>[];
    var phase = 0.0;
    for (final (from, to, length, noise) in notes) {
      final count = (rate * length).round();
      for (var i = 0; i < count; i++) {
        final k = i / count;
        phase += 2 * math.pi * (from + (to - from) * k) / rate;
        final tone =
            (math.sin(phase) + 0.45 * math.sin(2 * phase) + 0.2 * math.sin(3 * phase)) / 1.4;
        final mixed = from == 0 ? 0.0 : tone * (1 - noise) + (random.nextDouble() * 2 - 1) * noise;
        samples.add((mixed * math.sin(math.pi * k) * 16000).round());
      }
    }
    return wrap(samples);
  }

  static Uint8List wrap(List<int> samples) {
    const rate = 22050;
    final data = ByteData(44 + samples.length * 2);
    void text(int at, String value) {
      for (var i = 0; i < value.length; i++) {
        data.setUint8(at + i, value.codeUnitAt(i));
      }
    }

    text(0, 'RIFF');
    data.setUint32(4, 36 + samples.length * 2, Endian.little);
    text(8, 'WAVE');
    text(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    data.setUint32(24, rate, Endian.little);
    data.setUint32(28, rate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    text(36, 'data');
    data.setUint32(40, samples.length * 2, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      data.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return data.buffer.asUint8List();
  }
}

class Logo extends StatefulWidget {
  const Logo({super.key, this.size = 160});
  final double size;

  @override
  State<Logo> createState() => _LogoState();
}

class _LogoState extends State<Logo> with SingleTickerProviderStateMixin {
  late final AnimationController shake =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 500))
        ..repeat(reverse: true);

  @override
  void dispose() {
    shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: Tween(begin: -0.02, end: 0.02).animate(shake),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.size * 0.24),
        child: Image.asset('icon.png', width: widget.size, height: widget.size),
      ),
    );
  }
}

void burst(BuildContext context, String emoji) {
  final overlay = Overlay.of(context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          onEnd: () => entry.remove(),
          builder: (_, v, __) => Opacity(
            opacity: (2 - 2 * v).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, -120 * v),
              child: Transform.scale(
                scale: 0.3 + 1.2 * Curves.elasticOut.transform(v),
                child: Text(emoji,
                    style: const TextStyle(fontSize: 100, decoration: TextDecoration.none)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final user = FirebaseAuth.instance.currentUser!;
  bool busy = false;

  late final mine = db.collection('users').doc(user.uid);
  late final profile = mine.snapshots();

  Future<void> changeUsername() async {
    final input = TextEditingController(
      text: (await mine.get()).data()?['username'] as String? ?? '',
    );
    final value = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('اسم المستخدم'),
        content: TextField(
          controller: input,
          autofocus: true,
          maxLength: 20,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            prefixText: '@',
            helperText: '3–20 حرفاً: إنجليزي أو أرقام أو . أو _',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, input.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (value == null) return;
    final username = usernameKey(value);
    if (!validUsername(username)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اسم المستخدم غير صالح. استخدم 3–20 حرفاً إنجليزياً أو أرقاماً أو . أو _')),
        );
      }
      return;
    }
    try {
      await db.runTransaction((transaction) async {
        final current = await transaction.get(mine);
        final old = current.data()?['username'] as String?;
        final newRef = db.collection('usernames').doc(username);
        final claim = await transaction.get(newRef);
        if (claim.exists && claim.data()?['uid'] != user.uid) {
          throw StateError('username-taken');
        }
        DocumentSnapshot<Map<String, dynamic>>? oldClaim;
        DocumentReference<Map<String, dynamic>>? oldRef;
        if (old != null && old != username) {
          oldRef = db.collection('usernames').doc(old);
          oldClaim = await transaction.get(oldRef);
        }
        if (oldRef != null && oldClaim?.data()?['uid'] == user.uid) {
          transaction.delete(oldRef);
        }
        transaction.set(newRef, {'uid': user.uid});
        transaction.set(mine, {
          'username': username,
          'usernameSearch': username,
        }, SetOptions(merge: true));
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ اسم المستخدم ✅')),
        );
      }
    } on StateError catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اسم المستخدم مستخدم بالفعل، جرّب اسماً آخر')),
        );
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ما زبط: ${e.code}')),
        );
      }
    }
  }

  Future<void> changeName(Map<String, dynamic> data) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger.showSnackBar(SnackBar(content: Text(text)));
    final at = data['nameAt'] as Timestamp?;
    if (at != null) {
      final left = at.toDate().add(const Duration(days: 14)).difference(DateTime.now());
      if (!left.isNegative) {
        return say('اسمك مش كل يوم يا فنان 😅 باقي ${left.inDays + 1} يوم');
      }
    }
    final input = TextEditingController(text: '${data['name'] ?? ''}');
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('اسمك الجديد ✏️'),
        content: TextField(
          controller: input,
          autofocus: true,
          maxLength: 30,
          decoration: const InputDecoration(helperText: 'بتقدر تغيره مرة كل أسبوعين'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, input.text.trim()), child: const Text('حفظ')),
        ],
      ),
    );
    if (name == null || name.isEmpty || name == data['name']) return;
    try {
      await mine.update(
          {'name': name, 'search': searchKey(name), 'nameAt': FieldValue.serverTimestamp()});
      await user.updateDisplayName(name);
      await db.collection('emails').doc(user.email!.toLowerCase()).set({'uid': user.uid, 'name': name});
      final friends = await mine.collection('friends').get();
      for (final f in friends.docs) {
        try {
          await friendDoc(f.id, user.uid).update({'name': name});
        } catch (_) {}
      }
      say('تشرفنا يا $name 🤝');
    } on FirebaseException catch (e) {
      say('ما زبط: ${e.code}');
    }
  }

  Future<void> changeBio(String current) async {
    final messenger = ScaffoldMessenger.of(context);
    final input = TextEditingController(text: current);
    final bio = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('شو بدك تكتب تحت اسمك؟ 📝'),
        content: TextField(
          controller: input,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(helperText: 'اتركها فاضية إذا ما بدك إشي'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, input.text.trim()), child: const Text('حفظ')),
        ],
      ),
    );
    if (bio == null || bio == current) return;
    try {
      await mine.set({'bio': bio}, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('ما زبط: ${e.code}')));
    }
  }

  Future<void> changePhoto() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 256, maxHeight: 256, imageQuality: 70);
      if (picked == null) return;
      setState(() => busy = true);
      final bytes = await picked.readAsBytes();
      if (bytes.length > 200000) {
        messenger.showSnackBar(const SnackBar(content: Text('الصورة كبيرة كتير، جرّب غيرها 🐘')));
      } else {
        await db
            .collection('users')
            .doc(user.uid)
            .set({'photo': Blob(bytes)}, SetOptions(merge: true));
        Sfx.play('like');
        messenger.showSnackBar(const SnackBar(content: Text('شو هالحلاوة! 😍')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('ما زبطت الصورة: $e')));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final name = user.displayName ?? '';
    final email = user.email ?? '';
    final shown = name.isEmpty ? email.split('@').first : name;
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات ⚙️'), automaticallyImplyLeading: true),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: GestureDetector(
              onTap: busy ? null : changePhoto,
              child: Avatar(
                  Contact(shown.isEmpty ? '؟' : shown, '', '', 0, blue, false, uid: user.uid),
                  radius: 70),
            ),
          ),
          const SizedBox(height: 16),
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: profile,
            builder: (context, snap) {
              final data = snap.data?.data();
              return Column(
                children: [
                  Text('${data?['name'] ?? shown}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                  if ('${data?['bio'] ?? ''}'.isNotEmpty)
                    Text('${data!['bio']}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, color: grey)),
                  if ('${data?['username'] ?? ''}'.isNotEmpty)
                    Text('@${data!['username']}', style: const TextStyle(color: grey)),
                  TextButton.icon(
                    onPressed: data == null ? null : changeUsername,
                    icon: const Icon(Icons.alternate_email, size: 18),
                    label: const Text('اسم المستخدم'),
                  ),
                  TextButton.icon(
                    onPressed: data == null ? null : () => changeBio('${data['bio'] ?? ''}'),
                    icon: const Icon(Icons.short_text, size: 18),
                    label: const Text('الكتابة تحت اسمي'),
                  ),
                  TextButton.icon(
                    onPressed: data == null ? null : () => changeName(data),
                    icon: const Icon(Icons.edit, size: 18),
                    label: const Text('غيّر اسمي'),
                  ),
                ],
              );
            },
          ),
          Text(email, textAlign: TextAlign.center, style: const TextStyle(color: grey)),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: busy ? null : changePhoto,
            icon: const Icon(Icons.photo_camera),
            label: Text(busy ? 'لحظة...' : 'غيّر صورتي'),
          ),
          const Divider(),
          for (final (icon, label) in [
            ('profile', 'الخصوصية'),
            ('gear', 'الأمان'),
            ('bell', 'اللغة'),
          ])
            ListTile(
              leading: tile(icon, 40),
              title: Text(label),
              onTap: () => label == 'الخصوصية'
                  ? Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const PrivacyPage()))
                  : soon(context, label),
            ),
          const Divider(),
          TextButton.icon(
            onPressed: () async {
              final navigator = Navigator.of(context);
              try {
                await db
                    .collection('tokens')
                    .doc(user.uid)
                    .delete()
                    .timeout(const Duration(seconds: 5));
              } catch (_) {}
              await Presence.hide().timeout(const Duration(seconds: 3), onTimeout: () {});
              navigator.popUntil((route) => route.isFirst);
              await FirebaseAuth.instance.signOut();
            },
            icon: const Icon(Icons.logout),
            label: const Text('طالع، باي 👋'),
          ),
        ],
      ),
    );
  }
}

class Header extends StatelessWidget {
  const Header(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              colors: [navy2, navy], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
        ),
        padding: EdgeInsets.fromLTRB(14, MediaQuery.of(context).padding.top + 10, 10, 10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset('icon.png', width: 46, height: 46),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title,
                  maxLines: 2,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            if (action != null) action!,
          ],
        ),
      ),
    );
  }
}

final db = FirebaseFirestore.instance;

DocumentReference<Map<String, dynamic>> friendDoc(String owner, String other) =>
    db.collection('users').doc(owner).collection('friends').doc(other);

String searchKey(String text) => text
    .trim()
    .toLowerCase()
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');

/// Public identifier. Phone numbers are never stored in the public users document.
String usernameKey(String text) =>
    text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_.]'), '');

bool validUsername(String text) =>
    RegExp(r'^[a-zA-Z][a-zA-Z0-9_.]{2,19}

const serverUrl =
    'https://script.google.com/macros/s/AKfycbxnkJ9BSTg0XjMIwL9wXuxqbYIHzy5g1thZQrFmo4tZ8gAu6ww9XNyXYcxZaxqK4tPf/exec';

Future<Map<String, dynamic>> server(String action, [Map<String, String> extra = const {}]) async {
  try {
    final idToken = await FirebaseAuth.instance.currentUser!.getIdToken();
    var response = await http
        .post(Uri.parse(serverUrl),
            body: jsonEncode({'action': action, 'idToken': idToken, ...extra}))
        .timeout(const Duration(seconds: 30));
    final next = response.headers['location'];
    if (response.statusCode == 302 && next != null) {
      response = await http.get(Uri.parse(next)).timeout(const Duration(seconds: 30));
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  } catch (_) {
    return {'error': 'network'};
  }
}

String problem(Object? error) => switch (error) {
      'wrong' => 'الكود غلط يا معلم 🙅',
      'expired' => 'الكود خلصت مدته، اطلب واحد جديد ⌛',
      'tries' => 'خربطت كتير! اطلب كود جديد 😅',
      'wait' => 'طوّل بالك دقيقة وبعدين اطلب كود ✋',
      'network' => 'النت مقطوع أو الخادم ما رد 📡',
      _ => 'صار خلل بالخادم 🛠️',
    };

class Gate extends StatefulWidget {
  const Gate({super.key});

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  final code = TextEditingController();
  bool ready = false;
  bool busy = true;
  bool needCode = false;
  StreamSubscription<String>? refresh;

  @override
  void initState() {
    super.initState();
    check(true);
  }

  @override
  void dispose() {
    refresh?.cancel();
    code.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> check(bool sendIfNeeded) async {
    setState(() => busy = true);
    try {
      var user = FirebaseAuth.instance.currentUser!;
      final result = await user.getIdTokenResult();
      final login = '${result.claims!['auth_time']}';
      final ref = db.collection('sessions').doc(user.uid).collection('logins').doc(login);
      // A login already confirmed on this phone opens at once, from the local copy.
      var cached = false;
      try {
        cached = (await ref.get(const GetOptions(source: Source.cache))).exists;
      } catch (_) {}
      if (cached || (await ref.get()).exists) {
        if (!cached || !user.emailVerified) {
          try {
            await user.getIdToken(true);
            await user.reload();
          } catch (_) {}
        }
        user = FirebaseAuth.instance.currentUser!;
        final email = user.email!.toLowerCase();
        final display = user.displayName ?? '';
        final fallback = display.isEmpty ? email.split('@').first : display;
        final uid = user.uid;
        // Runs in the background so the app opens without waiting.
        unawaited(() async {
          try {
            final me = db.collection('users').doc(uid);
            var name = (await me.get()).data()?['name'] as String? ?? '';
            if (name.isEmpty) {
              name = fallback;
              await me.set({'name': name, 'search': searchKey(name)}, SetOptions(merge: true));
            }
            await db.collection('emails').doc(email).set({'uid': uid, 'name': name});
          } catch (_) {}
        }());
        ready = true;
        register(user.uid);
      } else {
        if (mounted) setState(() => needCode = true);
        if (sendIfNeeded) await sendCode();
      }
    } on FirebaseException catch (e) {
      needCode = true;
      show('ما زبط: ${e.code}');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> register(String uid) async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final doc = db.collection('tokens').doc(uid);
      final token = await messaging.getToken();
      if (token != null) await doc.set({'token': token});
      refresh = messaging.onTokenRefresh.listen((t) => doc.set({'token': t}));
    } catch (_) {
      show('الإشعارات ما تفعّلت 🔕');
    }
  }

  Future<void> sendCode() async {
    final result = await server('sendCode');
    show(result['ok'] == true ? 'بعتنالك كود على الإيميل 📬' : problem(result['error']));
  }

  Future<void> submit() async {
    final typed = code.text.trim();
    if (typed.length != 6) return show('الكود ٦ أرقام');
    setState(() => busy = true);
    final result = await server('checkCode', {'code': typed});
    if (result['ok'] == true) {
      await check(false);
    } else {
      show(problem(result['error']));
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ready) return const HomePage();
    if (!needCode) return const Scaffold(body: Center(child: Logo()));
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return Scaffold(
      body: Column(
        children: [
          const Header('لحظة، مين إنت؟ 🕵️'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Center(child: Logo(size: 110)),
                const SizedBox(height: 20),
                Text(
                  'اكتب الكود اللي وصلك على:\n$email\nإذا مش ظاهر شوف مجلد Spam',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: code,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 30, letterSpacing: 10),
                  decoration: const InputDecoration(filled: true, fillColor: surface),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(busy ? 'لحظة...' : 'فوتني 🚪'),
                ),
                TextButton(
                    onPressed: busy ? null : sendCode, child: const Text('ابعت كود جديد')),
                TextButton(
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  child: const Text('خروج'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = true;
  bool busy = false;

  Future<void> submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final n = name.text.trim();
    if (register && n.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('شو اسمك يا غالي؟ 🤨')));
      return;
    }
    setState(() => busy = true);
    try {
      final auth = FirebaseAuth.instance;
      if (register) {
        final result = await auth.createUserWithEmailAndPassword(
            email: email.text.trim(), password: password.text);
        await result.user!.updateDisplayName(n);
      } else {
        await auth.signInWithEmailAndPassword(
            email: email.text.trim(), password: password.text);
      }
    } on FirebaseException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('ما زبط: ${e.code}')));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Widget field(TextEditingController c, String label,
      {bool secret = false, TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: secret,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const Header('ولك الووو 👋'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Center(child: Logo(size: 130)),
                const SizedBox(height: 20),
                if (register) field(name, 'الاسم'),
                field(email, 'الإيميل', type: TextInputType.emailAddress),
                field(password, 'كلمة السر (6 خانات على الأقل)', secret: true),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(register ? 'سجّلني يا معلم 😎' : 'فوتني 🚪'),
                ),
                TextButton(
                  onPressed: () => setState(() => register = !register),
                  child: Text(register ? 'ولك أنا عندي حساب' : 'أنا جديد هون'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// "Active now" and last seen. Whoever hides theirs cannot see other people's.
class Presence {
  static final sharing = ValueNotifier<bool>(true);

  static DocumentReference<Map<String, dynamic>> of(String uid) =>
      db.collection('presence').doc(uid);

  static Future<void> beat(bool online) async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null || !sharing.value) return;
    try {
      await of(me).set({'online': online, 'at': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  static Future<void> hide() async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return;
    try {
      await of(me).delete();
    } catch (_) {}
  }
}

class Active extends StatefulWidget {
  const Active(this.uid, {super.key, required this.builder});
  final String uid;
  final Widget Function(BuildContext context, bool online, DateTime? seen) builder;

  @override
  State<Active> createState() => _ActiveState();
}

class _ActiveState extends State<Active> {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? sub;
  Timer? clock;
  Map<String, dynamic>? data;

  void follow() {
    sub?.cancel();
    sub = null;
    if (!Presence.sharing.value) {
      if (mounted) setState(() => data = null);
      return;
    }
    sub = Presence.of(widget.uid).snapshots().listen((d) {
      if (mounted) setState(() => data = d.data());
    }, onError: (_) {
      if (mounted) setState(() => data = null);
    });
  }

  @override
  void initState() {
    super.initState();
    follow();
    Presence.sharing.addListener(follow);
    // Someone whose app was killed stops counting as active after a while.
    clock = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void didUpdateWidget(Active old) {
    super.didUpdateWidget(old);
    if (old.uid != widget.uid) {
      data = null;
      follow();
    }
  }

  @override
  void dispose() {
    Presence.sharing.removeListener(follow);
    clock?.cancel();
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final at = (data?['at'] as Timestamp?)?.toDate();
    final online = data?['online'] == true &&
        at != null &&
        DateTime.now().difference(at) < const Duration(minutes: 3);
    return widget.builder(context, online, at);
  }
}

String lastSeen(DateTime at) {
  final now = DateTime.now();
  final clock = '${at.hour}:${at.minute.toString().padLeft(2, '0')}';
  final today = at.year == now.year && at.month == now.month && at.day == now.day;
  return today ? 'آخر ظهور $clock' : 'آخر ظهور ${at.day}/${at.month} - $clock';
}

Widget dotted(Widget picture, bool online) => Stack(
      children: [
        picture,
        if (online)
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: const Color(0xFF31D158),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
              ),
            ),
          ),
      ],
    );

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('الخصوصية 🔒')),
      body: ValueListenableBuilder<bool>(
        valueListenable: Presence.sharing,
        builder: (context, on, _) => ListView(
          children: [
            SwitchListTile(
              value: on,
              activeColor: orange,
              title: const Text('أظهر نشاطي وآخر ظهور 🟢'),
              subtitle: const Text(
                  'بيشوفه أصحابك بس. إذا طفيته، ما بتقدر إنت كمان تشوف نشاطهم.'),
              onChanged: (value) async {
                try {
                  await db
                      .collection('users')
                      .doc(me)
                      .set({'showActive': value}, SetOptions(merge: true));
                } on FirebaseException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('ما زبط: ${e.code}')));
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Timer? heart;
  late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> privacy;
  int index = 0;
  final seen = <String, int>{};
  final photos = <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
  bool first = true;
  late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> alerts;

  @override
  void initState() {
    super.initState();
    final me = FirebaseAuth.instance.currentUser!.uid;
    WidgetsBinding.instance.addObserver(this);
    privacy = db.collection('users').doc(me).snapshots().listen((d) {
      final on = d.data()?['showActive'] != false;
      Presence.sharing.value = on;
      on ? Presence.beat(true) : Presence.hide();
    }, onError: (_) {});
    heart = Timer.periodic(const Duration(seconds: 60), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) Presence.beat(true);
    });
    alerts = db.collection('users').doc(me).collection('friends').snapshots().listen((snap) {
      for (final d in snap.docs) {
        final data = d.data();
        photos.putIfAbsent(
            d.id,
            () => db
                .collection('users')
                .doc(d.id)
                .snapshots()
                .listen(savePhoto, onError: (_) {}));
        final count = data['status'] == 'incoming'
            ? 1
            : (data['unread'] as num?)?.toInt() ?? 0;
        if (!first && count > (seen[d.id] ?? 0)) {
          Sfx.play(ChatRoom.open == d.id ? 'chat_in' : 'receive');
          HapticFeedback.vibrate();
          if (ChatRoom.open != d.id && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(data['status'] == 'incoming'
                  ? '🤝 ${data['name']} بده يصير صاحبك'
                  : '💬 ولك الووو! ${data['name']}: ${data['last']}'),
            ));
          }
        }
        if (data['status'] == 'friend' && count > 0 && count != seen[d.id]) {
          markDelivered(me, d.id);
        }
        seen[d.id] = count;
      }
      first = false;
    }, onError: (_) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) Presence.beat(true);
    if (state == AppLifecycleState.paused) Presence.beat(false);
  }

  Future<void> markDelivered(String me, String other) async {
    try {
      final ids = [me, other]..sort();
      final snap = await db
          .collection('chats')
          .doc(ids.join('_'))
          .collection('messages')
          .orderBy('at', descending: true)
          .limit(30)
          .get();
      for (final m in snap.docs) {
        if (m.data()['from'] == other && m.data()['got'] != true) {
          await m.reference.update({'got': true});
        }
      }
    } catch (_) {}
  }

  Future<void> savePhoto(DocumentSnapshot<Map<String, dynamic>> user) async {
    final photo = user.data()?['photo'] as Blob?;
    if (photo == null) return;
    final dir = await getApplicationSupportDirectory();
    await File('${dir.path}/avatar_${user.id}').writeAsBytes(photo.bytes);
  }

  @override
  void dispose() {
    for (final photo in photos.values) {
      photo.cancel();
    }
    alerts.cancel();
    privacy.cancel();
    heart?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const pages = [ChatsPage(), StatusPage(), MarketPage(), ReelsPage(), ProfilePage()];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: [
          NavigationDestination(icon: tile('chat', 38), label: 'الدردشة'),
          NavigationDestination(icon: tile('status', 38), label: 'الحالات'),
          NavigationDestination(icon: tile('market', 38), label: 'السوق'),
          NavigationDestination(icon: tile('reels', 38), label: 'ريلز'),
          NavigationDestination(icon: tile('gear', 38), label: 'الإعدادات'),
        ],
      ),
    );
  }
}

const native = MethodChannel('walak/media');
const partSize = 700000;
const maxVideo = 12000000;
const maxFile = 10000000;

// Big things are cut into parts, each one a small document.
Future<void> uploadParts(CollectionReference<Map<String, dynamic>> parts, Uint8List bytes,
    void Function(double) progress) async {
  final me = FirebaseAuth.instance.currentUser!.uid;
  final count = (bytes.length / partSize).ceil();
  for (var i = 0; i < count; i++) {
    final end = math.min(bytes.length, (i + 1) * partSize);
    await parts.doc('$i'.padLeft(3, '0')).set({
      'from': me,
      'data': Blob(Uint8List.sublistView(bytes, i * partSize, end)),
    }).timeout(const Duration(seconds: 90));
    progress((i + 1) / count);
  }
}

Future<void> deleteParts(CollectionReference<Map<String, dynamic>> parts) async {
  for (final d in (await parts.get()).docs) {
    await d.reference.delete();
  }
}

// Downloads once, then opens from the phone.
Future<File> fetchParts(CollectionReference<Map<String, dynamic>> parts, String name, int size) async {
  final dir = Directory('${(await getApplicationSupportDirectory()).path}/media');
  await dir.create(recursive: true);
  final file = File('${dir.path}/$name');
  if (await file.exists() && await file.length() == size) return file;
  final docs = (await parts.get()).docs.toList()..sort((a, b) => a.id.compareTo(b.id));
  final bytes = BytesBuilder();
  for (final d in docs) {
    bytes.add((d.data()['data'] as Blob).bytes);
  }
  if (bytes.length != size) throw 'الملف ناقص';
  await file.writeAsBytes(bytes.takeBytes());
  return file;
}

class Video {
  Video(this.bytes, this.thumb);
  final Uint8List bytes;
  final Uint8List? thumb;
}

// Shrinks a video on the phone before it is sent. A longer one is trimmed first.
// Returns null if the person backs out of trimming.
Future<Video?> prepareVideo(BuildContext context, String path, int seconds) async {
  var info = await native.invokeMapMethod<String, dynamic>('info', {'path': path, 'at': 0});
  final length = (info?['ms'] as int?) ?? 0;
  int? start;
  // Phones often record a fraction over the limit.
  if (length > seconds * 1000 + 1500) {
    if (!context.mounted) return null;
    start = await Navigator.push<int>(
        context, MaterialPageRoute(builder: (_) => TrimPage(File(path), seconds)));
    if (start == null) return null;
    info = await native.invokeMapMethod<String, dynamic>('info', {'path': path, 'at': start});
  }
  final dir = await getTemporaryDirectory();
  var ready = '${dir.path}/small_${DateTime.now().millisecondsSinceEpoch}.mp4';
  try {
    await native.invokeMethod('compress', {
      'input': path,
      'output': ready,
      if (start != null) 'start': start,
      if (start != null) 'end': start + seconds * 1000,
    });
    // A clip that was already small can come out bigger.
    if (start == null && await File(ready).length() > await File(path).length()) ready = path;
  } catch (_) {
    if (start != null) throw 'ما قدرت أقص هالفيديو، جرّب غيره 😕';
    ready = path;
  }
  if (await File(ready).length() > maxVideo) throw 'الفيديو تقيل كتير، قصّره شوي ✂️';
  return Video(await File(ready).readAsBytes(), info?['thumb'] as Uint8List?);
}

class TrimPage extends StatefulWidget {
  const TrimPage(this.file, this.seconds, {super.key});
  final File file;
  final int seconds;

  @override
  State<TrimPage> createState() => _TrimPageState();
}

class _TrimPageState extends State<TrimPage> {
  late final VideoPlayerController video = VideoPlayerController.file(widget.file);
  double start = 0;

  int get window => widget.seconds * 1000;

  // Keeps playing inside the chosen part only.
  void loop() {
    final at = video.value.position.inMilliseconds;
    if (video.value.isPlaying && at > start + window) {
      video.seekTo(Duration(milliseconds: start.round()));
    }
  }

  @override
  void initState() {
    super.initState();
    video.addListener(loop);
    video.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      video.setLooping(true);
      video.play();
    }).catchError((_) {});
  }

  @override
  void dispose() {
    video.removeListener(loop);
    video.dispose();
    super.dispose();
  }

  String clock(num ms) {
    final total = ms ~/ 1000;
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final ready = video.value.isInitialized;
    final most =
        ready ? math.max(0, video.value.duration.inMilliseconds - window).toDouble() : 0.0;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('قص ${widget.seconds} ثانية ✂️'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: ready
                    ? AspectRatio(
                        aspectRatio: video.value.aspectRatio, child: VideoPlayer(video))
                    : const CircularProgressIndicator(color: Colors.white),
              ),
            ),
            Text('من ${clock(start)} إلى ${clock(start + window)}',
                style: const TextStyle(color: Colors.white, fontSize: 18)),
            // Time runs left to right.
            Directionality(
              textDirection: TextDirection.ltr,
              child: Slider(
                value: math.min(start, most),
                max: math.max(most, 1.0),
                onChanged: ready
                    ? (v) {
                        setState(() => start = math.min(v, most));
                        video.seekTo(Duration(milliseconds: start.round()));
                      }
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: ready ? () => Navigator.pop(context, start.round()) : null,
                icon: const Icon(Icons.content_cut),
                label: const Text('قص وكمّل'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VideoBox extends StatefulWidget {
  const VideoBox(this.file, {super.key, this.paused, this.onReady});
  final File file;
  final ValueNotifier<bool>? paused;
  final void Function(Duration)? onReady;

  @override
  State<VideoBox> createState() => _VideoBoxState();
}

class _VideoBoxState extends State<VideoBox> {
  late final VideoPlayerController video = VideoPlayerController.file(widget.file);

  void follow() {
    if (!video.value.isInitialized) return;
    widget.paused?.value == true ? video.pause() : video.play();
  }

  @override
  void initState() {
    super.initState();
    widget.paused?.addListener(follow);
    video.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      widget.onReady?.call(video.value.duration);
      if (widget.paused?.value != true) video.play();
    }).catchError((_) {});
  }

  @override
  void dispose() {
    widget.paused?.removeListener(follow);
    video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!video.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    return Center(
        child: AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video)));
  }
}

class VideoPage extends StatefulWidget {
  const VideoPage(this.file, {super.key});
  final File file;

  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  final paused = ValueNotifier(false);
  int round = 0;

  @override
  void dispose() {
    paused.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
              onPressed: () => setState(() {
                    paused.value = false;
                    round++;
                  }),
              icon: const Icon(Icons.replay)),
          IconButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                paused.value = true;
                try {
                  await native.invokeMethod('save', {
                    'path': widget.file.path,
                    'name': 'walak_${DateTime.now().millisecondsSinceEpoch}.mp4',
                    'open': false,
                  });
                  messenger.showSnackBar(const SnackBar(content: Text('انحفظ بالتنزيلات 📥')));
                } catch (_) {
                  messenger.showSnackBar(const SnackBar(content: Text('ما قدرت أحفظه')));
                }
              },
              icon: const Icon(Icons.download)),
        ],
      ),
      body: SafeArea(
        child: GestureDetector(
          onTap: () => paused.value = !paused.value,
          child: VideoBox(widget.file, key: ValueKey(round), paused: paused),
        ),
      ),
    );
  }
}

const statusColors = [Color(0xFF6A3DE8), Color(0xFF0084FF), Color(0xFF00897B), Color(0xFFE64A19), Color(0xFFC2185B)];

Timestamp dayAgo() => Timestamp.fromDate(DateTime.now().subtract(const Duration(hours: 24)));

typedef Statuses = List<QueryDocumentSnapshot<Map<String, dynamic>>>;

// One arc for every status, with a small gap between them.
class RingPainter extends CustomPainter {
  RingPainter(this.count);
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = count == 0 ? surface : orange;
    final box = (Offset.zero & size).deflate(1.5);
    if (count <= 1) {
      canvas.drawOval(box, pen);
      return;
    }
    final step = 2 * math.pi / count;
    final gap = math.min(0.16, step * 0.3);
    for (var i = 0; i < count; i++) {
      canvas.drawArc(box, -math.pi / 2 + i * step + gap / 2, step - gap, false, pen);
    }
  }

  @override
  bool shouldRepaint(RingPainter old) => old.count != count;
}

class StatusStrip extends StatefulWidget {
  const StatusStrip(this.friends, {super.key});
  final List<String> friends;

  @override
  State<StatusStrip> createState() => _StatusStripState();
}

class _StatusStripState extends State<StatusStrip> {
  final me = FirebaseAuth.instance.currentUser!.uid;
  final subs = <String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>{};
  final byUser = <String, Statuses>{};
  Statuses everyone = [];
  late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> public;

  @override
  void initState() {
    super.initState();
    public = db
        .collection('public_status')
        .where('at', isGreaterThan: dayAgo())
        .orderBy('at', descending: true)
        .limit(40)
        .snapshots()
        .listen((s) {
      if (mounted) setState(() => everyone = s.docs);
    }, onError: (_) {});
    follow();
    cleanUp();
  }

  void follow() {
    final wanted = {me, ...widget.friends};
    for (final uid in wanted) {
      subs.putIfAbsent(
          uid,
          () => db
                  .collection('users')
                  .doc(uid)
                  .collection('status')
                  .where('at', isGreaterThan: dayAgo())
                  .snapshots()
                  .listen((s) {
                if (mounted) setState(() => byUser[uid] = s.docs);
              }, onError: (_) {}));
    }
    for (final uid in subs.keys.toList()) {
      if (!wanted.contains(uid)) {
        subs.remove(uid)!.cancel();
        byUser.remove(uid);
      }
    }
  }

  // Old statuses are removed from the server when their owner opens the app.
  Future<void> cleanUp() async {
    try {
      final old = await db
          .collection('users')
          .doc(me)
          .collection('status')
          .where('at', isLessThan: dayAgo())
          .get();
      for (final d in old.docs) {
        await removeStatus(d.id);
      }
    } catch (_) {}
  }

  @override
  void didUpdateWidget(StatusStrip old) {
    super.didUpdateWidget(old);
    follow();
  }

  @override
  void dispose() {
    public.cancel();
    for (final s in subs.values) {
      s.cancel();
    }
    super.dispose();
  }

  void compose() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const StatusComposer()));
  }

  void view(String uid, String name, Statuses items) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => StatusViewer(name: name, items: items, mine: uid == me)));
  }

  Widget circle(String uid, String label, int count, String note, VoidCallback onTap,
      {Widget? trailing}) {
    return ListTile(
      onTap: onTap,
      leading: CustomPaint(
        painter: RingPainter(count),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Avatar(Contact(label.isEmpty ? '؟' : label, '', '', 0, blue, false, uid: uid),
              radius: 24),
        ),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(note, style: const TextStyle(color: grey)),
      trailing: trailing,
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = <String, Map<String, QueryDocumentSnapshot<Map<String, dynamic>>>>{};
    final since = dayAgo();
    for (final d in [...byUser.values.expand((list) => list), ...everyone]) {
      final at = d.data()['at'] as Timestamp?;
      if (at != null && at.compareTo(since) < 0) continue;
      people.putIfAbsent('${d.data()['uid']}', () => {})[d.id] = d;
    }
    Statuses sorted(String uid) {
      int when(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
          (d.data()['at'] as Timestamp?)?.millisecondsSinceEpoch ?? (1 << 52);
      return people[uid]!.values.toList()..sort((a, b) => when(a).compareTo(when(b)));
    }

    final mine = people.containsKey(me);
    final others = people.keys.where((u) => u != me).toList()
      ..sort((a, b) =>
          (widget.friends.contains(a) ? 0 : 1).compareTo(widget.friends.contains(b) ? 0 : 1));
    String ago(Statuses items) {
      final at = (items.last.data()['at'] as Timestamp?)?.toDate();
      final minutes = at == null ? 0 : DateTime.now().difference(at).inMinutes;
      return minutes < 60 ? 'قبل $minutes دقيقة' : 'قبل ${minutes ~/ 60} ساعة';
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        circle(
          me,
          'حالتي',
          mine ? sorted(me).length : 0,
          mine ? ago(sorted(me)) : 'كبّس وحط حالة',
          () => mine ? view(me, 'حالتي', sorted(me)) : compose(),
          trailing: tileButton('plus', 'حالة جديدة', compose),
        ),
        const Divider(height: 1),
        for (final uid in others)
          circle(
            uid,
            '${sorted(uid).last.data()['name']}',
            sorted(uid).length,
            ago(sorted(uid)),
            () => view(uid, '${sorted(uid).last.data()['name']}', sorted(uid)),
            trailing: widget.friends.contains(uid)
                ? null
                : const Text('🌍', style: TextStyle(fontSize: 20)),
          ),
        if (others.isEmpty)
          const Padding(
            padding: EdgeInsets.all(30),
            child: Text('لسا ما حدا حط حالة 🦗',
                textAlign: TextAlign.center, style: TextStyle(color: grey)),
          ),
      ],
    );
  }
}

CollectionReference<Map<String, dynamic>> statusViews(String owner, String id) =>
    db.collection('users').doc(owner).collection('status').doc(id).collection('views');

Future<void> removeStatus(String id) async {
  final me = FirebaseAuth.instance.currentUser!.uid;
  try {
    for (final v in (await statusViews(me, id).get()).docs) {
      await v.reference.delete();
    }
  } catch (_) {}
  try {
    final data = (await db.collection('users').doc(me).collection('status').doc(id).get()).data();
    final video = data?['video'] as String?;
    if (video != null) {
      final media = db.collection('users').doc(me).collection('media').doc(video);
      await deleteParts(media.collection('parts'));
      await media.delete();
    }
  } catch (_) {}
  try {
    await db.collection('public_status').doc(id).delete();
  } catch (_) {}
  await db.collection('users').doc(me).collection('status').doc(id).delete();
}

class StatusComposer extends StatefulWidget {
  const StatusComposer({super.key});

  @override
  State<StatusComposer> createState() => _StatusComposerState();
}

class _StatusComposerState extends State<StatusComposer> {
  final words = TextEditingController();
  Uint8List? picture;
  Video? video;
  double? progress;
  int color = 0;
  bool public = false;
  bool busy = false;

  @override
  void dispose() {
    words.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> pick(ImageSource source) async {
    try {
      final picked = await ImagePicker()
          .pickImage(source: source, maxWidth: 1080, maxHeight: 1080, imageQuality: 55);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 700000) return show('الصورة تقيلة كتير 🐘');
      if (mounted) {
        setState(() {
          picture = bytes;
          video = null;
        });
      }
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  Future<void> pickVideo(ImageSource source) async {
    try {
      final picked =
          await ImagePicker().pickVideo(source: source);
      if (picked == null || !mounted) return;
      setState(() => busy = true);
      if (!mounted) return;
      final ready = await prepareVideo(context, picked.path, 30);
      if (ready != null && mounted) {
        setState(() {
          video = ready;
          picture = ready.thumb;
        });
      }
    } catch (e) {
      show('$e');
    }
    if (mounted) setState(() => busy = false);
  }

  void chooseVideo() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.videocam, color: blue),
              title: const Text('صوّر فيديو 🎥'),
              onTap: () {
                Navigator.pop(sheet);
                pickVideo(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.video_library, color: blue),
              title: const Text('من المعرض 🎬'),
              onTap: () {
                Navigator.pop(sheet);
                pickVideo(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> publish() async {
    final text = words.text.trim();
    final image = picture;
    final film = video;
    if (text.isEmpty && image == null && film == null) return show('اكتب إشي أو حط صورة 😄');
    setState(() => busy = true);
    try {
      final me = FirebaseAuth.instance.currentUser!.uid;
      final name = (await db.collection('users').doc(me).get()).data()?['name'] ?? '';
      final own = db.collection('users').doc(me).collection('status').doc();
      String? videoId;
      if (film != null) {
        final media = db.collection('users').doc(me).collection('media').doc();
        await media.set({'public': public});
        await uploadParts(media.collection('parts'), film.bytes, (p) {
          if (mounted) setState(() => progress = p);
        });
        videoId = media.id;
      }
      final data = {
        if (videoId != null) 'video': videoId,
        if (videoId != null) 'size': film!.bytes.length,
        'uid': me,
        'name': name,
        'at': FieldValue.serverTimestamp(),
        'text': text,
        'color': color,
        'public': public,
        if (image != null) 'image': Blob(image),
      };
      final batch = db.batch();
      batch.set(own, data);
      if (public) batch.set(db.collection('public_status').doc(own.id), data);
      await batch.commit();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      show('ما انتشرت: ${e is FirebaseException ? e.code : e}');
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = picture;
    return Scaffold(
      backgroundColor: statusColors[color],
      appBar: AppBar(
        backgroundColor: statusColors[color],
        surfaceTintColor: statusColors[color],
        foregroundColor: Colors.white,
        title: const Text('حالة جديدة'),
        actions: [
          IconButton(
              onPressed: () => setState(() => color = (color + 1) % statusColors.length),
              icon: const Icon(Icons.palette)),
          IconButton(
              onPressed: () => pick(ImageSource.camera), icon: const Icon(Icons.photo_camera)),
          IconButton(onPressed: () => pick(ImageSource.gallery), icon: const Icon(Icons.photo)),
          IconButton(onPressed: busy ? null : chooseVideo, icon: const Icon(Icons.videocam)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: image == null
                  ? const SizedBox()
                  : Padding(
                      padding: const EdgeInsets.all(12),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Image.memory(image),
                          if (video != null)
                            const Icon(Icons.play_circle_fill, size: 64, color: Colors.white),
                        ],
                      ),
                    ),
            ),
            if (busy) LinearProgressIndicator(value: progress, color: Colors.white),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: words,
                maxLength: 200,
                maxLines: 3,
                minLines: 1,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'شو عندك؟ 💬',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                  counterStyle: TextStyle(color: Colors.white70),
                ),
              ),
            ),
            if (image == null) const Spacer(),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ChoiceChip(
                      label: const Text('أصحابي 👥'),
                      selected: !public,
                      onSelected: (_) => setState(() => public = false)),
                  const SizedBox(width: 8),
                  ChoiceChip(
                      label: const Text('العامة 🌍'),
                      selected: public,
                      onSelected: (_) => setState(() => public = true)),
                  const Spacer(),
                  FilledButton(
                      onPressed: busy ? null : publish, child: Text(busy ? 'لحظة...' : 'انشر 🚀')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusViewer extends StatefulWidget {
  const StatusViewer({super.key, required this.name, required this.items, required this.mine});
  final String name;
  final Statuses items;
  final bool mine;

  @override
  State<StatusViewer> createState() => _StatusViewerState();
}

class _StatusViewerState extends State<StatusViewer> with SingleTickerProviderStateMixin {
  int index = 0;
  Stream<QuerySnapshot<Map<String, dynamic>>>? views;
  final paused = ValueNotifier(false);
  final films = <String, Future<File>>{};
  final reply = TextEditingController();
  final focus = FocusNode();
  final marks = <String, Future<void>>{};
  bool friend = false;
  late final AnimationController progress =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    progress.addStatusListener((s) {
      if (s == AnimationStatus.completed) next();
    });
    focus.addListener(() => focus.hasFocus ? hold() : resume());
    opened();
    checkFriend();
  }

  // Only friends can get a message about their status.
  Future<void> checkFriend() async {
    if (widget.mine) return;
    try {
      final me = FirebaseAuth.instance.currentUser!.uid;
      final doc = await friendDoc(me, '${widget.items.first.data()['uid']}').get();
      if (mounted) setState(() => friend = doc.data()?['status'] == 'friend');
    } catch (_) {}
  }

  String quote(Map<String, dynamic> data) {
    final words = '${data['text'] ?? ''}';
    final kind = data['video'] != null ? '🎬' : (data['image'] != null ? '📷' : '');
    return '⭕ حالة: $kind $words';
  }

  Future<void> answer(String text, {bool emoji = false}) async {
    final d = widget.items[index];
    final owner = '${d.data()['uid']}';
    try {
      if (emoji) {
        burst(context, text);
        Sfx.play('tick');
        await marks[d.id];
        final me = FirebaseAuth.instance.currentUser!.uid;
        await statusViews(owner, d.id).doc(me).update({'reaction': text});
      }
      if (friend) {
        await sendTo(owner, text, {'text': text, 'reply': quote(d.data()), 'replyFrom': owner});
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ما زبط: ${e.code}')));
      }
    }
  }

  void sendReply() {
    final text = reply.text.trim();
    if (text.isEmpty) return;
    reply.clear();
    focus.unfocus();
    answer(text);
  }

  Widget answerBar() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final e in ['👍', '❤️', '😂', '😘'])
                  InkWell(
                    onTap: () => answer(e, emoji: true),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(e, style: const TextStyle(fontSize: 32)),
                    ),
                  ),
              ],
            ),
            if (friend)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: reply,
                      focusNode: focus,
                      onSubmitted: (_) => sendReply(),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'رد على الحالة...',
                        hintStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  tileButton('send', 'إرسال', sendReply, 40),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<File> film(QueryDocumentSnapshot<Map<String, dynamic>> d) => films.putIfAbsent(d.id, () {
        final data = d.data();
        final parts = db
            .collection('users')
            .doc('${data['uid']}')
            .collection('media')
            .doc('${data['video']}')
            .collection('parts');
        return fetchParts(parts, '${data['video']}.mp4', (data['size'] as num).toInt());
      });

  // A video sets its own length once it is ready.
  void videoReady(String id, Duration length) {
    if (!mounted || widget.items[index].id != id) return;
    progress.duration = length > Duration.zero ? length : const Duration(seconds: 6);
    progress.forward(from: 0);
  }

  // Mine: watch who saw it. Someone else's: record that I saw it.
  void opened() {
    final d = widget.items[index];
    paused.value = false;
    if (d.data()['video'] == null) {
      progress.duration = const Duration(seconds: 6);
      progress.forward(from: 0);
    } else {
      progress.stop();
      progress.value = 0;
    }
    final owner = '${d.data()['uid']}';
    if (widget.mine) {
      views = statusViews(owner, d.id).orderBy('at', descending: true).snapshots();
    } else {
      marks[d.id] = markViewed(owner, d.id);
    }
  }

  Future<void> markViewed(String owner, String id) async {
    try {
      final me = FirebaseAuth.instance.currentUser!.uid;
      final view = statusViews(owner, id).doc(me);
      final name = (await db.collection('users').doc(me).get()).data()?['name'] ?? '';
      // Only the first time counts; a second write is refused by the rules.
      await view.set({'name': name, 'at': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  void hold() {
    progress.stop();
    paused.value = true;
  }

  void resume() {
    paused.value = false;
    // A video still loading starts the bar itself.
    if (widget.items[index].data()['video'] == null || progress.value > 0) progress.forward();
  }

  Future<void> showViewers(List<QueryDocumentSnapshot<Map<String, dynamic>>> seen) async {
    hold();
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: seen.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(30),
                child: Text('لسا ما حدا شافها 🦗', textAlign: TextAlign.center),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final v in seen)
                    ListTile(
                      leading: Avatar(
                          Contact('${v.data()['name']}'.isEmpty ? '؟' : '${v.data()['name']}', '',
                              '', 0, blue, false,
                              uid: v.id),
                          radius: 20),
                      title: Text('${v.data()['name']}'),
                      trailing: Text(
                          '${v.data()['reaction'] ?? ''}  ${clockTime(v.data()['at'] as Timestamp?)}',
                          style: const TextStyle(color: grey, fontSize: 16)),
                    ),
                ],
              ),
      ),
    );
    if (mounted) resume();
  }

  String clockTime(Timestamp? at) {
    final t = at?.toDate();
    return t == null ? '' : '${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    progress.dispose();
    paused.dispose();
    reply.dispose();
    focus.dispose();
    super.dispose();
  }

  void next() {
    if (!mounted) return;
    if (index + 1 >= widget.items.length) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      index++;
      opened();
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.items[index];
    final data = d.data();
    final image = data['image'] as Blob?;
    final text = '${data['text'] ?? ''}';
    final at = (data['at'] as Timestamp?)?.toDate();
    final ago = at == null ? 0 : DateTime.now().difference(at).inMinutes;
    final color = statusColors[((data['color'] as num?)?.toInt() ?? 0) % statusColors.length];
    return Scaffold(
      backgroundColor: image == null ? color : Colors.black,
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: next,
          onLongPressStart: (_) => hold(),
          onLongPressEnd: (_) => resume(),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: AnimatedBuilder(
                  animation: progress,
                  builder: (_, __) => Row(
                    children: [
                      for (var i = 0; i < widget.items.length; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                  minHeight: 4,
                                  value: i < index ? 1.0 : (i == index ? progress.value : 0.0),
                                  color: Colors.white,
                                  backgroundColor: Colors.white30),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              ListTile(
                title: Text('${widget.name}  ${index + 1}/${widget.items.length}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text(
                    '${ago < 60 ? 'قبل $ago دقيقة' : 'قبل ${ago ~/ 60} ساعة'}  ${data['public'] == true ? '🌍' : '👥'}',
                    style: const TextStyle(color: Colors.white70)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.mine)
                      IconButton(
                          onPressed: () async {
                            progress.stop();
                            final navigator = Navigator.of(context);
                            try {
                              await removeStatus(d.id);
                            } catch (_) {}
                            navigator.pop();
                          },
                          icon: const Icon(Icons.delete, color: Colors.white)),
                    IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, color: Colors.white)),
                  ],
                ),
              ),
              Expanded(
                child: data['video'] != null
                    ? FutureBuilder<File>(
                        key: ValueKey('video-${d.id}'),
                        future: film(d),
                        builder: (context, snap) {
                          final file = snap.data;
                          if (file != null) {
                            return VideoBox(file,
                                paused: paused, onReady: (length) => videoReady(d.id, length));
                          }
                          return Center(
                              child: snap.hasError
                                  ? const Text('ما نزل الفيديو 😕',
                                      style: TextStyle(color: Colors.white))
                                  : const CircularProgressIndicator(color: Colors.white));
                        },
                      )
                    : image == null
                        ? const SizedBox()
                        : Center(child: Image.memory(image.bytes, gaplessPlayback: true)),
              ),
              if (text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 26, color: Colors.white)),
                ),
              if (image == null && data['video'] == null) const Spacer(),
              if (widget.mine)
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  key: ValueKey(d.id),
                  stream: views,
                  builder: (context, snap) {
                    final seen = snap.data?.docs ?? [];
                    return TextButton.icon(
                      onPressed: () => showViewers(seen),
                      icon: const Icon(Icons.visibility, color: Colors.white),
                      label: Text('${seen.length} شافوها',
                          style: const TextStyle(color: Colors.white, fontSize: 17)),
                    );
                  },
                )
              else
                answerBar(),
            ],
          ),
        ),
      ),
    );
  }
}

// A button picture from the app identity.
final _tiles = <String, Uint8List>{};

Widget tile(String name, [double size = 36]) => Image.memory(
    _tiles.putIfAbsent(name, () => base64Decode(tileData[name]!)),
    width: size,
    height: size,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium);

Widget tileButton(String name, String label, VoidCallback onTap,
        [double size = 36, Color? caption]) =>
    Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(size / 4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tile(name, size),
              if (caption != null)
                Text(label, style: TextStyle(fontSize: 10, height: 1.3, color: caption)),
            ],
          ),
        ),
      ),
    );

// A row of choices at the bottom of the screen.
void choose(BuildContext context, List<(String, String, VoidCallback)> items) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: navy,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final (icon, label, action) in items)
              InkWell(
                onTap: () {
                  Navigator.pop(sheet);
                  action();
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    tile(icon, 72),
                    const SizedBox(height: 8),
                    Text(label, style: const TextStyle(color: Colors.white, fontSize: 15)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

void soon(BuildContext context, String what) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$what جاية قريباً 🚧')));
}

// Sends a chat message from outside the chat screen (status reactions and replies).
Future<void> sendTo(String other, String summary, Map<String, dynamic> content) async {
  final me = FirebaseAuth.instance.currentUser!.uid;
  final ids = [me, other]..sort();
  final now = FieldValue.serverTimestamp();
  final last = {'last': summary, 'lastFrom': me, 'lastAt': now};
  final batch = db.batch();
  batch.set(db.collection('chats').doc(ids.join('_')).collection('messages').doc(),
      {...content, 'from': me, 'at': now});
  batch.update(friendDoc(me, other), last);
  batch.update(friendDoc(other, me), {...last, 'unread': FieldValue.increment(1)});
  await batch.commit();
  unawaited(server('notify', {'to': other}));
}

class StatusPage extends StatefulWidget {
  const StatusPage({super.key});

  @override
  State<StatusPage> createState() => _StatusPageState();
}

class _StatusPageState extends State<StatusPage> {
  late final friends = db
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser!.uid)
      .collection('friends')
      .snapshots();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Header('الحالات'),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: friends,
            builder: (context, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              return StatusStrip([
                for (final d in snap.data!.docs)
                  if (d.data()['status'] == 'friend') d.id
              ]);
            },
          ),
        ),
      ],
    );
  }
}

class MarketPage extends StatelessWidget {
  const MarketPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Header('السوق'),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                tile('market', 110),
                const SizedBox(height: 16),
                const Text('سوق ولك الووو قريباً 🛒\nبيع واشتري وفاصل بالدردشة',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: grey)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class PersonPage extends StatelessWidget {
  const PersonPage(this.contact, this.uid, {super.key});
  final Contact contact;
  final String uid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الملف الشخصي')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(child: Avatar(contact, radius: 90)),
          const SizedBox(height: 16),
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: db.collection('users').doc(uid).snapshots(),
            builder: (context, snap) {
              final data = snap.data?.data();
              return Column(
                children: [
                  Text('${data?['name'] ?? contact.name}',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                  Text('${data?['bio'] ?? ''}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, color: grey)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final me = FirebaseAuth.instance.currentUser!.uid;
  late final friends = db.collection('users').doc(me).collection('friends').snapshots();

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void openSearch() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchPage()));
  }

  Future<void> deleteChat(String uid, String name) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('متأكد يا زلمة؟ 🗑️'),
        content: Text('تنحذف محادثة $name من عندك بس. الصداقة بتضل.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('حذف', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await friendDoc(me, uid).update({
        'cleared': FieldValue.serverTimestamp(),
        'last': FieldValue.delete(),
        'lastFrom': FieldValue.delete(),
        'lastAt': FieldValue.delete(),
        'unread': 0,
      });
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  Future<void> answer(String other, bool accept) async {
    final batch = db.batch();
    if (accept) {
      batch.update(friendDoc(me, other), {'status': 'friend'});
      batch.update(friendDoc(other, me), {'status': 'friend'});
    } else {
      batch.delete(friendDoc(me, other));
      batch.delete(friendDoc(other, me));
    }
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Header(
          'ولك الووو',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              tileButton('search', 'دوّر صاحب', openSearch, 38, Colors.white),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const ProfilePage())),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                      color: lightNavy, borderRadius: BorderRadius.circular(22)),
                  child: Avatar(
                      Contact(FirebaseAuth.instance.currentUser!.email!.toUpperCase(), '', '', 0,
                          blue, false,
                          uid: me),
                      radius: 27),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: InkWell(
            onTap: openSearch,
            borderRadius: BorderRadius.circular(30),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(30)),
              child: const Row(
                children: [
                  Icon(Icons.search, color: grey),
                  SizedBox(width: 10),
                  Text('بحث', style: TextStyle(color: grey, fontSize: 16)),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: friends,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('خطأ: ${snap.error}'));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              int when(Map<String, dynamic> d) =>
                  (d['lastAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                  (d.containsKey('lastAt') ? 1 << 52 : 0);
              final docs = snap.data!.docs.toList()
                ..sort((a, b) => when(b.data()).compareTo(when(a.data())));
              if (docs.isEmpty) {
                return const SingleChildScrollView(
                  child: Column(
                    children: [
                      SizedBox(height: 40),
                      Logo(),
                      SizedBox(height: 16),
                      Text('ولا صاحب؟ 😢 كبّس على البحث ودوّرلك على حدا'),
                    ],
                  ),
                );
              }
              return ListView(
                padding: EdgeInsets.zero,
                children: [for (final d in docs) person(d.id, d.data())],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget person(String uid, Map<String, dynamic> data) {
    const palette = [Color(0xFF26A69A), Color(0xFFEC407A), Color(0xFF42A5F5), Color(0xFFFFA726)];
    final name = '${data['name']}';
    final c = Contact(name.isEmpty ? '؟' : name, '', '', 0,
        palette[uid.codeUnitAt(0) % palette.length], false,
        uid: uid);
    final status = data['status'];
    final unread = (data['unread'] as num?)?.toInt() ?? 0;

    String subtitle = '${data['last'] ?? 'يلا احكيله الو 👋'}';
    if (status == 'sent') subtitle = 'مستنيين حضرته يوافق ⏳';
    if (status == 'incoming') subtitle = 'بده يصير صاحبك 🤝';
    if (status == 'blocked') subtitle = 'محظور 🚫 (كبّس لتفك الحظر)';

    Widget? trailing;
    if (status == 'incoming') {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
              onPressed: () => answer(uid, true),
              icon: const Icon(Icons.check_circle, color: Colors.greenAccent)),
          IconButton(
              onPressed: () => answer(uid, false),
              icon: const Icon(Icons.cancel, color: Colors.red)),
        ],
      );
    } else if (unread > 0) {
      trailing = CircleAvatar(
        radius: 12,
        backgroundColor: orange,
        child: Text('$unread', style: const TextStyle(fontSize: 12, color: Colors.white)),
      );
    }

    return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: status == 'friend'
            ? Active(uid,
                builder: (context, online, _) => dotted(Avatar(c, radius: 28), online))
            : Avatar(c, radius: 28),
        title: Text(c.name,
            style: TextStyle(
                fontSize: 17, fontWeight: unread > 0 ? FontWeight.w900 : FontWeight.w500)),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: unread > 0 ? FontWeight.w900 : FontWeight.normal,
            color: unread > 0 ? ink : grey,
          ),
        ),
        trailing: trailing,
        onLongPress: status == 'friend' ? () => deleteChat(uid, c.name) : null,
        onTap: status == 'friend'
            ? () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatRoom(
                      contact: c,
                      uid: uid,
                      cleared: data.containsKey('cleared')
                          ? (data['cleared'] as Timestamp?) ?? Timestamp.now()
                          : null,
                    ),
                  ),
                )
            : status == 'blocked'
                ? () => unblock(uid, c.name)
                : null,
    );
  }

  Future<void> unblock(String uid, String name) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('تفك الحظر عن $name؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('لا')),
          TextButton(
              onPressed: () => Navigator.pop(dialog, true), child: const Text('فك الحظر')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await friendDoc(me, uid).update({'status': 'friend'});
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final me = FirebaseAuth.instance.currentUser!.uid;
  final query = TextEditingController();
  List<MapEntry<String, String>> results = [];
  final bios = <String, String>{};
  String message = 'ابحث باسم المستخدم أو الاسم أو الإيميل 🔎';
  Timer? wait;
  int latest = 0;
  String mode = 'username';

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void typed(String text) {
    wait?.cancel();
    wait = Timer(const Duration(milliseconds: 400), () => search(text));
  }

  void changeMode(String value) {
    setState(() {
      mode = value;
      results = [];
      bios.clear();
      message = value == 'phone'
          ? 'البحث برقم الهاتف سيتاح بعد إعداد التحقق والحماية 🔒'
          : 'اكتب للبحث 🔎';
    });
    if (value != 'phone' && query.text.trim().isNotEmpty) search(query.text);
  }

  Future<void> search(String text) async {
    final turn = ++latest;
    final raw = text.trim();
    final key = searchKey(raw);
    var found = <MapEntry<String, String>>[];
    var note = 'دوّرنا تحت الكنباية وما لقينا حدا 🛋️';
    try {
      if (raw.isEmpty) {
        note = 'اكتب للبحث 🔎';
      } else if (mode == 'phone') {
        note = 'البحث برقم الهاتف يحتاج تأكيد SMS وفهرساً خاصاً لا يكشف أرقام المستخدمين. سنفعّله بعد إعداد خدمة التحقق 🔒';
      } else if (mode == 'username') {
        final username = usernameKey(raw.startsWith('@') ? raw.substring(1) : raw);
        if (username.isNotEmpty) {
          final claim = (await db.collection('usernames').doc(username).get()).data();
          final uid = claim?['uid'] as String?;
          if (uid != null) {
            final userDoc = await db.collection('users').doc(uid).get();
            if (userDoc.exists) {
              final data = userDoc.data() ?? {};
              found = [MapEntry(uid, '${data['name'] ?? data['username'] ?? username}')];
              bios[uid] = '${data['bio'] ?? ''}';
            }
          }
        }
      } else if (mode == 'email' || key.contains('@')) {
        final email = raw.toLowerCase();
        if (!email.contains('/')) {
          final d = (await db.collection('emails').doc(email).get()).data();
          if (d != null) found = [MapEntry('${d['uid']}', '${d['name']}')];
        }
      } else {
        final snap = await db
            .collection('users')
            .orderBy('search')
            .startAt([key])
            .endAt(['$key\uf8ff'])
            .limit(20)
            .get();
        found = [for (final d in snap.docs) MapEntry(d.id, '${d.data()['name']}')];
        for (final d in snap.docs) {
          bios[d.id] = '${d.data()['bio'] ?? ''}';
        }
      }
    } on FirebaseException catch (e) {
      note = 'ما زبط: ${e.code}';
    }
    if (!mounted || turn != latest) return;
    setState(() {
      results = found.where((r) => r.key != me).toList();
      message = note;
    });
  }

  Future<void> add(String other, String name) async {
    try {
      final current = (await friendDoc(me, other).get()).data();
      if (current != null) {
        return show(current['status'] == 'friend' ? 'أنتو أصدقاء' : 'في طلب بينكم من قبل');
      }
      final myName = (await db.collection('users').doc(me).get()).data()!['name'];
      final batch = db.batch();
      batch.set(friendDoc(me, other), {'name': name, 'status': 'sent'});
      batch.set(friendDoc(other, me), {'name': myName, 'status': 'incoming'});
      await batch.commit();
      unawaited(server('notify', {'to': other}));
      show('طار الطلب 🕊️');
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  @override
  void dispose() {
    wait?.cancel();
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: query,
          autofocus: true,
          onChanged: typed,
          style: const TextStyle(color: Colors.white),
          cursorColor: Colors.white,
          textDirection: mode == 'phone' ? TextDirection.ltr : TextDirection.rtl,
          keyboardType: mode == 'phone' ? TextInputType.phone : TextInputType.text,
          decoration: InputDecoration(
            hintText: mode == 'username'
                ? 'اسم المستخدم مثل walak_123'
                : mode == 'phone'
                    ? 'رقم الهاتف'
                    : mode == 'email'
                        ? 'البريد الإلكتروني'
                        : 'الاسم',
            hintStyle: const TextStyle(color: Colors.white70),
            border: InputBorder.none,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('اسم المستخدم'),
                  selected: mode == 'username',
                  onSelected: (_) => changeMode('username'),
                ),
                ChoiceChip(
                  label: const Text('الاسم'),
                  selected: mode == 'name',
                  onSelected: (_) => changeMode('name'),
                ),
                ChoiceChip(
                  label: const Text('الإيميل'),
                  selected: mode == 'email',
                  onSelected: (_) => changeMode('email'),
                ),
                ChoiceChip(
                  label: const Text('رقم الهاتف'),
                  selected: mode == 'phone',
                  onSelected: (_) => changeMode('phone'),
                ),
              ],
            ),
          ),
          Expanded(
            child: results.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(message, textAlign: TextAlign.center,
                          style: const TextStyle(color: grey)),
                    ),
                  )
                : ListView(
                    children: [
                      for (final r in results)
                        ListTile(
                          leading: Avatar(
                              Contact(r.value.isEmpty ? '؟' : r.value, '', '', 0, blue, false,
                                  uid: r.key),
                              radius: 24),
                          title: Text(r.value),
                          subtitle: (bios[r.key] ?? '').isEmpty
                              ? null
                              : Text(bios[r.key]!,
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: FilledButton(
                            onPressed: () => add(r.key, r.value),
                            child: const Text('إضافة'),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

const stickerColors = [Colors.white, Color(0xFFFFE234), Color(0xFFFF2D55), blue, Color(0xFF34C759), ink];

// Draws a sticker on a 384x384 canvas: used for the live preview and the saved picture.
void paintSticker(Canvas canvas, ui.Image image,
    {required bool frame, required String text, required int color, required Offset at, required double size}) {
  final source = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
  final scale = math.min(352 / image.width, 352 / image.height);
  final target = Rect.fromCenter(
      center: const Offset(192, 192), width: image.width * scale, height: image.height * scale);
  if (frame) {
    final white = Paint()..colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcIn);
    for (var i = 0; i < 24; i++) {
      final angle = i * math.pi / 12;
      canvas.drawImageRect(
          image, source, target.shift(Offset(math.cos(angle) * 9, math.sin(angle) * 9)), white);
    }
  }
  canvas.drawImageRect(image, source, target, Paint()..filterQuality = FilterQuality.medium);
  if (text.isEmpty) return;
  final edge = stickerColors[color] == ink ? Colors.white : ink;
  for (final outline in [true, false]) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: outline ? null : stickerColors[color],
          foreground: outline
              ? (Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = size / 6
                ..strokeJoin = StrokeJoin.round
                ..color = edge)
              : null,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    )..layout(maxWidth: 370);
    painter.paint(canvas, Offset(at.dx * 384 - painter.width / 2, at.dy * 384 - painter.height / 2));
  }
}

class StickerPainter extends CustomPainter {
  StickerPainter(this.draw);
  final void Function(Canvas) draw;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 384);
    draw(canvas);
  }

  @override
  bool shouldRepaint(StickerPainter old) => true;
}

Future<ui.Image> decodeImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  return (await codec.getNextFrame()).image;
}

Future<Uint8List> pngOf(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

// Cuts away the empty (transparent) edges and shrinks to at most 360 pixels.
Future<ui.Image> trimImage(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  var left = image.width, top = image.height, right = -1, bottom = -1;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (data!.getUint8((y * image.width + x) * 4 + 3) > 20) {
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
  }
  if (right < left) throw 'ما لقيت إشي بالصورة';
  final width = right - left + 1, height = bottom - top + 1;
  final scale = math.min(1.0, 360 / math.max(width, height));
  final w = math.max(1, (width * scale).round()), h = math.max(1, (height * scale).round());
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
      image,
      Rect.fromLTWH(left.toDouble(), top.toDouble(), width.toDouble(), height.toDouble()),
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..filterQuality = FilterQuality.medium);
  return recorder.endRecording().toImage(w, h);
}

class Draft {
  Draft(this.data, this.send);
  final Map<String, dynamic> data;
  final bool send;
}

class StickerEditor extends StatefulWidget {
  const StickerEditor(this.picture, {super.key, this.saved});
  final Uint8List picture;
  final Map<String, dynamic>? saved;

  @override
  State<StickerEditor> createState() => _StickerEditorState();
}

class _StickerEditorState extends State<StickerEditor> {
  final words = TextEditingController();
  ui.Image? image;
  ui.Image? original;
  bool frame = true;
  bool busy = false;
  int color = 0;
  double size = 52;
  Offset at = const Offset(0.5, 0.84);

  @override
  void initState() {
    super.initState();
    final saved = widget.saved;
    if (saved != null) {
      words.text = '${saved['text'] ?? ''}';
      // A sticker saved without its original already has its frame drawn.
      frame = saved['frame'] == true;
      color = (saved['color'] as num?)?.toInt() ?? 0;
      size = (saved['size'] as num?)?.toDouble() ?? 52;
      at = Offset((saved['x'] as num?)?.toDouble() ?? 0.5, (saved['y'] as num?)?.toDouble() ?? 0.84);
    }
    load();
  }

  @override
  void dispose() {
    words.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> load() async {
    try {
      final loaded = await trimImage(await decodeImage(widget.picture));
      if (mounted) setState(() => image = loaded);
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  Future<void> removeBackground() async {
    final before = image;
    if (before == null) return;
    setState(() => busy = true);
    final segmenter = SubjectSegmenter(
      options: SubjectSegmenterOptions(
        enableForegroundBitmap: true,
        enableForegroundConfidenceMask: false,
        enableMultipleSubjects:
            SubjectResultOptions(enableConfidenceMask: false, enableSubjectBitmap: false),
      ),
    );
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/cut.png');
      await file.writeAsBytes(await pngOf(before));
      final result = await segmenter.processImage(InputImage.fromFilePath(file.path));
      final cut = await trimImage(await decodeImage(result.foregroundBitmap!));
      if (mounted) {
        setState(() {
          original = before;
          image = cut;
          frame = true;
        });
      }
    } catch (_) {
      show('ما قدرت أشيل الخلفية. أول مرة بدها نت ودقيقة، جرّب كمان مرة ⏳');
    }
    try {
      await segmenter.close();
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }

  void draw(Canvas canvas, ui.Image picture) => paintSticker(canvas, picture,
      frame: frame, text: words.text.trim(), color: color, at: at, size: size);

  Future<void> done(bool send) async {
    final picture = image;
    if (picture == null || busy) return;
    setState(() => busy = true);
    try {
      var png = Uint8List(0);
      for (final side in [384, 300, 220]) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..scale(side / 384);
        draw(canvas, picture);
        png = await pngOf(await recorder.endRecording().toImage(side, side));
        if (png.length <= 500000) break;
      }
      final base = await pngOf(picture);
      final keep = png.length + base.length < 900000;
      if (!mounted) return;
      Navigator.pop(
          context,
          Draft({
            'data': Blob(png),
            if (keep) 'base': Blob(base),
            if (keep) 'text': words.text.trim(),
            if (keep) 'frame': frame,
            'color': color,
            'size': size,
            'x': at.dx,
            'y': at.dy,
          }, send));
    } catch (e) {
      show('ما زبط الملصق: $e');
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final picture = image;
    return Scaffold(
      appBar: AppBar(title: const Text('زبّط الملصق ✂️')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: SizedBox(
                width: 300,
                height: 300,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: const Color(0xFFB9C2CC), borderRadius: BorderRadius.circular(20)),
                  child: picture == null
                      ? const Center(child: CircularProgressIndicator())
                      : GestureDetector(
                          onPanUpdate: (d) => setState(() => at = Offset(
                              (at.dx + d.delta.dx / 300).clamp(0.0, 1.0),
                              (at.dy + d.delta.dy / 300).clamp(0.0, 1.0))),
                          child: CustomPaint(
                              painter: StickerPainter((canvas) => draw(canvas, picture))),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: busy ? null : removeBackground,
                  icon: const Icon(Icons.auto_fix_high),
                  label: Text(busy ? 'لحظة...' : 'شيل الخلفية'),
                ),
                if (original != null)
                  TextButton(
                      onPressed: () => setState(() {
                            image = original;
                            original = null;
                          }),
                      child: const Text('رجّع الخلفية')),
                FilterChip(
                  label: const Text('إطار أبيض'),
                  selected: frame,
                  onSelected: (v) => setState(() => frame = v),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: words,
              maxLength: 30,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'اكتب عالملصق (واسحب الكتابة بإصبعك)', filled: true, fillColor: surface),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < stickerColors.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => color = i),
                    child: CircleAvatar(
                      radius: color == i ? 20 : 15,
                      backgroundColor: grey,
                      child: CircleAvatar(
                          radius: color == i ? 17 : 13, backgroundColor: stickerColors[i]),
                    ),
                  ),
              ],
            ),
            Slider(value: size, min: 28, max: 90, onChanged: (v) => setState(() => size = v)),
            FilledButton.icon(
              onPressed: busy || picture == null ? null : () => done(true),
              icon: const Icon(Icons.send_rounded),
              label: const Text('احفظ وابعت'),
            ),
            TextButton(
              onPressed: busy || picture == null ? null : () => done(false),
              child: const Text('احفظ بس'),
            ),
          ],
        ),
      ),
    );
  }
}

class ClipMaker extends StatefulWidget {
  const ClipMaker({super.key});

  @override
  State<ClipMaker> createState() => _ClipMakerState();
}

class _ClipMakerState extends State<ClipMaker> {
  final title = TextEditingController();
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  Uint8List? audio;
  Uint8List? picture;
  String ext = 'm4a';
  bool recording = false;
  Timer? limit;

  @override
  void dispose() {
    limit?.cancel();
    title.dispose();
    recorder.dispose();
    player.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> record() async {
    try {
      if (recording) {
        limit?.cancel();
        final path = await recorder.stop();
        final bytes = path == null ? null : await File(path).readAsBytes();
        if (mounted) {
          setState(() {
            recording = false;
            audio = bytes;
            ext = 'm4a';
          });
        }
        return;
      }
      if (!await recorder.hasPermission()) return show('اسمحلي بالمايك 🎤');
      await player.stop();
      final dir = await getTemporaryDirectory();
      await recorder.start(
        const RecordConfig(
            encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100, numChannels: 1),
        path: '${dir.path}/maker.m4a',
      );
      if (!mounted) return;
      setState(() => recording = true);
      limit = Timer(const Duration(seconds: 30), () {
        if (recording) record();
      });
    } catch (e) {
      show('ما زبط التسجيل: $e');
    }
  }

  Future<void> pickAudio() async {
    try {
      final file = await openFile(acceptedTypeGroups: [
        XTypeGroup(label: 'audio', mimeTypes: ['audio/*', 'video/mpeg', 'video/mp4'])
      ]);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 600000) return show('المقطع طويل كتير، خليه أقل من 600 كيلو ✂️');
      final dot = file.name.lastIndexOf('.');
      var kind = dot < 0 ? 'mp3' : file.name.substring(dot + 1).toLowerCase();
      if (kind == 'mpeg') kind = 'mp3';
      if (title.text.isEmpty && dot > 0) title.text = file.name.substring(0, dot);
      if (mounted) {
        setState(() {
          audio = bytes;
          ext = kind;
        });
      }
    } catch (e) {
      show('ما زبط الملف: $e');
    }
  }

  Future<void> pickPicture() async {
    try {
      final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 200, maxHeight: 200, imageQuality: 70);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 200000) return show('الصورة كبيرة، جرّب غيرها 🐘');
      if (mounted) setState(() => picture = bytes);
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  Future<void> preview() async {
    final bytes = audio;
    if (bytes == null) return;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/maker_preview.$ext');
      await file.writeAsBytes(bytes);
      await player.stop();
      await player.play(DeviceFileSource(file.path));
    } catch (e) {
      show('ما اشتغل الصوت: $e');
    }
  }

  void done(bool send) {
    final bytes = audio;
    if (bytes == null || recording) return show('سجّل أو اختار صوت أول 🎤');
    if (title.text.trim().isEmpty) return show('سمّيه بإشي 😄');
    final image = picture;
    Navigator.pop(
        context,
        Draft({
          'audio': Blob(bytes),
          'ext': ext,
          'title': title.text.trim(),
          if (image != null) 'image': Blob(image),
        }, send));
  }

  @override
  Widget build(BuildContext context) {
    final image = picture;
    return Scaffold(
      appBar: AppBar(title: const Text('اعمل صوت مضحك 🗣️')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: GestureDetector(
                onTap: pickPicture,
                child: CircleAvatar(
                  radius: 55,
                  backgroundColor: surface,
                  backgroundImage: image == null ? null : MemoryImage(image),
                  child: image == null
                      ? const Icon(Icons.add_a_photo, size: 40, color: blue)
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: title,
              maxLength: 30,
              decoration:
                  const InputDecoration(labelText: 'اسم الصوت', filled: true, fillColor: surface),
            ),
            FilledButton.tonalIcon(
              onPressed: record,
              icon: Icon(recording ? Icons.stop_circle : Icons.mic),
              label: Text(recording ? 'وقّف التسجيل (لحد 30 ثانية)' : 'سجّل بصوتك'),
            ),
            FilledButton.tonalIcon(
              onPressed: recording ? null : pickAudio,
              icon: const Icon(Icons.audio_file),
              label: const Text('اختار ملف من التلفون'),
            ),
            if (audio != null && !recording)
              TextButton.icon(
                  onPressed: preview,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('اسمعه')),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => done(true),
              icon: const Icon(Icons.send_rounded),
              label: const Text('احفظ وابعت'),
            ),
            TextButton(onPressed: () => done(false), child: const Text('احفظ بس')),
          ],
        ),
      ),
    );
  }
}

class ChatRoom extends StatefulWidget {
  const ChatRoom({super.key, required this.contact, required this.uid, this.cleared});
  final Contact contact;
  final String uid;
  final Timestamp? cleared;

  static String? open;

  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> with WidgetsBindingObserver {
  static const emojis = ['👍', '❤️', '😂', '😘'];
  final input = TextEditingController();
  final me = FirebaseAuth.instance.currentUser!.uid;
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  late final CollectionReference<Map<String, dynamic>> messages;
  late final about = db.collection('users').doc(widget.uid).snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> stream;
  late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> reading;
  late final StreamSubscription<void> finished;
  late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> reacting;
  Map<String, String?>? theirs;
  Map<String, dynamic>? replying;
  Timer? clock;
  bool recording = false;
  int seconds = 0;
  String? playing;
  late Timestamp? since = widget.cleared;
  bool searching = false;
  final query = TextEditingController();

  @override
  void initState() {
    super.initState();
    ChatRoom.open = widget.uid;
    WidgetsBinding.instance.addObserver(this);
    final ids = [me, widget.uid]..sort();
    messages = db.collection('chats').doc(ids.join('_')).collection('messages');
    stream = messages
        .orderBy('at', descending: true)
        .limit(100)
        .snapshots(includeMetadataChanges: true);
    final mine = friendDoc(me, widget.uid);
    reading = mine.snapshots().listen((d) {
      if (((d.data()?['unread'] as num?) ?? 0) > 0) mine.update({'unread': 0});
    });
    reacting = messages.orderBy('at', descending: true).limit(100).snapshots().listen((snap) {
      final now = <String, String?>{
        for (final d in snap.docs)
          d.id: (d.data()['reactions'] as Map?)?[widget.uid] as String?
      };
      latestDocs = snap.docs;
      markRead();
      final before = theirs;
      theirs = now;
      if (before == null || !mounted) return;
      for (final entry in now.entries) {
        final emoji = entry.value;
        if (emoji != null && before.containsKey(entry.key) && before[entry.key] != emoji) {
          burst(context, emoji);
          Sfx.play(soundFor[emoji] ?? 'like');
          break;
        }
      }
    }, onError: (_) {});
    finished = player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => playing = null);
    });
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> latestDocs = [];
  final marked = <String>{};

  // Only while the chat is really on screen.
  void markRead() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (!mounted || (state != null && state != AppLifecycleState.resumed)) return;
    for (final d in latestDocs) {
      if (d.data()['from'] == widget.uid && d.data()['read'] != true && marked.add(d.id)) {
        d.reference.update({'read': true, 'got': true}).catchError((_) {
          marked.remove(d.id);
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => markRead();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ChatRoom.open = null;
    clock?.cancel();
    reading.cancel();
    finished.cancel();
    reacting.cancel();
    recorder.dispose();
    player.dispose();
    input.dispose();
    query.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void openProfile() {
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => PersonPage(widget.contact, widget.uid)));
  }

  Future<bool> sure(String title, String text, String yes) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(yes, style: const TextStyle(color: Colors.red))),
        ],
      ),
    );
    return answer == true;
  }

  Future<void> clearChat() async {
    if (!await sure('تمسح المحادثة؟ 🧹', 'بتنمسح من عندك بس.', 'امسح')) return;
    try {
      await friendDoc(me, widget.uid).update({
        'cleared': FieldValue.serverTimestamp(),
        'last': FieldValue.delete(),
        'lastFrom': FieldValue.delete(),
        'lastAt': FieldValue.delete(),
        'unread': 0,
      });
      if (mounted) setState(() => since = Timestamp.now());
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  Future<void> block() async {
    final name = widget.contact.name;
    if (!await sure('تحظر $name؟ 🚫', 'ما حدا فيكم بيقدر يبعت للتاني، وما بيشوف حالاتك.', 'احظر')) {
      return;
    }
    if (!mounted) return;
    final navigator = Navigator.of(context);
    try {
      await friendDoc(me, widget.uid).update({'status': 'blocked'});
      navigator.pop();
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  String preview(Map<String, dynamic> m) {
    if (m['audio'] != null) return '🎤 رسالة صوتية';
    if (m['sticker'] != null) return '🤪 ملصق';
    if (m['kind'] == 'video') return '🎬 فيديو';
    if (m['file'] != null) return '📎 ${m['name']}';
    if (m['image'] != null) return '📷 صورة';
    if (m['clip'] != null) return '🗣️ 😜';
    return '${m['text']}';
  }

  static const stickers = [
    '😂|متت ضحك',
    '🙄|يا زلمة!',
    '📞|ولك الووو',
    '🏃|جاي جاي',
    '😴|صحصح!',
    '🙆🏽‍♂️|على راسي',
    '☕|تعال عالقهوة',
    '😤|مطنشني؟',
  ];

  static const faces = ['🤪', '😜', '🤣', '😋', '😝', '🤓', '😏', '🙃', '🤠', '🥴', '😎', '🤡'];

  String face(String clip) =>
      faces[clip.codeUnits.fold<int>(0, (a, b) => a + b) % faces.length];

  String clipName(String clip) =>
      Media.names[clip] ??
      {'laugh': 'ضحكة', 'kiss': 'بوسة', 'heart': 'دقات قلب'}[clip] ??
      Media.title(clip);

  Widget clipIcon(String clip, double size) {
    final name = Media.names[clip];
    for (final picture in Media.inside('clips', Media.pictures)) {
      if (name != null && Media.names[picture] == name) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(size / 4),
          child: Image.asset(picture, width: size, height: size, fit: BoxFit.cover),
        );
      }
    }
    return Text(face(clip), style: TextStyle(fontSize: size * 0.75));
  }

  Future<void> playBytes(String id, List<int> bytes, String ext) async {
    try {
      await player.stop();
      if (playing == id) {
        setState(() => playing = null);
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/play_$id.$ext');
      await file.writeAsBytes(bytes);
      await player.play(DeviceFileSource(file.path));
      if (mounted) setState(() => playing = id);
    } catch (e) {
      show('ما اشتغل الصوت: $e');
    }
  }

  Future<void> playClip(String id, String clip) async {
    if (!clip.startsWith('clips/')) return Sfx.play(clip);
    final data = await rootBundle.load(clip);
    await playBytes(id, data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        clip.substring(clip.lastIndexOf('.') + 1));
  }

  Future<void> sendPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker()
          .pickImage(source: source, maxWidth: 1080, maxHeight: 1080, imageQuality: 60);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 700000) return show('الصورة تقيلة كتير 🐘');
      await deliver('📷 صورة', {'text': '', 'image': Blob(bytes)});
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  Widget stickerFace(String sticker) {
    if (sticker.startsWith('stickers/')) {
      return Image.asset(sticker,
          width: 150, errorBuilder: (_, __, ___) => const Text('🤷 حدّث التطبيق'));
    }
    final parts = sticker.split('|');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(parts.first, style: const TextStyle(fontSize: 70)),
        Text(parts.last,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: blue)),
      ],
    );
  }

  late final myStickers = db.collection('users').doc(me).collection('stickers');

  Future<void> editSticker(Uint8List picture,
      {Map<String, dynamic>? saved, DocumentReference<Map<String, dynamic>>? ref}) async {
    final draft = await Navigator.push<Draft>(
        context, MaterialPageRoute(builder: (_) => StickerEditor(picture, saved: saved)));
    if (draft == null || !mounted) return;
    try {
      unawaited((ref ?? myStickers.doc())
          .set(draft.data)
          .catchError((_) => show('ما انحفظ الملصق، تأكد من الرولز')));
      if (draft.send) {
        await deliver(
            '🤪 ملصق', {'text': '', 'sticker': 'custom', 'image': draft.data['data'] as Blob});
      } else {
        show('انحفظ بملصقاتك 🤩');
      }
    } catch (e) {
      show('ما زبط الملصق: $e');
    }
  }

  Future<void> addSticker() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera, color: blue),
              title: const Text('صوّر هلأ 📸'),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo, color: blue),
              title: const Text('من المعرض 🖼️'),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final picked = await ImagePicker()
          .pickImage(source: source, maxWidth: 720, maxHeight: 720, imageQuality: 90);
      if (picked == null) return;
      await editSticker(await picked.readAsBytes());
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  void manage(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (data['audio'] == null)
              ListTile(
                leading: const Icon(Icons.edit, color: blue),
                title: const Text('تعديل'),
                onTap: () {
                  Navigator.pop(sheet);
                  final base = data['base'] as Blob?;
                  editSticker((base ?? data['data'] as Blob).bytes,
                      saved: base == null ? {} : data, ref: d.reference);
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('حذف'),
              onTap: () {
                Navigator.pop(sheet);
                d.reference.delete();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> keep(Map<String, dynamic> m) async {
    try {
      await myStickers.add(m['clip'] != null
          ? {
              'audio': m['audio'],
              'ext': m['ext'],
              'title': m['title'],
              if (m['image'] != null) 'image': m['image'],
            }
          : {'data': m['image']});
      show('انضاف للمفضلة ⭐');
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  void pickSticker() {
    final all = [...Media.inside('stickers', Media.pictures), ...stickers];
    final added = myStickers.limit(100).snapshots();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: added,
          builder: (context, snap) => GridView.count(
            crossAxisCount: 3,
            padding: const EdgeInsets.all(12),
            children: [
              InkWell(
                onTap: () {
                  Navigator.pop(sheet);
                  addSticker();
                },
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_photo_alternate, size: 48, color: blue),
                    Text('اعمل ملصق'),
                  ],
                ),
              ),
              for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                if (d.data()['data'] != null)
                  InkWell(
                    onTap: () {
                      Navigator.pop(sheet);
                      deliver('🤪 ملصق',
                          {'text': '', 'sticker': 'custom', 'image': d.data()['data'] as Blob});
                    },
                    onLongPress: () {
                      Navigator.pop(sheet);
                      manage(d);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Image.memory((d.data()['data'] as Blob).bytes),
                    ),
                  ),
              for (final sticker in all)
                InkWell(
                  onTap: () {
                    Navigator.pop(sheet);
                    deliver('🤪 ملصق', {'text': '', 'sticker': sticker});
                  },
                  child: FittedBox(fit: BoxFit.scaleDown, child: stickerFace(sticker)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> sendOwnClip(Map<String, dynamic> data) => deliver('🗣️ 😜', {
        'text': '',
        'clip': 'custom',
        'audio': data['audio'],
        'ext': data['ext'],
        'title': data['title'],
        if (data['image'] != null) 'image': data['image'],
      });

  Future<void> makeClip() async {
    final draft = await Navigator.push<Draft>(
        context, MaterialPageRoute(builder: (_) => const ClipMaker()));
    if (draft == null || !mounted) return;
    unawaited(myStickers
        .add(draft.data)
        .then<void>((_) {})
        .catchError((_) => show('ما انحفظ الصوت، تأكد من الرولز')));
    if (draft.send) await sendOwnClip(draft.data);
  }

  late final files =
      db.collection('chats').doc(([me, widget.uid]..sort()).join('_')).collection('files');
  double? uploading;
  final loading = <String>{};

  Future<void> sendBig(String kind, String name, Uint8List bytes, Uint8List? thumb) async {
    final id = messages.doc().id;
    try {
      await uploadParts(files.doc(id).collection('parts'), bytes, (p) {
        if (mounted) setState(() => uploading = p);
      });
      await deliver(kind == 'video' ? '🎬 فيديو' : '📎 $name', {
        'text': '',
        'file': id,
        'kind': kind,
        'name': name,
        'size': bytes.length,
        if (thumb != null) 'thumb': Blob(thumb),
      });
    } catch (e) {
      show('ما انبعت: ${e is FirebaseException ? e.code : e}');
    }
  }

  Future<void> sendVideo(ImageSource source) async {
    if (uploading != null) return show('استنى اللي قبله يخلص ⏳');
    try {
      final picked =
          await ImagePicker().pickVideo(source: source);
      if (picked == null || !mounted) return;
      setState(() => uploading = 0);
      final video = await prepareVideo(context, picked.path, 90);
      if (video != null) await sendBig('video', 'video.mp4', video.bytes, video.thumb);
    } catch (e) {
      show('$e');
    }
    if (mounted) setState(() => uploading = null);
  }

  Future<void> sendFile() async {
    if (uploading != null) return show('استنى اللي قبله يخلص ⏳');
    try {
      final picked = await openFile();
      if (picked == null || !mounted) return;
      if (await picked.length() > maxFile) return show('أقصى حجم للملف 10 ميجا 🐘');
      setState(() => uploading = 0);
      await sendBig('file', picked.name.isEmpty ? 'file' : picked.name, await picked.readAsBytes(), null);
    } catch (e) {
      show('ما زبط الملف: $e');
    }
    if (mounted) setState(() => uploading = null);
  }

  Future<void> openBig(Map<String, dynamic> m) async {
    final id = '${m['file']}';
    if (!loading.add(id)) return;
    setState(() {});
    try {
      final name = '${m['name']}'.replaceAll(RegExp(r'[\\/:]'), '_');
      final ending = name.contains('.') ? name.substring(name.lastIndexOf('.')) : '';
      final file = await fetchParts(
          files.doc(id).collection('parts'), '$id$ending', (m['size'] as num).toInt());
      if (!mounted) return;
      if (m['kind'] == 'video') {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => VideoPage(file)));
      } else {
        final opened = await native
            .invokeMethod<bool>('save', {'path': file.path, 'name': name, 'open': true});
        if (opened != true) show('انحفظ بالتنزيلات 📥');
      }
    } catch (e) {
      show('ما نزل: ${e is FirebaseException ? e.code : e}');
    } finally {
      loading.remove(id);
      if (mounted) setState(() {});
    }
  }

  Widget bigBubble(Map<String, dynamic> m, Color color) {
    final busy = loading.contains('${m['file']}');
    final size = '${((m['size'] as num) / 1000000).toStringAsFixed(1)} ميجا';
    final thumb = m['thumb'] as Blob?;
    return InkWell(
      onTap: () => openBig(m),
      child: m['kind'] == 'video'
          ? Stack(
              alignment: Alignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: thumb == null
                      ? Container(width: 220, height: 140, color: Colors.black)
                      : Image.memory(thumb.bytes, width: 220, gaplessPlayback: true),
                ),
                busy
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Icon(Icons.play_circle_fill, size: 56, color: Colors.white),
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                busy
                    ? SizedBox(
                        width: 30, height: 30, child: CircularProgressIndicator(color: color))
                    : Icon(Icons.insert_drive_file, size: 34, color: color),
                const SizedBox(width: 10),
                Flexible(
                  child: Text('${m['name']}\n$size',
                      style: TextStyle(fontSize: 14, color: color)),
                ),
              ],
            ),
    );
  }

  Widget squarePicture(Blob picture, double size) => ClipRRect(
        borderRadius: BorderRadius.circular(size / 4),
        child: Image.memory(picture.bytes,
            width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true),
      );

  void pickClip() {
    final own = Media.inside('clips', Media.audio);
    final all = own.isEmpty ? ['laugh', 'kiss', 'heart'] : own;
    final added = myStickers.limit(100).snapshots();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: added,
          builder: (context, snap) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              ListTile(
                leading: const Icon(Icons.add_circle, size: 40, color: blue),
                title: const Text('اعمل صوت جديد'),
                onTap: () {
                  Navigator.pop(sheet);
                  makeClip();
                },
              ),
              for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                if (d.data()['audio'] != null)
                  ListTile(
                    leading: d.data()['image'] != null
                        ? squarePicture(d.data()['image'] as Blob, 44)
                        : Text(face(d.id), style: const TextStyle(fontSize: 32)),
                    title: Text('${d.data()['title']}'),
                    trailing: IconButton(
                        onPressed: () => playBytes(
                            d.id, (d.data()['audio'] as Blob).bytes, '${d.data()['ext']}'),
                        icon: const Icon(Icons.play_arrow, color: blue)),
                    onLongPress: () {
                      Navigator.pop(sheet);
                      manage(d);
                    },
                    onTap: () {
                      Navigator.pop(sheet);
                      sendOwnClip(d.data());
                    },
                  ),
              for (final clip in all)
                ListTile(
                  leading: clipIcon(clip, 44),
                  title: Text(clipName(clip)),
                  trailing: IconButton(
                      onPressed: () => Sfx.play(clip),
                      icon: const Icon(Icons.play_arrow, color: blue)),
                  onTap: () {
                    Navigator.pop(sheet);
                    deliver('🗣️ 😜', {'text': '', 'clip': clip});
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> deliver(String summary, Map<String, dynamic> content) async {
    final reply = replying;
    if (mounted) setState(() => replying = null);
    Sfx.play('send');
    final now = FieldValue.serverTimestamp();
    final last = {'last': summary, 'lastFrom': me, 'lastAt': now};
    final batch = db.batch();
    batch.set(messages.doc(), {
      ...content,
      'from': me,
      'at': now,
      if (reply != null) 'reply': preview(reply),
      if (reply != null) 'replyFrom': reply['from'],
    });
    batch.update(friendDoc(me, widget.uid), last);
    batch.update(friendDoc(widget.uid, me), {...last, 'unread': FieldValue.increment(1)});
    try {
      await batch.commit();
      unawaited(server('notify', {'to': widget.uid}));
    } on FirebaseException catch (e) {
      show('ما انبعتت: ${e.code}');
    }
  }

  void send() {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    deliver(text, {'text': text});
  }

  Future<void> startRecording() async {
    try {
      if (!await recorder.hasPermission()) return show('اسمحلي بالمايك، كيف بدي أسمعك؟ 🎤');
      final dir = await getTemporaryDirectory();
      await recorder.start(
        const RecordConfig(
            encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1),
        path: '${dir.path}/voice.m4a',
      );
      if (!mounted) return;
      setState(() {
        recording = true;
        seconds = 0;
      });
      clock = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => seconds++);
        if (seconds >= 60) stopRecording(true);
      });
    } catch (e) {
      show('ما زبط التسجيل: $e');
    }
  }

  Future<void> stopRecording(bool keep) async {
    if (!recording) return;
    recording = false;
    clock?.cancel();
    final length = seconds;
    setState(() {});
    try {
      final path = await recorder.stop();
      if (!keep || path == null || length < 1) return;
      final bytes = await File(path).readAsBytes();
      await deliver('🎤 رسالة صوتية', {'text': '', 'audio': Blob(bytes), 'secs': length});
    } catch (e) {
      show('ما زبط التسجيل: $e');
    }
  }

  Future<void> play(String id, Blob audio) async {
    try {
      await player.stop();
      if (playing == id) {
        setState(() => playing = null);
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/play_$id.m4a');
      await file.writeAsBytes(audio.bytes);
      await player.play(DeviceFileSource(file.path));
      if (mounted) setState(() => playing = id);
    } catch (e) {
      show('ما اشتغل الصوت: $e');
    }
  }

  Future<void> react(String id, String emoji, bool remove) async {
    try {
      await messages.doc(id).update({'reactions.$me': remove ? FieldValue.delete() : emoji});
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  Future<void> unsend(String id) async {
    final last = latestDocs.isNotEmpty && latestDocs.first.id == id;
    String? file;
    for (final d in latestDocs) {
      if (d.id == id) file = d.data()['file'] as String?;
    }
    try {
      await messages.doc(id).delete();
    } on FirebaseException catch (_) {
      return show('فات الأوان، شافها 👀');
    }
    if (file != null) {
      try {
        await deleteParts(files.doc(file).collection('parts'));
      } catch (_) {}
    }
    try {
      final note = {'last': '🚫 انحذفت رسالة', 'lastFrom': me};
      if (last) await friendDoc(me, widget.uid).update(note);
      await friendDoc(widget.uid, me).update({
        if (last) ...note,
        if (!last) 'lastFrom': me,
        'unread': FieldValue.increment(-1),
      });
    } catch (_) {}
  }

  void options(String id, Map<String, dynamic> m) {
    final current = (m['reactions'] as Map?)?[me];
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final e in emojis)
                  InkWell(
                    onTap: () {
                      Navigator.pop(sheet);
                      react(id, e, current == e);
                      if (current != e) {
                        burst(context, e);
                        Sfx.play(soundFor[e]!);
                      }
                    },
                    child: CircleAvatar(
                      radius: 28,
                      backgroundColor: current == e ? const Color(0xFFCCE4FF) : surface,
                      child: Text(e, style: const TextStyle(fontSize: 30)),
                    ),
                  ),
              ],
            ),
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('رد'),
              onTap: () {
                Navigator.pop(sheet);
                setState(() => replying = m);
              },
            ),
            if (m['clip'] == 'custom' || m['sticker'] == 'custom')
              ListTile(
                leading: const Icon(Icons.star, color: Colors.amber),
                title: const Text('ضيفه للمفضلة'),
                onTap: () {
                  Navigator.pop(sheet);
                  keep(m);
                },
              ),
            if (m['image'] != null && m['clip'] == null)
              ListTile(
                leading: const Icon(Icons.content_cut),
                title: Text(m['sticker'] != null ? 'عدّل عليه' : 'اعملها ملصق'),
                onTap: () {
                  Navigator.pop(sheet);
                  editSticker((m['image'] as Blob).bytes, saved: {});
                },
              ),
            if (m['from'] == me && m['read'] != true)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('احذفها قبل ما يشوفها 🤫'),
                onTap: () {
                  Navigator.pop(sheet);
                  unsend(id);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget ticks(Map<String, dynamic> m, bool pending) {
    final read = m['read'] == true;
    final got = read || m['got'] == true;
    return Icon(
      pending ? Icons.access_time : (got ? Icons.done_all : Icons.done),
      size: 17,
      color: read ? blue : grey,
    );
  }

  Widget bubble(String id, Map<String, dynamic> m, bool pending) {
    final mine = m['from'] == me;
    final color = mine ? Colors.white : ink;
    final audio = m['audio'] as Blob?;
    final image = m['image'] as Blob?;
    final sticker = m['sticker'] as String?;
    final clip = m['clip'] as String?;
    final counts = <String, int>{};
    for (final e in (m['reactions'] as Map?)?.values ?? const []) {
      counts['$e'] = (counts['$e'] ?? 0) + 1;
    }
    final reactions =
        counts.entries.map((e) => e.value > 1 ? '${e.key} ${e.value}' : e.key).join('  ');
    final secs = (m['secs'] as num?)?.toInt() ?? 0;
    return TweenAnimationBuilder<double>(
      key: ValueKey(id),
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: GestureDetector(
        onLongPress: () {
          HapticFeedback.mediumImpact();
          options(id, m);
        },
        child: Column(
          crossAxisAlignment: mine ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 280),
              margin: EdgeInsets.only(bottom: reactions.isEmpty && !mine ? 8 : 2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                color: sticker != null ? Colors.transparent : (mine ? blue : Colors.white),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (m['reply'] != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsetsDirectional.only(start: 8),
                      decoration: BoxDecoration(
                        border: BorderDirectional(start: BorderSide(color: color, width: 3)),
                      ),
                      child: Text(
                        '${m['replyFrom'] == me ? 'أنت' : widget.contact.name}: ${m['reply']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: color.withAlpha(190)),
                      ),
                    ),
                  if (m['file'] != null)
                    bigBubble(m, color)
                  else if (image != null && sticker == null && clip == null)
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            backgroundColor: Colors.black,
                            appBar: AppBar(
                                backgroundColor: Colors.black, foregroundColor: Colors.white),
                            body: Center(
                                child: InteractiveViewer(child: Image.memory(image.bytes))),
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(image.bytes, width: 240, gaplessPlayback: true),
                      ),
                    )
                  else if (image != null && clip == null)
                    Image.memory(image.bytes, width: 150, gaplessPlayback: true)
                  else if (sticker != null)
                    stickerFace(sticker)
                  else if (clip != null)
                    InkWell(
                      onTap: () => clip == 'custom'
                          ? playBytes(id, audio!.bytes, '${m['ext']}')
                          : playClip(id, clip),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(playing == id ? Icons.stop_circle : Icons.play_circle_fill,
                              size: 36, color: color),
                          const SizedBox(width: 8),
                          if (clip != 'custom')
                            clipIcon(clip, 44)
                          else if (image != null)
                            squarePicture(image, 44)
                          else
                            Text(face(id), style: const TextStyle(fontSize: 32)),
                          const SizedBox(width: 8),
                          Flexible(
                              child: Text(clip == 'custom' ? '${m['title']}' : clipName(clip),
                                  style: TextStyle(fontSize: 16, color: color))),
                        ],
                      ),
                    )
                  else if (audio != null)
                    InkWell(
                      onTap: () => play(id, audio),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(playing == id ? Icons.stop_circle : Icons.play_circle_fill,
                              size: 36, color: color),
                          const SizedBox(width: 10),
                          Icon(Icons.graphic_eq, color: color),
                          const SizedBox(width: 10),
                          Text('0:${secs.toString().padLeft(2, '0')}',
                              style: TextStyle(color: color)),
                        ],
                      ),
                    )
                  else
                    Text('${m['text']}', style: TextStyle(fontSize: 16, color: color)),
                ],
              ),
            ),
            if (reactions.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(bottom: mine ? 2 : 8),
                child: Text(reactions, style: const TextStyle(fontSize: 18)),
              ),
            if (mine)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: ticks(m, pending)),
          ],
        ),
      ),
    ));
  }

  Widget sendButton(IconData icon, VoidCallback onPressed) {
    return Container(
      decoration: const BoxDecoration(gradient: brand, shape: BoxShape.circle),
      child: IconButton(onPressed: onPressed, icon: Icon(icon, color: Colors.white)),
    );
  }

  Widget composer() {
    if (recording) {
      return Row(
        children: [
          IconButton(
              onPressed: () => stopRecording(false),
              icon: const Icon(Icons.delete, color: Colors.redAccent)),
          Expanded(
            child: Text('🔴 طربنا يا فنان... 0:${seconds.toString().padLeft(2, '0')}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: Colors.white)),
          ),
          sendButton(Icons.send_rounded, () => stopRecording(true)),
        ],
      );
    }
    return Row(
      children: [
        tileButton(
            'sticker',
            'ملصقات',
            () => choose(context, [
                  ('sticker', 'ملصقات', pickSticker),
                  ('sounds', 'صوتيات', pickClip),
                ]),
            36,
            Colors.white),
        const SizedBox(width: 4),
        Expanded(
          child: TextField(
            controller: input,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => send(),
            decoration: InputDecoration(
              hintText: 'انطق هالجوهرة 💎',
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        tileButton(
            'clip',
            'إرفاق',
            () => choose(context, [
                  ('camera', 'صورة', () => sendPhoto(ImageSource.gallery)),
                  ('videocam', 'فيديو', () => sendVideo(ImageSource.gallery)),
                  ('clip', 'ملف', sendFile),
                ]),
            36,
            Colors.white),
        tileButton(
            'camera',
            'الكاميرا',
            () => choose(context, [
                  ('camera', 'صوّر صورة', () => sendPhoto(ImageSource.camera)),
                  ('videocam', 'صوّر فيديو', () => sendVideo(ImageSource.camera)),
                ]),
            36,
            Colors.white),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: input,
          builder: (context, value, _) => value.text.trim().isEmpty
              ? tileButton('mic', 'تسجيل', startRecording, 36, Colors.white)
              : tileButton('send', 'إرسال', send, 36, Colors.white),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.contact;
    final reply = replying;
    return Scaffold(
      backgroundColor: paper,
      appBar: searching
          ? AppBar(
              leading: IconButton(
                  onPressed: () => setState(() {
                        searching = false;
                        query.clear();
                      }),
                  icon: const Icon(Icons.close)),
              title: TextField(
                controller: query,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.white),
                cursorColor: Colors.white,
                decoration: const InputDecoration(
                    hintText: 'دوّر بالمحادثة...',
                    hintStyle: TextStyle(color: Colors.white70),
                    border: InputBorder.none),
              ),
            )
          : AppBar(
              titleSpacing: 0,
              title: InkWell(
                onTap: openProfile,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration:
                          const BoxDecoration(color: lightNavy, shape: BoxShape.circle),
                      child: Active(widget.uid,
                          builder: (context, online, _) =>
                              dotted(Avatar(c, radius: 22), online)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: about,
                        builder: (context, snap) {
                          final bio = '${snap.data?.data()?['bio'] ?? ''}';
                          return Active(
                            widget.uid,
                            builder: (context, online, seen) {
                              final note = online
                                  ? 'نشط الآن 🟢'
                                  : (seen != null ? lastSeen(seen) : bio);
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 18)),
                                  if (note.isNotEmpty)
                                    Text(note,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 12, color: Colors.white70)),
                                ],
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                tileButton('phone', 'صوت', () => soon(context, 'المكالمات'), 32, Colors.white),
                tileButton(
                    'videocam', 'فيديو', () => soon(context, 'مكالمات الفيديو'), 32, Colors.white),
                PopupMenuButton<String>(
                  onSelected: (choice) {
                    if (choice == 'profile') openProfile();
                    if (choice == 'search') setState(() => searching = true);
                    if (choice == 'clear') clearChat();
                    if (choice == 'block') block();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'profile', child: Text('عرض الملف الشخصي')),
                    PopupMenuItem(value: 'search', child: Text('بحث')),
                    PopupMenuItem(value: 'clear', child: Text('مسح محتوى الدردشة')),
                    PopupMenuItem(value: 'block', child: Text('حظر')),
                  ],
                ),
              ],
            ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: stream,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Center(child: Text('ما بتقدروا تحكوا مع بعض هلأ 🚫'));
                  }
                  final from = since;
                  final wanted = searching ? searchKey(query.text) : '';
                  final docs = (snap.data?.docs ?? []).where((d) {
                    final at = d.data()['at'] as Timestamp?;
                    if (wanted.isNotEmpty && !searchKey(preview(d.data())).contains(wanted)) {
                      return false;
                    }
                    return from == null || at == null || at.compareTo(from) > 0;
                  });
                  if (snap.hasData && docs.isEmpty && wanted.isNotEmpty) {
                    return const Center(child: Text('ما لقيت إشي 🔍'));
                  }
                  if (snap.hasData && docs.isEmpty) {
                    return const Center(
                        child: Text('ولا كلمة؟ 🦗\nابدأ إنت وقول الو',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18, color: grey)));
                  }
                  return ListView(
                    reverse: true,
                    padding: const EdgeInsets.all(14),
                    children: [
                      for (final d in docs) bubble(d.id, d.data(), d.metadata.hasPendingWrites)
                    ],
                  );
                },
              ),
            ),
            if (uploading != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    Text(uploading == 0 ? 'بجهّز... 🎬' : 'برفع ${(uploading! * 100).round()}%'),
                    LinearProgressIndicator(value: uploading == 0 ? null : uploading),
                  ],
                ),
              ),
            if (reply != null)
              Container(
                color: surface,
                padding: const EdgeInsetsDirectional.only(start: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('رد على: ${preview(reply)}',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    IconButton(
                        onPressed: () => setState(() => replying = null),
                        icon: const Icon(Icons.close)),
                  ],
                ),
              ),
            Container(
                color: navy,
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                child: composer()),
          ],
        ),
      ),
    );
  }
}

class CallsPage extends StatelessWidget {
  const CallsPage({super.key});

  @override
  Widget build(BuildContext context) {
    void call(Contact c, bool video) => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => CallScreen(contact: c, video: video)),
        );
    return Column(
      children: [
        const Header('المكالمات 📞'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final c in contacts)
                Card(
                  color: surface,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: Avatar(c, radius: 26),
                    title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(c.time, style: const TextStyle(color: grey)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                            onPressed: () => call(c, false),
                            icon: const Icon(Icons.call_rounded, color: blue)),
                        IconButton(
                            onPressed: () => call(c, true),
                            icon: const Icon(Icons.videocam_rounded, color: blue)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.contact, required this.video});
  final Contact contact;
  final bool video;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  int seconds = 0;
  bool muted = false;
  bool speaker = false;
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    Sfx.play('ring');
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => seconds++));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Widget round(IconData icon, Color color, VoidCallback onTap) {
    return Material(
      color: color,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Icon(icon, size: 30, color: Colors.white),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final time =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Theme(
      data: ThemeData.dark(),
      child: Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF4A2C9D), bg],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 70),
              Avatar(widget.contact, radius: 70),
              const SizedBox(height: 20),
              Text(widget.contact.name,
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('${widget.video ? 'فيديو' : 'صوت'} (تجريبي)  $time',
                  style: const TextStyle(color: Colors.white70)),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  round(muted ? Icons.mic_off : Icons.mic, muted ? blue : Colors.white24,
                      () => setState(() => muted = !muted)),
                  round(Icons.call_end, Colors.red, () => Navigator.pop(context)),
                  round(Icons.volume_up, speaker ? blue : Colors.white24,
                      () => setState(() => speaker = !speaker)),
                ],
              ),
              const SizedBox(height: 50),
            ],
          ),
        ),
      ),
    ));
  }
}

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  final liked = <int>{};

  Widget action(IconData icon, String label, {Color color = Colors.white, VoidCallback? onTap}) {
    return Column(
      children: [
        IconButton(onPressed: onTap ?? () {}, iconSize: 36, icon: Icon(icon, color: color)),
        Text(label),
        const SizedBox(height: 10),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const looks = [
      ([Color(0xFF3F2B96), Color(0xFFA8C0FF)], '🌆', 'غروب عمّان'),
      ([Color(0xFF11998E), Color(0xFF38EF7D)], '🌿', 'طلعة الجمعة'),
      ([Color(0xFFC31432), Color(0xFF240B36)], '🍔', 'أطيب أكلة'),
      ([Color(0xFFF7971E), Color(0xFFFFD200)], '⚽', 'جول خرافي'),
    ];
    return Theme(
      data: ThemeData.dark(),
      child: Material(
        color: Colors.black,
        child: PageView.builder(
      scrollDirection: Axis.vertical,
      itemCount: looks.length,
      itemBuilder: (_, i) {
        final (colors, emoji, caption) = looks[i];
        final c = contacts[i];
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                Center(child: Text(emoji, style: const TextStyle(fontSize: 130))),
                const PositionedDirectional(
                  start: 18,
                  top: 14,
                  child: Text('ريلز', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                ),
                PositionedDirectional(
                  start: 16,
                  bottom: 20,
                  child: Row(
                    children: [
                      Avatar(c, radius: 22),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                          Text(caption),
                        ],
                      ),
                    ],
                  ),
                ),
                PositionedDirectional(
                  end: 8,
                  bottom: 20,
                  child: Column(
                    children: [
                      action(
                        Icons.favorite,
                        liked.contains(i) ? '121' : '120',
                        color: liked.contains(i) ? Colors.red : Colors.white,
                        onTap: () =>
                            setState(() => liked.contains(i) ? liked.remove(i) : liked.add(i)),
                      ),
                      action(Icons.mode_comment, '14'),
                      action(Icons.send, 'مشاركة'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    )));
  }
}

// Button pictures from the app identity.
const tileData = {
  'reels': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXaolOlkVQ0TmglY6RpZmAYMFFVMClmiqKUbzWYbk6fpahHmtXUmjtFXnUzn+askDneTUfa3d+f2e1idokZMk0ZM010hpY0T2fz2mAkSWZGd5rn25pGX3UoGhJidomeNzkzTGY5grFfSxtGX3b/4DwifuFacYR1hpiwP0GBkKDfPkJMP0JyhJaDf4DEQj03VG4HFy4tSmUaNE8pQ1sjO1RbcIQsl+hMtfASKUXR6fNDW3IDBhdMZHobZ8olieLu+v04pe4ddtX61kkCDSQOIzkiedZDq+0lhNxPa4MUPHIxZY3a8vpac4lZxPf3xzcaQ2tkeIsZMk0nWolqhJdt1fr3yEaPprX2tzdkx/hJSUz+5kwzJSjxiTD2lzT61DsZXsEhaMkyd6uxx9H3pjInGRp4lKcWFBmlusdRU1LI2+QcVpEZMk05YH0nabFHJCf67I0uGydRRy+Km6fNqkfzuUZqVzX522f786n85nH985EzMzGbtMQZMk15ZjKoiDbK1dklqja6AAAAgHRSTlP//w//+e7//P//////EP//////HF2OBqf/7Pj/pf+m/2P//0///3Oi/wL//0b///7+/v7+/gD///7//v/+//////////7////+/////f////0E//7//////////////////////////////y7/////////////////////uf///zmpoxMAAA/0SURBVHjatZuJQxpZ8sebCHhGY45JMkkmc+29++sTbWwEoUEOESIMECTmN6KgoiaeGeOVf32r3tEXDWZ2diuA8KD70996VfUOiBBx2yO8//m7b4vUcjm8c4sNtAW8M8NncA++/On+/UgE704TnC/+9k0k8s1fRquWvam+cZh1EcgeQrct+LIP6QQC7p9/QYzbbMogjQu2vD57+RMgfYHffBN59B1nvHGIGaZloZ8k4k3EG7EF8en9yP17/UCQ9x3TM7zPPAw8/132NBK55wU+IvIctK+U83X29J5FFLi+R4hjLB+c123i19OIWUQK/BvwKC52B4rJ+l0wF1Fg+hDnDXWfeBD/U5M5USDx+aiYGwYT/wiJGmq8d48BH0W+c/IWvHF499Xjze8NVVMtpPzUAkb+nBusbSBDdGO8VFlVdD0tSbps2ffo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',
  'chat': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXcsUw5UWkzTF9IYHZLWmSpm1kqJirmzGlHXnZHXnZhdIcXL0ojM0o0TWVhdYiJdEmUnaYJGDA1TmZ7Yjl3hpeTr8PmlyYOHzgZLkl8gF52hpeYcjmHlaMZL0pALypecopacIRygpV6iprHbi7/9jnr9vsZMk3X6/UIGS85U2wwS2RdcYdDW3L9tzArRFtOZHoiOlIWLEb+xToPIjn6qSv9ykMACybwiCW11egABRnd8Pj2lij61kuqzOGrxtdWbIFleIr95kf72DsZMUzH3OhyhZbh7fVccYRMOSyUprT953JKWFQrKCyHmqmpu8jPuU2RiU/M1dsYMUxyVzNqSS6smU1oak/EytA5U2qKWi762mWrtLv+5Tx2eE98lKYZMUwZMUxYRzJMY3qcwte0pk294fQaMkxqe42VZzOsaC7mfSLvhh7664FCW3NbZleYtMjLiTAZMUwbPWG5dzHUlzLTxFMLGzBYbYLLeC3/8lM5VGtncX6Wk1aHkpu5hzbXumYJQf4uAAAAgHRSTlP/peyp7f///ypdMUP/F6H//6Ri/xD//zAC/6L/Abv/Z8pG0v////7//v7+AP7///7//v/////+///////////+/f//BP/+//3/////////////Lf7/////BP///////5C6/wL////OBf//////Bv///2//////Bgb//zH//////3K5QjsAAAyoSURBVHjatZuJX9PYFscjAuro+Jx5s8+8/eUmadr0pqGhDaG00BZKoZRdQEAUGdRxG7fxqTP/+jvnLlnaFErtnA+UWjHf/M52z02iYsbs7Vt4+ewfN/85Pz8jLYvfF7fRy9eu3jPNe/fiBCX6h59+Ms2vfvh3TVo5sHluM/I0+oZe7URGgV+Z5r9+KEcwAjQTij3f0vDFjb3JXr5mmk8SgV/9bH52M8LpB4JHlcfvaaDyyZNu4M+meZOzAsxMTxHp881AYz/S6UsRkUrA+/lm+XxZ51MkK2aXnpi340BwZ3k+EDdzQU4CotP+J4mK5M0nCZOh76XG6N8kURG8BC+eIegipA6iwnhvZ/pjISk9CA3t9u3bAvj27eVzkvACmBSYfGsEb1nmSOA981pvZUZ/OZFCEv+SxFRoiIZPvkSnKsC72tOLRn/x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',
  'phone': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVhaFhWq9yqmVXUsE41TWbq5JYZMEthzv3v33MUJ04lit5fc4Ynd9lHXnQ2TmWi7fskYptJYHakijznpDfN8f0ZLkpLYXZhdIdfkrGLaDcgHC4YL0o9Qz40S2MpTGlEPkKBkJ96ipuEa0KyspMRP4FdcoVdcYZ6ipt3h5nCv4EaMUwjOlIrQ1oyS2M6U2oXLUkIGTEsmepYbIEypfBDWnFOZHn71zP3yDQZacwBCSf+5DQPIzv6uDEBCRwneNZKt/coieRYbYFkeIobc9UYMEsohNjQtjf71ktbcoaslzk6tPoROG1RVUYZWqtESkWJeTr3yUNyaDqK2fjIqTiTh0iw5/z96W8WRHRMSDtoWjhzhJWW5PwreLBYVTxtaEZsx/aKeUoZMEsWRopneYuXhjv+5FEFG0c6UmolZ7CvmEi6ojoZMEs1NTktZ5LNqkgYMEsrJzBmW0N5cz3axTrQ8/4ZLklEOTQZMEsbYrYZVpchXKgyhbk1ltBFXHNOZHjx22uM59KwAAAAgHRSTlPy////Gf9d///5/x//pqf//yr///8uXab2//+4/2Le/xCi////Z8oDRv/+//7+/v7//wD//v7///////////////7+/wT////8///////////////////////+////////Lv8E////Bv///47///+6//////8F/87//////wIC//EZsU8AAA25SURBVHjarZuHX9vIEscFBAKk91xvr65kVpZzFkJuObB9xsY0h3KEEkIILYRA6r1c8q+/mW1aNeO8zxsSbBmzX/1+OzO7UhzDCcXTp45z6dLf7/3jd4yHIn59+OuXh3Hl7o1PjvPXX2GCoR/8+CP8/en+HzJ+++M3PcRJsPPoFXrDcT59SgP+03H+9RMnxUBKbCwePAgdROPKXVCZCAQ3L90LIL/pkDRBDxIIceQN3VcFhMm7F5aTjOgaY2Pim3gCD3hw1XGeR4FPnaf3GI1P0cNeWWOJ0DHOUnH1uSIakndJk/awN+sSRk6NC5JoBLwk0IM0YV8ckmgIXnL+/R9AUaLB8vPSw3NYPA+6jZdJeq6/OPb8+XMJdO51p/UeGRnigFP541UJvOTc7ZYe5xHGxFf3wDd+51xA4CXnRtqc9aDnfJQWF4Bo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',
  'videocam': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWtmVc6TWBJXXLt3mFcWluaXy/Sqlvt342TakPmiyIZL0k5TF9kdocZL0kdLkRLX3Pf7/c4TF83TFxGPkRzZDpQZXiEkp0OHjdecYRSaoShsr3GcSITJT4OHjc+QjpzPTF4h5Z2hZd/jpmAjpq6z+HTvo0HFy2OqLk0RlhEWW56l603TGMYLEY8UmhbboBTc5AmOk9RZXiassJKSUwaMEkADCMSJDmCnLAABxr7/O2xx9NphJpriqTG2uRleIpSbYiku8rU5u/+/dH8ty38xjWWrsD8ykP8+7D72Er9+Y74qSy80d2YsL785lBpSTf993TC091egJ0aMEpqU0MpJixXRTr6qBZyVDn71jAZLkf7xhSNVzFTUVGUZDfPhyz2lxD8txjRljfJpUv7622qaTK1djBld4gOEhznly4YLkhJOjGNeEVQZHf91hT65DQaMEpEWG3GeCwYLUcaMEo6NTa70uAaMEo9UWXOuVP2tkMZLklFWm5kdYZ0g5KXh1PGl0R2llrqAAAAgHRSTlP/E6T/5v//////oaumQ+ZV/2Le//8rELlz5P//J3///0a70on///7//v7//v7+AP7//v///v/+//////7///7+////////////////////////Av///////wb///////////////8E//8u//8C//+SBf+6Lv//zgX//2suMQL//y4eVJAAAA+6SURBVHjapZuJY9pIssaVOPdk7pk93x7v7T4khEAS6LLEIQzYmMP4wsb4iB3bcWLnvibJzGz+9a2qbgmJyyQpGweQ6F9/VdXV3UIRMjF78AAev/3p7p+LalFlVmKmf6pdu/rtz48zmceP4wQh+uIPf4DHv/7Pi1hx2LAPemlm6M/DyCjw90zmn/87iaROFJlMBg80/gZ7CX+vfgvIscDff8/8dncEMtGZrDlOmWpXf808fz4KhODdjTluStiSn2hXM5nnw8AHmQd3o7DxypKfaVefh0Qh4P3GfKhPcuKMTacnvPw1IAohb5IPL2s+DZbEX3qKz+hNfjgdvAiIAkvP39RP1pX+RLuS+SUA/v4go88asYntpVIp/Bu8ih7hr3755RcOfPDg7mfSsK0UoVLM8AnRqQPhATr5qysc+CDzpxm8OMribaVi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',
  'mic': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVLX3OkZlM6TmNHW29jdIU2S2BLX3NecIGVaD02S2B3hpSEkZzXZDvYZEH7o3AaMUlec4NdboJ+jph0gpF6i5i+iHKcsr/f8PkZLkcvRFkHFiwoOk8aMEg1TGI7UmlEWW51l7BrfY5MSE5QZHgBDCOUtsqrxdNWd5Nqi6ZLaIUABxsSJDuEpbuJq8Kivcz7uEX5qEZkeIv3h0XweDt8obvSlkn4l0fOd0T4hj1qg5cZLkeQZ0bSh0WQWD37lz3H2uSbw9jU5u5EPUR0Uzz9xElySjq0a0WtdET8pT4aMEjwekfWok1kS0ddgZ1UUFeuZD4wMz2LWkZwVUh9pcG60d3Ra0MZLkdQZHiDnLBDWG3vazkaL0g7UWVNOzsaMEgiLkKrWD0ZLkcZLkgaL0gaMEf6sj7l9f0aMEgaMEg4TWJWQz5DWGxFWW5egaB5hpW0iFCozOC71eEaMEhOY3dec4NkdYaZc0qtdT7B090kLT00SF00R1wzR1s9UWc+XoBIXXHeI+jLAAAAgHRSTlOa/7TOoWJvKP8WogH///9nZ8otRtL////+/v///v7+/v8A//7////+//7//////////v/////////+BP//////////////////BP///////////////y8C/wX/uQT/K///cIrPkv//Q7sC/y26/wL////MKwIy/////ymTzjX/Q5Yu7RIAAA4ISURBVHjanZqJY9NGFsZF6X3tvStpxrbkSLYux7FjnDghcUhDQkICIeEIBGg5CrSUQu9u223/9X3vzYw0siXb9JH4wpmfvnfNaCTDzdn338PvO399828h2NxUq6Hhc+4j8eKs8fZ3t1z31q08wdDffPCB6/79/X8OpHVSa4LNdAQjdtb4bhSpA7923X+8nwMBaladZfbVH657u0zhD29KzESH1iYTxpHP3du3C4FvCu+Fry9jihmaSCPHo0iNisM0eD1Ataq9JpG3U2IK/AEc+eeEieGraAIAz1XxPn2qPVdEQ6bLD+NBm4Z5PfufezcDfu2+M8IrxQgFhVaZiWgI3lRWdZqoUVxljH/37l2l8JYx1YnlIBoZHir4sszwC28o4C337dLyquZin1eTjTURlNlb6FQDeN+ViavWSjT9SXvP/YKARkG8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',
  'send': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXmy55UXWfYrGnOtpJMWGWXoKgpMDsZNVI5R1YfMUhZcYUjNEmPmqMdMEdRXWpFU2QnVXf98tU7TV9BPkMlWoJmdYOgbTCkeUQYJThmc4N4go5Wq9i1gzyvnH0LHzg3TWF6h5MKHjg/oM9DPkFAP0dkc4N3g5B60PadlYmlr7mF1/vAiD3qw30ZLkfp9foxRVomOU9FV2s4TGEaMUkGGDBcanxVZXY8UWUPIzpKSUtrWUpMqNbe8PgAAxnb6/MADCR4Y05pdoRYU1BVsN1YteKEZ0vK1Nrj7fF4hZI0fKxzVTj05803g7Tt2LNHmshURToZRWiQZTXQuJMtZ49juOOstLgaLkaTd1a5xs3Fy85ibXqYpK+wu8RtxO6FWzLVx65GPTplSzWOmqRrcXZodYSodTa0h020mHPLpW5EibP447gwOkmmiWWqmoXn28iThHGBjZq0pI0aLkdGWm7R2+I8UWY+mspMlbyHeWg4TWLIlk8aLkcjLUMycpg6jcFjtN7gB0RNAAAAgHRSTlP/Hf//oPvx4SKY+BgJW1rd//+6/v+h//8RLwL///+TYKJn/ye/Z0b/f7r////+//7+/v7+/gD+/v7+///////+/v7+///////+/////////v///////gT////+///////+///+Bf///////wT//v/+//4uAv8H///8Av+5/////ziG5cUAAA25SURBVHjarZuHY9pIFsblXlI32Wy2316vKjACRBVgUwwGDAT37sSOu504iTdl91+/92Y00qhh7Lvngm1AP77vlRkRRYq54uVL+Prur8+mCxjTq/F4fDU+He8TEfgMjEejD4fexmJv37oJkvjL/fvw9ctY9aLqRMEVe/AZHzwejQ7BYd+GAb+Pxf72ix9CQXurq/1URkJj9KGbKIlufvdMZKyu9oPE+0A8yCHRVxsIyXvGSf8PjAspiJRs3stnyJoOlxXpa11gJDDg5sm72Ds3EOwsTE+v3iVJ1qEdgsVxxyQnShZv6H8y0HP0aJR+4k/4PRoViBIrz6EA1M04jx56bE9Yf3GICPz+5cs7KBP12KQApI1+9+6dBXw5NDqIrESAf5aEcIwQT379lQGHYg8HFZYAWoSlpk+o7LvKf+Lxh9ivTOHQALRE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',
  'sticker': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWZYi1fdYjfq0yhO0XYmTNHYXf20lxiMycaMEsZMEw2UGerjTcqIh0bMEqjSE40T2daUy5JYnfy5bfi3c9zhpetnZPQNT0ZL0oyS2QzTGRTWWSumURsNEFJYne+0d/Qt6BfdIiHLzrZU1hsgZOAfIJsgZJtgZK9wLzafDUaMUz3+vv9xzY6VGwIGS0ySmP91UQXLUghO1X8uCsDBhZDW3IkPFQrQ1v7pyZLZHn90jwPIzjX5vA0Fxf7VFvwSFJFGxcBCyPl6+/3y0NUbIERExr3miQZMEtoeYktKCzR1tpbc4fO2+X8pxYmDA2Gi5Svtbo1NS2OlJrEys/7mhcpGyNMJi1NRiprVyx4hI775ZHWOkb7WmH76K7y6M6yusKSm6QZMEuaoqu5xM7SRlHOpzju17FKOC7Vt0Pa8v5RVFu0lTikqK374XFvLDfkPUn8txz72Gs6VGxxZzRlZ20ZMUsxSmNuc3uOeTRNIxpGSE72uEr514f789NqRjSXhDnwxYpppprOAAAAgHRSTlP/EP///xD//5Jdo///0/8u/6z//wn//wpky+3//1v//6T//6L/RtL///7///7//v/+AP///v/+//7//////////////v//BP7///7//////////////////v////////8u/////////////////////wb//7kC//////////////N2O/wAAA7TSURBVHjapZuJX9rKFsdjtWrt3t7u997e5W2IkcBAhAAauBHDowpSwR3XatXaRVut3fzX3zmzJDMhYG/f+aAg4nz5nW0mw6jFFfvwAb5uPhx6NPqDZsLNNOFr9NHQw5sf2IiyafIPP/0EX3/+a2FhYSpg/1Xsr7/gplg6Le4Ve3z7cjx++XInIOD++WcHhExIB8ftZrd/AWQosKcn3vObAIEGBfG3LKkaqJREesCeePw3huqOSfLvyWRw4HYb4TYUj78LAlFeN1Iy5K0Hh5cZqg2984iax+vmuk7Dw/gM0QHk201B1HxeGCfd3Vd/wwRRY+nZxkt2ceDIjwAFEYE/9fR0ZY2MMBeO/JA0z969e8eBPT23Q70YHpwf9uyQAPbEf2nLjdC/YL/A3pWiBv1r9EKM9IqH6FQNeJfbczEMNjJqpiKWbzqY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',
  'share': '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',
  'camera': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXtnyDoqFAZL0g7UGQgGSBHXXKeV0n68ZBkdonfXjDCqZ4cLkZWLycZL0hFWm1KU2GriWW3lDfmVUYYLkh1hZU9QDw8UGNzVSqfPkOkXhqYrbfzOTQ9T11HXXJhc4ZyjJ6Mmafc7/Q7TV5XeJb+zSf+43hZbIN4h5i1z+B5PkZ/jp2nOT2HfoCKmKOywb4yS2U6VG0IGC4XLUZDW3FYbIBMY3oaMUoxRVpwl7QABBkmOlG61OEBCyT5/PRMaYS20d4RIznD2eSyydT8yDrT5+9HTFT5uDJUdI9OU1dkjKtneIj90zz2pyp0hJL8yULP1tT91UODqMOTt83Fy8qyt7cqKTD0miWrqqjLua0ZMEpdhqeOpbN9pcG1pJmrmI82NjZnV0xMNyunvMh8obx0VDD79a775nD9+9SNZTKwdi/OmDBuc3mQlZfMwrnxmEdsSS2MiozLiCmJm6dURCtmaW2HWjOqaif941EZLkjYpTUYMElzYk/k6+2YdTGzhC/Z17i42AvlAAAAgHRSTlP//6YO/xH//xH//97/XaXn////MQn/qP////b/8VWi/wz/Yu3//3O4//9G//+J//7+//7+AP7+/v////////7////////+//7+//7///7//////////////wT////////+///////////+///////////+//////8E/yz//////6q0GcEAAA9+SURBVHjatZuJQ9paFsajtS611fa1r8tb5817b/YZSIDEhAAhLIJstqxKUaSoIPrc6tZW51+fc+69CQkkgG9mTllCwPvLd865597cpJzfZvPz+PzTDz+Hw4EAPEabzwcPN1te+v7hQ78fn1bjrB/+8Ad4/vObs8OcaWtWW6UWXg2PPRZqy0tDSCsQcH/7swOIYYi5KXWVuvQ9IB2BL174X/w5Z8OER0N8kxmotIg0gRC8H0zWKFJgMpKXvXlh46Xf/2AQOO+f/8FOCzvrcm7ciy0T85lbFnv5wCRyJo/5cYQPHTgTm0mkwBfAM2I2kQe99zaDyDGeM83Rf5MK84D1PxhEBL6Yn59Q2YQgbN/r8Xn6Bjs8Dx48YMD5+R/GBsw7EkekmI2TreXlhGfZY7WXBnDe/ye7svtIo4c/bFIikUpIkm3fH9GpqPChmxO97iTPaAMeEFOJhG0vhpGDurPkIuv30jwelNduwksCVBKd+CK9ROBD//eB+yX+OBo0jajunWQATQOnAnBpiOL73bB+/I4PbhJEImF+B9tSIrUEQP/De2X9eHnQPJIukrEORDHFgplKke2HEMOliTo06Upez3gg5aUSl7HMKcWYlmg2lyCGyyQZ3WAe420syGMEikg6Pl2/yrbtvE63uQwxHFuDPZPg+kZdeJHd+zXWtUhMXJxWOonEA+5759h5JkyQIR4DXibndq9umn1cNxsDFyf+yC25lsPfhWM9vnma2d3fi3VTn5vNJuAWKrF19HDiJbc84D23WjUJjNAI8KJytRvaXb9Z/gzE2bts8mov3wWy9B13j6Qf5XKkGUDi0b39EEjsNJud0yyX+XWOCpSkyYFej6QMmQhGNhDYXFZIl8Acjc3th1Di5UHyl8weuDd5CQLtwDFxUwSNdzdNlKRmt9s+JhrbB5m5UAglxjJXe7uAzmfbg8Ax0RJ5Xh5lqqZIF5XK6V23e3nRTUIIQyjxam6XkjGCBtAzEieRB/K0wEecaOUGDfYFFFnmRalzysWSXJLjYlf7CNzfJVwAZ5tUIAO65iXLPo8CvHIp5G6FNV7mlWYHUHtou/vWb+cyp32gK8nKBB7fCoXirhYKBWSel2YvOWDt79uPBlKm83kEUIH8oCaICqmRAq/KayNw8Xg0VFBkXvvcfUPy026769zF5xSL4bA2SEbVyARIP8VDHKrEARi1GHzqf45Hg6Ec/HobJF4NAefWuS4oTDkDB5Jf1XCXKh+G4tEImE4epgWD7D0SB4ma9nl2ITk3wNufy/ySvUi5ABWkPJ5Fez27gx8kFCh9CUWD0LyLITi0BhITs6fc3iBwL8ZxCxdtGsPBegKtq4+/Wvh24auv4FEGIHR4la+DQJ01becEI3SXHm+VZU1p3sWGFe6tx5KV08uL44TiCJxd+PbbbxcQWqZ+lROQoZEBHAUhkG3EIVG17andwRhCb9ydQ2j2oNvhBvJT0YhH//569vXr17N/1XhMVp4IjJggI3LsA9vWfzqDHOOfFgz7t2lzAJy7ApnZUyuQwFR8qkbGMIE+EGhTxnBGykSoTyOQNqBxe1uSvj7/evvrr2ETnufnr2anuIPTu9uL9jk30B1UmzGsVASB1riZGD3CJBI2+FRVnUvtzM7xzg6OKiZQIl1AwmrZ6/XWesbpN9TKk0IIe1yfaO0WlK8jGdImkOpPOr9Lpbze77y+lFSGIsQrCVuWIo9PuVVLCy/SD5vV/kJeocKFfhr+az0wA86SyHjK9bu72sNiWTDqCK0rcWMjavgzCHIsxoB0Qye+jfYLHhjsjMfXQKNGgeRMgxSvQCgEmRh1NjNhoGVbT6REPcKAeAhRvV6vn1GrtyJ6qxWJSkBUGBAHBhCoxYFH27ZEKNLnseTAbUMdHh4qJkBdp9rjdcXINjCljr+OnKFECkRDgTnIfPjz6EDRsriTACKtszUfdFcwRQrk6jp+a7DQgroka/2CLItkbwu7mAn0CPCFToBW/9mqCqqLBls5ic40SK/BDS1Qj0SDf+kHNV5fVFNPp6aeEvss8z8G38HusmwBYhfkcYgxHWiH0vBEo98EkIa+kSDtwTF0JFNyejRoAWrq51+nDJP5XPBdS9eVAaCqIdBMmaBdKZGnB1QcIZW1epTl+5dCPYC1VxZyEZMYPwPg1G9oU1xlludz0QmAVtcSd0ajP/I4NevppGcVCsVCIfoFt0s+RErfGKlkAf7G/fYVAb5zAAoWlw4wkaf70Jm5LwjDZovFImm+AHuKiATPBU2XNqcY8beu6qZQiCMw6EDECtKCaaDsi4ITCatUPTw5PKyWgPovvRAKtTDNfXrQAGrlHWZlFZOGAUUrUCQKgw5EGOi+0UDeCUwGi8VC8ZDEjZR2JXCm6yUdDiSgwqyAEIMRn0y/J79RFV3vKxQBqFCgEv/JdUpGeNVQHHG9Mm+MI9gxVGWtBMgvoRxOtAgxqucsZyGBVrDVMhWKotkttFyaTaTTlhVossId0ABQChX0QuEEupM6U27fPjs4eHbb3kaolgOVhdAhb2q0zB5h3EYcAOEY8dSHI6c+2A8hB/FhHw5VOhrjnAbzMoW49s36eiazDv8ymZtXMA6okl4sFQnRF4wa5ZZUdNNagsoUmkCYTPDasAkC1qkc8o62ZV4+v8kwgzMj4CY7cEiLVSTirE3y2abs9E1hZ15UoUSB2uqPq4aFTUOHwrTbB/Er1GBGNXO3TmnrBjSWudkBt1bB4XHMFjoH0hxP7USaNAbQRuqbBAlVDKE+ni9zv2SILmaUmDzn1cVSoRXXwQWSz3kpSeD7LpVGAb0CcSiJXzm5HrPzCDGWPyZxbKFTBZflKyuQzA0168UQ44UKlKJfCj+dAO/mKp8HjMEygbGpHV5dA6di8kvOy2UIJJVGGXSpbWU47CMCiwV9m5+5Jbx8LNO3GLXMQRnCWCzFP8qq4A50VhiwMsMeDUrFl0IBTo3OAbYOyCsLLZOnzHwHpijFVqGuyZrH63EDio4utSlUIEWBV1TU8jOgAS//6hlJFiSt383cQlhjyVh2GyRCnYW5i8LWpY2FOs8oYMAG9IV9InpUj9Z5fidPeedyeYo5M5Mvq/KzDCG2VTlXLBXAp6LXvtoyBmhd2feGvVD5q1+KhZ7Md6jAZ7Kmgqp8HgU+UzV1J0aAdzMwXJQKOZh0DKBGAPvq2ApqgIQQxoiEXD6gwFtVUAkbFSJ9JhlLJtGnslLSC2e8CfTcA2hcWQrAlEmColbalreT1KXQA3amCBsltnn+NobAZPIcCq6uV6G6S/cD0osJbPFbgXoM/avKy8RzAMlPTeXRowSYz99wjJc8htNyGDaUewMD9PKcrw8sAVA9x3aRAr0+RkOIRnKUGGTNSVGHqQGv3FOhZcWWAYsAPKbtEll5kxczeQxYug8QeAPL+xbgOeXl84O8PEMyly5ODAz3gV4rUIKhrqTJj6mO2/OD9WTMBEKGnnfIF9kdTJpivTwMJMPiKGC/KPkgSyHZ0VHlSjIL7ZbVbewGhjNj0OFnYH82WXksKzCNO+SdgBJd/nEBWi5x+aAfanWQGJBnugTYgZqaNMIGPBjv28DLJrvQ8Uulwhp0fMlphdCukGfAweszPqg0fK5QLZ7I8itoFpDguZ2DGBsmsm1eLWfJF8ektBVhviw4LkmiQmFI4fClZJFljSbPVEjDMBCp5Xb34Obm4K4Dw2D5IIYCT8tquXpUAt+rkwCJwjACB8cyBYNYKhWhKB8jEIjnOJ8rw4oIzlB3DpJUIC9/PKq6hdAKFHGl3AQO8jCI/FqxegS1ZmYhWcG2s7c7bGLNb3du6FEszKDAagHWTXiHECrkzI4B0Qygw3xExGWaUumoJ6szB1lCTIIz28fH7U6XysMUhSnGEbgUOsWwR42o2YG8C1DCtClWayVJVh9XshWO4zBbCYe+UV6qVqviKMbG3wGFLsCA11miUq3Bv7Ks7sBFD46rVCpZ02DzdIf8pFGsOgn0oEMVZ5c6AnF51ndUrda2gPj4kois9C2bvQR95a1ao1RMOQl0c6kWCLtc18Nvc0eN2tHWNsTxeKGSNYkgcOHNjCpvH9aqDVjYV3nN48yzAAVLDOn9AWxoYrwATIVV7eyoUTqqJuBkp/zqDUd9Wqlwb97ArEZONGqNBnQJOLfwDM+5B7uFKAhYdnjbvQb2vihgjI4ajVqtV8aVwcfHF5dgF8ePZ+Bj+WMJeEdVONnFCJqX2qzXp0TRBAoCAw6cPQk2o1mBbv1YNtb76UJlOXV4VNtqYE5BE4IwePZlPZkRwJ0ESFzqcDnJdqaoHNYeEWQvsU1/DVcNEh8Pa7XGVrV2qFnOsy1mNsYPKZRGXX/CFSCtByJBS6229bT3Eaz3dAs/oLwelDSVLBoo1J3kTN58USRlGPhWf+dqb1dFPP7EIURra2vrUY3ZI/jQeFQ9SYACVQivfPjw1tHev62L1KUCt2gA6+9GWRpHUJn3nTTAsVumNR49apz4ePA+r6w6096DfXj/VlQJcJGbNoAr5Kv37/HN8vs6POof6m9XwkQkn+idIAat0WhsnfQSuDoAp4WbKyONKZzmnhhJYwCZgXfqxD4QA2+lvSJe9MKF8d4/TsBmP/rI2iLgPKvp9GigQIFPuE8IRHel335ADGkbfvCBvNptFZE8WeIj6zS0f2iiJ/zzZjo9GskWFT5x14siBQbeflgZZ+nNsEfEFQnzKoMmSN7w6irhjUKuqgS4uMH5p2mpUbWV9+OB6fTmahivd9PyAUUpjGddm+nNTYM5wGWfcV1IE8VpuNvkE6ttsvf9eOJKemhlJby6SS1ttxUr36fSbvjJz137MU/JUpRvAo14yJsmEd5/NnGbRKcBNtXhVoAu04DADW7D/8ToGLKUXpnM0mlHUWmnSKbTq5LK6swTAPo3/GZXxGWdsLsFbCsA1hsUB2//sd1cBRM/emsBCvQj8JNZ3lRb2XYt5U7FecQtBexWBowgAv3MqQL//zTkgUPpjXQb18SpI++1+C9xOE5Mb2ywexOvr68JUKRLlf97moA8YcMEgtLnIuLI/v+5YaPwwACaN7RC4ohkP/mamOsfm1+L94I+pzzjll1GZNCxfz45iB6jALxr+03JG/6NaXG0OtaC2DcaBrJvhDYB84Xps9x2DTumx/P6frXIHOFfbAxGXb/Js9xYDjn0aXoMULQkAXsw1e7yhOlP/o0Nx1vnYe+TaXFsiEQzMH2Q+1FOP7HIG/zPAXggz6cXJ8kZw/miJTGGf7kI6vzXG67/GwGLDvzg+ZORUDNvjIRxTrbF6SfPsbVrO+E/Qsc5RoMNsmMAAAAASUVORK5CYII=',
  'clip': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWWl5kdMEg3TGFLXW8dMEcaL0g1S2NLYHVRYHJdcIKrYxrdyrM1R1tfcoSVdlGu0ejlmSYySWK2iVT+2Frl39cZMElRZnh0hZLCeyhUNh5yRhlab4B5ipZvgZB5ipaHWSnCjFLIrJDs9/vT5/MYLUYHGC4mOU87U2k0S2NEWnAbMUnF3Opdb4AtQ1pQZXkRJDm51ugABRmWt9B1la4ACyOrx9loiqary+OKq8WKpblleYz9/NHh7PTc8fpbdIpvhJemu81JSEZWbIKbwduFmq39+bLR1toaLkh9obwbMEhURTlbhKHQhirwpjTqmSn5yFJ1UjP+85UjMkjGycz72nD96okaLkhEWnBmd4lagZ18pMKXZDDRehg0Nzo6UWlXUUqnai250N3xuUYnKS+QWCnWhhX+4HEaMEirtLvFZxD2tjsbMEggLkMkNEg1TGROZHdccIJrSC5sWUZ3h5WxZRm3ejDRpXImNEhHPjhFWnFFW3FzYEzXlDHSlE7Xs4zIuamcOAvLAAAAgHRSTlP/XClgo86plOcx/v/Oqv//8WL///8rKqL////KLUbSnv/////+//7+/v7+/wD+/v///////////////v////7+//79/////wT/Av///////v//Bv///i4FAv//////BP//////////jP///7r/MAICC/7/Av///7r/K7r/+P///5HSu20AABFCSURBVHjanZuHY9tGssbhFjt22iXX3t29hkYSIIhOgDSbSEqyZTVb7rLjbscll+Y4PfnX3zezCxBgE/UmlsWI0f7wTdtZEFHqJfv6a3y9f+rsP4eNxhBfR1qtUVtg586e+ulWvX7rVpmgFP/lu+/q9X/97b/60tpl67E1jmPnzv61Xv/qq0VA4P7zb1MgQVkuttZYKLNW+/kUVM4F3r5df//DIqV3FGMJpoT8qejXHHi7Xv8QUkgOrThcJOrI9SsV/lP80dmCSCXnff0hPLfEd0sdBwZb/qJsP9/KiUrGe3+4HLeQtIAxZSfrnxeBzGsMj0OqFHQdh6iI9Hz/mKoqxzdJJOB3t78+Rl4cQatW8xd4Jf4I+/zzzyXw9u0PV8JV5rGqbPIbv6gUflD8+XsZ8Hb91NFOXJCD1el181fThjf+VP+3UPjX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',
  'bell': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVLX3Kqnl85TmRVaHpldobl12fV04IKGDBWaXtlcG10g5K3mkuAjZkSIDMAACAJEx8oO1EaMEccMEg6UGU3TGE/VGphb4J5h5N0g5B3hZS2mEq4lkn7rx/AsWfImkL/718aLUb+xzYvRFoLGC42S2IcMUn9uC0mOlFEWG391kpjdoc8UWf+0jz7mSj8pypSZXgBCCgUJDn+5VD3y0f85nP97IsZLkZRV0opJi798ZRmdoZPRzWQh0+zdytuWDTQmDX4iCkkGCQ2NTaRZzAAARxIOS5zRyyyiTb++WtpaU22pFDRtk4ZLkasmk1HSUV2dFGEWC3HiDPPqThdboDCfSgaLkeIfEj022xWUztecIGSdTjIq0saLUY5TGJFWm7st0H+9FZbYlJzg5ClaicZLUbSyHAaLkZWant3hZPSsDo9UmdEWW2DSSmbllerp2vGumkaLkcaMEdFWW5jdIWOimWli0XZw1r/4T04TWNCLipEWG1GW25hXkx8aTmzkDy3s21zhZANAAAAgHRSTlNf9KqupPD/AyrkohcCQb//AonUNX/J+y1G0mee/yr/if7//v7+/v///v4A/v////7///7///8D/////f/+//7///////////////7/Lv3+//////7/uf/+//v//48EAv////3/zf9vAgL/Byv/////QwiSM/////8w/7rQ///+/+9FqdcAAAzqSURBVHjarZuHY9pIFsaVbLlt13tX8UiWLIgKBrzYcAY3wLgkcTnbsZPb9GzK7qbctsu/fu+9mZFGQgK8uy8OxnLQT9+rM4JoXsYePIC/H2jvfHhtNpuHrxL79kvtybnnnZ9nCZr6wycPPe+PH/35P9w+FfZvtGs3rs16DfP8Kq4R9EkeqQIB96ePEg63Gzemnn6yfQOE80Ig4L56V2i6UcKZv6QtEPKJd/64UOG7HPaTkBbgCx7oceGq5z0uAL5bqOyScuYlJGNXHyfEBPjVp5/+4caPkbYgVBXZ3MJvvVsq8KH3VaErJ2pRfVcG4oZP/iuIBPxknDd/rUwGt/kiGfwR/uCDpEmoICLw4UNvqqwxxFxeS54wZrdu3Upc+s50L2bcRAIIohyaZldToDYJVxiVhFDCMYsO/g6dqnkPvA8m+1Lx2tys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',
  'profile': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWpUWFhXFEmjdMkZpnycYbXplBgL0Y1SV9MX3FQYXTX8fsZLUXz2WUnHC0ZOF2Pczz3l6RakrQrTmxKJTtw1vyy3uzTUWntmzQPHzM1SmBbUjhOq9KpmVFNX3KQPFSriDs1SWBgb4F1g5AefcYziblmdodgboALGC4oOlJsfIpzgpD/0T0ZLEQJFy0kOFAvRVsTJDpFWGw3TGJdbn79x0YbleoBBhk8UWcppvNSZHcCDCMdMkohnO37uUT900uPttFyl7NVeJQ2tfnK5vT7qjmGq8ZVhaotJi/7uTyx1+mNyusZLUVliqdmeIj3WXD9xTuS1PRLaoUXjeN2tdf2ZHp6p8Z7oryIpbqqxtfD3epNxvhuhZjySmVMfaX+51UcaKnPpk4ZLUU4My2y4/nYtU+FmqtORDGYw9qszeMaWI1GWW7IVWwZLERbgZ1It/JuyPakussZLEUYR3M4TGIre7BY1/7rRV0SFB2Nd0Wqh0itk0kaLUZFPTFsWDV1ZjhpdoVqNeBAAAAAgHRSTlP/+P//////F6Iq/13/+f////nx//////8frf///13+/2MSDP//uP+6nkaJ//7+/v7+/v4A///+/v/+//7///////////////////8D//7////+////////////////////LP//////////Av+5/////47/Bv/////////O////BONoL3oAAA//SURBVHjatZuJX9PYFoBTNhEVl1HHWdTZ3rwtW9OS0MQ2iVhCS1kqFMqm7IsjisgM4Pqvv3POvUlv0rQ485t3BLomX856z703Srl2uXx/MFNIlywKf7hAMoP3L7/I5V68iJ9cEl/89BP8/ufmVFL8wp8SvCQmmcHLSaQI/JzL/fsfMZD/a9ezwu+Fig7eB2Qq8PPn3I+A+7Xe7dq/iJFEXhaVjIA/5nKDXdTJ/gUSioUymMtdSgJ/zP042In0p86ftTglEsMyvnkbESMNL/9FGJwx0iQpBgo9WJdyb0Xg5yTvSxXqQOIsUUIiAX8SeRcQuikUktpxLaJE8fn5ixVLxxgt43WWt2/fhsDLg51hpBE6Kt1wltGdAqLRjwGRcyk06f2uusVNFgae1UUfjRhaJAyq/YBGlViAdreewUMxGz3vTBNBApLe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',
  'search': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWfVjWZpa7RoDnboF02TmdZLCpIXnR2sN2YZ0ilyOAyKTGMmqZHXnSyjkY0TGRXXWe6kz3WbEr+65s2T2cyS2I3XYMWL0oZMUwXLEZneYvQXDldUjtzhZV2h5YbPGBleIlqkq1HXndabIF5iJfBzNMZMkwlOlI6U2syS2MHGTAuRFq15fceOVhDWnGo2vIUK0YNIjqLye6Y0/JOZHlkiq7J6PTy+vwBCyNxlbaUt82qyNdbg6pyuOf9mkNQa4VXc4xFSU8BBxz86o1PVFVmeIr9o0n953CIqsX4dTlVfKLzaDb72FZ9wu12o8mMpLRuhJX98o76hjr9lj1WSTrX8frqt00ZMUyziDXyx0z82GxtVTe20t38h0eJZzPRpkVxnMPF3OYZMk07Y4eSczj8x3IZMk1pSDf8eEOmvMv5u27j7O8kLEM6UmpGO0N8obwZMUwtJzVlWUeQd0SFnK4aMk0oFyJNOTaBvOjZtE7L1dr94lp5Yzp4iJiveFL+8Xd0ZEOgU5J8AAAAgHRSTlP/////G/8P/////wSm/673////XeD/G0OqG///LaX/uP9GQX///v7+/v7+/wD+//7+///+//////////////7+//////3//////////////f///////y3/////////////kP///87///////8E//+6/////23/////////Bf///43ZObEAAA5/SURBVHjatZuJQ9rYFsajTvd22pmu82bmzbwlN7kRSIDEBFSWolCLoC3uW61aa/dau6//+jvn3JuQYEBrfUdFDJBfvrPdm5uoJPbb3Ov7D9Qftgf3X8/F7FzZRzsGmCm+TfPBfWBeu9YNeDKR+Nf5ZHfT4LuH6fJBj9jPlxOJn2KB5z4n/vhzimys04rSCmjZbJYeDmvnTyZOntwP/JxI/DnVndGVkMTvZG87T96LAj8nPv8VkA6CHATYTzwZEBWf9xuxgNPVXT13CeGLBrsj3D8lnoaBxJPKCt8J0w5nPpGA5xJ/SHkxEcp2xRyeFiIi8Ny5c1PAO7Qo7Wj29OnTAPjnWERez1rUjgr82QeeS/wHeAfTtIPLHoo+/Efwik7PL6NTFUiYP3ryRPrF0/R9PLKg4YhX5EZdxzAqid8SfxVkgnTrZr3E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',
  'gear': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVTYF80TmZGXXMdLkZEXHKpn1qdsL3//YQkHB4ZL0kZL0ovSWEvSGBLYHZccINjdol2h5mqbiWcgjjqliLq3F5ILR5gdoh8i5/GfifHumbf8PkZMUsIGC0yS2N1lrI6U2srRFsYLkitx9UjOlQdN1P9xjeXtclDWnERIzj6uTBNZHn91kmGpLoABxqOrMP4pysACySjvM2CnLJrjKlWa4JleYxbcohwhZf94lnU5u7zmyfs9/q50dz3y0T90jwpKCnG2eT95WS71OE2NSt9oLsYLkr+93FPSC9tWS8ZMUvTpzVIOyh0ZDUUFhw5UmtYVTiSdTQYMEoZMUyKai6xiDMaMUypl0rHqEjZuEsYLkmyzeDh7fM0TWXH1dwaMk3OhivLmDXDzNIYLko4KBxSNh1rRh1neo12hpaHWyWxeCvquUQZMEsiHCJlTSfs2nAxS2M0TGU7VGw8VG1LY3lPZHtidol8oMCDfEuLhEyCkJ6HlqS6lDy2p1WntL3SxWvjrEAWtl9nAAAAgHRSTlPuVxvmjf////9ztpPOVBW5m///////fyz////+//7//v7+//8A///+///+/////////////v3+/v////////////////8F////Lf////8G//+6zv//kv///y///wP/a////4r///8LAv///0P///8ouzW5Aro1////AgH///////OjV9MAAA8GSURBVHjapZuHf5vWFsdJ0r3XmyDEkABJgAENLMuyFMvbTmzHzm5Gk6ZpRsdr+7pex7/ec+6AC1zZ8cv5JLGkiPvld9a9wLXSqNr23atX1Je2K1fvbksGVyq0/xdmUlNN8pK+v/LgZqOxPhd4udE4951bdwXjb+onWI3+y014ifbtuUbjUynwl18b//ggpdbnNsit3e712vBP+6z2w/nG999XgY8bjQ9KqB6xk0dD+W2X/Gy78+yVRuN8Gfi48cX7BRITVBh8/pBlq5MokFjg3+8uY7xE4BeN/wqoeVLkI2chZj+lAf8PJyoZj7uwVw7TXBVnMk4kwF8JbyAJWUFI/aWMERH46y9fVDOkFLD6SwPrly9fZsBfHr9f1vZS3qvVeGHy9zX8+x0HPm78vQRrn4FVYwActJ4VPv+Y9QL64xx2AAV47/Xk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',
  'gift': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVhWFihYGHmZorarEvhVmOdYCtRquX78JZjTjEqEx3VcClhkp0ZLkZWN0uOIjmknVSfNUZZIyjVJjseL0k5TGHxmKPckSbi02CvhTVJXG+w5M8aLkYtW2YzaY0vp65Uc5ttxJJnd4avaYQ2SWFIW2+FkJvI8M82od1sl23IHkI1SV98iJVQzdOapZa8xFRHWW43y8NodoV3hZIeNlBteopafcKgwZvsvMUwRVkZLEUlOU/9yDcMGC38pSlFV2seNlEcMUk4TGHvN1EHCiUUJDk8UWXUJkX5mCb6uC9TZXYGBxv7Z2/6iR33iiP0R1MtFyj91jr710sxJihPFy7oLEn6ykdrGzQZLUX6V2j4d478423WNUopCib4V1nyeipQNirSmDS1KEL8dXd0JDflaiv95E5ndoWwJTwUExxLKCuSJDn32WeQVyn7hoptRijNIzzWozjzeRnQR1L7l5fjWCQZLUX5lByyGzWrdzD+4zqOWG60mEY4MS6RKkS4lTz9eqQTrB7VAAAAgHRSTlP+//////////////6i////////4Q7/////FP9f9v///v8W/6uqAv////9bDP///0//uZstf/////7+/v////4A/v7////+/////v/////////+//////8D///////////////////9//////////////////8u///////+/////0NBBRgAABDqSURBVHjapZuJQ9rKFsYnAi2ouNali21ve9vbd9e3PwhBlgRIgxBJBEVQVOpVXLDVV7Va67/+zpmZhCQstX3nelFDmF++M+ecORNTkui2fzwenU5+o0W7DkyPPv64mkisrroHJ85f8M2Po9NRj+Fo0e+y6dGPXqQT+DCR+OPHxZ6WcVgKjL44LcK/2UZ/hiMvf04kHvQEvvol8cvfR7j92TFC3g6yxa/ajw8TDx92A39JJP7uAv3557PvGr8XknrPDfwh8cPfOOZP0k0ZAMpkXA7nZs+CLdINBB6gnn2b0zJfs1SH/9CaSGLxvmmGPKJSOHSq21h8sVMecCIFvko8/C5lbLye4erEZuj/nIjAV69+uPOcWdp6ZAaF8ZToxX/w4IEN/FuH1d+LiFp0snBonnCRDo0f7fxqAV9awFeJf94h5B1e5JceGWAp98/09NTP6FQCCfjDN8Qil+YqKl67EkiPSwAiTiOBCP3xbjgeH57r7zYyNOQnpAsHn3qJwIeJP7y8jMVKdULE40ox8ma8r8AhMCJ6L0NIptCpAOxXrxfJYie/PLLI+O+/k74CQWLYfVAkpdK4mAKJJPGwK+rZ98Vxn89HIhnPKsBsvDT++xuxJ89PBSbdvIjv0yck4hz+2LMmLqbIdUxVfSTVc+LI3Pjv4z2BQi+eOP5pefnT7rX4EuaQsNDgk2YVBwSqcbV8jYe6hxWB2HsSid8/JIge3jXwwErjBOaQ6VrMuApECoDvVbUMCntnABJ7AsWw4A8nPfooDiSWAPgHBcKYi4ssRW2gbxl4kVRfYp+gSRIaoSL9wt9tHgiM/ExeUjdGyAvwvFWRKOSJcC2QVD8eXnikz/GkCC8if1+MXHdwYuQleUJHfFFFW7QiA7iZlFUGI99gosfQE+VPMeD5EJeKPGEaAAixVR0ijgLoWQi+B8nDKPZpeffaqgQcSIQqIG9fOKLfrpnss19jgiejStTypg0UoUUlc2XBngDCliwsSODTW6FD5OubqCiSJCmKOIAFX1E4S5bhxKTboeLbDBAdeUnsAokiqzPEleGpCAwk41AyDOWldF6jlKZLkiZLUQdQFEce/fu3t0nHR0nKXkAxcm5hGjvAlAjXrRBBEIgBXIWFu+gkUnlwUbIBp70QCD3NwXv9+vX9t07vOMMkMnRbnblyygAe+W1mZubsbObKYEQ+NZTM3QbyjCs45/j47ExwEpPk0aPXr90LB3HogUJfdUZqBDxFgLazswNDDYVhLpOc6HBbEnjhobPj/EaxuLEzg0Tu1WjmEQBJ1DUNxDVjBDR2gHDp5D8z+Y2NjXw+v3N2RijR8hb/AS5KImdnO4jDM8+u4AC/lt8AaMcLLz3E3YkQ4cq+AlGRjRngAQ1fQCUdK+KMfLwo6ersDOTR8/JrO8dhjUt8C7y3UTbt9ieItxFwOVQA3k71eGcHZCJRYET783T+rmaOqRfgLCQeg1PZLEZGHr1VvMWnR+/RETg9cwy8ahWH2thYc2pk0whRpQkwfUWuj9pOGIBU1Fuqz1Pp+qezpJHj/BrWWMorFlEjgSC0Kxg4QQt3eBBcKHJHkNlUQ5lx1Z1eCl0ela98G/lq3o8GvGJxLX98FsbROlGlz1AeAjf8gj+/g0DJitOuYp5a6A9UZEnYWcsLTV3XmxN+kJhOF/MwQyiR+QcSXkAexufpgalpmikA2W/IitjLMiP37g0C6gC8CYV0XdY0feyUE9GpUQVNhAQEXhqApwchwNVNc3JvLe9vaUofXF+gyIETk83t7e2DJly9PlGkRL/kMIHyimOAk83KdjabHdvz53sBUwv37vUH4hno0vzFXja7d5Ld3m7qmtY8LaaninnMf2PaMOBbeKc4VSyeVjRZnhxD3F+y2Yv0Rg9g6qd7P/UBWiUEgf6LCwCCXWwfmDKKBCKUODJ0POQXDJlsTKWLY7osmRW4sr8ADoAnp0YXcOGnn4A38mxhgaT6LNkYpcR/coFjbG9fXOztociD9NSUKZOZY8hNKAN6Ol1rarLewWUvLqbGJG/QZJ4+XVhIiTj1xLMzcRYtmMT0SXbqBMfZA+KBKcnNYlGXqtWNNcjMHbNeq5kg7yDL7WTqYip92nItihQoJhWFHSPerVXnLAh6fay2YhMBCURzQjJofq9t5FtSExZdcy87xXhTU1MnlCe5FSYdfJLzkW6eQvsKMK1ZS1uXDyK3ESDpQKPAJv4CsYk8dMVJNl0UdA1bDdqWKB6h0ECKZLNQ8BMHLklZMhp+18yJdHqFEXEmb1q6ZBZpLhSLJvKyJydcHOBOJ2WN9hrwaZlREZpMirzXiZLNzc2Cjy/KrGGiZyqfg0FoLOBqNXO7luYygbhtSjrkIzX4sQnzdkJtBXBhSdP2J+fjs4H2Z4N1VTBUFFs3jk0icHOTAUWezUqQjM+tz+3u7r4PokjNPNiugSF2Lzsm12sWsH7A9GXh3dOJFhD2G/MqWCxW9vmE4Gc2ICUiLkrekOEOMIlvRshv99HWSyXY7pR8wZAi7UOdMSsHNzc3Y2NjTV2uMN5BXT84GKtUKqZp6rq0L0mNwJaqxsHUcrm0Pnf/vo9gfVDgBijeBY2Kz58TUdjc9NM0oMDxw8P7lq0DdHfdJ3xGlRr+D6/1ug7RWzk4qJh0rulB1iNKDV+phJvKculwHezQF8/lCgbGLLvnqjwBIOxuBIGup7jEG3PLs+fn8bJFnTu8DhpUYDPcbN7cTEyATFOXWEzpLbPJjoKFW1DkDcGHLLjYQ19u6cOHpaXCJBR7fs9XeYPAiBVAIgXOga6YOjurxkqH9w8FqMr1yoR/LT/E1/ONUwRKRgvGr5s3Nf8aNdpdTED504Lj99fLvgLCznOF80IDe2gGjDwfocBIJ9ONuV1wIxhCY76WFqoI+SGEwZBVWIxvzDo0vUGfr1z2BRoSMCc4kkL9E1D/2rNAy+XOz8+BSYFcYWTkzQgRXaXl89xyDGMFqPBfUGv5gZKn1w8t62kTaHrQV4YLQitvBUNw4MaPF8SQO/kJWQvEzxFXWLKA1i1zKEA9gGB0C7nrMzThmO7jqtXj46pQCWl6AxKG4cplOK/ku2zsa/Wmv9NDbVS0QG7JMgZ03Hf3AA0fBSIztusL1f0MVz2u+it1LRTw0eg7PCxZSPjma+9rOkeuQU2oaEcdYM4JxFDtAsZUTox92tqvF9egc0LkREhrjEPUrq8zJCeCYeYEQ5rpz6/5AbfSC5js/EViAHD5y75+ulYsQlDk/SH9kueKg4g4eIVUzzW0CavgNeWjXKFQYMCCM2h6ujTGKlMH6PdDf3iqtXFctXy4TplcItAwtwtL8SNtL+0ALnWIra/NoaoypLq85QDKbZgwWrYolMosQSWBEXOABOCBC7jEgblhgwKV3kBJCvhiMYYEoM5cSoEN5mdk5uIqlJNyvEBdlkPzAgvUcrnNQAiX474KoTjqwUuVMW2g379WqzdUe3ZVdfY8TksJ0wc5Hj+SPUA4OnzUgqqIqwU0M5iF+Eocq3GUrYay0Z5XIS0sIPb4p04gWpzzmMKleLCjEKMUaQ1sVtmCiB4F2jTucLGFnrbW/yhtK6AuG+3LOCR+nQP9NS9Q/bAJuCXmOJjDNgfWKLBw1NBhIWlNQgcp8SKjJJ/du/fsGRkZWchgD0NXZdw+E98R1GVkBo26wIDFLmB8eLPAJQKSA+nCXDMlw4DFxJgMFGYNGwgip59hI0zb4ZFnkSj+yTEqKZqwGwN/TOq0PzD3YDnwI7DlBWLgF7gt2QqzY3TxMtoB7F0KDiAiFzjw13sjEfonTgSS3eWYep6bvQS3SDqs9Ns1nMNWPGYlqA3kyQavOQqE9jwUqst6O0D7iEJ8q+UEglvFfyFwBJpi1nQwYAkiRoVQz7Vl3YQVHvr4MVQYV+2iEMu920SFVgEDhZUxE6IkVGnKreECqsvl1PcNFxADhyxkcO1X2N9wIWg0so4rFGiIQ6w3a3sVsx6CtsIYxmyJW0gA2uWSppukh7SQOba9si23NjE9sUZ4gYAkNDuSVlvFgdB0YXMSoO1SFjwFm9JQ42g2zmuCGsttMuA5JEBgMgTxXzfp/gmADRAXp63U+8+y4gZGCetTGS4pokuhxWDE0qVWSa+srGB3qEt12LS02oGtOC0LNO9pumF4aSFJqtB+EYFthmNAV5lBIEVZSMgPCxgrx3bnNVRYg1Eg1gMBzC1Znzwazqlq7gMkwzAcgqYt1AoMt2S+o1nZk9txFzDZBaRdVJJvKmQLGLOA4NSVrCkN52aHA23KBKHD8DO2aVpoEkMS1oQD1hKnt+Wg6gAq3UBbnhsICr9wIO3q56F/XCrMBgIt7BF1A1tFgyXAhw+QcHuWSzUPMNobKNrAQ1vhl32T82DfMo9xi2VsE6IEhOqNAEu3D9ijAXAlC/MNLtWOHECJKUy657CzuekP3L9eptESpyvuMIV9oEZXDEPeBhgqPJC7gSzJKZY4/DkACC612isGfQd56FifGDDrBW5RIM1wzD3a0/BHNfjm0QUsOYH7dj9HV+Hh/9JKk7OsAxzTAh2gwYHR8FWYIQmjJZ9kIoOARQcQ815991+2MMW7gXKgSyFwbocACUyCuCdPnj4dyYCn7wSkSACe51gUDQCytEDg1e0tQ5JoEnF//XVExG3jAOD1smN1igGQj9oDGO92KQEefAlhogDu6V+fP4nSbSoCSxYQ2jZHWjiBy2UbyHqoPsD3FhA6bri7Xb2duSLRzK9Pn488YRvxLuCkBax0Aa2CGR8E5C5Fp4Zf3AIyTJLKwq8jGb48ITBYsuJ/eSvUBxhzAuNuYMXpUhsISPHqdkaAOYyKIxHrYF9g+juBRgcITSF5AbdNMP1ZICVZlDqA70N3cSl2xh5grgcQqhnu9UnSesYq2QGqFlC/k0spsJ4dAOTD0+2a/VSXDSz3AKb/fyCPEqowah/wAA2Hwi/fDYwm+Rct3tNJhmRHXMDYe6N+J2DcBdQunUB7xWfPxk2TUedihcAGA2LFBGDtLnN4JyCzUfLY9YwebBEbcwwYcwLTX1WoZ/l6WJEvVeu9Ld3bRD0mH91AW2GsC/jpK3OY5gr3baDqAYLWj2R12qPQ8O3yJejOQKaQAdMMCO/CmhGQJDdwepUkRt1ASQpuqWwN+gbglmHW0ivYUEJvcMlwW3ALx7P9jY7C0yYun+IGEW6XXb5H5vI3AYFVQ4UABG1bl0GDbUddw39MkFWXRL4J1vaRuexrAHCF7aOleTdwuAuYrjEgROn8kcF3v16BqwB8HO0i4g3S/eD8bEehBxjrBtZWajW8OFNrBy2a5I1RACY8Ei0kZUp1a+ce9gJ7zCHd/zbxkxbN0wSDwAQCP3offFU6f82Cm794jz19Iw9UOGtgb1CbaNowrzg2gwhMeJ3qYcLtYPjjBQB3+yrMQUkx0zX8C6L9sR4P8IJD2aOCq6ujPd5WHDolU5cDu8t9XQoZrrd0m6YovR4YHqUPCzPgau9nip1M2ZiHW+jLvYBqfLbhuDilzxPKqzaw1zR2+xbuoAfgfj1HvnvXAV42aFAqnNbniWmcQPuB1kFEJ1MOWjJt4NaRznDojmj/B7Q5z3pkdzDRKVMPfkGZm+9otHBxA13p4tkPJa8mekZOp8w7ZBrBLR/cfIrPtnXZgRvw8PnoqsXrPHYNBwYQqauczEa7bch3E4cJb/McD5ZDDH0c/cqj8BypsGeI7kaLwuPzjqfnnY/Ow9HHX0M6q5BFG/gg/+hjh7w7/uOA/sz/8x8HcOTqx8dfg2IKKMpgbX3++cP/AIpGKZBlbM7yAAAAAElFTkSuQmCC',
  'heart': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWdYk5cUlQcL0Y8TV5JWWlteIWHjpnxoTxiLEEiM0X3mUr7n6AeMUc6SltRYG+1kUQ6SluKYjK5kjolNEdNXG15hI4RECBqXDxueIT/bYH/414cJDI/QDM9SFdvfId6g4+PcTyBipSAiZL9v8P/wjz/1mEaLUQ1R1kmNkr9Z2/7V2UKFipFVmj1R1v+cnckOVHmLFA7TWDwN1YdMUhWZXT4TWI+UGIVJDhHSVD6yskCDSP9eIMzNTr91Vj95HQbLUT86YfYK073yU/72mcrGC0hLkNUUlNqd4T60s7+hYzwuEkpKzb4Ul5XSDL98ZlhbXz7w7qtKUZwVzNRJDn3q0UaLURJGjBEOzSTKEOwhToADB53g446S1xnVEjRNlPTp0VxN0uLN0uFZzWZdTquNk3JmkP6q6n7urJjcX6kejYaLUVrIzuzV2f4ZlYaLERqHjdkTDHRRFnHWWn6eFAZLEX7h0j7l5kcMEbHlTjUoz1SN0VHV2qGJD2TSVrKZXI8UF6j7d8PAAAAgHRSTlP+8l4gpxoG//+n//8rsRr/W/H/zU8J//+5//8p/9R/gGe2////nv7+/v////7//wD//v/+/v/+//7////+/v8D///+/////v3///79/////v///v//L////////QT///////////////3/jP///7n//////8///wH///8G/////1fNb/oAAAvOSURBVHjatZsJf9LMFodDrVqtu77r3beSBCEUBFJIoIRQLctbpAul1250u63VVmurrdtXv2fOZJLJwlb1/BACJHnyP9sEZyoofrs1cuOhKIpJamKSbeEb9wb3ldce3hi59V5R3hfcJxf4N+9hh1sH7yYGsGRykL3eHSwqSqHQDfhRUR6NPh7O0unH6cledvueorwIBF67plz7xz//a9tT2/5H7Mnck0Es4JpG7ygfP/qBPynK39wcZM11BT1+MrAbRtF7buBV5eqvnKK5uaCLf/L4kjb6UbniBgLv6dM5YgN5qV9c0/iUhuiSGKfh+QojCm7eJWEMQCEE40seRkTgNeUq8aKHN1SmWop4Uth5DoNdockqYH7+9NQFG8p7abcccu4wYMI+e/HihQ38dW6Y5Esz1KQtKRy2VYW72W0GvKb8dW5AbRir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',
  'sounds': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXt5mGonlSebE1jYDreVlAhkukYMU3Uo2HynJf1rC/l2jgkFy1HX3VeZ1ufJzk3UGddGjUPGzNrPEEZMlE4RzUYMU1meot1hZWPWTghYZZ1jDWioJ2aMUSFlKHMJTc5Umt+lKObojjYOkNKX3Z0iFT65OVleIpStfHsSTvn6JBHXnUBCSc3UGkhRGtedIZ0h5Z2yeuefIQNEislOFMefsEygrllTzFfdYh8jZyfdDWAk6GewC651EKk5PrSq0oYMU0JGDAwSmQ6U2soQ1wRIzlZb4MWLEciPFZDW3L6Zk8BCylNZHr5d0owKTP4h0f3l0j6x0r3Wkj5t0j5p0dXbIH71kxbcYUzNDSTtTCsyS9keIrMJjkYMU1NNjj85VNtZklyhZW0WElFKzPNaE7yljlURkJuWURsRjtwRUTxpjdMRTwABhtpOzuIqy7NqE/1eTu0ZkrRd0oYMU1VVEWHVzq51DNTOkTRhkjxaDnzhjrG2Ti5iEnQl0jwVT34xzyQVUnnBXxvAAAAgHRSTlP//v////+m/v/+/vwQ8f8T/wr/2/9dEw7+/////wj/pfb//6H//6L///9PoWfkc7j//38p//9Byka/if///7n+/v7+/v8A/v7+//7+///////////+/v7////9/wT//v/+///////////+//////////8u/////////////////6V91IoAAA0kSURBVHjarduJW9vGEgBw2SYmQEggQAhJm/u1Te+++9Y6Wq+wYslXHUOxoZzhvsIRyMG//mZmV7IkS7bF9/YLDsFCP83s7CHV1fKBdu8efv341d/e+Nqv8Ifa625tNtRGH39/61Y+j1/+pvn/8eWX8PXPJ9B+f/J7oP1GLXAVvS4Ar2D0eQfpB6fz+b//FAUp7ddf4wOdjWyvZmcffwtkJDg9nZ/+Kcy88bIZ5cy+jhDgJdge38nfudMJQnhf+RgvbdExRYYT2x7n83fC4HT+XtCLz18iqx1kEATPF1ufccn89dSoeaIEvyTPsyKL4nXiuFTLvcrl2qImvWmP67MC+5PoFbmcYSpRo+E3/VtsHiNKvQ8q0F7lBGeMjY/fUeD0va/e9DO6XnW3cm5EYc/gzIL23fi4BO/lf+yjFnsHllP9lQt7jFl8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',
  'reaction': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWZo6ra0m+woFZqaV3hmytUKiLL1dmtzN8IFi3UaSfcuFMYLklhcoVKX3UZL0o1TmRtRyict8kfDxPYNTaSLzGkjTkzS2JJX3R2hpYHEieRfEUwSF93kqeaUSjYPUD7pCkDDCMZLkgZL0kzSmFMX3VdcYP5oCnz1zhCO0FwSStyg5PYQUD+sCtvgpGrP0OBfoP+wjH+wTAYLUf9xzIKGC06U2n92Uc0TGLu9/r9uC0tRForQlokOlL91DkDBRhDWm/+41JPZXj7lyc0GhkBCSQbMkz76G0SIzfX6/X8qCf6y0Xd8PguKCf+9nFSRy/RNzdrVzD5iSopGyIVFBv++IX3ailKOClneIn5di44NCmt1+/4mBuTdjORZy42Ihzm6+yjy+X8ox0XLEd4ZTXMqEhYbYGvmEerhjSShk+oZy/Rhy1ccYTTuEmdyeWxdy3PqDhTVVGyljjXxVGIVydJSkpsJydnaHF0hJGyNTX+5Dn464NYKCZvZ0X/8VYzS2JbUjPwJMc4AAAAgHRSTlP////5/f///gz//yEREKEf/v/1////pKoIrf9k9v//C2lWzsxbpKvt/xSi/1RG//8pnv7+/v7//v7+/gD//v7+//7+///+//7+/v/////////////////+///+/////////wT///7////////////9//////////7///////8D/yhdHrIAAA+DSURBVHjarZuJQ9P4EsfTgxsRXY/1WPd8b999NCH0Sght0tCQ1thitdKCSKXI9nELgrD8629mfrmbVtEd6ZE0zSffmfnNb5JGLhew33+Hx81H936eH2xZ+HMfg+3ne49u5vqN8y98+y08/vb4FO2Fz34je/vbW7TFa1ji/o1c7saNQUDA/fNvpyHQW/i7DmRhwXleILv/CyAjgdPTuek/OSDCDJFj7w9eFz5poNIn0gVO53J/evsJMZ/a9dxc5Mq5e7nczTAQ5Q1QNFDFnPMyh3t1bSGwRHbvpkvkXN41NM1d31wiZ6fL9OeivoTmJ3JRvIU/TNicM3iR+LsD/HZ6emi8vlBTuGD8jlWFgNPT9wdI+yJOFAztngOczv0SIe6LojU/1B6hUzng3ejXdk1J88No2fl8Pg/P2XkMIwd1576fd13/UULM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',
  'market': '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',
  'status': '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',
  'plus': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEUmN1MdLEX+twAsQF4AAAAMEygBCiggLkj+wQDAjQpIOx4XJDwuQmGGZRMcKUMcK0QAVVVVVVUAAH8sPVm9iwo/Pz8qPVvHlAgbK0IcK0QdKkQAPz8Af38qPVssQV8tQmAfHz8fP18rPVszM2Y7MiBrVBgAAD8AAP8bKUMdMUkqJyMgLUcpO1kqPVkxP2IsQF0uQF8uQGEuQWAuQ2EtQmHvrAMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC9GYZ+AAAAgHRSTlP+/v/+AP/////////9/zPLAwMCMf8Eyv9KjLAEAkjNtQgIjQX//wQBbjT/b2+jND+ON1Jui/8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACP1X8AAAALASURBVHja7dttb7IwFAbggxwBJxYRBEEHOnXv79vz///aU0AGaL+A9GRmvROXmJBenpZqNWeAjbj8MX/9ShP97CTp1+v8MGQtUH+y4o+P70S3ec718jGS74/DsEKQv5bPtAeroaafzSIrcIbopX1qpZl6+eDHoIub9/65gnzfVEWW4By9xNZBBgi6nXg4b4JzvJZTXlnkdSlC5YE8ECoRivV7kzSdtWl9K9YR8n3i6bw+mRXyGnUv35AZ6G4CG6THDjZuAbp4Q+Bx8SabVOB/PB1IwifV5eDqLrBpQDu4WyFkOwKIku0NWGFABwa4ArIVPKwiEN2iPzcqbAPKCoMteEAaD551Sk9/hhda8AUC2ikl5n5/tKEoMkFjODSakQ4a+0k9j4Z0MLTquZIP+oN6CMCRpcBLBscKVKACFXjZb21jQfh5QgCKruwAHh9eDgcYASi40NA6gOIIQFE6gYYw/hFoCGeiC2jsQ390Ev9f40wjuMQPJ0Y3cGINrNMMmhFcYIXdwW7xiUFrpEAFKvDPgfTvNF3fSx+vRAkbg+9Fl+wkfh7uevw8pP/EJwaFJzkhaEo8CA+pT94KVOCFgqYCLwY0/yyoyQVPf2SXDIa1r6kDqz1otkgOTmrfsv1wl4GtxmgLDk9+SJEKCk8w7UCtRUAba+cGNLPF1eId12YADRzQCMO5mBaM4YkWfIIHjTQPsHUoPWcLGBHOKUS824RRVsgQZkg4pw7OYIkLk8ozF7gE3onpEIkmL5Cv4ZRuFRnHeCPdFCMaL+JU3io4XZPcN856euhNnNFMKssbd/N2T5JlzBbwp6GV7w3ZHt8R9ZZd6WLp/TQlL5FJvHMcVnpV2/UU19J2R7Qu1u+ksZzFMriYCRvL8yJx0TsZL7Aq7/ifA7LXwaIe19KJGNbLOwaL13LL7uMeUCe+Z7fYLA8R/wNoIGEi9f4T5wAAAABJRU5ErkJggg==',
};
).hasMatch(text);


const serverUrl =
    'https://script.google.com/macros/s/AKfycbxnkJ9BSTg0XjMIwL9wXuxqbYIHzy5g1thZQrFmo4tZ8gAu6ww9XNyXYcxZaxqK4tPf/exec';

Future<Map<String, dynamic>> server(String action, [Map<String, String> extra = const {}]) async {
  try {
    final idToken = await FirebaseAuth.instance.currentUser!.getIdToken();
    var response = await http
        .post(Uri.parse(serverUrl),
            body: jsonEncode({'action': action, 'idToken': idToken, ...extra}))
        .timeout(const Duration(seconds: 30));
    final next = response.headers['location'];
    if (response.statusCode == 302 && next != null) {
      response = await http.get(Uri.parse(next)).timeout(const Duration(seconds: 30));
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  } catch (_) {
    return {'error': 'network'};
  }
}

String problem(Object? error) => switch (error) {
      'wrong' => 'الكود غلط يا معلم 🙅',
      'expired' => 'الكود خلصت مدته، اطلب واحد جديد ⌛',
      'tries' => 'خربطت كتير! اطلب كود جديد 😅',
      'wait' => 'طوّل بالك دقيقة وبعدين اطلب كود ✋',
      'network' => 'النت مقطوع أو الخادم ما رد 📡',
      _ => 'صار خلل بالخادم 🛠️',
    };

class Gate extends StatefulWidget {
  const Gate({super.key});

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  final code = TextEditingController();
  bool ready = false;
  bool busy = true;
  bool needCode = false;
  StreamSubscription<String>? refresh;

  @override
  void initState() {
    super.initState();
    check(true);
  }

  @override
  void dispose() {
    refresh?.cancel();
    code.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> check(bool sendIfNeeded) async {
    setState(() => busy = true);
    try {
      var user = FirebaseAuth.instance.currentUser!;
      final result = await user.getIdTokenResult();
      final login = '${result.claims!['auth_time']}';
      final ref = db.collection('sessions').doc(user.uid).collection('logins').doc(login);
      // A login already confirmed on this phone opens at once, from the local copy.
      var cached = false;
      try {
        cached = (await ref.get(const GetOptions(source: Source.cache))).exists;
      } catch (_) {}
      if (cached || (await ref.get()).exists) {
        if (!cached || !user.emailVerified) {
          try {
            await user.getIdToken(true);
            await user.reload();
          } catch (_) {}
        }
        user = FirebaseAuth.instance.currentUser!;
        final email = user.email!.toLowerCase();
        final display = user.displayName ?? '';
        final fallback = display.isEmpty ? email.split('@').first : display;
        final uid = user.uid;
        // Runs in the background so the app opens without waiting.
        unawaited(() async {
          try {
            final me = db.collection('users').doc(uid);
            var name = (await me.get()).data()?['name'] as String? ?? '';
            if (name.isEmpty) {
              name = fallback;
              await me.set({'name': name, 'search': searchKey(name)}, SetOptions(merge: true));
            }
            await db.collection('emails').doc(email).set({'uid': uid, 'name': name});
          } catch (_) {}
        }());
        ready = true;
        register(user.uid);
      } else {
        if (mounted) setState(() => needCode = true);
        if (sendIfNeeded) await sendCode();
      }
    } on FirebaseException catch (e) {
      needCode = true;
      show('ما زبط: ${e.code}');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> register(String uid) async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final doc = db.collection('tokens').doc(uid);
      final token = await messaging.getToken();
      if (token != null) await doc.set({'token': token});
      refresh = messaging.onTokenRefresh.listen((t) => doc.set({'token': t}));
    } catch (_) {
      show('الإشعارات ما تفعّلت 🔕');
    }
  }

  Future<void> sendCode() async {
    final result = await server('sendCode');
    show(result['ok'] == true ? 'بعتنالك كود على الإيميل 📬' : problem(result['error']));
  }

  Future<void> submit() async {
    final typed = code.text.trim();
    if (typed.length != 6) return show('الكود ٦ أرقام');
    setState(() => busy = true);
    final result = await server('checkCode', {'code': typed});
    if (result['ok'] == true) {
      await check(false);
    } else {
      show(problem(result['error']));
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ready) return const HomePage();
    if (!needCode) return const Scaffold(body: Center(child: Logo()));
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return Scaffold(
      body: Column(
        children: [
          const Header('لحظة، مين إنت؟ 🕵️'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Center(child: Logo(size: 110)),
                const SizedBox(height: 20),
                Text(
                  'اكتب الكود اللي وصلك على:\n$email\nإذا مش ظاهر شوف مجلد Spam',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: code,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 30, letterSpacing: 10),
                  decoration: const InputDecoration(filled: true, fillColor: surface),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(busy ? 'لحظة...' : 'فوتني 🚪'),
                ),
                TextButton(
                    onPressed: busy ? null : sendCode, child: const Text('ابعت كود جديد')),
                TextButton(
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  child: const Text('خروج'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = true;
  bool busy = false;

  Future<void> submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final n = name.text.trim();
    if (register && n.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('شو اسمك يا غالي؟ 🤨')));
      return;
    }
    setState(() => busy = true);
    try {
      final auth = FirebaseAuth.instance;
      if (register) {
        final result = await auth.createUserWithEmailAndPassword(
            email: email.text.trim(), password: password.text);
        await result.user!.updateDisplayName(n);
      } else {
        await auth.signInWithEmailAndPassword(
            email: email.text.trim(), password: password.text);
      }
    } on FirebaseException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('ما زبط: ${e.code}')));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Widget field(TextEditingController c, String label,
      {bool secret = false, TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: secret,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const Header('ولك الووو 👋'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Center(child: Logo(size: 130)),
                const SizedBox(height: 20),
                if (register) field(name, 'الاسم'),
                field(email, 'الإيميل', type: TextInputType.emailAddress),
                field(password, 'كلمة السر (6 خانات على الأقل)', secret: true),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(register ? 'سجّلني يا معلم 😎' : 'فوتني 🚪'),
                ),
                TextButton(
                  onPressed: () => setState(() => register = !register),
                  child: Text(register ? 'ولك أنا عندي حساب' : 'أنا جديد هون'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// "Active now" and last seen. Whoever hides theirs cannot see other people's.
class Presence {
  static final sharing = ValueNotifier<bool>(true);

  static DocumentReference<Map<String, dynamic>> of(String uid) =>
      db.collection('presence').doc(uid);

  static Future<void> beat(bool online) async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null || !sharing.value) return;
    try {
      await of(me).set({'online': online, 'at': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  static Future<void> hide() async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return;
    try {
      await of(me).delete();
    } catch (_) {}
  }
}

class Active extends StatefulWidget {
  const Active(this.uid, {super.key, required this.builder});
  final String uid;
  final Widget Function(BuildContext context, bool online, DateTime? seen) builder;

  @override
  State<Active> createState() => _ActiveState();
}

class _ActiveState extends State<Active> {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? sub;
  Timer? clock;
  Map<String, dynamic>? data;

  void follow() {
    sub?.cancel();
    sub = null;
    if (!Presence.sharing.value) {
      if (mounted) setState(() => data = null);
      return;
    }
    sub = Presence.of(widget.uid).snapshots().listen((d) {
      if (mounted) setState(() => data = d.data());
    }, onError: (_) {
      if (mounted) setState(() => data = null);
    });
  }

  @override
  void initState() {
    super.initState();
    follow();
    Presence.sharing.addListener(follow);
    // Someone whose app was killed stops counting as active after a while.
    clock = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void didUpdateWidget(Active old) {
    super.didUpdateWidget(old);
    if (old.uid != widget.uid) {
      data = null;
      follow();
    }
  }

  @override
  void dispose() {
    Presence.sharing.removeListener(follow);
    clock?.cancel();
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final at = (data?['at'] as Timestamp?)?.toDate();
    final online = data?['online'] == true &&
        at != null &&
        DateTime.now().difference(at) < const Duration(minutes: 3);
    return widget.builder(context, online, at);
  }
}

String lastSeen(DateTime at) {
  final now = DateTime.now();
  final clock = '${at.hour}:${at.minute.toString().padLeft(2, '0')}';
  final today = at.year == now.year && at.month == now.month && at.day == now.day;
  return today ? 'آخر ظهور $clock' : 'آخر ظهور ${at.day}/${at.month} - $clock';
}

Widget dotted(Widget picture, bool online) => Stack(
      children: [
        picture,
        if (online)
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: const Color(0xFF31D158),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
              ),
            ),
          ),
      ],
    );

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('الخصوصية 🔒')),
      body: ValueListenableBuilder<bool>(
        valueListenable: Presence.sharing,
        builder: (context, on, _) => ListView(
          children: [
            SwitchListTile(
              value: on,
              activeColor: orange,
              title: const Text('أظهر نشاطي وآخر ظهور 🟢'),
              subtitle: const Text(
                  'بيشوفه أصحابك بس. إذا طفيته، ما بتقدر إنت كمان تشوف نشاطهم.'),
              onChanged: (value) async {
                try {
                  await db
                      .collection('users')
                      .doc(me)
                      .set({'showActive': value}, SetOptions(merge: true));
                } on FirebaseException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('ما زبط: ${e.code}')));
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Timer? heart;
  late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> privacy;
  int index = 0;
  final seen = <String, int>{};
  final photos = <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
  bool first = true;
  late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> alerts;

  @override
  void initState() {
    super.initState();
    final me = FirebaseAuth.instance.currentUser!.uid;
    WidgetsBinding.instance.addObserver(this);
    privacy = db.collection('users').doc(me).snapshots().listen((d) {
      final on = d.data()?['showActive'] != false;
      Presence.sharing.value = on;
      on ? Presence.beat(true) : Presence.hide();
    }, onError: (_) {});
    heart = Timer.periodic(const Duration(seconds: 60), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) Presence.beat(true);
    });
    alerts = db.collection('users').doc(me).collection('friends').snapshots().listen((snap) {
      for (final d in snap.docs) {
        final data = d.data();
        photos.putIfAbsent(
            d.id,
            () => db
                .collection('users')
                .doc(d.id)
                .snapshots()
                .listen(savePhoto, onError: (_) {}));
        final count = data['status'] == 'incoming'
            ? 1
            : (data['unread'] as num?)?.toInt() ?? 0;
        if (!first && count > (seen[d.id] ?? 0)) {
          Sfx.play(ChatRoom.open == d.id ? 'chat_in' : 'receive');
          HapticFeedback.vibrate();
          if (ChatRoom.open != d.id && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(data['status'] == 'incoming'
                  ? '🤝 ${data['name']} بده يصير صاحبك'
                  : '💬 ولك الووو! ${data['name']}: ${data['last']}'),
            ));
          }
        }
        if (data['status'] == 'friend' && count > 0 && count != seen[d.id]) {
          markDelivered(me, d.id);
        }
        seen[d.id] = count;
      }
      first = false;
    }, onError: (_) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) Presence.beat(true);
    if (state == AppLifecycleState.paused) Presence.beat(false);
  }

  Future<void> markDelivered(String me, String other) async {
    try {
      final ids = [me, other]..sort();
      final snap = await db
          .collection('chats')
          .doc(ids.join('_'))
          .collection('messages')
          .orderBy('at', descending: true)
          .limit(30)
          .get();
      for (final m in snap.docs) {
        if (m.data()['from'] == other && m.data()['got'] != true) {
          await m.reference.update({'got': true});
        }
      }
    } catch (_) {}
  }

  Future<void> savePhoto(DocumentSnapshot<Map<String, dynamic>> user) async {
    final photo = user.data()?['photo'] as Blob?;
    if (photo == null) return;
    final dir = await getApplicationSupportDirectory();
    await File('${dir.path}/avatar_${user.id}').writeAsBytes(photo.bytes);
  }

  @override
  void dispose() {
    for (final photo in photos.values) {
      photo.cancel();
    }
    alerts.cancel();
    privacy.cancel();
    heart?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const pages = [ChatsPage(), StatusPage(), MarketPage(), ReelsPage(), ProfilePage()];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: [
          NavigationDestination(icon: tile('chat', 38), label: 'الدردشة'),
          NavigationDestination(icon: tile('status', 38), label: 'الحالات'),
          NavigationDestination(icon: tile('market', 38), label: 'السوق'),
          NavigationDestination(icon: tile('reels', 38), label: 'ريلز'),
          NavigationDestination(icon: tile('gear', 38), label: 'الإعدادات'),
        ],
      ),
    );
  }
}

const native = MethodChannel('walak/media');
const partSize = 700000;
const maxVideo = 12000000;
const maxFile = 10000000;

// Big things are cut into parts, each one a small document.
Future<void> uploadParts(CollectionReference<Map<String, dynamic>> parts, Uint8List bytes,
    void Function(double) progress) async {
  final me = FirebaseAuth.instance.currentUser!.uid;
  final count = (bytes.length / partSize).ceil();
  for (var i = 0; i < count; i++) {
    final end = math.min(bytes.length, (i + 1) * partSize);
    await parts.doc('$i'.padLeft(3, '0')).set({
      'from': me,
      'data': Blob(Uint8List.sublistView(bytes, i * partSize, end)),
    }).timeout(const Duration(seconds: 90));
    progress((i + 1) / count);
  }
}

Future<void> deleteParts(CollectionReference<Map<String, dynamic>> parts) async {
  for (final d in (await parts.get()).docs) {
    await d.reference.delete();
  }
}

// Downloads once, then opens from the phone.
Future<File> fetchParts(CollectionReference<Map<String, dynamic>> parts, String name, int size) async {
  final dir = Directory('${(await getApplicationSupportDirectory()).path}/media');
  await dir.create(recursive: true);
  final file = File('${dir.path}/$name');
  if (await file.exists() && await file.length() == size) return file;
  final docs = (await parts.get()).docs.toList()..sort((a, b) => a.id.compareTo(b.id));
  final bytes = BytesBuilder();
  for (final d in docs) {
    bytes.add((d.data()['data'] as Blob).bytes);
  }
  if (bytes.length != size) throw 'الملف ناقص';
  await file.writeAsBytes(bytes.takeBytes());
  return file;
}

class Video {
  Video(this.bytes, this.thumb);
  final Uint8List bytes;
  final Uint8List? thumb;
}

// Shrinks a video on the phone before it is sent. A longer one is trimmed first.
// Returns null if the person backs out of trimming.
Future<Video?> prepareVideo(BuildContext context, String path, int seconds) async {
  var info = await native.invokeMapMethod<String, dynamic>('info', {'path': path, 'at': 0});
  final length = (info?['ms'] as int?) ?? 0;
  int? start;
  // Phones often record a fraction over the limit.
  if (length > seconds * 1000 + 1500) {
    if (!context.mounted) return null;
    start = await Navigator.push<int>(
        context, MaterialPageRoute(builder: (_) => TrimPage(File(path), seconds)));
    if (start == null) return null;
    info = await native.invokeMapMethod<String, dynamic>('info', {'path': path, 'at': start});
  }
  final dir = await getTemporaryDirectory();
  var ready = '${dir.path}/small_${DateTime.now().millisecondsSinceEpoch}.mp4';
  try {
    await native.invokeMethod('compress', {
      'input': path,
      'output': ready,
      if (start != null) 'start': start,
      if (start != null) 'end': start + seconds * 1000,
    });
    // A clip that was already small can come out bigger.
    if (start == null && await File(ready).length() > await File(path).length()) ready = path;
  } catch (_) {
    if (start != null) throw 'ما قدرت أقص هالفيديو، جرّب غيره 😕';
    ready = path;
  }
  if (await File(ready).length() > maxVideo) throw 'الفيديو تقيل كتير، قصّره شوي ✂️';
  return Video(await File(ready).readAsBytes(), info?['thumb'] as Uint8List?);
}

class TrimPage extends StatefulWidget {
  const TrimPage(this.file, this.seconds, {super.key});
  final File file;
  final int seconds;

  @override
  State<TrimPage> createState() => _TrimPageState();
}

class _TrimPageState extends State<TrimPage> {
  late final VideoPlayerController video = VideoPlayerController.file(widget.file);
  double start = 0;

  int get window => widget.seconds * 1000;

  // Keeps playing inside the chosen part only.
  void loop() {
    final at = video.value.position.inMilliseconds;
    if (video.value.isPlaying && at > start + window) {
      video.seekTo(Duration(milliseconds: start.round()));
    }
  }

  @override
  void initState() {
    super.initState();
    video.addListener(loop);
    video.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      video.setLooping(true);
      video.play();
    }).catchError((_) {});
  }

  @override
  void dispose() {
    video.removeListener(loop);
    video.dispose();
    super.dispose();
  }

  String clock(num ms) {
    final total = ms ~/ 1000;
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final ready = video.value.isInitialized;
    final most =
        ready ? math.max(0, video.value.duration.inMilliseconds - window).toDouble() : 0.0;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('قص ${widget.seconds} ثانية ✂️'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: ready
                    ? AspectRatio(
                        aspectRatio: video.value.aspectRatio, child: VideoPlayer(video))
                    : const CircularProgressIndicator(color: Colors.white),
              ),
            ),
            Text('من ${clock(start)} إلى ${clock(start + window)}',
                style: const TextStyle(color: Colors.white, fontSize: 18)),
            // Time runs left to right.
            Directionality(
              textDirection: TextDirection.ltr,
              child: Slider(
                value: math.min(start, most),
                max: math.max(most, 1.0),
                onChanged: ready
                    ? (v) {
                        setState(() => start = math.min(v, most));
                        video.seekTo(Duration(milliseconds: start.round()));
                      }
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: ready ? () => Navigator.pop(context, start.round()) : null,
                icon: const Icon(Icons.content_cut),
                label: const Text('قص وكمّل'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VideoBox extends StatefulWidget {
  const VideoBox(this.file, {super.key, this.paused, this.onReady});
  final File file;
  final ValueNotifier<bool>? paused;
  final void Function(Duration)? onReady;

  @override
  State<VideoBox> createState() => _VideoBoxState();
}

class _VideoBoxState extends State<VideoBox> {
  late final VideoPlayerController video = VideoPlayerController.file(widget.file);

  void follow() {
    if (!video.value.isInitialized) return;
    widget.paused?.value == true ? video.pause() : video.play();
  }

  @override
  void initState() {
    super.initState();
    widget.paused?.addListener(follow);
    video.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      widget.onReady?.call(video.value.duration);
      if (widget.paused?.value != true) video.play();
    }).catchError((_) {});
  }

  @override
  void dispose() {
    widget.paused?.removeListener(follow);
    video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!video.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    return Center(
        child: AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video)));
  }
}

class VideoPage extends StatefulWidget {
  const VideoPage(this.file, {super.key});
  final File file;

  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  final paused = ValueNotifier(false);
  int round = 0;

  @override
  void dispose() {
    paused.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
              onPressed: () => setState(() {
                    paused.value = false;
                    round++;
                  }),
              icon: const Icon(Icons.replay)),
          IconButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                paused.value = true;
                try {
                  await native.invokeMethod('save', {
                    'path': widget.file.path,
                    'name': 'walak_${DateTime.now().millisecondsSinceEpoch}.mp4',
                    'open': false,
                  });
                  messenger.showSnackBar(const SnackBar(content: Text('انحفظ بالتنزيلات 📥')));
                } catch (_) {
                  messenger.showSnackBar(const SnackBar(content: Text('ما قدرت أحفظه')));
                }
              },
              icon: const Icon(Icons.download)),
        ],
      ),
      body: SafeArea(
        child: GestureDetector(
          onTap: () => paused.value = !paused.value,
          child: VideoBox(widget.file, key: ValueKey(round), paused: paused),
        ),
      ),
    );
  }
}

const statusColors = [Color(0xFF6A3DE8), Color(0xFF0084FF), Color(0xFF00897B), Color(0xFFE64A19), Color(0xFFC2185B)];

Timestamp dayAgo() => Timestamp.fromDate(DateTime.now().subtract(const Duration(hours: 24)));

typedef Statuses = List<QueryDocumentSnapshot<Map<String, dynamic>>>;

// One arc for every status, with a small gap between them.
class RingPainter extends CustomPainter {
  RingPainter(this.count);
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = count == 0 ? surface : orange;
    final box = (Offset.zero & size).deflate(1.5);
    if (count <= 1) {
      canvas.drawOval(box, pen);
      return;
    }
    final step = 2 * math.pi / count;
    final gap = math.min(0.16, step * 0.3);
    for (var i = 0; i < count; i++) {
      canvas.drawArc(box, -math.pi / 2 + i * step + gap / 2, step - gap, false, pen);
    }
  }

  @override
  bool shouldRepaint(RingPainter old) => old.count != count;
}

class StatusStrip extends StatefulWidget {
  const StatusStrip(this.friends, {super.key});
  final List<String> friends;

  @override
  State<StatusStrip> createState() => _StatusStripState();
}

class _StatusStripState extends State<StatusStrip> {
  final me = FirebaseAuth.instance.currentUser!.uid;
  final subs = <String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>{};
  final byUser = <String, Statuses>{};
  Statuses everyone = [];
  late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> public;

  @override
  void initState() {
    super.initState();
    public = db
        .collection('public_status')
        .where('at', isGreaterThan: dayAgo())
        .orderBy('at', descending: true)
        .limit(40)
        .snapshots()
        .listen((s) {
      if (mounted) setState(() => everyone = s.docs);
    }, onError: (_) {});
    follow();
    cleanUp();
  }

  void follow() {
    final wanted = {me, ...widget.friends};
    for (final uid in wanted) {
      subs.putIfAbsent(
          uid,
          () => db
                  .collection('users')
                  .doc(uid)
                  .collection('status')
                  .where('at', isGreaterThan: dayAgo())
                  .snapshots()
                  .listen((s) {
                if (mounted) setState(() => byUser[uid] = s.docs);
              }, onError: (_) {}));
    }
    for (final uid in subs.keys.toList()) {
      if (!wanted.contains(uid)) {
        subs.remove(uid)!.cancel();
        byUser.remove(uid);
      }
    }
  }

  // Old statuses are removed from the server when their owner opens the app.
  Future<void> cleanUp() async {
    try {
      final old = await db
          .collection('users')
          .doc(me)
          .collection('status')
          .where('at', isLessThan: dayAgo())
          .get();
      for (final d in old.docs) {
        await removeStatus(d.id);
      }
    } catch (_) {}
  }

  @override
  void didUpdateWidget(StatusStrip old) {
    super.didUpdateWidget(old);
    follow();
  }

  @override
  void dispose() {
    public.cancel();
    for (final s in subs.values) {
      s.cancel();
    }
    super.dispose();
  }

  void compose() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const StatusComposer()));
  }

  void view(String uid, String name, Statuses items) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => StatusViewer(name: name, items: items, mine: uid == me)));
  }

  Widget circle(String uid, String label, int count, String note, VoidCallback onTap,
      {Widget? trailing}) {
    return ListTile(
      onTap: onTap,
      leading: CustomPaint(
        painter: RingPainter(count),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Avatar(Contact(label.isEmpty ? '؟' : label, '', '', 0, blue, false, uid: uid),
              radius: 24),
        ),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(note, style: const TextStyle(color: grey)),
      trailing: trailing,
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = <String, Map<String, QueryDocumentSnapshot<Map<String, dynamic>>>>{};
    final since = dayAgo();
    for (final d in [...byUser.values.expand((list) => list), ...everyone]) {
      final at = d.data()['at'] as Timestamp?;
      if (at != null && at.compareTo(since) < 0) continue;
      people.putIfAbsent('${d.data()['uid']}', () => {})[d.id] = d;
    }
    Statuses sorted(String uid) {
      int when(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
          (d.data()['at'] as Timestamp?)?.millisecondsSinceEpoch ?? (1 << 52);
      return people[uid]!.values.toList()..sort((a, b) => when(a).compareTo(when(b)));
    }

    final mine = people.containsKey(me);
    final others = people.keys.where((u) => u != me).toList()
      ..sort((a, b) =>
          (widget.friends.contains(a) ? 0 : 1).compareTo(widget.friends.contains(b) ? 0 : 1));
    String ago(Statuses items) {
      final at = (items.last.data()['at'] as Timestamp?)?.toDate();
      final minutes = at == null ? 0 : DateTime.now().difference(at).inMinutes;
      return minutes < 60 ? 'قبل $minutes دقيقة' : 'قبل ${minutes ~/ 60} ساعة';
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        circle(
          me,
          'حالتي',
          mine ? sorted(me).length : 0,
          mine ? ago(sorted(me)) : 'كبّس وحط حالة',
          () => mine ? view(me, 'حالتي', sorted(me)) : compose(),
          trailing: tileButton('plus', 'حالة جديدة', compose),
        ),
        const Divider(height: 1),
        for (final uid in others)
          circle(
            uid,
            '${sorted(uid).last.data()['name']}',
            sorted(uid).length,
            ago(sorted(uid)),
            () => view(uid, '${sorted(uid).last.data()['name']}', sorted(uid)),
            trailing: widget.friends.contains(uid)
                ? null
                : const Text('🌍', style: TextStyle(fontSize: 20)),
          ),
        if (others.isEmpty)
          const Padding(
            padding: EdgeInsets.all(30),
            child: Text('لسا ما حدا حط حالة 🦗',
                textAlign: TextAlign.center, style: TextStyle(color: grey)),
          ),
      ],
    );
  }
}

CollectionReference<Map<String, dynamic>> statusViews(String owner, String id) =>
    db.collection('users').doc(owner).collection('status').doc(id).collection('views');

Future<void> removeStatus(String id) async {
  final me = FirebaseAuth.instance.currentUser!.uid;
  try {
    for (final v in (await statusViews(me, id).get()).docs) {
      await v.reference.delete();
    }
  } catch (_) {}
  try {
    final data = (await db.collection('users').doc(me).collection('status').doc(id).get()).data();
    final video = data?['video'] as String?;
    if (video != null) {
      final media = db.collection('users').doc(me).collection('media').doc(video);
      await deleteParts(media.collection('parts'));
      await media.delete();
    }
  } catch (_) {}
  try {
    await db.collection('public_status').doc(id).delete();
  } catch (_) {}
  await db.collection('users').doc(me).collection('status').doc(id).delete();
}

class StatusComposer extends StatefulWidget {
  const StatusComposer({super.key});

  @override
  State<StatusComposer> createState() => _StatusComposerState();
}

class _StatusComposerState extends State<StatusComposer> {
  final words = TextEditingController();
  Uint8List? picture;
  Video? video;
  double? progress;
  int color = 0;
  bool public = false;
  bool busy = false;

  @override
  void dispose() {
    words.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> pick(ImageSource source) async {
    try {
      final picked = await ImagePicker()
          .pickImage(source: source, maxWidth: 1080, maxHeight: 1080, imageQuality: 55);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 700000) return show('الصورة تقيلة كتير 🐘');
      if (mounted) {
        setState(() {
          picture = bytes;
          video = null;
        });
      }
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  Future<void> pickVideo(ImageSource source) async {
    try {
      final picked =
          await ImagePicker().pickVideo(source: source);
      if (picked == null || !mounted) return;
      setState(() => busy = true);
      if (!mounted) return;
      final ready = await prepareVideo(context, picked.path, 30);
      if (ready != null && mounted) {
        setState(() {
          video = ready;
          picture = ready.thumb;
        });
      }
    } catch (e) {
      show('$e');
    }
    if (mounted) setState(() => busy = false);
  }

  void chooseVideo() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.videocam, color: blue),
              title: const Text('صوّر فيديو 🎥'),
              onTap: () {
                Navigator.pop(sheet);
                pickVideo(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.video_library, color: blue),
              title: const Text('من المعرض 🎬'),
              onTap: () {
                Navigator.pop(sheet);
                pickVideo(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> publish() async {
    final text = words.text.trim();
    final image = picture;
    final film = video;
    if (text.isEmpty && image == null && film == null) return show('اكتب إشي أو حط صورة 😄');
    setState(() => busy = true);
    try {
      final me = FirebaseAuth.instance.currentUser!.uid;
      final name = (await db.collection('users').doc(me).get()).data()?['name'] ?? '';
      final own = db.collection('users').doc(me).collection('status').doc();
      String? videoId;
      if (film != null) {
        final media = db.collection('users').doc(me).collection('media').doc();
        await media.set({'public': public});
        await uploadParts(media.collection('parts'), film.bytes, (p) {
          if (mounted) setState(() => progress = p);
        });
        videoId = media.id;
      }
      final data = {
        if (videoId != null) 'video': videoId,
        if (videoId != null) 'size': film!.bytes.length,
        'uid': me,
        'name': name,
        'at': FieldValue.serverTimestamp(),
        'text': text,
        'color': color,
        'public': public,
        if (image != null) 'image': Blob(image),
      };
      final batch = db.batch();
      batch.set(own, data);
      if (public) batch.set(db.collection('public_status').doc(own.id), data);
      await batch.commit();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      show('ما انتشرت: ${e is FirebaseException ? e.code : e}');
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = picture;
    return Scaffold(
      backgroundColor: statusColors[color],
      appBar: AppBar(
        backgroundColor: statusColors[color],
        surfaceTintColor: statusColors[color],
        foregroundColor: Colors.white,
        title: const Text('حالة جديدة'),
        actions: [
          IconButton(
              onPressed: () => setState(() => color = (color + 1) % statusColors.length),
              icon: const Icon(Icons.palette)),
          IconButton(
              onPressed: () => pick(ImageSource.camera), icon: const Icon(Icons.photo_camera)),
          IconButton(onPressed: () => pick(ImageSource.gallery), icon: const Icon(Icons.photo)),
          IconButton(onPressed: busy ? null : chooseVideo, icon: const Icon(Icons.videocam)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: image == null
                  ? const SizedBox()
                  : Padding(
                      padding: const EdgeInsets.all(12),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Image.memory(image),
                          if (video != null)
                            const Icon(Icons.play_circle_fill, size: 64, color: Colors.white),
                        ],
                      ),
                    ),
            ),
            if (busy) LinearProgressIndicator(value: progress, color: Colors.white),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: words,
                maxLength: 200,
                maxLines: 3,
                minLines: 1,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'شو عندك؟ 💬',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                  counterStyle: TextStyle(color: Colors.white70),
                ),
              ),
            ),
            if (image == null) const Spacer(),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ChoiceChip(
                      label: const Text('أصحابي 👥'),
                      selected: !public,
                      onSelected: (_) => setState(() => public = false)),
                  const SizedBox(width: 8),
                  ChoiceChip(
                      label: const Text('العامة 🌍'),
                      selected: public,
                      onSelected: (_) => setState(() => public = true)),
                  const Spacer(),
                  FilledButton(
                      onPressed: busy ? null : publish, child: Text(busy ? 'لحظة...' : 'انشر 🚀')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusViewer extends StatefulWidget {
  const StatusViewer({super.key, required this.name, required this.items, required this.mine});
  final String name;
  final Statuses items;
  final bool mine;

  @override
  State<StatusViewer> createState() => _StatusViewerState();
}

class _StatusViewerState extends State<StatusViewer> with SingleTickerProviderStateMixin {
  int index = 0;
  Stream<QuerySnapshot<Map<String, dynamic>>>? views;
  final paused = ValueNotifier(false);
  final films = <String, Future<File>>{};
  final reply = TextEditingController();
  final focus = FocusNode();
  final marks = <String, Future<void>>{};
  bool friend = false;
  late final AnimationController progress =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    progress.addStatusListener((s) {
      if (s == AnimationStatus.completed) next();
    });
    focus.addListener(() => focus.hasFocus ? hold() : resume());
    opened();
    checkFriend();
  }

  // Only friends can get a message about their status.
  Future<void> checkFriend() async {
    if (widget.mine) return;
    try {
      final me = FirebaseAuth.instance.currentUser!.uid;
      final doc = await friendDoc(me, '${widget.items.first.data()['uid']}').get();
      if (mounted) setState(() => friend = doc.data()?['status'] == 'friend');
    } catch (_) {}
  }

  String quote(Map<String, dynamic> data) {
    final words = '${data['text'] ?? ''}';
    final kind = data['video'] != null ? '🎬' : (data['image'] != null ? '📷' : '');
    return '⭕ حالة: $kind $words';
  }

  Future<void> answer(String text, {bool emoji = false}) async {
    final d = widget.items[index];
    final owner = '${d.data()['uid']}';
    try {
      if (emoji) {
        burst(context, text);
        Sfx.play('tick');
        await marks[d.id];
        final me = FirebaseAuth.instance.currentUser!.uid;
        await statusViews(owner, d.id).doc(me).update({'reaction': text});
      }
      if (friend) {
        await sendTo(owner, text, {'text': text, 'reply': quote(d.data()), 'replyFrom': owner});
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ما زبط: ${e.code}')));
      }
    }
  }

  void sendReply() {
    final text = reply.text.trim();
    if (text.isEmpty) return;
    reply.clear();
    focus.unfocus();
    answer(text);
  }

  Widget answerBar() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final e in ['👍', '❤️', '😂', '😘'])
                  InkWell(
                    onTap: () => answer(e, emoji: true),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(e, style: const TextStyle(fontSize: 32)),
                    ),
                  ),
              ],
            ),
            if (friend)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: reply,
                      focusNode: focus,
                      onSubmitted: (_) => sendReply(),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'رد على الحالة...',
                        hintStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  tileButton('send', 'إرسال', sendReply, 40),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<File> film(QueryDocumentSnapshot<Map<String, dynamic>> d) => films.putIfAbsent(d.id, () {
        final data = d.data();
        final parts = db
            .collection('users')
            .doc('${data['uid']}')
            .collection('media')
            .doc('${data['video']}')
            .collection('parts');
        return fetchParts(parts, '${data['video']}.mp4', (data['size'] as num).toInt());
      });

  // A video sets its own length once it is ready.
  void videoReady(String id, Duration length) {
    if (!mounted || widget.items[index].id != id) return;
    progress.duration = length > Duration.zero ? length : const Duration(seconds: 6);
    progress.forward(from: 0);
  }

  // Mine: watch who saw it. Someone else's: record that I saw it.
  void opened() {
    final d = widget.items[index];
    paused.value = false;
    if (d.data()['video'] == null) {
      progress.duration = const Duration(seconds: 6);
      progress.forward(from: 0);
    } else {
      progress.stop();
      progress.value = 0;
    }
    final owner = '${d.data()['uid']}';
    if (widget.mine) {
      views = statusViews(owner, d.id).orderBy('at', descending: true).snapshots();
    } else {
      marks[d.id] = markViewed(owner, d.id);
    }
  }

  Future<void> markViewed(String owner, String id) async {
    try {
      final me = FirebaseAuth.instance.currentUser!.uid;
      final view = statusViews(owner, id).doc(me);
      final name = (await db.collection('users').doc(me).get()).data()?['name'] ?? '';
      // Only the first time counts; a second write is refused by the rules.
      await view.set({'name': name, 'at': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  void hold() {
    progress.stop();
    paused.value = true;
  }

  void resume() {
    paused.value = false;
    // A video still loading starts the bar itself.
    if (widget.items[index].data()['video'] == null || progress.value > 0) progress.forward();
  }

  Future<void> showViewers(List<QueryDocumentSnapshot<Map<String, dynamic>>> seen) async {
    hold();
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: seen.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(30),
                child: Text('لسا ما حدا شافها 🦗', textAlign: TextAlign.center),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final v in seen)
                    ListTile(
                      leading: Avatar(
                          Contact('${v.data()['name']}'.isEmpty ? '؟' : '${v.data()['name']}', '',
                              '', 0, blue, false,
                              uid: v.id),
                          radius: 20),
                      title: Text('${v.data()['name']}'),
                      trailing: Text(
                          '${v.data()['reaction'] ?? ''}  ${clockTime(v.data()['at'] as Timestamp?)}',
                          style: const TextStyle(color: grey, fontSize: 16)),
                    ),
                ],
              ),
      ),
    );
    if (mounted) resume();
  }

  String clockTime(Timestamp? at) {
    final t = at?.toDate();
    return t == null ? '' : '${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    progress.dispose();
    paused.dispose();
    reply.dispose();
    focus.dispose();
    super.dispose();
  }

  void next() {
    if (!mounted) return;
    if (index + 1 >= widget.items.length) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      index++;
      opened();
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.items[index];
    final data = d.data();
    final image = data['image'] as Blob?;
    final text = '${data['text'] ?? ''}';
    final at = (data['at'] as Timestamp?)?.toDate();
    final ago = at == null ? 0 : DateTime.now().difference(at).inMinutes;
    final color = statusColors[((data['color'] as num?)?.toInt() ?? 0) % statusColors.length];
    return Scaffold(
      backgroundColor: image == null ? color : Colors.black,
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: next,
          onLongPressStart: (_) => hold(),
          onLongPressEnd: (_) => resume(),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: AnimatedBuilder(
                  animation: progress,
                  builder: (_, __) => Row(
                    children: [
                      for (var i = 0; i < widget.items.length; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                  minHeight: 4,
                                  value: i < index ? 1.0 : (i == index ? progress.value : 0.0),
                                  color: Colors.white,
                                  backgroundColor: Colors.white30),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              ListTile(
                title: Text('${widget.name}  ${index + 1}/${widget.items.length}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text(
                    '${ago < 60 ? 'قبل $ago دقيقة' : 'قبل ${ago ~/ 60} ساعة'}  ${data['public'] == true ? '🌍' : '👥'}',
                    style: const TextStyle(color: Colors.white70)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.mine)
                      IconButton(
                          onPressed: () async {
                            progress.stop();
                            final navigator = Navigator.of(context);
                            try {
                              await removeStatus(d.id);
                            } catch (_) {}
                            navigator.pop();
                          },
                          icon: const Icon(Icons.delete, color: Colors.white)),
                    IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, color: Colors.white)),
                  ],
                ),
              ),
              Expanded(
                child: data['video'] != null
                    ? FutureBuilder<File>(
                        key: ValueKey('video-${d.id}'),
                        future: film(d),
                        builder: (context, snap) {
                          final file = snap.data;
                          if (file != null) {
                            return VideoBox(file,
                                paused: paused, onReady: (length) => videoReady(d.id, length));
                          }
                          return Center(
                              child: snap.hasError
                                  ? const Text('ما نزل الفيديو 😕',
                                      style: TextStyle(color: Colors.white))
                                  : const CircularProgressIndicator(color: Colors.white));
                        },
                      )
                    : image == null
                        ? const SizedBox()
                        : Center(child: Image.memory(image.bytes, gaplessPlayback: true)),
              ),
              if (text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 26, color: Colors.white)),
                ),
              if (image == null && data['video'] == null) const Spacer(),
              if (widget.mine)
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  key: ValueKey(d.id),
                  stream: views,
                  builder: (context, snap) {
                    final seen = snap.data?.docs ?? [];
                    return TextButton.icon(
                      onPressed: () => showViewers(seen),
                      icon: const Icon(Icons.visibility, color: Colors.white),
                      label: Text('${seen.length} شافوها',
                          style: const TextStyle(color: Colors.white, fontSize: 17)),
                    );
                  },
                )
              else
                answerBar(),
            ],
          ),
        ),
      ),
    );
  }
}

// A button picture from the app identity.
final _tiles = <String, Uint8List>{};

Widget tile(String name, [double size = 36]) => Image.memory(
    _tiles.putIfAbsent(name, () => base64Decode(tileData[name]!)),
    width: size,
    height: size,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium);

Widget tileButton(String name, String label, VoidCallback onTap,
        [double size = 36, Color? caption]) =>
    Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(size / 4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tile(name, size),
              if (caption != null)
                Text(label, style: TextStyle(fontSize: 10, height: 1.3, color: caption)),
            ],
          ),
        ),
      ),
    );

// A row of choices at the bottom of the screen.
void choose(BuildContext context, List<(String, String, VoidCallback)> items) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: navy,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final (icon, label, action) in items)
              InkWell(
                onTap: () {
                  Navigator.pop(sheet);
                  action();
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    tile(icon, 72),
                    const SizedBox(height: 8),
                    Text(label, style: const TextStyle(color: Colors.white, fontSize: 15)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

void soon(BuildContext context, String what) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$what جاية قريباً 🚧')));
}

// Sends a chat message from outside the chat screen (status reactions and replies).
Future<void> sendTo(String other, String summary, Map<String, dynamic> content) async {
  final me = FirebaseAuth.instance.currentUser!.uid;
  final ids = [me, other]..sort();
  final now = FieldValue.serverTimestamp();
  final last = {'last': summary, 'lastFrom': me, 'lastAt': now};
  final batch = db.batch();
  batch.set(db.collection('chats').doc(ids.join('_')).collection('messages').doc(),
      {...content, 'from': me, 'at': now});
  batch.update(friendDoc(me, other), last);
  batch.update(friendDoc(other, me), {...last, 'unread': FieldValue.increment(1)});
  await batch.commit();
  unawaited(server('notify', {'to': other}));
}

class StatusPage extends StatefulWidget {
  const StatusPage({super.key});

  @override
  State<StatusPage> createState() => _StatusPageState();
}

class _StatusPageState extends State<StatusPage> {
  late final friends = db
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser!.uid)
      .collection('friends')
      .snapshots();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Header('الحالات'),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: friends,
            builder: (context, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              return StatusStrip([
                for (final d in snap.data!.docs)
                  if (d.data()['status'] == 'friend') d.id
              ]);
            },
          ),
        ),
      ],
    );
  }
}

class MarketPage extends StatelessWidget {
  const MarketPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Header('السوق'),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                tile('market', 110),
                const SizedBox(height: 16),
                const Text('سوق ولك الووو قريباً 🛒\nبيع واشتري وفاصل بالدردشة',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: grey)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class PersonPage extends StatelessWidget {
  const PersonPage(this.contact, this.uid, {super.key});
  final Contact contact;
  final String uid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الملف الشخصي')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(child: Avatar(contact, radius: 90)),
          const SizedBox(height: 16),
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: db.collection('users').doc(uid).snapshots(),
            builder: (context, snap) {
              final data = snap.data?.data();
              return Column(
                children: [
                  Text('${data?['name'] ?? contact.name}',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                  Text('${data?['bio'] ?? ''}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, color: grey)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final me = FirebaseAuth.instance.currentUser!.uid;
  late final friends = db.collection('users').doc(me).collection('friends').snapshots();

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void openSearch() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchPage()));
  }

  Future<void> deleteChat(String uid, String name) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('متأكد يا زلمة؟ 🗑️'),
        content: Text('تنحذف محادثة $name من عندك بس. الصداقة بتضل.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('حذف', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await friendDoc(me, uid).update({
        'cleared': FieldValue.serverTimestamp(),
        'last': FieldValue.delete(),
        'lastFrom': FieldValue.delete(),
        'lastAt': FieldValue.delete(),
        'unread': 0,
      });
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  Future<void> answer(String other, bool accept) async {
    final batch = db.batch();
    if (accept) {
      batch.update(friendDoc(me, other), {'status': 'friend'});
      batch.update(friendDoc(other, me), {'status': 'friend'});
    } else {
      batch.delete(friendDoc(me, other));
      batch.delete(friendDoc(other, me));
    }
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Header(
          'ولك الووو',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              tileButton('search', 'دوّر صاحب', openSearch, 38, Colors.white),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const ProfilePage())),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                      color: lightNavy, borderRadius: BorderRadius.circular(22)),
                  child: Avatar(
                      Contact(FirebaseAuth.instance.currentUser!.email!.toUpperCase(), '', '', 0,
                          blue, false,
                          uid: me),
                      radius: 27),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: InkWell(
            onTap: openSearch,
            borderRadius: BorderRadius.circular(30),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(30)),
              child: const Row(
                children: [
                  Icon(Icons.search, color: grey),
                  SizedBox(width: 10),
                  Text('بحث', style: TextStyle(color: grey, fontSize: 16)),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: friends,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('خطأ: ${snap.error}'));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              int when(Map<String, dynamic> d) =>
                  (d['lastAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                  (d.containsKey('lastAt') ? 1 << 52 : 0);
              final docs = snap.data!.docs.toList()
                ..sort((a, b) => when(b.data()).compareTo(when(a.data())));
              if (docs.isEmpty) {
                return const SingleChildScrollView(
                  child: Column(
                    children: [
                      SizedBox(height: 40),
                      Logo(),
                      SizedBox(height: 16),
                      Text('ولا صاحب؟ 😢 كبّس على البحث ودوّرلك على حدا'),
                    ],
                  ),
                );
              }
              return ListView(
                padding: EdgeInsets.zero,
                children: [for (final d in docs) person(d.id, d.data())],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget person(String uid, Map<String, dynamic> data) {
    const palette = [Color(0xFF26A69A), Color(0xFFEC407A), Color(0xFF42A5F5), Color(0xFFFFA726)];
    final name = '${data['name']}';
    final c = Contact(name.isEmpty ? '؟' : name, '', '', 0,
        palette[uid.codeUnitAt(0) % palette.length], false,
        uid: uid);
    final status = data['status'];
    final unread = (data['unread'] as num?)?.toInt() ?? 0;

    String subtitle = '${data['last'] ?? 'يلا احكيله الو 👋'}';
    if (status == 'sent') subtitle = 'مستنيين حضرته يوافق ⏳';
    if (status == 'incoming') subtitle = 'بده يصير صاحبك 🤝';
    if (status == 'blocked') subtitle = 'محظور 🚫 (كبّس لتفك الحظر)';

    Widget? trailing;
    if (status == 'incoming') {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
              onPressed: () => answer(uid, true),
              icon: const Icon(Icons.check_circle, color: Colors.greenAccent)),
          IconButton(
              onPressed: () => answer(uid, false),
              icon: const Icon(Icons.cancel, color: Colors.red)),
        ],
      );
    } else if (unread > 0) {
      trailing = CircleAvatar(
        radius: 12,
        backgroundColor: orange,
        child: Text('$unread', style: const TextStyle(fontSize: 12, color: Colors.white)),
      );
    }

    return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: status == 'friend'
            ? Active(uid,
                builder: (context, online, _) => dotted(Avatar(c, radius: 28), online))
            : Avatar(c, radius: 28),
        title: Text(c.name,
            style: TextStyle(
                fontSize: 17, fontWeight: unread > 0 ? FontWeight.w900 : FontWeight.w500)),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: unread > 0 ? FontWeight.w900 : FontWeight.normal,
            color: unread > 0 ? ink : grey,
          ),
        ),
        trailing: trailing,
        onLongPress: status == 'friend' ? () => deleteChat(uid, c.name) : null,
        onTap: status == 'friend'
            ? () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatRoom(
                      contact: c,
                      uid: uid,
                      cleared: data.containsKey('cleared')
                          ? (data['cleared'] as Timestamp?) ?? Timestamp.now()
                          : null,
                    ),
                  ),
                )
            : status == 'blocked'
                ? () => unblock(uid, c.name)
                : null,
    );
  }

  Future<void> unblock(String uid, String name) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('تفك الحظر عن $name؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('لا')),
          TextButton(
              onPressed: () => Navigator.pop(dialog, true), child: const Text('فك الحظر')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await friendDoc(me, uid).update({'status': 'friend'});
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final me = FirebaseAuth.instance.currentUser!.uid;
  List<MapEntry<String, String>> results = [];
  final bios = <String, String>{};
  String message = 'اكتب اسم صاحبك أو إيميله 🔎';
  Timer? wait;
  int latest = 0;

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void typed(String text) {
    wait?.cancel();
    wait = Timer(const Duration(milliseconds: 400), () => search(text));
  }

  Future<void> search(String text) async {
    final turn = ++latest;
    final key = searchKey(text);
    var found = <MapEntry<String, String>>[];
    var note = 'دوّرنا تحت الكنباية وما لقينا حدا 🛋️';
    try {
      if (key.isEmpty) {
        note = 'اكتب اسم صاحبك أو إيميله 🔎';
      } else if (key.contains('@')) {
        final email = text.trim().toLowerCase();
        if (!email.contains('/')) {
          final d = (await db.collection('emails').doc(email).get()).data();
          if (d != null) found = [MapEntry('${d['uid']}', '${d['name']}')];
        }
      } else {
        final snap = await db
            .collection('users')
            .orderBy('search')
            .startAt([key])
            .endAt(['$key\uf8ff'])
            .limit(20)
            .get();
        found = [for (final d in snap.docs) MapEntry(d.id, '${d.data()['name']}')];
        for (final d in snap.docs) {
          bios[d.id] = '${d.data()['bio'] ?? ''}';
        }
      }
    } on FirebaseException catch (e) {
      note = 'ما زبط: ${e.code}';
    }
    if (!mounted || turn != latest) return;
    setState(() {
      results = found.where((r) => r.key != me).toList();
      message = note;
    });
  }

  Future<void> add(String other, String name) async {
    try {
      final current = (await friendDoc(me, other).get()).data();
      if (current != null) {
        return show(current['status'] == 'friend' ? 'أنتو أصدقاء' : 'في طلب بينكم من قبل');
      }
      final myName = (await db.collection('users').doc(me).get()).data()!['name'];
      final batch = db.batch();
      batch.set(friendDoc(me, other), {'name': name, 'status': 'sent'});
      batch.set(friendDoc(other, me), {'name': myName, 'status': 'incoming'});
      await batch.commit();
      unawaited(server('notify', {'to': other}));
      show('طار الطلب 🕊️');
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  @override
  void dispose() {
    wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          onChanged: typed,
          style: const TextStyle(color: Colors.white),
          cursorColor: Colors.white,
          decoration: const InputDecoration(
              hintText: 'بحث',
              hintStyle: TextStyle(color: Colors.white70),
              border: InputBorder.none),
        ),
      ),
      body: results.isEmpty
          ? Center(child: Text(message, style: const TextStyle(color: grey)))
          : ListView(
              children: [
                for (final r in results)
                  ListTile(
                    leading: Avatar(
                        Contact(r.value.isEmpty ? '؟' : r.value, '', '', 0, blue, false, uid: r.key),
                        radius: 24),
                    title: Text(r.value),
                    subtitle: (bios[r.key] ?? '').isEmpty
                        ? null
                        : Text(bios[r.key]!, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: FilledButton(
                      onPressed: () => add(r.key, r.value),
                      child: const Text('إضافة'),
                    ),
                  ),
              ],
            ),
    );
  }
}

const stickerColors = [Colors.white, Color(0xFFFFE234), Color(0xFFFF2D55), blue, Color(0xFF34C759), ink];

// Draws a sticker on a 384x384 canvas: used for the live preview and the saved picture.
void paintSticker(Canvas canvas, ui.Image image,
    {required bool frame, required String text, required int color, required Offset at, required double size}) {
  final source = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
  final scale = math.min(352 / image.width, 352 / image.height);
  final target = Rect.fromCenter(
      center: const Offset(192, 192), width: image.width * scale, height: image.height * scale);
  if (frame) {
    final white = Paint()..colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcIn);
    for (var i = 0; i < 24; i++) {
      final angle = i * math.pi / 12;
      canvas.drawImageRect(
          image, source, target.shift(Offset(math.cos(angle) * 9, math.sin(angle) * 9)), white);
    }
  }
  canvas.drawImageRect(image, source, target, Paint()..filterQuality = FilterQuality.medium);
  if (text.isEmpty) return;
  final edge = stickerColors[color] == ink ? Colors.white : ink;
  for (final outline in [true, false]) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: outline ? null : stickerColors[color],
          foreground: outline
              ? (Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = size / 6
                ..strokeJoin = StrokeJoin.round
                ..color = edge)
              : null,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    )..layout(maxWidth: 370);
    painter.paint(canvas, Offset(at.dx * 384 - painter.width / 2, at.dy * 384 - painter.height / 2));
  }
}

class StickerPainter extends CustomPainter {
  StickerPainter(this.draw);
  final void Function(Canvas) draw;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 384);
    draw(canvas);
  }

  @override
  bool shouldRepaint(StickerPainter old) => true;
}

Future<ui.Image> decodeImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  return (await codec.getNextFrame()).image;
}

Future<Uint8List> pngOf(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

// Cuts away the empty (transparent) edges and shrinks to at most 360 pixels.
Future<ui.Image> trimImage(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  var left = image.width, top = image.height, right = -1, bottom = -1;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (data!.getUint8((y * image.width + x) * 4 + 3) > 20) {
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
  }
  if (right < left) throw 'ما لقيت إشي بالصورة';
  final width = right - left + 1, height = bottom - top + 1;
  final scale = math.min(1.0, 360 / math.max(width, height));
  final w = math.max(1, (width * scale).round()), h = math.max(1, (height * scale).round());
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
      image,
      Rect.fromLTWH(left.toDouble(), top.toDouble(), width.toDouble(), height.toDouble()),
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..filterQuality = FilterQuality.medium);
  return recorder.endRecording().toImage(w, h);
}

class Draft {
  Draft(this.data, this.send);
  final Map<String, dynamic> data;
  final bool send;
}

class StickerEditor extends StatefulWidget {
  const StickerEditor(this.picture, {super.key, this.saved});
  final Uint8List picture;
  final Map<String, dynamic>? saved;

  @override
  State<StickerEditor> createState() => _StickerEditorState();
}

class _StickerEditorState extends State<StickerEditor> {
  final words = TextEditingController();
  ui.Image? image;
  ui.Image? original;
  bool frame = true;
  bool busy = false;
  int color = 0;
  double size = 52;
  Offset at = const Offset(0.5, 0.84);

  @override
  void initState() {
    super.initState();
    final saved = widget.saved;
    if (saved != null) {
      words.text = '${saved['text'] ?? ''}';
      // A sticker saved without its original already has its frame drawn.
      frame = saved['frame'] == true;
      color = (saved['color'] as num?)?.toInt() ?? 0;
      size = (saved['size'] as num?)?.toDouble() ?? 52;
      at = Offset((saved['x'] as num?)?.toDouble() ?? 0.5, (saved['y'] as num?)?.toDouble() ?? 0.84);
    }
    load();
  }

  @override
  void dispose() {
    words.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> load() async {
    try {
      final loaded = await trimImage(await decodeImage(widget.picture));
      if (mounted) setState(() => image = loaded);
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  Future<void> removeBackground() async {
    final before = image;
    if (before == null) return;
    setState(() => busy = true);
    final segmenter = SubjectSegmenter(
      options: SubjectSegmenterOptions(
        enableForegroundBitmap: true,
        enableForegroundConfidenceMask: false,
        enableMultipleSubjects:
            SubjectResultOptions(enableConfidenceMask: false, enableSubjectBitmap: false),
      ),
    );
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/cut.png');
      await file.writeAsBytes(await pngOf(before));
      final result = await segmenter.processImage(InputImage.fromFilePath(file.path));
      final cut = await trimImage(await decodeImage(result.foregroundBitmap!));
      if (mounted) {
        setState(() {
          original = before;
          image = cut;
          frame = true;
        });
      }
    } catch (_) {
      show('ما قدرت أشيل الخلفية. أول مرة بدها نت ودقيقة، جرّب كمان مرة ⏳');
    }
    try {
      await segmenter.close();
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }

  void draw(Canvas canvas, ui.Image picture) => paintSticker(canvas, picture,
      frame: frame, text: words.text.trim(), color: color, at: at, size: size);

  Future<void> done(bool send) async {
    final picture = image;
    if (picture == null || busy) return;
    setState(() => busy = true);
    try {
      var png = Uint8List(0);
      for (final side in [384, 300, 220]) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..scale(side / 384);
        draw(canvas, picture);
        png = await pngOf(await recorder.endRecording().toImage(side, side));
        if (png.length <= 500000) break;
      }
      final base = await pngOf(picture);
      final keep = png.length + base.length < 900000;
      if (!mounted) return;
      Navigator.pop(
          context,
          Draft({
            'data': Blob(png),
            if (keep) 'base': Blob(base),
            if (keep) 'text': words.text.trim(),
            if (keep) 'frame': frame,
            'color': color,
            'size': size,
            'x': at.dx,
            'y': at.dy,
          }, send));
    } catch (e) {
      show('ما زبط الملصق: $e');
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final picture = image;
    return Scaffold(
      appBar: AppBar(title: const Text('زبّط الملصق ✂️')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: SizedBox(
                width: 300,
                height: 300,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: const Color(0xFFB9C2CC), borderRadius: BorderRadius.circular(20)),
                  child: picture == null
                      ? const Center(child: CircularProgressIndicator())
                      : GestureDetector(
                          onPanUpdate: (d) => setState(() => at = Offset(
                              (at.dx + d.delta.dx / 300).clamp(0.0, 1.0),
                              (at.dy + d.delta.dy / 300).clamp(0.0, 1.0))),
                          child: CustomPaint(
                              painter: StickerPainter((canvas) => draw(canvas, picture))),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: busy ? null : removeBackground,
                  icon: const Icon(Icons.auto_fix_high),
                  label: Text(busy ? 'لحظة...' : 'شيل الخلفية'),
                ),
                if (original != null)
                  TextButton(
                      onPressed: () => setState(() {
                            image = original;
                            original = null;
                          }),
                      child: const Text('رجّع الخلفية')),
                FilterChip(
                  label: const Text('إطار أبيض'),
                  selected: frame,
                  onSelected: (v) => setState(() => frame = v),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: words,
              maxLength: 30,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'اكتب عالملصق (واسحب الكتابة بإصبعك)', filled: true, fillColor: surface),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < stickerColors.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => color = i),
                    child: CircleAvatar(
                      radius: color == i ? 20 : 15,
                      backgroundColor: grey,
                      child: CircleAvatar(
                          radius: color == i ? 17 : 13, backgroundColor: stickerColors[i]),
                    ),
                  ),
              ],
            ),
            Slider(value: size, min: 28, max: 90, onChanged: (v) => setState(() => size = v)),
            FilledButton.icon(
              onPressed: busy || picture == null ? null : () => done(true),
              icon: const Icon(Icons.send_rounded),
              label: const Text('احفظ وابعت'),
            ),
            TextButton(
              onPressed: busy || picture == null ? null : () => done(false),
              child: const Text('احفظ بس'),
            ),
          ],
        ),
      ),
    );
  }
}

class ClipMaker extends StatefulWidget {
  const ClipMaker({super.key});

  @override
  State<ClipMaker> createState() => _ClipMakerState();
}

class _ClipMakerState extends State<ClipMaker> {
  final title = TextEditingController();
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  Uint8List? audio;
  Uint8List? picture;
  String ext = 'm4a';
  bool recording = false;
  Timer? limit;

  @override
  void dispose() {
    limit?.cancel();
    title.dispose();
    recorder.dispose();
    player.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> record() async {
    try {
      if (recording) {
        limit?.cancel();
        final path = await recorder.stop();
        final bytes = path == null ? null : await File(path).readAsBytes();
        if (mounted) {
          setState(() {
            recording = false;
            audio = bytes;
            ext = 'm4a';
          });
        }
        return;
      }
      if (!await recorder.hasPermission()) return show('اسمحلي بالمايك 🎤');
      await player.stop();
      final dir = await getTemporaryDirectory();
      await recorder.start(
        const RecordConfig(
            encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100, numChannels: 1),
        path: '${dir.path}/maker.m4a',
      );
      if (!mounted) return;
      setState(() => recording = true);
      limit = Timer(const Duration(seconds: 30), () {
        if (recording) record();
      });
    } catch (e) {
      show('ما زبط التسجيل: $e');
    }
  }

  Future<void> pickAudio() async {
    try {
      final file = await openFile(acceptedTypeGroups: [
        XTypeGroup(label: 'audio', mimeTypes: ['audio/*', 'video/mpeg', 'video/mp4'])
      ]);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 600000) return show('المقطع طويل كتير، خليه أقل من 600 كيلو ✂️');
      final dot = file.name.lastIndexOf('.');
      var kind = dot < 0 ? 'mp3' : file.name.substring(dot + 1).toLowerCase();
      if (kind == 'mpeg') kind = 'mp3';
      if (title.text.isEmpty && dot > 0) title.text = file.name.substring(0, dot);
      if (mounted) {
        setState(() {
          audio = bytes;
          ext = kind;
        });
      }
    } catch (e) {
      show('ما زبط الملف: $e');
    }
  }

  Future<void> pickPicture() async {
    try {
      final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 200, maxHeight: 200, imageQuality: 70);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 200000) return show('الصورة كبيرة، جرّب غيرها 🐘');
      if (mounted) setState(() => picture = bytes);
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  Future<void> preview() async {
    final bytes = audio;
    if (bytes == null) return;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/maker_preview.$ext');
      await file.writeAsBytes(bytes);
      await player.stop();
      await player.play(DeviceFileSource(file.path));
    } catch (e) {
      show('ما اشتغل الصوت: $e');
    }
  }

  void done(bool send) {
    final bytes = audio;
    if (bytes == null || recording) return show('سجّل أو اختار صوت أول 🎤');
    if (title.text.trim().isEmpty) return show('سمّيه بإشي 😄');
    final image = picture;
    Navigator.pop(
        context,
        Draft({
          'audio': Blob(bytes),
          'ext': ext,
          'title': title.text.trim(),
          if (image != null) 'image': Blob(image),
        }, send));
  }

  @override
  Widget build(BuildContext context) {
    final image = picture;
    return Scaffold(
      appBar: AppBar(title: const Text('اعمل صوت مضحك 🗣️')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: GestureDetector(
                onTap: pickPicture,
                child: CircleAvatar(
                  radius: 55,
                  backgroundColor: surface,
                  backgroundImage: image == null ? null : MemoryImage(image),
                  child: image == null
                      ? const Icon(Icons.add_a_photo, size: 40, color: blue)
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: title,
              maxLength: 30,
              decoration:
                  const InputDecoration(labelText: 'اسم الصوت', filled: true, fillColor: surface),
            ),
            FilledButton.tonalIcon(
              onPressed: record,
              icon: Icon(recording ? Icons.stop_circle : Icons.mic),
              label: Text(recording ? 'وقّف التسجيل (لحد 30 ثانية)' : 'سجّل بصوتك'),
            ),
            FilledButton.tonalIcon(
              onPressed: recording ? null : pickAudio,
              icon: const Icon(Icons.audio_file),
              label: const Text('اختار ملف من التلفون'),
            ),
            if (audio != null && !recording)
              TextButton.icon(
                  onPressed: preview,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('اسمعه')),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => done(true),
              icon: const Icon(Icons.send_rounded),
              label: const Text('احفظ وابعت'),
            ),
            TextButton(onPressed: () => done(false), child: const Text('احفظ بس')),
          ],
        ),
      ),
    );
  }
}

class ChatRoom extends StatefulWidget {
  const ChatRoom({super.key, required this.contact, required this.uid, this.cleared});
  final Contact contact;
  final String uid;
  final Timestamp? cleared;

  static String? open;

  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> with WidgetsBindingObserver {
  static const emojis = ['👍', '❤️', '😂', '😘'];
  final input = TextEditingController();
  final me = FirebaseAuth.instance.currentUser!.uid;
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  late final CollectionReference<Map<String, dynamic>> messages;
  late final about = db.collection('users').doc(widget.uid).snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> stream;
  late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> reading;
  late final StreamSubscription<void> finished;
  late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> reacting;
  Map<String, String?>? theirs;
  Map<String, dynamic>? replying;
  Timer? clock;
  bool recording = false;
  int seconds = 0;
  String? playing;
  late Timestamp? since = widget.cleared;
  bool searching = false;
  final query = TextEditingController();

  @override
  void initState() {
    super.initState();
    ChatRoom.open = widget.uid;
    WidgetsBinding.instance.addObserver(this);
    final ids = [me, widget.uid]..sort();
    messages = db.collection('chats').doc(ids.join('_')).collection('messages');
    stream = messages
        .orderBy('at', descending: true)
        .limit(100)
        .snapshots(includeMetadataChanges: true);
    final mine = friendDoc(me, widget.uid);
    reading = mine.snapshots().listen((d) {
      if (((d.data()?['unread'] as num?) ?? 0) > 0) mine.update({'unread': 0});
    });
    reacting = messages.orderBy('at', descending: true).limit(100).snapshots().listen((snap) {
      final now = <String, String?>{
        for (final d in snap.docs)
          d.id: (d.data()['reactions'] as Map?)?[widget.uid] as String?
      };
      latestDocs = snap.docs;
      markRead();
      final before = theirs;
      theirs = now;
      if (before == null || !mounted) return;
      for (final entry in now.entries) {
        final emoji = entry.value;
        if (emoji != null && before.containsKey(entry.key) && before[entry.key] != emoji) {
          burst(context, emoji);
          Sfx.play(soundFor[emoji] ?? 'like');
          break;
        }
      }
    }, onError: (_) {});
    finished = player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => playing = null);
    });
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> latestDocs = [];
  final marked = <String>{};

  // Only while the chat is really on screen.
  void markRead() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (!mounted || (state != null && state != AppLifecycleState.resumed)) return;
    for (final d in latestDocs) {
      if (d.data()['from'] == widget.uid && d.data()['read'] != true && marked.add(d.id)) {
        d.reference.update({'read': true, 'got': true}).catchError((_) {
          marked.remove(d.id);
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => markRead();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ChatRoom.open = null;
    clock?.cancel();
    reading.cancel();
    finished.cancel();
    reacting.cancel();
    recorder.dispose();
    player.dispose();
    input.dispose();
    query.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void openProfile() {
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => PersonPage(widget.contact, widget.uid)));
  }

  Future<bool> sure(String title, String text, String yes) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(yes, style: const TextStyle(color: Colors.red))),
        ],
      ),
    );
    return answer == true;
  }

  Future<void> clearChat() async {
    if (!await sure('تمسح المحادثة؟ 🧹', 'بتنمسح من عندك بس.', 'امسح')) return;
    try {
      await friendDoc(me, widget.uid).update({
        'cleared': FieldValue.serverTimestamp(),
        'last': FieldValue.delete(),
        'lastFrom': FieldValue.delete(),
        'lastAt': FieldValue.delete(),
        'unread': 0,
      });
      if (mounted) setState(() => since = Timestamp.now());
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  Future<void> block() async {
    final name = widget.contact.name;
    if (!await sure('تحظر $name؟ 🚫', 'ما حدا فيكم بيقدر يبعت للتاني، وما بيشوف حالاتك.', 'احظر')) {
      return;
    }
    if (!mounted) return;
    final navigator = Navigator.of(context);
    try {
      await friendDoc(me, widget.uid).update({'status': 'blocked'});
      navigator.pop();
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  String preview(Map<String, dynamic> m) {
    if (m['audio'] != null) return '🎤 رسالة صوتية';
    if (m['sticker'] != null) return '🤪 ملصق';
    if (m['kind'] == 'video') return '🎬 فيديو';
    if (m['file'] != null) return '📎 ${m['name']}';
    if (m['image'] != null) return '📷 صورة';
    if (m['clip'] != null) return '🗣️ 😜';
    return '${m['text']}';
  }

  static const stickers = [
    '😂|متت ضحك',
    '🙄|يا زلمة!',
    '📞|ولك الووو',
    '🏃|جاي جاي',
    '😴|صحصح!',
    '🙆🏽‍♂️|على راسي',
    '☕|تعال عالقهوة',
    '😤|مطنشني؟',
  ];

  static const faces = ['🤪', '😜', '🤣', '😋', '😝', '🤓', '😏', '🙃', '🤠', '🥴', '😎', '🤡'];

  String face(String clip) =>
      faces[clip.codeUnits.fold<int>(0, (a, b) => a + b) % faces.length];

  String clipName(String clip) =>
      Media.names[clip] ??
      {'laugh': 'ضحكة', 'kiss': 'بوسة', 'heart': 'دقات قلب'}[clip] ??
      Media.title(clip);

  Widget clipIcon(String clip, double size) {
    final name = Media.names[clip];
    for (final picture in Media.inside('clips', Media.pictures)) {
      if (name != null && Media.names[picture] == name) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(size / 4),
          child: Image.asset(picture, width: size, height: size, fit: BoxFit.cover),
        );
      }
    }
    return Text(face(clip), style: TextStyle(fontSize: size * 0.75));
  }

  Future<void> playBytes(String id, List<int> bytes, String ext) async {
    try {
      await player.stop();
      if (playing == id) {
        setState(() => playing = null);
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/play_$id.$ext');
      await file.writeAsBytes(bytes);
      await player.play(DeviceFileSource(file.path));
      if (mounted) setState(() => playing = id);
    } catch (e) {
      show('ما اشتغل الصوت: $e');
    }
  }

  Future<void> playClip(String id, String clip) async {
    if (!clip.startsWith('clips/')) return Sfx.play(clip);
    final data = await rootBundle.load(clip);
    await playBytes(id, data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        clip.substring(clip.lastIndexOf('.') + 1));
  }

  Future<void> sendPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker()
          .pickImage(source: source, maxWidth: 1080, maxHeight: 1080, imageQuality: 60);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 700000) return show('الصورة تقيلة كتير 🐘');
      await deliver('📷 صورة', {'text': '', 'image': Blob(bytes)});
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  Widget stickerFace(String sticker) {
    if (sticker.startsWith('stickers/')) {
      return Image.asset(sticker,
          width: 150, errorBuilder: (_, __, ___) => const Text('🤷 حدّث التطبيق'));
    }
    final parts = sticker.split('|');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(parts.first, style: const TextStyle(fontSize: 70)),
        Text(parts.last,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: blue)),
      ],
    );
  }

  late final myStickers = db.collection('users').doc(me).collection('stickers');

  Future<void> editSticker(Uint8List picture,
      {Map<String, dynamic>? saved, DocumentReference<Map<String, dynamic>>? ref}) async {
    final draft = await Navigator.push<Draft>(
        context, MaterialPageRoute(builder: (_) => StickerEditor(picture, saved: saved)));
    if (draft == null || !mounted) return;
    try {
      unawaited((ref ?? myStickers.doc())
          .set(draft.data)
          .catchError((_) => show('ما انحفظ الملصق، تأكد من الرولز')));
      if (draft.send) {
        await deliver(
            '🤪 ملصق', {'text': '', 'sticker': 'custom', 'image': draft.data['data'] as Blob});
      } else {
        show('انحفظ بملصقاتك 🤩');
      }
    } catch (e) {
      show('ما زبط الملصق: $e');
    }
  }

  Future<void> addSticker() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera, color: blue),
              title: const Text('صوّر هلأ 📸'),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo, color: blue),
              title: const Text('من المعرض 🖼️'),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final picked = await ImagePicker()
          .pickImage(source: source, maxWidth: 720, maxHeight: 720, imageQuality: 90);
      if (picked == null) return;
      await editSticker(await picked.readAsBytes());
    } catch (e) {
      show('ما زبطت الصورة: $e');
    }
  }

  void manage(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (data['audio'] == null)
              ListTile(
                leading: const Icon(Icons.edit, color: blue),
                title: const Text('تعديل'),
                onTap: () {
                  Navigator.pop(sheet);
                  final base = data['base'] as Blob?;
                  editSticker((base ?? data['data'] as Blob).bytes,
                      saved: base == null ? {} : data, ref: d.reference);
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('حذف'),
              onTap: () {
                Navigator.pop(sheet);
                d.reference.delete();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> keep(Map<String, dynamic> m) async {
    try {
      await myStickers.add(m['clip'] != null
          ? {
              'audio': m['audio'],
              'ext': m['ext'],
              'title': m['title'],
              if (m['image'] != null) 'image': m['image'],
            }
          : {'data': m['image']});
      show('انضاف للمفضلة ⭐');
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  void pickSticker() {
    final all = [...Media.inside('stickers', Media.pictures), ...stickers];
    final added = myStickers.limit(100).snapshots();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: added,
          builder: (context, snap) => GridView.count(
            crossAxisCount: 3,
            padding: const EdgeInsets.all(12),
            children: [
              InkWell(
                onTap: () {
                  Navigator.pop(sheet);
                  addSticker();
                },
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_photo_alternate, size: 48, color: blue),
                    Text('اعمل ملصق'),
                  ],
                ),
              ),
              for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                if (d.data()['data'] != null)
                  InkWell(
                    onTap: () {
                      Navigator.pop(sheet);
                      deliver('🤪 ملصق',
                          {'text': '', 'sticker': 'custom', 'image': d.data()['data'] as Blob});
                    },
                    onLongPress: () {
                      Navigator.pop(sheet);
                      manage(d);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Image.memory((d.data()['data'] as Blob).bytes),
                    ),
                  ),
              for (final sticker in all)
                InkWell(
                  onTap: () {
                    Navigator.pop(sheet);
                    deliver('🤪 ملصق', {'text': '', 'sticker': sticker});
                  },
                  child: FittedBox(fit: BoxFit.scaleDown, child: stickerFace(sticker)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> sendOwnClip(Map<String, dynamic> data) => deliver('🗣️ 😜', {
        'text': '',
        'clip': 'custom',
        'audio': data['audio'],
        'ext': data['ext'],
        'title': data['title'],
        if (data['image'] != null) 'image': data['image'],
      });

  Future<void> makeClip() async {
    final draft = await Navigator.push<Draft>(
        context, MaterialPageRoute(builder: (_) => const ClipMaker()));
    if (draft == null || !mounted) return;
    unawaited(myStickers
        .add(draft.data)
        .then<void>((_) {})
        .catchError((_) => show('ما انحفظ الصوت، تأكد من الرولز')));
    if (draft.send) await sendOwnClip(draft.data);
  }

  late final files =
      db.collection('chats').doc(([me, widget.uid]..sort()).join('_')).collection('files');
  double? uploading;
  final loading = <String>{};

  Future<void> sendBig(String kind, String name, Uint8List bytes, Uint8List? thumb) async {
    final id = messages.doc().id;
    try {
      await uploadParts(files.doc(id).collection('parts'), bytes, (p) {
        if (mounted) setState(() => uploading = p);
      });
      await deliver(kind == 'video' ? '🎬 فيديو' : '📎 $name', {
        'text': '',
        'file': id,
        'kind': kind,
        'name': name,
        'size': bytes.length,
        if (thumb != null) 'thumb': Blob(thumb),
      });
    } catch (e) {
      show('ما انبعت: ${e is FirebaseException ? e.code : e}');
    }
  }

  Future<void> sendVideo(ImageSource source) async {
    if (uploading != null) return show('استنى اللي قبله يخلص ⏳');
    try {
      final picked =
          await ImagePicker().pickVideo(source: source);
      if (picked == null || !mounted) return;
      setState(() => uploading = 0);
      final video = await prepareVideo(context, picked.path, 90);
      if (video != null) await sendBig('video', 'video.mp4', video.bytes, video.thumb);
    } catch (e) {
      show('$e');
    }
    if (mounted) setState(() => uploading = null);
  }

  Future<void> sendFile() async {
    if (uploading != null) return show('استنى اللي قبله يخلص ⏳');
    try {
      final picked = await openFile();
      if (picked == null || !mounted) return;
      if (await picked.length() > maxFile) return show('أقصى حجم للملف 10 ميجا 🐘');
      setState(() => uploading = 0);
      await sendBig('file', picked.name.isEmpty ? 'file' : picked.name, await picked.readAsBytes(), null);
    } catch (e) {
      show('ما زبط الملف: $e');
    }
    if (mounted) setState(() => uploading = null);
  }

  Future<void> openBig(Map<String, dynamic> m) async {
    final id = '${m['file']}';
    if (!loading.add(id)) return;
    setState(() {});
    try {
      final name = '${m['name']}'.replaceAll(RegExp(r'[\\/:]'), '_');
      final ending = name.contains('.') ? name.substring(name.lastIndexOf('.')) : '';
      final file = await fetchParts(
          files.doc(id).collection('parts'), '$id$ending', (m['size'] as num).toInt());
      if (!mounted) return;
      if (m['kind'] == 'video') {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => VideoPage(file)));
      } else {
        final opened = await native
            .invokeMethod<bool>('save', {'path': file.path, 'name': name, 'open': true});
        if (opened != true) show('انحفظ بالتنزيلات 📥');
      }
    } catch (e) {
      show('ما نزل: ${e is FirebaseException ? e.code : e}');
    } finally {
      loading.remove(id);
      if (mounted) setState(() {});
    }
  }

  Widget bigBubble(Map<String, dynamic> m, Color color) {
    final busy = loading.contains('${m['file']}');
    final size = '${((m['size'] as num) / 1000000).toStringAsFixed(1)} ميجا';
    final thumb = m['thumb'] as Blob?;
    return InkWell(
      onTap: () => openBig(m),
      child: m['kind'] == 'video'
          ? Stack(
              alignment: Alignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: thumb == null
                      ? Container(width: 220, height: 140, color: Colors.black)
                      : Image.memory(thumb.bytes, width: 220, gaplessPlayback: true),
                ),
                busy
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Icon(Icons.play_circle_fill, size: 56, color: Colors.white),
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                busy
                    ? SizedBox(
                        width: 30, height: 30, child: CircularProgressIndicator(color: color))
                    : Icon(Icons.insert_drive_file, size: 34, color: color),
                const SizedBox(width: 10),
                Flexible(
                  child: Text('${m['name']}\n$size',
                      style: TextStyle(fontSize: 14, color: color)),
                ),
              ],
            ),
    );
  }

  Widget squarePicture(Blob picture, double size) => ClipRRect(
        borderRadius: BorderRadius.circular(size / 4),
        child: Image.memory(picture.bytes,
            width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true),
      );

  void pickClip() {
    final own = Media.inside('clips', Media.audio);
    final all = own.isEmpty ? ['laugh', 'kiss', 'heart'] : own;
    final added = myStickers.limit(100).snapshots();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: added,
          builder: (context, snap) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              ListTile(
                leading: const Icon(Icons.add_circle, size: 40, color: blue),
                title: const Text('اعمل صوت جديد'),
                onTap: () {
                  Navigator.pop(sheet);
                  makeClip();
                },
              ),
              for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                if (d.data()['audio'] != null)
                  ListTile(
                    leading: d.data()['image'] != null
                        ? squarePicture(d.data()['image'] as Blob, 44)
                        : Text(face(d.id), style: const TextStyle(fontSize: 32)),
                    title: Text('${d.data()['title']}'),
                    trailing: IconButton(
                        onPressed: () => playBytes(
                            d.id, (d.data()['audio'] as Blob).bytes, '${d.data()['ext']}'),
                        icon: const Icon(Icons.play_arrow, color: blue)),
                    onLongPress: () {
                      Navigator.pop(sheet);
                      manage(d);
                    },
                    onTap: () {
                      Navigator.pop(sheet);
                      sendOwnClip(d.data());
                    },
                  ),
              for (final clip in all)
                ListTile(
                  leading: clipIcon(clip, 44),
                  title: Text(clipName(clip)),
                  trailing: IconButton(
                      onPressed: () => Sfx.play(clip),
                      icon: const Icon(Icons.play_arrow, color: blue)),
                  onTap: () {
                    Navigator.pop(sheet);
                    deliver('🗣️ 😜', {'text': '', 'clip': clip});
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> deliver(String summary, Map<String, dynamic> content) async {
    final reply = replying;
    if (mounted) setState(() => replying = null);
    Sfx.play('send');
    final now = FieldValue.serverTimestamp();
    final last = {'last': summary, 'lastFrom': me, 'lastAt': now};
    final batch = db.batch();
    batch.set(messages.doc(), {
      ...content,
      'from': me,
      'at': now,
      if (reply != null) 'reply': preview(reply),
      if (reply != null) 'replyFrom': reply['from'],
    });
    batch.update(friendDoc(me, widget.uid), last);
    batch.update(friendDoc(widget.uid, me), {...last, 'unread': FieldValue.increment(1)});
    try {
      await batch.commit();
      unawaited(server('notify', {'to': widget.uid}));
    } on FirebaseException catch (e) {
      show('ما انبعتت: ${e.code}');
    }
  }

  void send() {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    deliver(text, {'text': text});
  }

  Future<void> startRecording() async {
    try {
      if (!await recorder.hasPermission()) return show('اسمحلي بالمايك، كيف بدي أسمعك؟ 🎤');
      final dir = await getTemporaryDirectory();
      await recorder.start(
        const RecordConfig(
            encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1),
        path: '${dir.path}/voice.m4a',
      );
      if (!mounted) return;
      setState(() {
        recording = true;
        seconds = 0;
      });
      clock = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => seconds++);
        if (seconds >= 60) stopRecording(true);
      });
    } catch (e) {
      show('ما زبط التسجيل: $e');
    }
  }

  Future<void> stopRecording(bool keep) async {
    if (!recording) return;
    recording = false;
    clock?.cancel();
    final length = seconds;
    setState(() {});
    try {
      final path = await recorder.stop();
      if (!keep || path == null || length < 1) return;
      final bytes = await File(path).readAsBytes();
      await deliver('🎤 رسالة صوتية', {'text': '', 'audio': Blob(bytes), 'secs': length});
    } catch (e) {
      show('ما زبط التسجيل: $e');
    }
  }

  Future<void> play(String id, Blob audio) async {
    try {
      await player.stop();
      if (playing == id) {
        setState(() => playing = null);
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/play_$id.m4a');
      await file.writeAsBytes(audio.bytes);
      await player.play(DeviceFileSource(file.path));
      if (mounted) setState(() => playing = id);
    } catch (e) {
      show('ما اشتغل الصوت: $e');
    }
  }

  Future<void> react(String id, String emoji, bool remove) async {
    try {
      await messages.doc(id).update({'reactions.$me': remove ? FieldValue.delete() : emoji});
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  Future<void> unsend(String id) async {
    final last = latestDocs.isNotEmpty && latestDocs.first.id == id;
    String? file;
    for (final d in latestDocs) {
      if (d.id == id) file = d.data()['file'] as String?;
    }
    try {
      await messages.doc(id).delete();
    } on FirebaseException catch (_) {
      return show('فات الأوان، شافها 👀');
    }
    if (file != null) {
      try {
        await deleteParts(files.doc(file).collection('parts'));
      } catch (_) {}
    }
    try {
      final note = {'last': '🚫 انحذفت رسالة', 'lastFrom': me};
      if (last) await friendDoc(me, widget.uid).update(note);
      await friendDoc(widget.uid, me).update({
        if (last) ...note,
        if (!last) 'lastFrom': me,
        'unread': FieldValue.increment(-1),
      });
    } catch (_) {}
  }

  void options(String id, Map<String, dynamic> m) {
    final current = (m['reactions'] as Map?)?[me];
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final e in emojis)
                  InkWell(
                    onTap: () {
                      Navigator.pop(sheet);
                      react(id, e, current == e);
                      if (current != e) {
                        burst(context, e);
                        Sfx.play(soundFor[e]!);
                      }
                    },
                    child: CircleAvatar(
                      radius: 28,
                      backgroundColor: current == e ? const Color(0xFFCCE4FF) : surface,
                      child: Text(e, style: const TextStyle(fontSize: 30)),
                    ),
                  ),
              ],
            ),
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('رد'),
              onTap: () {
                Navigator.pop(sheet);
                setState(() => replying = m);
              },
            ),
            if (m['clip'] == 'custom' || m['sticker'] == 'custom')
              ListTile(
                leading: const Icon(Icons.star, color: Colors.amber),
                title: const Text('ضيفه للمفضلة'),
                onTap: () {
                  Navigator.pop(sheet);
                  keep(m);
                },
              ),
            if (m['image'] != null && m['clip'] == null)
              ListTile(
                leading: const Icon(Icons.content_cut),
                title: Text(m['sticker'] != null ? 'عدّل عليه' : 'اعملها ملصق'),
                onTap: () {
                  Navigator.pop(sheet);
                  editSticker((m['image'] as Blob).bytes, saved: {});
                },
              ),
            if (m['from'] == me && m['read'] != true)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('احذفها قبل ما يشوفها 🤫'),
                onTap: () {
                  Navigator.pop(sheet);
                  unsend(id);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget ticks(Map<String, dynamic> m, bool pending) {
    final read = m['read'] == true;
    final got = read || m['got'] == true;
    return Icon(
      pending ? Icons.access_time : (got ? Icons.done_all : Icons.done),
      size: 17,
      color: read ? blue : grey,
    );
  }

  Widget bubble(String id, Map<String, dynamic> m, bool pending) {
    final mine = m['from'] == me;
    final color = mine ? Colors.white : ink;
    final audio = m['audio'] as Blob?;
    final image = m['image'] as Blob?;
    final sticker = m['sticker'] as String?;
    final clip = m['clip'] as String?;
    final counts = <String, int>{};
    for (final e in (m['reactions'] as Map?)?.values ?? const []) {
      counts['$e'] = (counts['$e'] ?? 0) + 1;
    }
    final reactions =
        counts.entries.map((e) => e.value > 1 ? '${e.key} ${e.value}' : e.key).join('  ');
    final secs = (m['secs'] as num?)?.toInt() ?? 0;
    return TweenAnimationBuilder<double>(
      key: ValueKey(id),
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: GestureDetector(
        onLongPress: () {
          HapticFeedback.mediumImpact();
          options(id, m);
        },
        child: Column(
          crossAxisAlignment: mine ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 280),
              margin: EdgeInsets.only(bottom: reactions.isEmpty && !mine ? 8 : 2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                color: sticker != null ? Colors.transparent : (mine ? blue : Colors.white),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (m['reply'] != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsetsDirectional.only(start: 8),
                      decoration: BoxDecoration(
                        border: BorderDirectional(start: BorderSide(color: color, width: 3)),
                      ),
                      child: Text(
                        '${m['replyFrom'] == me ? 'أنت' : widget.contact.name}: ${m['reply']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: color.withAlpha(190)),
                      ),
                    ),
                  if (m['file'] != null)
                    bigBubble(m, color)
                  else if (image != null && sticker == null && clip == null)
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            backgroundColor: Colors.black,
                            appBar: AppBar(
                                backgroundColor: Colors.black, foregroundColor: Colors.white),
                            body: Center(
                                child: InteractiveViewer(child: Image.memory(image.bytes))),
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(image.bytes, width: 240, gaplessPlayback: true),
                      ),
                    )
                  else if (image != null && clip == null)
                    Image.memory(image.bytes, width: 150, gaplessPlayback: true)
                  else if (sticker != null)
                    stickerFace(sticker)
                  else if (clip != null)
                    InkWell(
                      onTap: () => clip == 'custom'
                          ? playBytes(id, audio!.bytes, '${m['ext']}')
                          : playClip(id, clip),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(playing == id ? Icons.stop_circle : Icons.play_circle_fill,
                              size: 36, color: color),
                          const SizedBox(width: 8),
                          if (clip != 'custom')
                            clipIcon(clip, 44)
                          else if (image != null)
                            squarePicture(image, 44)
                          else
                            Text(face(id), style: const TextStyle(fontSize: 32)),
                          const SizedBox(width: 8),
                          Flexible(
                              child: Text(clip == 'custom' ? '${m['title']}' : clipName(clip),
                                  style: TextStyle(fontSize: 16, color: color))),
                        ],
                      ),
                    )
                  else if (audio != null)
                    InkWell(
                      onTap: () => play(id, audio),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(playing == id ? Icons.stop_circle : Icons.play_circle_fill,
                              size: 36, color: color),
                          const SizedBox(width: 10),
                          Icon(Icons.graphic_eq, color: color),
                          const SizedBox(width: 10),
                          Text('0:${secs.toString().padLeft(2, '0')}',
                              style: TextStyle(color: color)),
                        ],
                      ),
                    )
                  else
                    Text('${m['text']}', style: TextStyle(fontSize: 16, color: color)),
                ],
              ),
            ),
            if (reactions.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(bottom: mine ? 2 : 8),
                child: Text(reactions, style: const TextStyle(fontSize: 18)),
              ),
            if (mine)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: ticks(m, pending)),
          ],
        ),
      ),
    ));
  }

  Widget sendButton(IconData icon, VoidCallback onPressed) {
    return Container(
      decoration: const BoxDecoration(gradient: brand, shape: BoxShape.circle),
      child: IconButton(onPressed: onPressed, icon: Icon(icon, color: Colors.white)),
    );
  }

  Widget composer() {
    if (recording) {
      return Row(
        children: [
          IconButton(
              onPressed: () => stopRecording(false),
              icon: const Icon(Icons.delete, color: Colors.redAccent)),
          Expanded(
            child: Text('🔴 طربنا يا فنان... 0:${seconds.toString().padLeft(2, '0')}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: Colors.white)),
          ),
          sendButton(Icons.send_rounded, () => stopRecording(true)),
        ],
      );
    }
    return Row(
      children: [
        tileButton(
            'sticker',
            'ملصقات',
            () => choose(context, [
                  ('sticker', 'ملصقات', pickSticker),
                  ('sounds', 'صوتيات', pickClip),
                ]),
            36,
            Colors.white),
        const SizedBox(width: 4),
        Expanded(
          child: TextField(
            controller: input,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => send(),
            decoration: InputDecoration(
              hintText: 'انطق هالجوهرة 💎',
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        tileButton(
            'clip',
            'إرفاق',
            () => choose(context, [
                  ('camera', 'صورة', () => sendPhoto(ImageSource.gallery)),
                  ('videocam', 'فيديو', () => sendVideo(ImageSource.gallery)),
                  ('clip', 'ملف', sendFile),
                ]),
            36,
            Colors.white),
        tileButton(
            'camera',
            'الكاميرا',
            () => choose(context, [
                  ('camera', 'صوّر صورة', () => sendPhoto(ImageSource.camera)),
                  ('videocam', 'صوّر فيديو', () => sendVideo(ImageSource.camera)),
                ]),
            36,
            Colors.white),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: input,
          builder: (context, value, _) => value.text.trim().isEmpty
              ? tileButton('mic', 'تسجيل', startRecording, 36, Colors.white)
              : tileButton('send', 'إرسال', send, 36, Colors.white),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.contact;
    final reply = replying;
    return Scaffold(
      backgroundColor: paper,
      appBar: searching
          ? AppBar(
              leading: IconButton(
                  onPressed: () => setState(() {
                        searching = false;
                        query.clear();
                      }),
                  icon: const Icon(Icons.close)),
              title: TextField(
                controller: query,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.white),
                cursorColor: Colors.white,
                decoration: const InputDecoration(
                    hintText: 'دوّر بالمحادثة...',
                    hintStyle: TextStyle(color: Colors.white70),
                    border: InputBorder.none),
              ),
            )
          : AppBar(
              titleSpacing: 0,
              title: InkWell(
                onTap: openProfile,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration:
                          const BoxDecoration(color: lightNavy, shape: BoxShape.circle),
                      child: Active(widget.uid,
                          builder: (context, online, _) =>
                              dotted(Avatar(c, radius: 22), online)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: about,
                        builder: (context, snap) {
                          final bio = '${snap.data?.data()?['bio'] ?? ''}';
                          return Active(
                            widget.uid,
                            builder: (context, online, seen) {
                              final note = online
                                  ? 'نشط الآن 🟢'
                                  : (seen != null ? lastSeen(seen) : bio);
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 18)),
                                  if (note.isNotEmpty)
                                    Text(note,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 12, color: Colors.white70)),
                                ],
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                tileButton('phone', 'صوت', () => soon(context, 'المكالمات'), 32, Colors.white),
                tileButton(
                    'videocam', 'فيديو', () => soon(context, 'مكالمات الفيديو'), 32, Colors.white),
                PopupMenuButton<String>(
                  onSelected: (choice) {
                    if (choice == 'profile') openProfile();
                    if (choice == 'search') setState(() => searching = true);
                    if (choice == 'clear') clearChat();
                    if (choice == 'block') block();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'profile', child: Text('عرض الملف الشخصي')),
                    PopupMenuItem(value: 'search', child: Text('بحث')),
                    PopupMenuItem(value: 'clear', child: Text('مسح محتوى الدردشة')),
                    PopupMenuItem(value: 'block', child: Text('حظر')),
                  ],
                ),
              ],
            ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: stream,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Center(child: Text('ما بتقدروا تحكوا مع بعض هلأ 🚫'));
                  }
                  final from = since;
                  final wanted = searching ? searchKey(query.text) : '';
                  final docs = (snap.data?.docs ?? []).where((d) {
                    final at = d.data()['at'] as Timestamp?;
                    if (wanted.isNotEmpty && !searchKey(preview(d.data())).contains(wanted)) {
                      return false;
                    }
                    return from == null || at == null || at.compareTo(from) > 0;
                  });
                  if (snap.hasData && docs.isEmpty && wanted.isNotEmpty) {
                    return const Center(child: Text('ما لقيت إشي 🔍'));
                  }
                  if (snap.hasData && docs.isEmpty) {
                    return const Center(
                        child: Text('ولا كلمة؟ 🦗\nابدأ إنت وقول الو',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18, color: grey)));
                  }
                  return ListView(
                    reverse: true,
                    padding: const EdgeInsets.all(14),
                    children: [
                      for (final d in docs) bubble(d.id, d.data(), d.metadata.hasPendingWrites)
                    ],
                  );
                },
              ),
            ),
            if (uploading != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    Text(uploading == 0 ? 'بجهّز... 🎬' : 'برفع ${(uploading! * 100).round()}%'),
                    LinearProgressIndicator(value: uploading == 0 ? null : uploading),
                  ],
                ),
              ),
            if (reply != null)
              Container(
                color: surface,
                padding: const EdgeInsetsDirectional.only(start: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('رد على: ${preview(reply)}',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    IconButton(
                        onPressed: () => setState(() => replying = null),
                        icon: const Icon(Icons.close)),
                  ],
                ),
              ),
            Container(
                color: navy,
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                child: composer()),
          ],
        ),
      ),
    );
  }
}

class CallsPage extends StatelessWidget {
  const CallsPage({super.key});

  @override
  Widget build(BuildContext context) {
    void call(Contact c, bool video) => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => CallScreen(contact: c, video: video)),
        );
    return Column(
      children: [
        const Header('المكالمات 📞'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final c in contacts)
                Card(
                  color: surface,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: Avatar(c, radius: 26),
                    title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(c.time, style: const TextStyle(color: grey)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                            onPressed: () => call(c, false),
                            icon: const Icon(Icons.call_rounded, color: blue)),
                        IconButton(
                            onPressed: () => call(c, true),
                            icon: const Icon(Icons.videocam_rounded, color: blue)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.contact, required this.video});
  final Contact contact;
  final bool video;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  int seconds = 0;
  bool muted = false;
  bool speaker = false;
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    Sfx.play('ring');
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => seconds++));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Widget round(IconData icon, Color color, VoidCallback onTap) {
    return Material(
      color: color,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Icon(icon, size: 30, color: Colors.white),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final time =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Theme(
      data: ThemeData.dark(),
      child: Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF4A2C9D), bg],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 70),
              Avatar(widget.contact, radius: 70),
              const SizedBox(height: 20),
              Text(widget.contact.name,
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('${widget.video ? 'فيديو' : 'صوت'} (تجريبي)  $time',
                  style: const TextStyle(color: Colors.white70)),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  round(muted ? Icons.mic_off : Icons.mic, muted ? blue : Colors.white24,
                      () => setState(() => muted = !muted)),
                  round(Icons.call_end, Colors.red, () => Navigator.pop(context)),
                  round(Icons.volume_up, speaker ? blue : Colors.white24,
                      () => setState(() => speaker = !speaker)),
                ],
              ),
              const SizedBox(height: 50),
            ],
          ),
        ),
      ),
    ));
  }
}

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  final liked = <int>{};

  Widget action(IconData icon, String label, {Color color = Colors.white, VoidCallback? onTap}) {
    return Column(
      children: [
        IconButton(onPressed: onTap ?? () {}, iconSize: 36, icon: Icon(icon, color: color)),
        Text(label),
        const SizedBox(height: 10),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const looks = [
      ([Color(0xFF3F2B96), Color(0xFFA8C0FF)], '🌆', 'غروب عمّان'),
      ([Color(0xFF11998E), Color(0xFF38EF7D)], '🌿', 'طلعة الجمعة'),
      ([Color(0xFFC31432), Color(0xFF240B36)], '🍔', 'أطيب أكلة'),
      ([Color(0xFFF7971E), Color(0xFFFFD200)], '⚽', 'جول خرافي'),
    ];
    return Theme(
      data: ThemeData.dark(),
      child: Material(
        color: Colors.black,
        child: PageView.builder(
      scrollDirection: Axis.vertical,
      itemCount: looks.length,
      itemBuilder: (_, i) {
        final (colors, emoji, caption) = looks[i];
        final c = contacts[i];
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                Center(child: Text(emoji, style: const TextStyle(fontSize: 130))),
                const PositionedDirectional(
                  start: 18,
                  top: 14,
                  child: Text('ريلز', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                ),
                PositionedDirectional(
                  start: 16,
                  bottom: 20,
                  child: Row(
                    children: [
                      Avatar(c, radius: 22),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                          Text(caption),
                        ],
                      ),
                    ],
                  ),
                ),
                PositionedDirectional(
                  end: 8,
                  bottom: 20,
                  child: Column(
                    children: [
                      action(
                        Icons.favorite,
                        liked.contains(i) ? '121' : '120',
                        color: liked.contains(i) ? Colors.red : Colors.white,
                        onTap: () =>
                            setState(() => liked.contains(i) ? liked.remove(i) : liked.add(i)),
                      ),
                      action(Icons.mode_comment, '14'),
                      action(Icons.send, 'مشاركة'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    )));
  }
}

// Button pictures from the app identity.
const tileData = {
  'reels': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXaolOlkVQ0TmglY6RpZmAYMFFVMClmiqKUbzWYbk6fpahHmtXUmjtFXnUzn+askDneTUfa3d+f2e1idokZMk0ZM010hpY0T2fz2mAkSWZGd5rn25pGX3UoGhJidomeNzkzTGY5grFfSxtGX3b/4DwifuFacYR1hpiwP0GBkKDfPkJMP0JyhJaDf4DEQj03VG4HFy4tSmUaNE8pQ1sjO1RbcIQsl+hMtfASKUXR6fNDW3IDBhdMZHobZ8olieLu+v04pe4ddtX61kkCDSQOIzkiedZDq+0lhNxPa4MUPHIxZY3a8vpac4lZxPf3xzcaQ2tkeIsZMk0nWolqhJdt1fr3yEaPprX2tzdkx/hJSUz+5kwzJSjxiTD2lzT61DsZXsEhaMkyd6uxx9H3pjInGRp4lKcWFBmlusdRU1LI2+QcVpEZMk05YH0nabFHJCf67I0uGydRRy+Km6fNqkfzuUZqVzX522f786n85nH985EzMzGbtMQZMk15ZjKoiDbK1dklqja6AAAAgHRSTlP//w//+e7//P//////EP//////HF2OBqf/7Pj/pf+m/2P//0///3Oi/wL//0b///7+/v7+/gD///7//v/+//////////7////+/////f////0E//7//////////////////////////////y7/////////////////////uf///zmpoxMAAA/0SURBVHjatZuJQxpZ8sebCHhGY45JMkkmc+29++sTbWwEoUEOESIMECTmN6KgoiaeGeOVf32r3tEXDWZ2diuA8KD70996VfUOiBBx2yO8//m7b4vUcjm8c4sNtAW8M8NncA++/On+/UgE704TnC/+9k0k8s1fRquWvam+cZh1EcgeQrct+LIP6QQC7p9/QYzbbMogjQu2vD57+RMgfYHffBN59B1nvHGIGaZloZ8k4k3EG7EF8en9yP17/UCQ9x3TM7zPPAw8/132NBK55wU+IvIctK+U83X29J5FFLi+R4hjLB+c123i19OIWUQK/BvwKC52B4rJ+l0wF1Fg+hDnDXWfeBD/U5M5USDx+aiYGwYT/wiJGmq8d48BH0W+c/IWvHF499Xjze8NVVMtpPzUAkb+nBusbSBDdGO8VFlVdD0tSbps2ffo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',
  'chat': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXcsUw5UWkzTF9IYHZLWmSpm1kqJirmzGlHXnZHXnZhdIcXL0ojM0o0TWVhdYiJdEmUnaYJGDA1TmZ7Yjl3hpeTr8PmlyYOHzgZLkl8gF52hpeYcjmHlaMZL0pALypecopacIRygpV6iprHbi7/9jnr9vsZMk3X6/UIGS85U2wwS2RdcYdDW3L9tzArRFtOZHoiOlIWLEb+xToPIjn6qSv9ykMACybwiCW11egABRnd8Pj2lij61kuqzOGrxtdWbIFleIr95kf72DsZMUzH3OhyhZbh7fVccYRMOSyUprT953JKWFQrKCyHmqmpu8jPuU2RiU/M1dsYMUxyVzNqSS6smU1oak/EytA5U2qKWi762mWrtLv+5Tx2eE98lKYZMUwZMUxYRzJMY3qcwte0pk294fQaMkxqe42VZzOsaC7mfSLvhh7664FCW3NbZleYtMjLiTAZMUwbPWG5dzHUlzLTxFMLGzBYbYLLeC3/8lM5VGtncX6Wk1aHkpu5hzbXumYJQf4uAAAAgHRSTlP/peyp7f///ypdMUP/F6H//6Ri/xD//zAC/6L/Abv/Z8pG0v////7//v7+AP7///7//v/////+///////////+/f//BP/+//3/////////////Lf7/////BP///////5C6/wL////OBf//////Bv///2//////Bgb//zH//////3K5QjsAAAyoSURBVHjatZuJX9PYFscjAuro+Jx5s8+8/eUmadr0pqGhDaG00BZKoZRdQEAUGdRxG7fxqTP/+jvnLlnaFErtnA+UWjHf/M52z02iYsbs7Vt4+ewfN/85Pz8jLYvfF7fRy9eu3jPNe/fiBCX6h59+Ms2vfvh3TVo5sHluM/I0+oZe7URGgV+Z5r9+KEcwAjQTij3f0vDFjb3JXr5mmk8SgV/9bH52M8LpB4JHlcfvaaDyyZNu4M+meZOzAsxMTxHp881AYz/S6UsRkUrA+/lm+XxZ51MkK2aXnpi340BwZ3k+EDdzQU4CotP+J4mK5M0nCZOh76XG6N8kURG8BC+eIegipA6iwnhvZ/pjISk9CA3t9u3bAvj27eVzkvACmBSYfGsEb1nmSOA981pvZUZ/OZFCEv+SxFRoiIZPvkSnKsC72tOLRn/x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',
  'phone': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVhaFhWq9yqmVXUsE41TWbq5JYZMEthzv3v33MUJ04lit5fc4Ynd9lHXnQ2TmWi7fskYptJYHakijznpDfN8f0ZLkpLYXZhdIdfkrGLaDcgHC4YL0o9Qz40S2MpTGlEPkKBkJ96ipuEa0KyspMRP4FdcoVdcYZ6ipt3h5nCv4EaMUwjOlIrQ1oyS2M6U2oXLUkIGTEsmepYbIEypfBDWnFOZHn71zP3yDQZacwBCSf+5DQPIzv6uDEBCRwneNZKt/coieRYbYFkeIobc9UYMEsohNjQtjf71ktbcoaslzk6tPoROG1RVUYZWqtESkWJeTr3yUNyaDqK2fjIqTiTh0iw5/z96W8WRHRMSDtoWjhzhJWW5PwreLBYVTxtaEZsx/aKeUoZMEsWRopneYuXhjv+5FEFG0c6UmolZ7CvmEi6ojoZMEs1NTktZ5LNqkgYMEsrJzBmW0N5cz3axTrQ8/4ZLklEOTQZMEsbYrYZVpchXKgyhbk1ltBFXHNOZHjx22uM59KwAAAAgHRSTlPy////Gf9d///5/x//pqf//yr///8uXab2//+4/2Le/xCi////Z8oDRv/+//7+/v7//wD//v7///////////////7+/wT////8///////////////////////+////////Lv8E////Bv///47///+6//////8F/87//////wIC//EZsU8AAA25SURBVHjarZuHX9vIEscFBAKk91xvr65kVpZzFkJuObB9xsY0h3KEEkIILYRA6r1c8q+/mW1aNeO8zxsSbBmzX/1+OzO7UhzDCcXTp45z6dLf7/3jd4yHIn59+OuXh3Hl7o1PjvPXX2GCoR/8+CP8/en+HzJ+++M3PcRJsPPoFXrDcT59SgP+03H+9RMnxUBKbCwePAgdROPKXVCZCAQ3L90LIL/pkDRBDxIIceQN3VcFhMm7F5aTjOgaY2Pim3gCD3hw1XGeR4FPnaf3GI1P0cNeWWOJ0DHOUnH1uSIakndJk/awN+sSRk6NC5JoBLwk0IM0YV8ckmgIXnL+/R9AUaLB8vPSw3NYPA+6jZdJeq6/OPb8+XMJdO51p/UeGRnigFP541UJvOTc7ZYe5xHGxFf3wDd+51xA4CXnRtqc9aDnfJQWF4BoOJ+cK/+Dk5lMzMXz4yoCPzFDoymSniDcQA7UZ6unAFMNFNi7svDvW0arZZmkmcn0yASJhnOjRyf5zOvRHqjnzwb6O0bLJCPsBHqYRcO5ojuZYmXyb288m8hPQOTPjjsbFiGIxOBkS35jT+Ali0k0/jLCjTdazXFhKloAzLtuHqj5fG0fmCMMybXik+AvPxXr+wvGja5edvXH6tRclCihtU4L5tMKh1DNlVqZC8bdVNz5OWC1jI1Oo+aiQmTmz/Zb4KyVHpnvjCvnVEHXGGmaptU2thq1PNM5MXHWaBEzHZm5ahgP0pa0jAmjJRLD2WgS02qdNlAnQ3asLiK/N9KUmdS34YtaqSKtYNgMIWZrpyaQtY0uIlOApm9DeB58M5NUqVwIgpjtU4HM30wXmQR8kKGM5pu+RgwZalkJAxJizQKSiXxFvgBooZmeafwy+MtGmMhlpichIa2dPBPpGpAAPQJNGyfPGBwcXBoe3OJERerKY8Zu1KBIgNpJJhqxtYCy2bMGBz9/rrvPlpDoC20xPRgxpMVETkzsm+RcIPCYnWPNr/uX6hBARFdpki6z3ekYRtukxIyIPHWZrfsWSQPydil59u9rfSMnA8/y9XrefTb81vPtpDQnO5iTtQYuFuGRyasaI/YrjaYlDTbEaio2HkDz6P1r1y5e91brQMy7c0sDYLGfkJVkkTeX/FkD1wq9n5D2IiM2BAZ52EbggQFlbY9R5PVdW1tYKze9zrO6C0PW2TTSBCDOFW/c+dpsO4QkVkMRGdSUYWjrD+anbd8H3qNHC9Xdk+NnCGSm2hFT2RjW1kENEpLrrJ1a+lwSkxN32GmYpiIaekkDrvj7tbW126+vbZZfeK8gaeoocT9BIgxOqNmebwgmIOf1tCTmARLzBg3URYBoaDGzsPbo9e1Hm7lyX9Prf+bOocTPq3remPycmUhCqXV64PJizzfaOtGCeYQO0CKWlQy00NC+tbXXt29vlsu5i6WRtwNM4tzSMcsbbg3/EoGvUbMll4qzDa3aSbuAba6m+akDLaz44gsU+PpaGYDl8rb3c92dA411kGjbRMNoI+DQtLWfl/0lEEnW2brcT1MUcoHAWygjMFeGvAGJzFQu0UwOhtyo8f7SkETQRWbZNLaIFQdaGUjR4hgKfASGlqenc9PlPW8VBYLEOpOYDsQk2eH95YD1F/Y6pioAF0cSFaKj9xfWbjMeAnPlbNPur7uMeFwEid2AlkVFfzkAjaYgrrgo8VQzNVCIS27fwqPXC5vcUYjyY8ibfMF1C/m5FazFUEDjjjRR60BUu/KQzKPEWlyhhTnqLQPwNuNx4HRuG0x1C/BV7y9GPCU4SSS0Bpmi2m+S4E2LSNyiVgyIU3gdgMLRHCdWd7++6RYg8se2Z9OQwkatcdqylKW8WhhR85CsYqbWogqx3wJwr3zx0QKfQUHMffDeFpDoDpx4oUkk62yXv3jKkKb6jsSJsxZVEg9Q4gaNKcS+/bi8CcCc1IfxkRa/YsDa2whwAwsPmqg7y5qoyB8GcDFxAomYqBpQ7IkkcDMXjj3v5BYQ3UUbgUSbwoabZ8GaqMpYulJDSbM0NIvuinyHIZcwBsyVN8shXDaXbXorOIlfYQPXgNBG2505sVbsWMEP6DyWQq2tNLFE3aGBQh0Yi2yuuut9Ncd4kbIApDmLKrFhtjXiTTA1IJA2O4FE4F4SMDfj2Su4IqKjJNJtJHLiLCByU911JRHbjSt/rizFLP2QTSKCqV4KD4e3FhlRegjvoLPoc0NJnMfDLZoAXE4A5nJVijhMUcaLMWF8JAaJSY8wT5TLxCqApwdRIG4vaDUXRz62i7bUR0ylkQRkOs+W/B3KXhMSMVEtmc9wWIhkqcWW31I2Cpx+zOy0KRGR1L0ZMZ9fl6bSFdS0qE5pVisMBWQ7xL1shDhd5fpIwNNkKjzdQVMbJuUS+bLkynYDCzFM4jwNAU2Wps1KVOJyUdnJLZWZYepM4i+iRD4mYZIBIYuffAsLHCz8YaBlCk81YnYaOpvOC5Bax0EoXXcDiabwVOYpNBs4OqaROcRJ9P7M6sTs9H9CfhKRFexRsMXrPiaGMBH4zNOaRYKscQv8XAy+74Nn7LKpWc1WokCfT5vKGSJ5pvYyXcV+MkuJKhW99rEwXQWUbZegmr1sJSAKS0kIqLBho3EWmacybwExHzpaYX4bwSYTLnyh9isaUCQNNYPsVAASRpq7s3rLpi3cCamsWUXgOgKJoe2F2KXoXogIZYhNW5dCSFit9HTd5YNyYBsvrWQDp+sKaBp6xtlCoiJmp5lE34yCTFOnMeBRDUZtUW45ZSv/K+6NSb+FmilYbBAdmCiR52l49GiwNrR7ExZ2i4p30pX51W+Dd6zPr65QfCMNAZnEZqlSVfWfzU1fL4Y6TRKMUhzsaHX1iKqfU/YiIig/oLw7GuGmyGqxUgVijhdkdnqUeJHaT9Goxoz+SJ4T+3kYiBI9ChKr2axsAWVmKjWTEFyAGIvr1F3WnwuRNAJEicXtUqVUlbxsrvyimDKNfFZCcY4FMYX8HttepcSJzNRyeTlCDGTQKJCSJInagRHpxNhuimBqqVRRrpb7SNHXp5GqKetBIJVO8CMj2vuZqcslKVEQ8VU/dOpshLhAmlI0Ml1JDMhNnamEiSxx7MgAKhUki55frbE5NIWpl0PTCBduXmihUg7F5NFUVLKl+Bov/5KYRpGq19XWJtATMlTNLk0kqaQhok9qzRFN9bYvIzGn1mO4b8OJ8WnjBej7fqgQRfVFoYYZX9xYS7X/RCI2nJwsR0lM4FE285BYVJacyKkgSakqCymOhohFuncZpzFJY0yewNmhDSVNmEjKFcZzmFdjSRDFylHme9RY7TF5XtE+sYseVynTh6q2piVNYgqzIZqlkpaqjMh2qb7q/pzHbiG3+/892N854shIT9WqkxopNcMG2VapKon/8YsRWwmWkWd34Bb58PDg8NbXUmTQ30PmGqQL0d4ONHJk+SPhRIEUbzzqH17CGzr1paWBlaLme7xADNKFWLSvX5ZEdqkIuTq6XCxqucF6nn00PAy3VmDvWZhb+rxlS2JC7dNUIJvGov1n4GoWrxVz030vxOWUjxLEP+Ac7dcFEVT2H8mZllDN1nSgTpRtlWGnq0KkCG+MeB7t1JGGdwPmloZfoa1+sAnQUqgLkJ19kSYQc49Jkc0Ue8eLhb5lELkxJ4mFOrfVD3puT0BJ3CtdDhMR+YLYRYBC9cEt1ot9H8DX9WOOQ+JSvyAm9NLziTOl8cuTJZ2YhTtVj79HxzJwA3ITTuD9rucd7bsS6S7ta0RtGaEG6YH4vjQ+Pi5TR6ks5z5+7Nu8ePFiGXPpMfW8k605Rax3PLm6hNYQg5DeNI6PT4aJUCXTSCuzOx1wPwdudtivBgLiz1p1BCVpvOuFuMuI49VsNNhCIotmGSbyh323cIsT51aZqeEe/s44JL0QoeeMx22NBqbOyJbMHPf4JHw1i74eGkOkRyICY7ZG4jqFVHmlspXdnwsPNmQ8IT0R4eKYERNsVQEXQVVua4HbOhsDkifG1LseiZA654msjFayMyDS3xoo3ALkShRI300ZziE5P3yd2EVkZXQ0W1pGWwdgDm+GNgAMeAifNnlCeiZKWyer6a6OZiso8oeBuVsnsWZDnzjGlPMyZTfZxdZ0X+FqdrQy2dz1zC38l1U73ExfOlMAHDp3t6w2EijyfXdkZXRy8vIoirTtiEBKhgDocImk12Qt0g/j0tgEZmUSAs5mxrYj95QoE+ggsKdZVJtBECl8jTMrCGPIph3NGHDpCQM63U1NEmlvKySMX8W7EHjvAzh4jH+a2jZdrPiUgqH8o4JTUz2YKvbzYpGnGlILTpx8T+1gb6e2GS+n3jgSONWTPrVJ64JE3oddnacCMPLjnknTSFMeFVKfSx33nttp02BNYg84geoDrYqYflMg+F3pK/7rV0Tm5PhM05Y8YYn4RcGTH9kVxLgcElzNa7sFdfECzOb2jCjN9zN/4/J9m2ojsR3xHedN+EPJU47MHBq6GRBc9oTvS/hsXM7EjTjELn/u+0KedqvjmzdCn/axa3jhkHxBUF+/RgvC9/nlkzCFYQ8dxdM+WA45dOdl+sV5IpMBImCfahtg/P7NHWdqKvGj8/Dq0MueFfIBkedrWD98yQ+4IU1e9D8H4Ik8OXzXpY2T+HxSRuURuewn7w7vOM6bN6n/G4Ejp54M6VCaWiIhaCxGDofuvIniHOe/s256JvAT8jIAAAAASUVORK5CYII=',
  'videocam': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWtmVc6TWBJXXLt3mFcWluaXy/Sqlvt342TakPmiyIZL0k5TF9kdocZL0kdLkRLX3Pf7/c4TF83TFxGPkRzZDpQZXiEkp0OHjdecYRSaoShsr3GcSITJT4OHjc+QjpzPTF4h5Z2hZd/jpmAjpq6z+HTvo0HFy2OqLk0RlhEWW56l603TGMYLEY8UmhbboBTc5AmOk9RZXiassJKSUwaMEkADCMSJDmCnLAABxr7/O2xx9NphJpriqTG2uRleIpSbYiku8rU5u/+/dH8ty38xjWWrsD8ykP8+7D72Er9+Y74qSy80d2YsL785lBpSTf993TC091egJ0aMEpqU0MpJixXRTr6qBZyVDn71jAZLkf7xhSNVzFTUVGUZDfPhyz2lxD8txjRljfJpUv7622qaTK1djBld4gOEhznly4YLkhJOjGNeEVQZHf91hT65DQaMEpEWG3GeCwYLUcaMEo6NTa70uAaMEo9UWXOuVP2tkMZLklFWm5kdYZ0g5KXh1PGl0R2llrqAAAAgHRSTlP/E6T/5v//////oaumQ+ZV/2Le//8rELlz5P//J3///0a70on///7//v7//v7+AP7//v///v/+//////7///7+////////////////////////Av///////wb///////////////8E//8u//8C//+SBf+6Lv//zgX//2suMQL//y4eVJAAAA+6SURBVHjapZuJY9pIssaVOPdk7pk93x7v7T4khEAS6LLEIQzYmMP4wsb4iB3bcWLnvibJzGz+9a2qbgmJyyQpGweQ6F9/VdXV3UIRMjF78AAev/3p7p+LalFlVmKmf6pdu/rtz48zmceP4wQh+uIPf4DHv/7Pi1hx2LAPemlm6M/DyCjw90zmn/87iaROFJlMBg80/gZ7CX+vfgvIscDff8/8dncEMtGZrDlOmWpXf808fz4KhODdjTluStiSn2hXM5nnw8AHmQd3o7DxypKfaVefh0Qh4P3GfKhPcuKMTacnvPw1IAohb5IPL2s+DZbEX3qKz+hNfjgdvAiIAkvP39RP1pX+RLuS+SUA/v4go88asYntpVIp/Bu8ih7hr3755RcOfPDg7mfSsK0UoVLM8AnRqQPhATr5qysc+CDzpxm8OMribaVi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',
  'mic': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVLX3OkZlM6TmNHW29jdIU2S2BLX3NecIGVaD02S2B3hpSEkZzXZDvYZEH7o3AaMUlec4NdboJ+jph0gpF6i5i+iHKcsr/f8PkZLkcvRFkHFiwoOk8aMEg1TGI7UmlEWW51l7BrfY5MSE5QZHgBDCOUtsqrxdNWd5Nqi6ZLaIUABxsSJDuEpbuJq8Kivcz7uEX5qEZkeIv3h0XweDt8obvSlkn4l0fOd0T4hj1qg5cZLkeQZ0bSh0WQWD37lz3H2uSbw9jU5u5EPUR0Uzz9xElySjq0a0WtdET8pT4aMEjwekfWok1kS0ddgZ1UUFeuZD4wMz2LWkZwVUh9pcG60d3Ra0MZLkdQZHiDnLBDWG3vazkaL0g7UWVNOzsaMEgiLkKrWD0ZLkcZLkgaL0gaMEf6sj7l9f0aMEgaMEg4TWJWQz5DWGxFWW5egaB5hpW0iFCozOC71eEaMEhOY3dec4NkdYaZc0qtdT7B090kLT00SF00R1wzR1s9UWc+XoBIXXHeI+jLAAAAgHRSTlOa/7TOoWJvKP8WogH///9nZ8otRtL////+/v///v7+/v8A//7////+//7//////////v/////////+BP//////////////////BP///////////////y8C/wX/uQT/K///cIrPkv//Q7sC/y26/wL////MKwIy/////ymTzjX/Q5Yu7RIAAA4ISURBVHjanZqJY9NGFsZF6X3tvStpxrbkSLYux7FjnDghcUhDQkICIeEIBGg5CrSUQu9u223/9X3vzYw0siXb9JH4wpmfvnfNaCTDzdn338PvO399828h2NxUq6Hhc+4j8eKs8fZ3t1z31q08wdDffPCB6/79/X8OpHVSa4LNdAQjdtb4bhSpA7923X+8nwMBaladZfbVH657u0zhD29KzESH1iYTxpHP3du3C4FvCu+Fry9jihmaSCPHo0iNisM0eD1Ataq9JpG3U2IK/AEc+eeEieGraAIAz1XxPn2qPVdEQ6bLD+NBm4Z5PfufezcDfu2+M8IrxQgFhVaZiWgI3lRWdZqoUVxljH/37l2l8JYx1YnlIBoZHir4sszwC28o4C337dLyquZin1eTjTURlNlb6FQDeN+ViavWSjT9SXvP/YKARkG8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',
  'send': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXmy55UXWfYrGnOtpJMWGWXoKgpMDsZNVI5R1YfMUhZcYUjNEmPmqMdMEdRXWpFU2QnVXf98tU7TV9BPkMlWoJmdYOgbTCkeUQYJThmc4N4go5Wq9i1gzyvnH0LHzg3TWF6h5MKHjg/oM9DPkFAP0dkc4N3g5B60PadlYmlr7mF1/vAiD3qw30ZLkfp9foxRVomOU9FV2s4TGEaMUkGGDBcanxVZXY8UWUPIzpKSUtrWUpMqNbe8PgAAxnb6/MADCR4Y05pdoRYU1BVsN1YteKEZ0vK1Nrj7fF4hZI0fKxzVTj05803g7Tt2LNHmshURToZRWiQZTXQuJMtZ49juOOstLgaLkaTd1a5xs3Fy85ibXqYpK+wu8RtxO6FWzLVx65GPTplSzWOmqRrcXZodYSodTa0h020mHPLpW5EibP447gwOkmmiWWqmoXn28iThHGBjZq0pI0aLkdGWm7R2+I8UWY+mspMlbyHeWg4TWLIlk8aLkcjLUMycpg6jcFjtN7gB0RNAAAAgHRSTlP/Hf//oPvx4SKY+BgJW1rd//+6/v+h//8RLwL///+TYKJn/ye/Z0b/f7r////+//7+/v7+/gD+/v7+///////+/v7+///////+/////////v///////gT////+///////+///+Bf///////wT//v/+//4uAv8H///8Av+5/////ziG5cUAAA25SURBVHjarZuHY9pIFsblXlI32Wy2316vKjACRBVgUwwGDAT37sSOu504iTdl91+/92Y00qhh7Lvngm1AP77vlRkRRYq54uVL+Prur8+mCxjTq/F4fDU+He8TEfgMjEejD4fexmJv37oJkvjL/fvw9ctY9aLqRMEVe/AZHzwejQ7BYd+GAb+Pxf72ix9CQXurq/1URkJj9KGbKIlufvdMZKyu9oPE+0A8yCHRVxsIyXvGSf8PjAspiJRs3stnyJoOlxXpa11gJDDg5sm72Ds3EOwsTE+v3iVJ1qEdgsVxxyQnShZv6H8y0HP0aJR+4k/4PRoViBIrz6EA1M04jx56bE9Yf3GICPz+5cs7KBP12KQApI1+9+6dBXw5NDqIrESAf5aEcIwQT379lQGHYg8HFZYAWoSlpk+o7LvKf+Lxh9ivTOHQALRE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',
  'sticker': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWZYi1fdYjfq0yhO0XYmTNHYXf20lxiMycaMEsZMEw2UGerjTcqIh0bMEqjSE40T2daUy5JYnfy5bfi3c9zhpetnZPQNT0ZL0oyS2QzTGRTWWSumURsNEFJYne+0d/Qt6BfdIiHLzrZU1hsgZOAfIJsgZJtgZK9wLzafDUaMUz3+vv9xzY6VGwIGS0ySmP91UQXLUghO1X8uCsDBhZDW3IkPFQrQ1v7pyZLZHn90jwPIzjX5vA0Fxf7VFvwSFJFGxcBCyPl6+/3y0NUbIERExr3miQZMEtoeYktKCzR1tpbc4fO2+X8pxYmDA2Gi5Svtbo1NS2OlJrEys/7mhcpGyNMJi1NRiprVyx4hI775ZHWOkb7WmH76K7y6M6yusKSm6QZMEuaoqu5xM7SRlHOpzju17FKOC7Vt0Pa8v5RVFu0lTikqK374XFvLDfkPUn8txz72Gs6VGxxZzRlZ20ZMUsxSmNuc3uOeTRNIxpGSE72uEr514f789NqRjSXhDnwxYpppprOAAAAgHRSTlP/EP///xD//5Jdo///0/8u/6z//wn//wpky+3//1v//6T//6L/RtL///7///7//v/+AP///v/+//7//////////////v//BP7///7//////////////////v////////8u/////////////////////wb//7kC//////////////N2O/wAAA7TSURBVHjapZuJX9rKFsdjtWrt3t7u997e5W2IkcBAhAAauBHDowpSwR3XatXaRVut3fzX3zmzJDMhYG/f+aAg4nz5nW0mw6jFFfvwAb5uPhx6NPqDZsLNNOFr9NHQw5sf2IiyafIPP/0EX3/+a2FhYSpg/1Xsr7/gplg6Le4Ve3z7cjx++XInIOD++WcHhExIB8ftZrd/AWQosKcn3vObAIEGBfG3LKkaqJREesCeePw3huqOSfLvyWRw4HYb4TYUj78LAlFeN1Iy5K0Hh5cZqg2984iax+vmuk7Dw/gM0QHk201B1HxeGCfd3Vd/wwRRY+nZxkt2ceDIjwAFEYE/9fR0ZY2MMBeO/JA0z969e8eBPT23Q70YHpwf9uyQAPbEf2nLjdC/YL/A3pWiBv1r9EKM9IqH6FQNeJfbczEMNjJqpiKWbzqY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',
  'share': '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',
  'camera': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXtnyDoqFAZL0g7UGQgGSBHXXKeV0n68ZBkdonfXjDCqZ4cLkZWLycZL0hFWm1KU2GriWW3lDfmVUYYLkh1hZU9QDw8UGNzVSqfPkOkXhqYrbfzOTQ9T11HXXJhc4ZyjJ6Mmafc7/Q7TV5XeJb+zSf+43hZbIN4h5i1z+B5PkZ/jp2nOT2HfoCKmKOywb4yS2U6VG0IGC4XLUZDW3FYbIBMY3oaMUoxRVpwl7QABBkmOlG61OEBCyT5/PRMaYS20d4RIznD2eSyydT8yDrT5+9HTFT5uDJUdI9OU1dkjKtneIj90zz2pyp0hJL8yULP1tT91UODqMOTt83Fy8qyt7cqKTD0miWrqqjLua0ZMEpdhqeOpbN9pcG1pJmrmI82NjZnV0xMNyunvMh8obx0VDD79a775nD9+9SNZTKwdi/OmDBuc3mQlZfMwrnxmEdsSS2MiozLiCmJm6dURCtmaW2HWjOqaif941EZLkjYpTUYMElzYk/k6+2YdTGzhC/Z17i42AvlAAAAgHRSTlP//6YO/xH//xH//97/XaXn////MQn/qP////b/8VWi/wz/Yu3//3O4//9G//+J//7+//7+AP7+/v////////7////////+//7+//7///7//////////////wT////////+///////////+///////////+//////8E/yz//////6q0GcEAAA9+SURBVHjatZuJQ9paFsajtS611fa1r8tb5817b/YZSIDEhAAhLIJstqxKUaSoIPrc6tZW51+fc+69CQkkgG9mTllCwPvLd865597cpJzfZvPz+PzTDz+Hw4EAPEabzwcPN1te+v7hQ78fn1bjrB/+8Ad4/vObs8OcaWtWW6UWXg2PPRZqy0tDSCsQcH/7swOIYYi5KXWVuvQ9IB2BL174X/w5Z8OER0N8kxmotIg0gRC8H0zWKFJgMpKXvXlh46Xf/2AQOO+f/8FOCzvrcm7ciy0T85lbFnv5wCRyJo/5cYQPHTgTm0mkwBfAM2I2kQe99zaDyDGeM83Rf5MK84D1PxhEBL6Yn59Q2YQgbN/r8Xn6Bjs8Dx48YMD5+R/GBsw7EkekmI2TreXlhGfZY7WXBnDe/ye7svtIo4c/bFIikUpIkm3fH9Gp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',
  'clip': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWWl5kdMEg3TGFLXW8dMEcaL0g1S2NLYHVRYHJdcIKrYxrdyrM1R1tfcoSVdlGu0ejlmSYySWK2iVT+2Frl39cZMElRZnh0hZLCeyhUNh5yRhlab4B5ipZvgZB5ipaHWSnCjFLIrJDs9/vT5/MYLUYHGC4mOU87U2k0S2NEWnAbMUnF3Opdb4AtQ1pQZXkRJDm51ugABRmWt9B1la4ACyOrx9loiqary+OKq8WKpblleYz9/NHh7PTc8fpbdIpvhJemu81JSEZWbIKbwduFmq39+bLR1toaLkh9obwbMEhURTlbhKHQhirwpjTqmSn5yFJ1UjP+85UjMkjGycz72nD96okaLkhEWnBmd4lagZ18pMKXZDDRehg0Nzo6UWlXUUqnai250N3xuUYnKS+QWCnWhhX+4HEaMEirtLvFZxD2tjsbMEggLkMkNEg1TGROZHdccIJrSC5sWUZ3h5WxZRm3ejDRpXImNEhHPjhFWnFFW3FzYEzXlDHSlE7Xs4zIuamcOAvLAAAAgHRSTlP/XClgo86plOcx/v/Oqv//8WL///8rKqL////KLUbSnv/////+//7+/v7+/wD+/v///////////////v////7+//79/////wT/Av///////v//Bv///i4FAv//////BP//////////jP///7r/MAICC/7/Av///7r/K7r/+P///5HSu20AABFCSURBVHjanZuHY9tGssbhFjt22iXX3t29hkYSIIhOgDSbSEqyZTVb7rLjbscll+Y4PfnX3zezCxBgE/UmlsWI0f7wTdtZEFHqJfv6a3y9f+rsP4eNxhBfR1qtUVtg586e+ulWvX7rVpmgFP/lu+/q9X/97b/60tpl67E1jmPnzv61Xv/qq0VA4P7zb1MgQVkuttZYKLNW+/kUVM4F3r5df//DIqV3FGMJpoT8qejXHHi7Xv8QUkgOrThcJOrI9SsV/lP80dmCSCXnff0hPLfEd0sdBwZb/qJsP9/KiUrGe3+4HLeQtIAxZSfrnxeBzGsMj0OqFHQdh6iI9Hz/mKoqxzdJJOB3t78+Rl4cQatW8xd4Jf4I+/zzzyXw9u0PV8JV5rGqbPIbv6gUflD8+XsZ8Hb91NFOXJCD1el181fThjf+VP+3UPjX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',
  'bell': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVLX3Kqnl85TmRVaHpldobl12fV04IKGDBWaXtlcG10g5K3mkuAjZkSIDMAACAJEx8oO1EaMEccMEg6UGU3TGE/VGphb4J5h5N0g5B3hZS2mEq4lkn7rx/AsWfImkL/718aLUb+xzYvRFoLGC42S2IcMUn9uC0mOlFEWG391kpjdoc8UWf+0jz7mSj8pypSZXgBCCgUJDn+5VD3y0f85nP97IsZLkZRV0opJi798ZRmdoZPRzWQh0+zdytuWDTQmDX4iCkkGCQ2NTaRZzAAARxIOS5zRyyyiTb++WtpaU22pFDRtk4ZLkasmk1HSUV2dFGEWC3HiDPPqThdboDCfSgaLkeIfEj022xWUztecIGSdTjIq0saLUY5TGJFWm7st0H+9FZbYlJzg5ClaicZLUbSyHAaLkZWant3hZPSsDo9UmdEWW2DSSmbllerp2vGumkaLkcaMEdFWW5jdIWOimWli0XZw1r/4T04TWNCLipEWG1GW25hXkx8aTmzkDy3s21zhZANAAAAgHRSTlNf9KqupPD/AyrkohcCQb//AonUNX/J+y1G0mee/yr/if7//v7+/v///v4A/v////7///7///8D/////f/+//7///////////////7/Lv3+//////7/uf/+//v//48EAv////3/zf9vAgL/Byv/////QwiSM/////8w/7rQ///+/+9FqdcAAAzqSURBVHjarZuHY9pIFsaVbLlt13tX8UiWLIgKBrzYcAY3wLgkcTnbsZPb9GzK7qbctsu/fu+9mZFGQgK8uy8OxnLQT9+rM4JoXsYePIC/H2jvfHhtNpuHrxL79kvtybnnnZ9nCZr6wycPPe+PH/35P9w+FfZvtGs3rs16DfP8Kq4R9EkeqQIB96ePEg63Gzemnn6yfQOE80Ig4L56V2i6UcKZv6QtEPKJd/64UOG7HPaTkBbgCx7oceGq5z0uAL5bqOyScuYlJGNXHyfEBPjVp5/+4caPkbYgVBXZ3MJvvVsq8KH3VaErJ2pRfVcG4oZP/iuIBPxknDd/rUwGt/kiGfwR/uCDpEmoICLw4UNvqqwxxFxeS54wZrdu3Upc+s50L2bcRAIIohyaZldToDYJVxiVhFDCMYsO/g6dqnkPvA8m+1Lx2tysRkDTNBWyiYnzmIDvlGd/oba53I95GJn4ljzDV131fuVpDzxtKi3ruoU503EcM880VVzWxIv08Ofez7Rz75vp6tSTm3pooYVOCkEOfyyicRi8KvgFAL0nBXWtFkEudA7RAkKit+Y4zCzG4UHHIdjamrWz/HeI4Ze5csvkyULea8iDl1pBwIllukT0HEeXsN0r945q//S0828LfVhSyMgLdp49f/6sj0jUWM4zGUhDmNO/8vy9Wi2K3Pc+1p5kePPjKZmRGAZWsAsvdSN3hH51JuDMEHwRNL97+fYewcDi6GNNS+NWXAM5gUFjKTIM2zDcVxjHCTz4x+bLZwC7TTDkudFftC/nxxpxeYlBPMJ7wIvjC9t21ydL1IPuvS0hjWguPP+r9vuFmXHgUctq1WxuVaMHQN2cAGxsuXBtAnY7igeD6Io2fxkg+LC/5cMZfN8wjH1Km0lAN0YDZZE7HPVaq+1olAJLG5ZsiObCHAC/c693Opubm52O3VmbBowwbPAwOGl3oZICBE7XJToW1CQWRbjebTabq6vNZmv9l9hvJioEbzza/L7VpLrVrXb0P21hWidOGqWDKRPihUrjHQ4Tshh4HBknLZIGL3QcJoClA8ZUp5pDHRRf21zf2WnstLpNBcmJzhjwEUkLdebgP7IaxUBT/FF685zOcd3vlgfP71GWDyEwXydIhwt1nBSLwOtNoDl0FMw6jja1IpxpKs2fOmhIuJ2X92pbW7ej6M0b338Tucb1lRbv4w6d0HE410kVNrFw5O8KgZlGL55QBw2cK+9vbfEy9qks0Kor66SSIYtL4eeHiRS0oushAJ0E2MgAzbmSCUM868P3QJsrGoePTKDatlHtrQYykoJaAgytY1cBlo0YznPeLm1FUa2GjdsXIn3D9e2qbXTWAxlIGS0JfATFIGmQYy0BLEtsAhKv8T7iFtFqvsAJjdWqXd2gXEwDmSoUQN1ag8oIugSk8zYm8vqLW25UW1pCoKvyfNeoAtFu83ls5oCuAEKO7ywPBofL8abGzzsaLpfwcGDfWbrtRoucV/NTooFfIBGQRNQVnACGdNCydo9qGAqDA51lSIWGUzxEYcILfWCLNddVJVKipkSW8GhtIRWGVqPm4oCxCTjn3IFTDArDiBO3+X7CW8rxkCgkXlDmJO7EDgMh4wqt8LnLR5pNCp0hnKPBCroT5dbLlLfojgvkEiv2P5qUOGiMknaneewTUAep9kUKdPowHgeMUKJXyGcQ7LUdXMHUlhaJ5xcAXZJYMXqWlaRI2H/rxqenRicEMvqWC6zaewg8FQIx1LuNlIgOXbOebfnIw5zhCQM4pSzApzyKVXIqDYUgfLYV0cV08AiUQ8z9bndWtTmzgRHkicVGUXyH4VNqU5Axa41UoOCNafSFxBMuEV71dMvgHiQgKD6hn21oEZrJlsGjdyiC+qFrRLtpqmFHewoCo0US6Pp5nJBoc4lVkqiHMHhljghgYPU6YD0IM7j0teu+Jj+yRuy7Q5PJ5sQwgkdQMWqLGefJyqjQqiqE0+8mIdsM0Mk6XnmzSYNFw5qIlrnAkWu4fSY7FNXgLqyZRE9DmJ+hJUTuU7vTDGhN0BOaqQOFDmM0Tcl0jTxKRe/swGouFeiQRwe3AUi8yM+zxnxqtxAYBuu2gf607RVcyTDGHFj0o0EOa1iEMZUfoJUIEnCtdRRJoF9iKbBiY2WgxHaVXNqj7kMmTsmYZsaYo7T1gPKIGwmQchRWoT6EsIYRLKMlhVGx97lPoTvtrfTaNCd1Js2hR62BIeQLkpg3uHReWsHybQGsuaX60qzhearz9Qhf7uhMz/CYtgvAPgExe1SPgmusEQFrtQKBJE0CedZUMIjACGWKhDpYCiSXJoOCAdq9kwlh0Lwiga4xxktoShDbPEtogx0STk99SljtKWBkzlCHU3Om+zriwNoYUOWlQGw2IfeioGWBkKUjCdSXKWcSIJZ9y31DwMU8UHASogRuQhhCwRrnkUtHsioA6KtAnBSNyBcKKR/Jj77gKAKTrOFpqgAzPgWermcU+m5aFQ5VRQSnJyAHSG1ZGAErlKbUa3S9hMjYbkOJ4SEA72SAwa4EHqknH8chsJLWRSmwG8caTxWHstRwd7PAQ5hqBHSNKQbACjJ5XaQRzPD0buxqfdePsGGbTiM2oAUkhU91f1mgnQWy9DsBd9wYOo0Pw4Lm79D3T9PejdX7FOf2JYCyEAucSnqPAWjCDBzwBQxOpzRrEDgi4FHtKP6RQGFt90KDlu3HJkrU++hTBRiEAw48OprGM2wB7PH+WcL83j3BeQi6+Jp5aPhDk6XA5lAA3ZmBK7zVlNghAhsA5Lr0Q0PJU9x7vPYphtN5CXCzOQEYvnK/10CX78cOkxIHQiLMaLwLgcAZeBLIK78UOIrbmqMvwz6vzzdV/dg/FNMZFz79WVBZYHHlS+Bp3NIcthMb7oARkTUaXCsj4GE0O1Cm6caENO1e2F1wqT4weNrwocwdKqrCnoWFS6YE2JsENAgIy1HDHem6Q+OD/gIXkrQ79O0ZcOJen8waqzCIdKTlPgo1DNcIbkg2dLnqIJnoUbgQe4q0MWC1UhhE8FcztNqwfUMgRbGfnczUumkBLWTQt+QCbEFKeBJYqbYLgGG4PBwOT4ewudF4dp4uO9m1B0SweerbOTPkV4FVyks/bA5ol2AYmxyIUcP+ymS0QWAYHMfFZy6xSrlPQ5g6/IJPONBJlh4ywriyXHYvw0t9uhekEumb1b0Ql260BJBUJjxaWAbrF8YPA+K6JiPRakne9VDXFJ6eEXjo2z8IyNMmE8Vmx+fp17IkkOOERBIIbqjaP0aiss6wupuY3tfbsDjWBI1+w+cyrdSDV5dzaEYi7ZrUirfCVrt93MW1v5ZGTi53yKFt6I5yJ60Y7Wur4ldy18l3u9UUKPbecgyjxmSroY0t6PCmB3Q1o2qLc03vatIqGaeGjI/+jKQcEH+LJWiNjL8hKXanGbwtQeQMsEJbX0vUNS9xsYwaB9JW6xVkVTydJogwoW2FlhSjJcSVK2RJyePbS/SmyjQc/h3DYRg3yKkiDUtdqvMKJJ4xm8TYsPM02eFCJOb7eM6lIV9YUKKUCoyF8btNRTgM4/4qbklZfhjngFjxsa9mZr7YFKtMNKrGUG3RGSCTHh1radUSq0wxWMDRezJKNQogy4QwaLv+DMDKVLMRyBM1p1A9gDVx8shWKr64i023SqctbptMTZrg642N9t5er9f7bCW1mzdv7u/v39y/KU353cpn3Hpoe2Ttja/5fZqxLL07VhbqG3bJu3aWtTpm8m5MUGxW0TbjrnY2Xog/nY1v98+0+/n1Y/gT4nhnU89/X9vOHBJDmN9sHEev720k9vnG52B7wrHiAyGhJV4a6pkmmjTxba1+V88czt+ryqxz9uyxDrZqiZ4ppjhL7wUVLPZ/U9e8s/IdshgpTM7loFn5V9aoR1usdMubt1/Dp0229RkNfbZXzfL201qbibjtaXXvYPq/Y8KnlrVfzQyhbmFxl9qBVwfgC32SSxUollyzoyyW6DaQlS73plyyrr8AoDeTRIW4n3Q28c5oCS17mAmBHgK3J0jMLBF47rc7HIdve8gMne2StwkID/ezZSERMvcoUemp+PBAF8pwXXwuis3iUFH0gKJP7n1RP5jk+NzGUn5gwbIm6Cu6hIN63ZPA+oxZxmTnE4+6o95rLgIqh79IgBPDmDsNnp+6Hq5XREeYxaWMYQCTT18CkRXkmNJAWLblKfdA9dmSRvDkR3azGtmkK80x9dna2rb3RfYzwnUvnzmF3Vd2VqXFzqLvoC70KR9KhgNnMwQx41Y5HKYhz7yEp3zsGnJo+4AVNImsM/X0QdflPpZNisPBtlevF36wHI6+OJiYaUzuhbKiJ2k8eKHIy//nALyQ7bO7pSUhhKVpwuSfEuLds21PlZcH8l/Wt+9zKCuKnnLyxK0lsPvb9TzO8/4Ph+nTaJg4kZgAAAAASUVORK5CYII=',
  'profile': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWpUWFhXFEmjdMkZpnycYbXplBgL0Y1SV9MX3FQYXTX8fsZLUXz2WUnHC0ZOF2Pczz3l6RakrQrTmxKJTtw1vyy3uzTUWntmzQPHzM1SmBbUjhOq9KpmVFNX3KQPFSriDs1SWBgb4F1g5AefcYziblmdodgboALGC4oOlJsfIpzgpD/0T0ZLEQJFy0kOFAvRVsTJDpFWGw3TGJdbn79x0YbleoBBhk8UWcppvNSZHcCDCMdMkohnO37uUT900uPttFyl7NVeJQ2tfnK5vT7qjmGq8ZVhaotJi/7uTyx1+mNyusZLUVliqdmeIj3WXD9xTuS1PRLaoUXjeN2tdf2ZHp6p8Z7oryIpbqqxtfD3epNxvhuhZjySmVMfaX+51UcaKnPpk4ZLUU4My2y4/nYtU+FmqtORDGYw9qszeMaWI1GWW7IVWwZLERbgZ1It/JuyPakussZLEUYR3M4TGIre7BY1/7rRV0SFB2Nd0Wqh0itk0kaLUZFPTFsWDV1ZjhpdoVqNeBAAAAAgHRSTlP/+P//////F6Iq/13/+f////nx//////8frf///13+/2MSDP//uP+6nkaJ//7+/v7+/v4A///+/v/+//7///////////////////8D//7////+////////////////////LP//////////Av+5/////47/Bv/////////O////BONoL3oAAA//SURBVHjatZuJX9PYFoBTNhEVl1HHWdTZ3rwtW9OS0MQ2iVhCS1kqFMqm7IsjisgM4Pqvv3POvUlv0rQ485t3BLomX856z703Srl2uXx/MFNIlywKf7hAMoP3L7/I5V68iJ9cEl/89BP8/ufmVFL8wp8SvCQmmcHLSaQI/JzL/fsfMZD/a9ezwu+Fig7eB2Qq8PPn3I+A+7Xe7dq/iJFEXhaVjIA/5nKDXdTJ/gUSioUymMtdSgJ/zP042In0p86ftTglEsMyvnkbESMNL/9FGJwx0iQpBgo9WJdyb0Xg5yTvSxXqQOIsUUIiAX8SeRcQuikUktpxLaJE8fn5ixVLxxgt43WWt2/fhsDLg51hpBE6Kt1wltGdAqLRjwGRcyk06f2uusVNFgae1UUfjRhaJAyq/YBGlViAdreewUMxGz3vTBNBApLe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',
  'search': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWfVjWZpa7RoDnboF02TmdZLCpIXnR2sN2YZ0ilyOAyKTGMmqZHXnSyjkY0TGRXXWe6kz3WbEr+65s2T2cyS2I3XYMWL0oZMUwXLEZneYvQXDldUjtzhZV2h5YbPGBleIlqkq1HXndabIF5iJfBzNMZMkwlOlI6U2syS2MHGTAuRFq15fceOVhDWnGo2vIUK0YNIjqLye6Y0/JOZHlkiq7J6PTy+vwBCyNxlbaUt82qyNdbg6pyuOf9mkNQa4VXc4xFSU8BBxz86o1PVFVmeIr9o0n953CIqsX4dTlVfKLzaDb72FZ9wu12o8mMpLRuhJX98o76hjr9lj1WSTrX8frqt00ZMUyziDXyx0z82GxtVTe20t38h0eJZzPRpkVxnMPF3OYZMk07Y4eSczj8x3IZMk1pSDf8eEOmvMv5u27j7O8kLEM6UmpGO0N8obwZMUwtJzVlWUeQd0SFnK4aMk0oFyJNOTaBvOjZtE7L1dr94lp5Yzp4iJiveFL+8Xd0ZEOgU5J8AAAAgHRSTlP/////G/8P/////wSm/673////XeD/G0OqG///LaX/uP9GQX///v7+/v7+/wD+//7+///+//////////////7+//////3//////////////f///////y3/////////////kP///87///////8E//+6/////23/////////Bf///43ZObEAAA5/SURBVHjatZuJQ9rYFsajTvd22pmu82bmzbwlN7kRSIDEBFSWolCLoC3uW61aa/dau6//+jvn3JuQYEBrfUdFDJBfvrPdm5uoJPbb3Ov7D9Qftgf3X8/F7FzZRzsGmCm+TfPBfWBeu9YNeDKR+Nf5ZHfT4LuH6fJBj9jPlxOJn2KB5z4n/vhzimys04rSCmjZbJYeDmvnTyZOntwP/JxI/DnVndGVkMTvZG87T96LAj8nPv8VkA6CHATYTzwZEBWf9xuxgNPVXT13CeGLBrsj3D8lnoaBxJPKCt8J0w5nPpGA5xJ/SHkxEcp2xRyeFiIi8Ny5c1PAO7Qo7Wj29OnTAPjnWERez1rUjgr82QeeS/wHeAfTtIPLHoo+/Efwik7PL6NTFUiYP3ryRPrF0/R9PLKg4YhX5EZdxzAqid8SfxVkgnTrZr3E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',
  'gear': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVTYF80TmZGXXMdLkZEXHKpn1qdsL3//YQkHB4ZL0kZL0ovSWEvSGBLYHZccINjdol2h5mqbiWcgjjqliLq3F5ILR5gdoh8i5/GfifHumbf8PkZMUsIGC0yS2N1lrI6U2srRFsYLkitx9UjOlQdN1P9xjeXtclDWnERIzj6uTBNZHn91kmGpLoABxqOrMP4pysACySjvM2CnLJrjKlWa4JleYxbcohwhZf94lnU5u7zmyfs9/q50dz3y0T90jwpKCnG2eT95WS71OE2NSt9oLsYLkr+93FPSC9tWS8ZMUvTpzVIOyh0ZDUUFhw5UmtYVTiSdTQYMEoZMUyKai6xiDMaMUypl0rHqEjZuEsYLkmyzeDh7fM0TWXH1dwaMk3OhivLmDXDzNIYLko4KBxSNh1rRh1neo12hpaHWyWxeCvquUQZMEsiHCJlTSfs2nAxS2M0TGU7VGw8VG1LY3lPZHtidol8oMCDfEuLhEyCkJ6HlqS6lDy2p1WntL3SxWvjrEAWtl9nAAAAgHRSTlPuVxvmjf////9ztpPOVBW5m///////fyz////+//7//v7+//8A///+///+/////////////v3+/v////////////////8F////Lf////8G//+6zv//kv///y///wP/a////4r///8LAv///0P///8ouzW5Aro1////AgH///////OjV9MAAA8GSURBVHjapZuHf5vWFsdJ0r3XmyDEkABJgAENLMuyFMvbTmzHzm5Gk6ZpRsdr+7pex7/ec+6AC1zZ8cv5JLGkiPvld9a9wLXSqNr23atX1Je2K1fvbksGVyq0/xdmUlNN8pK+v/LgZqOxPhd4udE4951bdwXjb+onWI3+y014ifbtuUbjUynwl18b//ggpdbnNsit3e712vBP+6z2w/nG999XgY8bjQ9KqB6xk0dD+W2X/Gy78+yVRuN8Gfi48cX7BRITVBh8/pBlq5MokFjg3+8uY7xE4BeN/wqoeVLkI2chZj+lAf8PJyoZj7uwVw7TXBVnMk4kwF8JbyAJWUFI/aWMERH46y9fVDOkFLD6SwPrly9fZsBfHr9f1vZS3qvVeGHy9zX8+x0HPm78vQRrn4FVYwActJ4VPv+Y9QL64xx2AAV47/Xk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',
  'gift': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEVhWFihYGHmZorarEvhVmOdYCtRquX78JZjTjEqEx3VcClhkp0ZLkZWN0uOIjmknVSfNUZZIyjVJjseL0k5TGHxmKPckSbi02CvhTVJXG+w5M8aLkYtW2YzaY0vp65Uc5ttxJJnd4avaYQ2SWFIW2+FkJvI8M82od1sl23IHkI1SV98iJVQzdOapZa8xFRHWW43y8NodoV3hZIeNlBteopafcKgwZvsvMUwRVkZLEUlOU/9yDcMGC38pSlFV2seNlEcMUk4TGHvN1EHCiUUJDk8UWXUJkX5mCb6uC9TZXYGBxv7Z2/6iR33iiP0R1MtFyj91jr710sxJihPFy7oLEn6ykdrGzQZLUX6V2j4d478423WNUopCib4V1nyeipQNirSmDS1KEL8dXd0JDflaiv95E5ndoWwJTwUExxLKCuSJDn32WeQVyn7hoptRijNIzzWozjzeRnQR1L7l5fjWCQZLUX5lByyGzWrdzD+4zqOWG60mEY4MS6RKkS4lTz9eqQTrB7VAAAAgHRSTlP+//////////////6i////////4Q7/////FP9f9v///v8W/6uqAv////9bDP///0//uZstf/////7+/v////4A/v7////+/////v/////////+//////8D///////////////////9//////////////////8u///////+/////0NBBRgAABDqSURBVHjapZuJQ9rKFsYnAi2ouNali21ve9vbd9e3PwhBlgRIgxBJBEVQVOpVXLDVV7Va67/+zpmZhCQstX3nelFDmF++M+ecORNTkui2fzwenU5+o0W7DkyPPv64mkisrroHJ85f8M2Po9NRj+Fo0e+y6dGPXqQT+DCR+OPHxZ6WcVgKjL44LcK/2UZ/hiMvf04kHvQEvvol8cvfR7j92TFC3g6yxa/ajw8TDx92A39JJP7uAv3557PvGr8XknrPDfwh8cPfOOZP0k0ZAMpkXA7nZs+CLdINBB6gnn2b0zJfs1SH/9CaSGLxvmmGPKJSOHSq21h8sVMecCIFvko8/C5lbLye4erEZuj/nIjAV69+uPOcWdp6ZAaF8ZToxX/w4IEN/FuH1d+LiFp0snBonnCRDo0f7fxqAV9awFeJf94h5B1e5Jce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',
  'heart': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWdYk5cUlQcL0Y8TV5JWWlteIWHjpnxoTxiLEEiM0X3mUr7n6AeMUc6SltRYG+1kUQ6SluKYjK5kjolNEdNXG15hI4RECBqXDxueIT/bYH/414cJDI/QDM9SFdvfId6g4+PcTyBipSAiZL9v8P/wjz/1mEaLUQ1R1kmNkr9Z2/7V2UKFipFVmj1R1v+cnckOVHmLFA7TWDwN1YdMUhWZXT4TWI+UGIVJDhHSVD6yskCDSP9eIMzNTr91Vj95HQbLUT86YfYK073yU/72mcrGC0hLkNUUlNqd4T60s7+hYzwuEkpKzb4Ul5XSDL98ZlhbXz7w7qtKUZwVzNRJDn3q0UaLURJGjBEOzSTKEOwhToADB53g446S1xnVEjRNlPTp0VxN0uLN0uFZzWZdTquNk3JmkP6q6n7urJjcX6kejYaLUVrIzuzV2f4ZlYaLERqHjdkTDHRRFnHWWn6eFAZLEX7h0j7l5kcMEbHlTjUoz1SN0VHV2qGJD2TSVrKZXI8UF6j7d8PAAAAgHRSTlP+8l4gpxoG//+n//8rsRr/W/H/zU8J//+5//8p/9R/gGe2////nv7+/v////7//wD//v/+/v/+//7////+/v8D///+/////v3///79/////v///v//L////////QT///////////////3/jP///7n//////8///wH///8G/////1fNb/oAAAvOSURBVHjatZsJf9LMFodDrVqtu77r3beSBCEUBFJIoIRQLctbpAul1250u63VVmurrdtXv2fOZJLJwlb1/BACJHnyP9sEZyoofrs1cuOhKIpJamKSbeEb9wb3ldce3hi59V5R3hfcJxf4N+9hh1sH7yYGsGRykL3eHSwqSqHQDfhRUR6NPh7O0unH6cledvueorwIBF67plz7xz//a9tT2/5H7Mnck0Es4JpG7ygfP/qBPynK39wcZM11BT1+MrAbRtF7buBV5eqvnKK5uaCLf/L4kjb6UbniBgLv6dM5YgN5qV9c0/iUhuiSGKfh+QojCm7eJWEMQCEE40seRkTgNeUq8aKHN1SmWop4Uth5DoNdockqYH7+9NQFG8p7abcccu4wYMI+e/HihQ38dW6Y5Esz1KQtKRy2VYW72W0GvKb8dW5AbRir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',
  'sounds': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEXt5mGonlSebE1jYDreVlAhkukYMU3Uo2HynJf1rC/l2jgkFy1HX3VeZ1ufJzk3UGddGjUPGzNrPEEZMlE4RzUYMU1meot1hZWPWTghYZZ1jDWioJ2aMUSFlKHMJTc5Umt+lKObojjYOkNKX3Z0iFT65OVleIpStfHsSTvn6JBHXnUBCSc3UGkhRGtedIZ0h5Z2yeuefIQNEislOFMefsEygrllTzFfdYh8jZyfdDWAk6GewC651EKk5PrSq0oYMU0JGDAwSmQ6U2soQ1wRIzlZb4MWLEciPFZDW3L6Zk8BCylNZHr5d0owKTP4h0f3l0j6x0r3Wkj5t0j5p0dXbIH71kxbcYUzNDSTtTCsyS9keIrMJjkYMU1NNjj85VNtZklyhZW0WElFKzPNaE7yljlURkJuWURsRjtwRUTxpjdMRTwABhtpOzuIqy7NqE/1eTu0ZkrRd0oYMU1VVEWHVzq51DNTOkTRhkjxaDnzhjrG2Ti5iEnQl0jwVT34xzyQVUnnBXxvAAAAgHRSTlP//v////+m/v/+/vwQ8f8T/wr/2/9dEw7+/////wj/pfb//6H//6L///9PoWfkc7j//38p//9Byka/if///7n+/v7+/v8A/v7+//7+///////////+/v7////9/wT//v/+///////////+//////////8u/////////////////6V91IoAAA0kSURBVHjarduJW9vGEgBw2SYmQEggQAhJm/u1Te+++9Y6Wq+wYslXHUOxoZzhvsIRyMG//mZmV7IkS7bF9/YLDsFCP83s7CHV1fKBdu8efv341d/e+Nqv8Ifa625tNtRGH39/61Y+j1/+pvn/8eWX8PXPJ9B+f/J7oP1GLXAVvS4Ar2D0eQfpB6fz+b//FAUp7ddf4wOdjWyvZmcffwtkJDg9nZ/+Kcy88bIZ5cy+jhDgJdge38nfudMJQnhf+RgvbdExRYYT2x7n83fC4HT+XtCLz18iqx1kEATPF1ufccn89dSoeaIEvyTPsyKL4nXiuFTLvcrl2qImvWmP67MC+5PoFbmcYSpRo+E3/VtsHiNKvQ8q0F7lBGeMjY/fUeD0va/e9DO6XnW3cm5EYc/gzIL23fi4BO/lf+yjFnsHllP9lQt7jFl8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',
  'reaction': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEWZo6ra0m+woFZqaV3hmytUKiLL1dmtzN8IFi3UaSfcuFMYLklhcoVKX3UZL0o1TmRtRyict8kfDxPYNTaSLzGkjTkzS2JJX3R2hpYHEieRfEUwSF93kqeaUSjYPUD7pCkDDCMZLkgZL0kzSmFMX3VdcYP5oCnz1zhCO0FwSStyg5PYQUD+sCtvgpGrP0OBfoP+wjH+wTAYLUf9xzIKGC06U2n92Uc0TGLu9/r9uC0tRForQlokOlL91DkDBRhDWm/+41JPZXj7lyc0GhkBCSQbMkz76G0SIzfX6/X8qCf6y0Xd8PguKCf+9nFSRy/RNzdrVzD5iSopGyIVFBv++IX3ailKOClneIn5di44NCmt1+/4mBuTdjORZy42Ihzm6+yjy+X8ox0XLEd4ZTXMqEhYbYGvmEerhjSShk+oZy/Rhy1ccYTTuEmdyeWxdy3PqDhTVVGyljjXxVGIVydJSkpsJydnaHF0hJGyNTX+5Dn464NYKCZvZ0X/8VYzS2JbUjPwJMc4AAAAgHRSTlP////5/f///gz//yEREKEf/v/1////pKoIrf9k9v//C2lWzsxbpKvt/xSi/1RG//8pnv7+/v7//v7+/gD//v7+//7+///+//7+/v/////////////////+///+/////////wT///7////////////9//////////7///////8D/yhdHrIAAA+DSURBVHjarZuJQ9P4EsfTgxsRXY/1WPd8b999NCH0Sght0tCQ1thitdKCSKXI9nELgrD8629mfrmbVtEd6ZE0zSffmfnNb5JGLhew33+Hx81H936eH2xZ+HMfg+3ne49u5vqN8y98+y08/vb4FO2Fz34je/vbW7TFa1ji/o1c7saNQUDA/fNvpyHQW/i7DmRhwXleILv/CyAjgdPTuek/OSDCDJFj7w9eFz5poNIn0gVO53J/evsJMZ/a9dxc5Mq5e7nczTAQ5Q1QNFDFnPMyh3t1bSGwRHbvpkvkXN41NM1d31wiZ6fL9OeivoTmJ3JRvIU/TNicM3iR+LsD/HZ6emi8vlBTuGD8jlWFgNPT9wdI+yJOFAztngOczv0SIe6LojU/1B6hUzng3ejXdk1J88No2fl8Pg/P2XkMIwd1576fd13/UULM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',
  'market': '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',
  'status': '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',
  'plus': 'iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAABgFBMVEUmN1MdLEX+twAsQF4AAAAMEygBCiggLkj+wQDAjQpIOx4XJDwuQmGGZRMcKUMcK0QAVVVVVVUAAH8sPVm9iwo/Pz8qPVvHlAgbK0IcK0QdKkQAPz8Af38qPVssQV8tQmAfHz8fP18rPVszM2Y7MiBrVBgAAD8AAP8bKUMdMUkqJyMgLUcpO1kqPVkxP2IsQF0uQF8uQGEuQWAuQ2EtQmHvrAMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC9GYZ+AAAAgHRSTlP+/v/+AP/////////9/zPLAwMCMf8Eyv9KjLAEAkjNtQgIjQX//wQBbjT/b2+jND+ON1Jui/8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACP1X8AAAALASURBVHja7dttb7IwFAbggxwBJxYRBEEHOnXv79vz///aU0AGaL+A9GRmvROXmJBenpZqNWeAjbj8MX/9ShP97CTp1+v8MGQtUH+y4o+P70S3ec718jGS74/DsEKQv5bPtAeroaafzSIrcIbopX1qpZl6+eDHoIub9/65gnzfVEWW4By9xNZBBgi6nXg4b4JzvJZTXlnkdSlC5YE8ECoRivV7kzSdtWl9K9YR8n3i6bw+mRXyGnUv35AZ6G4CG6THDjZuAbp4Q+Bx8SabVOB/PB1IwifV5eDqLrBpQDu4WyFkOwKIku0NWGFABwa4ArIVPKwiEN2iPzcqbAPKCoMteEAaD551Sk9/hhda8AUC2ikl5n5/tKEoMkFjODSakQ4a+0k9j4Z0MLTquZIP+oN6CMCRpcBLBscKVKACFXjZb21jQfh5QgCKruwAHh9eDgcYASi40NA6gOIIQFE6gYYw/hFoCGeiC2jsQ390Ev9f40wjuMQPJ0Y3cGINrNMMmhFcYIXdwW7xiUFrpEAFKvDPgfTvNF3fSx+vRAkbg+9Fl+wkfh7uevw8pP/EJwaFJzkhaEo8CA+pT94KVOCFgqYCLwY0/yyoyQVPf2SXDIa1r6kDqz1otkgOTmrfsv1wl4GtxmgLDk9+SJEKCk8w7UCtRUAba+cGNLPF1eId12YADRzQCMO5mBaM4YkWfIIHjTQPsHUoPWcLGBHOKUS824RRVsgQZkg4pw7OYIkLk8ozF7gE3onpEIkmL5Cv4ZRuFRnHeCPdFCMaL+JU3io4XZPcN856euhNnNFMKssbd/N2T5JlzBbwp6GV7w3ZHt8R9ZZd6WLp/TQlL5FJvHMcVnpV2/UU19J2R7Qu1u+ksZzFMriYCRvL8yJx0TsZL7Aq7/ifA7LXwaIe19KJGNbLOwaL13LL7uMeUCe+Z7fYLA8R/wNoIGEi9f4T5wAAAABJRU5ErkJggg==',
};
