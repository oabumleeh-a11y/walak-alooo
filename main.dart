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
        appBarTheme: const AppBarTheme(backgroundColor: bg, surfaceTintColor: bg),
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
            (Icons.lock, 'الخصوصية'),
            (Icons.security, 'الأمان'),
            (Icons.language, 'اللغة'),
          ])
            ListTile(
              leading: Icon(icon, color: blue),
              title: Text(label),
              onTap: () => soon(context, label),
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
    return Padding(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 12, 12, 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('icon.png', width: 44, height: 44),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink)),
          ),
          if (action != null) action!,
        ],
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

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;
  final seen = <String, int>{};
  final photos = <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
  bool first = true;
  late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> alerts;

  @override
  void initState() {
    super.initState();
    final me = FirebaseAuth.instance.currentUser!.uid;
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const pages = [ChatsPage(), StatusPage(), MarketPage(), ReelsPage(), ProfilePage()];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        backgroundColor: bg,
        indicatorColor: const Color(0xFFFFEBB0),
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: [
          NavigationDestination(icon: tile('chat', 30), label: 'الدردشة'),
          NavigationDestination(icon: tile('status', 30), label: 'الحالات'),
          NavigationDestination(icon: tile('market', 30), label: 'السوق'),
          NavigationDestination(icon: tile('reels', 30), label: 'ريلز'),
          NavigationDestination(icon: tile('gear', 30), label: 'الإعدادات'),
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

  Widget circle(String uid, String label, bool ring, String note, VoidCallback onTap,
      {Widget? trailing}) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: ring ? orange : surface, width: 3),
        ),
        child: Avatar(Contact(label.isEmpty ? '؟' : label, '', '', 0, blue, false, uid: uid),
            radius: 24),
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
          mine,
          mine ? ago(sorted(me)) : 'كبّس وحط حالة',
          () => mine ? view(me, 'حالتي', sorted(me)) : compose(),
          trailing: tileButton('plus', 'حالة جديدة', compose),
        ),
        const Divider(height: 1),
        for (final uid in others)
          circle(
            uid,
            '${sorted(uid).last.data()['name']}',
            true,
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

Widget tileButton(String name, String label, VoidCallback onTap, [double size = 36]) => Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(size / 4),
        child: Padding(padding: const EdgeInsets.all(3), child: tile(name, size)),
      ),
    );

// A row of choices at the bottom of the screen.
void choose(BuildContext context, List<(String, String, VoidCallback)> items) {
  showModalBottomSheet<void>(
    context: context,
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
                  children: [tile(icon, 64), const SizedBox(height: 8), Text(label)],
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
              IconButton.filledTonal(
                onPressed: openSearch,
                style: IconButton.styleFrom(backgroundColor: surface),
                icon: const Icon(Icons.person_add, color: ink),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const ProfilePage())),
                child: Avatar(
                    Contact(FirebaseAuth.instance.currentUser!.email!.toUpperCase(), '', '', 0,
                        blue, false,
                        uid: me),
                    radius: 20),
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
        leading: Avatar(c, radius: 28),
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
          decoration: const InputDecoration(hintText: 'بحث', border: InputBorder.none),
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
                color: sticker != null ? Colors.transparent : (mine ? blue : surface),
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
              icon: const Icon(Icons.delete, color: Colors.red)),
          Expanded(
            child: Text('🔴 طربنا يا فنان... 0:${seconds.toString().padLeft(2, '0')}',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
          ),
          sendButton(Icons.send_rounded, () => stopRecording(true)),
        ],
      );
    }
    return Row(
      children: [
        tileButton(
            'sticker',
            'ملصقات وصوتيات',
            () => choose(context, [
                  ('sticker', 'ملصقات', pickSticker),
                  ('mic', 'صوتيات', pickClip),
                ])),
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
              fillColor: surface,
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
            34),
        tileButton(
            'camera',
            'الكاميرا',
            () => choose(context, [
                  ('camera', 'صوّر صورة', () => sendPhoto(ImageSource.camera)),
                  ('videocam', 'صوّر فيديو', () => sendVideo(ImageSource.camera)),
                ]),
            34),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: input,
          builder: (context, value, _) => value.text.trim().isEmpty
              ? tileButton('mic', 'تسجيل', startRecording, 40)
              : tileButton('send', 'إرسال', send, 40),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.contact;
    final reply = replying;
    return Scaffold(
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
                decoration: const InputDecoration(
                    hintText: 'دوّر بالمحادثة...', border: InputBorder.none),
              ),
            )
          : AppBar(
              titleSpacing: 0,
              title: InkWell(
                onTap: openProfile,
                child: Row(
                  children: [
                    Avatar(c, radius: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: about,
                        builder: (context, snap) {
                          final bio = '${snap.data?.data()?['bio'] ?? ''}';
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 18)),
                              if (bio.isNotEmpty)
                                Text(bio,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, color: grey)),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                tileButton('phone', 'مكالمة صوتية', () => soon(context, 'المكالمات'), 30),
                tileButton('videocam', 'مكالمة فيديو', () => soon(context, 'مكالمات الفيديو'), 30),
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
            Padding(padding: const EdgeInsets.all(10), child: composer()),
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
  'chat': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEWlWzejX0soIyQdL03hZznVoEzmnyvPV0NPoNlfWldsUi/s2pOnjDjx8u/633k0l93fPilnaGuql2MtZJVfKCQkKj0ZGGNTW2rlqoL/0TYXIDMXJDkdR3JRWmmfpa88RlerrqsnMUZtdINRi7drxPeJkJwmL0K5sYUdY2k8gbZRPUF0doN1fIl9hZOSNy/Iz9g1QFN/AH9zfIh5g5CUPkC7ybu/ws2Bzv/7Yi39wRr5XCoTGjMAAAAUJUXjRzD6xSr7mGb6vhgWITzdRzUoGy3ykyv9o3TwjCZ0NTX95Y1NJy2WQzr2d0b5hlH5lFcuJS15VU7SZUXra0M7RFb72m30yUhJUmf4uSaEWVDvlx2NPDZETWJESVj51FdLNDFQRzAo5UGCAAAAYHRSTlP///n0///////u////Df///wj///8FCFb//16r/5FdsweVxv//lVT/H///KK9Y/01fAli4/xNY//////4A/v/////+//////////////////////////7///////7////ypLyPAAANN0lEQVR42q2aCXviOBKG5QsCOSah0/cx09Nz7Jx77zooxsFxEtoQHNMhpOmE/P9/sV+VJB8cuXorTwBjo9dfqVSSJYn9kj3F/+a7t43GxdWnR9tFo/H9j3/dRFE7m6WyRfFxB5Tnbx0nklJG2qQTsMkgCu40/RP82nEufn8HzHfLQE+BcQJcJb/W1D19agD1bAEE/HNoCYCJ018bZ19hjVmKgiDQ+f6vXHAZtEMcCT1xw/IODo4fawfKPOtXRn15x0UXoJ39zW+pJtJLjy4eDocHJeOjyjeVs/oUXTU8xR8dHr+wroCSzj83tSahON9RpcuGdzwPebQBNSNVjU2lSXD9/NshOdaLY3VbsAHs1NjgdJC/npa/nzOXjS5gVQdnIEXfK03KdfCbnHns4dOB77cLK3++r/lkA8BeWET6kSUJiuu3xHlxjBg4GPiLv/H12xJbfcb33dPhMUjSYZLAy29wXMqcU8L4cIJfhanycm57CaO9jDk4uATpahMtV+z/fROc2CPOgM5xLAz9kvMWC72nOPx61AOpsbmzL57uP4fjLM1xD3RbGMx57zZrr2S329uHsZTOu/0dsQ9BMkXp8BukmiZXVXQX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',
  'reels': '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',
  'phone': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEXpl1zZXUagYErVnzJaNShZVlTx3JBjTSWeTzkWHSmokF7urowWHzjePi0NDmT6+voSHTEUIDQiMEhqbG6JOznnZz1UXGv/0Do6RFVSW2ksN0mOkZWrm4MrNEdqbZF5go06RFY7RFdbOUDuzm4AAP89QTs6QVN1fIloc4JtkZGVnqyvuMr/+cn9wBn7vRj8xi0TGyv8YyzwliwWJ0YWIjgAAAD82nD5uiX4XCn3yUb+54krJS3jRi+PZzYpNEjujCUWGBkpJhn70lKpdTqzqXVqVypTRyd6dVg8RlWNdjLumh0pGyrbRDP1pyXmu0S1lTrKqESmiTbZs0Z4ZStOKC5IOSc2NCvyox45MhqcgjUhLEb2dkn2l23+4Xm3mEPyp0vNVNGGAAAAYHRSTlP///////b////g//8J/woKWabbBf//XP/NoZ4W/2EPTRxR//8B/49KjQdXHf/////+///+/gD///////////7////////////+///////////////////////+//////9o5F56AAAOv0lEQVR42q1ah0LjSBKVE7YZhjSBSZsv30ndWA2yEAbZO/KOMc5hTDL//xf3qluhJQt29+Z6gDHG7ueqehW7jRNt7eD732/fVyqVL7+/KnJ9qeT94R//2gu3i5eRPHx1crL39sOtEBz/hLDpO1lC/Qj/IJet/z15Ice7L768/2FPbrkJtAOYQ7wVQN+6BH3Y23dv9zShNIneHtIH4txbQvjf/ugqyi/8KBbDZyqVJcBI/Hc/QEkbQN+RNHz52+etrbNvXKfGdkUAyr54G6vPCM3z/QFweHcbIA+n37weHs6M3wSHit7vhTKFEr2qk4236dP8n9bD2VaVhKrsKZlCierc5ssXhLIFgTqby3Vd+s5dbGO5nQ5BbZOlKkomBXQAnO7W2ekWYPBGx7G+dTEGrLPP5ADvT3YV0E6Mg0UoWKZpWpYp30I/8Zt8Qj5j0lI/1cvUb1b8pPzPIrkipFcEtHuyCw9dkspOO8BgpCTG1KbRMjceyMdmRg75TAwIKKm9i48n3xPQP+twMInDIHIHugUlmMlyVRLJpASLto7+mF2MnRb5oXi39+rE2CEH4ttnIc7p2RatB5a8OwctrbMsghWrljmDxwW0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',
  'videocam': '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',
  'mic': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEXhqkoZM1UqJiRLU19OdZnqnyusjTYzZ5RPNio1k9ReTyYpTnJToNWm0ejaX0VliqusklDy2IX+0jiLZTD53HePtM/aUTb4+frO6/ngPStub3JYX2+hX0ogJj4bHmcbJTkZXF+hoqaRl6IWIjg4hLxxwvEnMUdWX25tdYSSp7CNOjzWtoQpM0ZVVap+g5CzucM1QFA3RFVjPEFxfId7gY9///+aP0GCiZKzvMWqxqrGqqr9wBj7vhcOGS/7xy4TJkfxligAAAATITv72W74uiVxpMr+54r2ykX8Yi6PeDRpncRSSCgqJyv7XCvumRo7Rlj81FRIVGl3clm2fDprVywoSGx4ZS7jRS9KlcuFfFxrlbgRFRuBWjdSha/MpzgpJho7PbtcAAAAYHRSTlP//Pr2/v////////3//////////////wz//wek/wUMWw0QTqv//5piV////1sDWyxfsP+NgAL/j1gJCf///v/+/wD+/////////////////v/+//////////////////9OribzAAAOf0lEQVR42q2aC0PayBbHJyEJKaigiLZqa5/bbbt3975fyUwgBiOSWmyBsrDA9/8W939m8jbQe7f3tErUJL85jzkzc2ZYPyfP8HX683mtVvv0HYLH//LyNH5dKiy7PAPlx3NN8yHed4nvadr5j2D9oQr0FJimxsHw+feJaqbWBOrpAxDwL2se9wmi16R8/p0Cw0ecE6r2Ur44D4LZ3moSU2t/OLz+Tjk8bNd8oHztrXx1Bvpb//QclgWGXV8fX323HAP2OeKw0PlprBNT+pzWYFje+LCVcnx8/L+yDhukVO1U6cSkfyTHb19fq5vGYUnGJOFDEULIbyWhBwj1K0i8pnQi0PP+ue/50btrBREicAvixIILd4eoW9Q/B7Tx1XUbbvfPAZCgs/451IkOJScMii9/KPKvBbxbfZsQ4+v2En3yr2Q8hk71QoNCH8A5HguXbgih005Q3JaEKT8q7hPhcRsRof3SfwHQGTmItw+vDo/HUEeMpQHFVor0gptjVKof/z1gM05uOuuz5/2fNVxKDrwzjoNLZE/nr8SRMNeQQIgMU32rascds7mnveyfMRlx5KDjK7T0SnGOCeRmD0szOTAFG470aLPZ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',
  'send': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEXw457woCRbWVeZWjndZEZKd54kJiZfTi/bpUznVzJNnNpgNC6ilGP6+vowTGsgLUiiZUtVhKkYT4eiopj43XpsbG8XGW0SGzyam6A3gL3i5ur/0TsTHjQpNUxUOkiJOzSghznEu4wQHDMjL0VNVmdWYXNqbKNxeohtdoiUm6eDvuU7R1wkjuGjq7Oyt8HM09sAAP8AVVU3QVZ/f/96hJV/iZl90f+qqv+vuMQsmusOJUj7xCYmesQNGjRzxvUAAAAwh88veLg5oe4ROWjxVy0FHUIUITknZqM3lNtGp+swYY4nWouCzPkrJS87SFwjMUhpdIgWRXXzlyf6wh6G0fz954xWtfL0yUr71FP52WscVIorHCz5uycRMlpmvPFNJy3maS9cAAAAYHRSTlP///n///34////////DPDy////6P8GBQsQ/1n/Wp//////qVyjYBZdmEz/n/+jtYcBA0oCTa7/A1f//v///v8A///////+/v/////////+/v7///////////////////+dGMB5AAALSklEQVR42q2ah3biSBaGRTBBxMah7e623Wk6zO7MbN6loExJQgGEzMgJG4N5/7fYe6tKQgKBMaa6OQeDqE/3v6GSlE6kHcGr8vNHmrfq5ZYNfvvjfxXo6lsl0rcyf3sIlH99vRwSi7yiUWgWGab//Q4wx0mgt53K9+ow+htTNnwHLyJeKxpeSEUTN1rdA9ThEgjwP6viF2RarVbdPjbX7Ys3a5rLL4OXaPBbX95Rdf8d7zgKAvIvQwsvqL5RB/N2cQH/ZRvM315EPpTXRduTumdwVHpOEqB/dipfLUoo2VNvbpL6i/YC/55tN4M3VUDRy98qkqQIeypVCh+76nOUzRugCJnS4b4kKdw/yKHkzU1413eJrbdpg2sBpfom9CpJCk+fr8hRBeeupzd30XpP/xng/dd+73wTIOBgQKoD1L7X3F3Tny6QdPkH5pMCDjoeBpw7fiu9u13hek9Ayv1Z6fwXQRXIH/rmBjg9Bt+hH2+edkRyVINadL9S6ShHnV8gffronx77a1OG7s2ubGprxKKQTsdKBw2a/joQnCA2L3blJ6a53KQjBQ3igf3kNJ0gvHfmpKYTmKR0/hIYFHJ2GXnNdhtrwe8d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',
  'camera': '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',
  'clip': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEXpo1ybXk3fni2XUjhfSideV1fcZkf41JqtklsnMkn42W8WGyb6+/vUroidhTb/0DdzdHbnZDmHPDhZJy0bKzyUmqZYYG8LDmMnMEQaZGgXIzgTHS8rNUlaY3GhpKdTO0FvdoV5gY5qcoJmmJi5lYKzucQ4QlYA//9VKipVVap8hZaFP0CNcXGDi5Svt8DCxc39wBj7vhcUGy77xy3xlSgAAAAXIjj72m8XJ0YsJC/0yUf5uiT+6I88RlnrZThxWC8pHC3vlxsrJxpGS1fwd0h2clfmWjO0ezuPdzH2pysYGRvZVTb6p2/70lJwa1Tzh1JNJy/7xJNLNzBuNjV4ZSrXtUnPWUVVRynKqUU5Mxv2uoq0lTmoijU4NCtFOxyyVUXieqL3AAAAYHRSTlP//////+7////1/+0L////Cf///wVYog1TBqtjmmAX/6iXxgv/WNkBBgNY/wmPPUP///7//wD+//7//////v///////v/////////////////////////////////////pwvS9AAAPDklEQVR42q2aCXvauhKGBWYnIUvXs+93X2wJHGSa4BBKWcsSCJBA8v//xf1Gso1tTNLn9KqnPZCAX89o5puRZFYLjW/w9+jN22w2e3NzeWAc/o0/8PWf3xzhUqd/DV2b7V7+XVEui3Ubo/7nB7d5vXj5llg/JoFeA5Mtqo/aNv+qgdvkvJgF6vUeCHhg8Amb29ub7OfD4+PzA5+42RLMBuq/6sJh0Gmt9gNhuH1TOM5/+LqRz7PCDee42uUbdekd6Kh29Bae5fbnY/rkxVePDx/YZ6B48Zcjzyam7TnKYv55FsbgU/l8/utRpQ/HSxhV//VI28S0PVn4tF8gWxRqRMP54iHiwxmNyKoUSHZW28RU+rxFSNoF7bKR+l6jYelhWnvDNE39P+vwEAKsDwWy6WeVn4wc95YyhykOURr4awbDSngVHaHbMUM3A7s+FBBgxV/Ieaz2W+3HIgxS9oxgCQwnZwQXV18y9XfNwygrilI/Fs4FbOKX/0HmstopJqjuceAvAYsxV8LSJliJdnjs4EWSdxWpUfqMi2ePTmvstPamiJcep+FclCjqPoyCC1rBC2sfljhNoQ81emxp14tvat8wiuy6TbFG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',
  'sticker': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEXapEvYVksnJiObZDhsVS6jW00eKkXnmSljW13v3pbW4OemkFhQMyqVnKPnaD3x7+6oijfePixkZmlSWmljM0QtNj9rd4lOVmcuNkj/0DZ1gpE6RVqvucUVFXGOPUKdoqjfx3EAdnYtNkRxeIY8RlaKkqG2xNDirog9QDo6Q1UiKjoiLD4AAP8A//9ye4NydYN/f/99gYl/hpChMTv7YS36XSr8wRsTGzIWJkX8xCbiRzAAAAD5vhkWITvxlSr8mGbdRjT+o3X4iE8nHC/4uSosJS2GXFP2+fstN0z5lFp2NTb95Y1OJzD1dkU7RVeLOzz1yUjvVFBIUmf62m7ra0P1pi1ETWLk7PNORi/601KORTjSU0j+4nhESlutSUnK1NqES2NRAAAAYHRSTlP///v////y//L///////8L//8OWP8E/5yj///a/wP/Ff8CXFSvV////1x/uAEBHY8CPUr//////v7//wD//v/////////////+///////+///////////////////////b/sSkAAAPGklEQVR42qWaCXvaSBKGhQ7ARmBn4vhIMklmZmdn9r4kN8ISxgjFwIAtG4g5HOf//4v9qrp1grOb3Xocg4PQqzq6urq6tYucvMK/g59P6vX7m5uhlJtvls/39frJzwfqdqlo2dvvQHn5u+Gw3a6KKn61IUGA10AE9CaVairyoh0yHJ68POBbboNeAaO+J/4/Uc9UBerVFugvFxcvq4HA04voqA75+K1iqdd6/fMwEgKPG1R/gpGKoB/AgYVAqTcur/5HueQfeqNZn0NCVV+m5tOUew5OobKILLpYygg/o9Hlbhlln47oVf6Zv16rAyXEycHF3zPQ9xfvq2TcunZ1+dytnxUFGCm57PP/4nfF1qHUmwOpE4H+TJy2CK0rftLLUb8/LUurxb8c+fOfZDrt94H6iLiognSgQN9fnIITaVf0YP0pX+r+r5J81QHrygoRfScAMOjVxWmQcPqOvFhJ8l1H3qGAd7Lr1J/pN9UFrTxJgwW/wx/gwGjT5FmKJNfZ/eTZVerK5IFSrS6JNPwHINrFDwcYpmEj4UzJmVeXBY7ruLusWXwYpWPeepC5hTB/cwDQq4uXiA3rF8lxZMxcXk1dp+yr5PlbrVbFmTtl+2YX5b/gViZQ6aeL77ULUsgG54rslQZt6Tb0rXnFWo/HEyXj8dqqzPN+LBLTByXjIfI0qdAVc+aXcrQi8kqedioWEGGYz2hRNLHX1jxzVgZysnjq3I2h0j8B+h2+QgCMDsVpFSyFd3NjPAkpQSFF6foSoutIZ7B+EE7Wm/lW5Mg/5e/OU0iBpx0MA1GXCk05X/WdklPmxoQ1iZb1RnMvlWajvgQtCMKxMS2603GdVCe3s4GXbg60n5B8LFLIdTgj9p2i9wkjk+3ebyyPs0cWvN370DAjoKIxLOiWQAmp03kn2sOftROkUnKLVIjjOveNeWUcAbNkyoxltVrFJHgl5IeGzlpVnFJ8ZiCy3d+0uhA2MilCu0+gghGc+TqM2qLekBQQPMg5xPf9c3rvrVaPs8YS81i4njtZDsrlPQYFda1OLhqNHAnqF7y6mSAH/gpt9kABZOAzJRX/nGkfZo1ItMNJxSkQ3ASEoYSJ4V4kIDJdKx/TRhgEQWMPVntcAeKfPyO+t9JMPRC24ZTMxqAXEnTTFh+vRhQCyArT3Dh11ggC/Rd2Tjwgdc7Pv4I6hKvCdT7eUlDPbov7PKgg8zEGTh1WAyaOZzMo9TWS72k2zLeebs1NnRedcVAAFUhTcHQLHADiGYf110BMMkV1B6nT6YyF+JyACsmAOW1B7pnF3kyOn5X3NQ6ZL95JIo2E+KTdBABd9ovJYLqWnMfVIH5kDNzkF2+c6ZL+X2yAZORJuKPU6BmQFVaZExNnbwtTMtq5n4BZJ6sY4gQKgk/SdClIkipRleLgt9Vg9RtHw1cxOf3YTxhP+ak3AX0ugjgfTKKMQy/5IeQXzCYhGWig2ch800QbVwVDOwPlM9U6bOtkL484j7Hv+1+Lt4J4Cy1KAkLZ51mQ08JAbcJgXkz6xH7JPMWI8P3CR95gYYRtMl7qCmm6ewJZBMoyKWIEhnv0PIq3eMDW8p9zEHJs/jPPq8FNwXielV/IdbtBRijIcDEbbjbwtkGZS7xBrTbwvILtulrURuSloSVNd5+aLtXVFohsIjySm9RdyiD+22uYehTpZs3L266mGUJApbzpdoAcUogIDIo9z9vhGib5saHzkkvohzEIqZO62iRQKjlFHxVA8FAD0wIMEs8kh9yQ2c5Pxo6HIcNrw3ZbP/TytluQSjkf3THoUwKSqFZEHprh3l4icio99wse8r1DvR3oRgNVQ9DWNS+zXber6UHYclQ9xCBRAPEkRArNVpwklay0Q4iWoDg0kKyXdP8VfbwMAjMHqnUXphBrJzWduwVy3PlERKSQNBWrQ5MnCh37MJbzhM9yXouwMDjzfUzvUMAepCSAuo1QTJw0GCp5kEqnFSQfSjrJ44Gjiyo1AwJhxso7JN6hCJYxa+17Dd3MggZO6o5swbZTUXe7DZKWi9NUQE87DFCeimAIkp+GA0DC8BK9B5lDGdQ1EtuhgOx0Mo1GavGA+Zstl9UCCC1haprWWAZDBJefpoSabdeSACHCYEECCyYgGkq0doOPbrdAlYlY5kBk/rYw4HHvLDbh8tj3kynIGwzSuZ0w3T5JrTtgkBYJni0Y1LkVFN4Bg9SEx/ND7CUZ08OTLWMKQGLqqZdU8Km8DqjEkHQHiG9yUlRRtTfNsGXQxxDpJ807bDmyl3S5hlxTmot8jvTzHKdfYxBlViMDsem4UpWma61F0CyCdF3enQL9zNvK3lKpHSCKhmkRJDLQdBxwLKQFtlezjcwTW4WJAvl5kDRd1wjEOAMJkZpOrmxtyj8rSjrqPmSz5NY70qsUz9Mq2kgptPAYhGgYFzX63C6Aft1LUjYBBqnDd87balFxSLPFx5EKuhRkFzUqgZZ7j0kqHbB4+XKqqA8PU81Y6pTCdUvrLgbJOAKoOimZLg/CMPrtUWFwfa2GvEUovzz1+bxiiTUoA8yb5rGgvMGWSEDtybyoUbUEmnEsZ/7tDqT1pJl8xSCIQWtYMTx+u3+N5Zzp+TIL7wCxj4ItENs5i9dFElwq2cSxVjuUBhPDenMf8ns0k5Yeh4vndZWPSqCS6fS9GcpSb5Fy0IKLVcKEx2q1w0PDZE1EcHPc3H942N+/3r8RBJJPMngGlGrkqvAGKDcwLi1TCnUXbEQXdxuC6k29+RaqPDxcX18/3FNbswg6DNr58A5KpqPk/ThARkg0Glm09he6FIqu4Zv6cfPtF1aFKNesD0CmJxfQ7CIesDtNJ2cJTMGNR6roE5VGZtA+fv36+Bi/Xjebzbe/l7d/eJAQvGuqFjZSCIWDshyloGd9JCsGBuH6GkWcZraDY9xN3ptunyFYmyarQyCerBKFRnhkQzbfCuWW1MjFukjUHz01xZCsDuHmJmOuCwSWt/WqSHr3kcbhLRWq0VxuyPKk0+tk5daoJTVCybCc8bQgIxlTeYSHre9fb8nD29c3IsW0UUAM5PhTQRdEraJGeZDroAj64KmmCJNiO6Ce/H0zcf31w/6Xt83je/Sq8psRcBGBkE8WmjbCdMRl0A6QWs9QNKySkUmgM0PeD8XJzad7CLZhArn/UNgAgeXkQNcMHmdtcauK4sKKj0H0BHCSOfMTyyW2S8wjG4LBjt0VlBNURCPDRhE/RjBRXb/URwUQOqDoS3uZ6bzzlSl279ygAxkFeYVi6qnRSLu/R7trnXTUilHXSprbFOBnvpdj5VRSBNIpOrKenp6so0h5KI4blJiQ+zDS7kV428uBbovBkKxalnFqOkrXK6Po9XBCzVWrArm7qzwdUcNTj2MT/bab5j4NBOrM9TpJT63oo7QpPp8EUOk8W0TAJMvMK0F49ATC05FNHIJVjlDsNz6gZVdtIi73vzwci2BS6SWtyJLpHNXc5d4ZKjkviwePqshEnclTRcq7f92RECgSFgp0cf8F2nz5ct1kTifdbNjWSMYDVAoasjxJ10cNRQqONneVOyUV/rcBxyTO6+uEU508dXpZk1n6qAhKVLLjdAF2rpYL5Kdgsslh2HYWGsjmByx7m5Lz0AzaE6tDCqXt6Dyo72Q98akdIYiStYFcWdLiBZFm3aXCobB5h0AzZqbk7CvO0x3qeme3Rn0n2+tAwuNhkS0sz6keXmK2O8ImQcayjqCO3pgZOttNcSLidNJOUAbi7lbfyXX6p2jR2JqX6cTFcYxepqDRw4GNF+q666YWY9K+l5x9xEH4RHd2s/btDlDWFUSIm5qXR3ncuaIpNowmk6OjiHr7hBkgfw73S5xOvpHW6+XaaP1C752MJ4zBoKATSGco4+yItwmiyDaxfka6PozIQZIjwifCZB5y/wNo+jFsR8ai1Hzh9QTWfiwaaYxZAQvwT89ytjS6LPdu0eqsRtailtfHS1eRZ2dnHpeSNOGTQsR5zZxeyXAM6qFmyIPcYpOYdMp3lLzicoILvRoWq8MHjJ/9Y+a8kArlNyhIo1sCDTPTldrRbd3ops0rL+VkiX3AS8hjKEQc+6knOQUvSJAIPudARcHMBJKGOp+WCJLiqfjz0koRyb4JTh35Tfqn4zpuoVkvQeImNd0WqkI6mRotKRaDQvhxZ2GwkOXb8AvNPwHyjuSUdh6djtTohirV+raPyJC8aWAbI0KBNUjind4tVPlmi/r1lxtwNqk+GUn1BVXU1RVoa0+Bu7jYN4BS3Vq3K3H4WfCqSQq2c5r7QxHZW5x05xcgbILI/SN7F0jOtxM6e2Boo+5OQWNu2ByKcBcnHa8d2uQD6ATDXBsV95Zyu6trOpUA1E4QMi2Kr2i8ScapW1aIWk6djY1tS423YS9L2uR6xq0xtqtEZFo5ljKexnVLeLvJ5YPSrj1Zjrbeqj9p7xHf9auWs8t0sq9vMCqcmFYDNlyk6mgWVbGRtcmnndJuOj7poS/YHh5gw5eqsumzKikULbXgdNs0pJimTXNhwNNcJ7c9XNAJ6vR4H/Yk2cKeuqWAc3Lq0w72ehyFQVqtCtm0DSfsHtfd8Xj85R6BsFmOQy5yU35ScdOiwS2Q0oHMW/KTKEz2y/Fmcmu0CsqUTfcCCbVH2//VA3XMILDuOtvPk8VOsu+HqXW9NseQ9dpolQa5W3Zvr/fixQtKMO2XF6+SgxOW23ELhzrc7f3H7XDZDp/01UUqB6dH28rVgx/kURAy3sZNEm8uyW/DigdDiunTyW0rg8MKPSG5tL/joyB0uIVrNpUTt57028XFWoUEhsMcEJzSES550umUqt2NnB/L2+qu+43Hd2Q6Ik7vifbAT/NHqnSuq/GZhP2X8pVrWSMDe8Ci+j5/SIxJ4W0F2tI15ZvReOjxBzwykr968o67KJTibulUh146JPbdn7AcFBOgep3e7ucrSCe5f3J9r9PJ//dm847cI07fq+No2UG+P2Ihh7X02KhUNr3N5m5z19q03M1mU+n9V5JcVqGvPI0nvCz48YLPUxWPJv5I+04BlaLj23cYmNY7y7Juv13GlECEPDP4zNFERmGNSmdxAmSbgLI2ZxvOO6Hg1zCTwh/ZYR65Qqz+YdfRRHlq8ODH052r+2+X4emzhy3Vec+//uH0TXX4f8mb+snL9+Xjo/8Gk9EMgwrovRsAAAAASUVORK5CYII=',
  'heart': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEVRn9qoVEcvS2whLklbKzRTV2hubnD+q4KsTjj6iWVQW21QeJyGOTZTXG0yOD+QPUTaZVJoNkGanKYqNUwgTYGWn6sfH3FveYhYia/WXj3X2N/u7e05RFc1gL1lZ5prdoUAAP8VcXEvERsuOkw5QlZ6hZSAuuJ8QTtVqqp///+zs8a/wsbatrYtmur8YS8PJEf7XS0ne8QAAAB3xfLiQzQPHDowhsw5oe4IHkGDzPc6RlsjWY8ZR3k2k9sud7ZGpeg0ZI79lnMrGy8pNk0QOGeJ0frdQzZPJzAVIT30dU3ua0T9pnlFc5oyIjRGUWfUZ0ndPTApaqZCTmNZs+5nu/GyR0bRS0XgPjIcVIoPMlxuNjT4hlv///+PRTnOVkgbTIGV81ULAAAAYHRSTlP///Pm/9YG////oP//WQT///8frP9RA1L//xX/XP8VkwED/3+kXP//AwIb/wf///7//wD///7///7//v///////////f/////+/////////////v///////////wj///+ZnAiZAAAM0UlEQVR42q2aB1/byBLA5RZK4AIpl3qXu3flVWll45Xk2JKNEJYs4hhTXbD5/t/izWyRVgV+JDCX5BK83v9O2dnZorUU+Ql+f/hru9H4dlb98qNy9q3R2H7zAbr6We1bS//6rNW6ebt9dEQeKRR+14623960Wr+WgX5q3ezWZGMHfgmhTirsg/Qj8aOsUBrxPqp/3TAbZUGAfysx1e7g63MuX79fng+qc8JgR403rGMVBGbbrYHOdD54p3WOC9Jhv0qk0xEfdNKfHFxo76qoe3S0y7pOQf9u3WxHFKz7VcOWnYPHynFHGzB3bd8InTSuz4cqqlPVjpHRSeTgEchjDfqMosYN10lj/kEOJe9Yt/jHxcXFOZf+3WL3bY3/v2/rqsAPztl4Bzj6BtdJY/G+jVpqfPjnfU1/AumfXxwcP6dRRLdbv3PQ78ghRGOYvuvqTyX9cyCBBp/ReBpMqpc4R7XOBZjMdS0cy0X/iVAHYD169LL1LwA9u2kA590xWs213D730xORdIwIcNOzlvZz6+0RcQaMY1n6BQ+ZzsXj+rdleFhaQJyjN61nWuumCgr9DZF8AWZLgvNxGtnNqXC1ZU0hSUHkaa03R4R+PQZrua4rMeePUAV1sWdO4PEfNK0eJKM3ANqOMBIOOv2Ec/7jgWfNPAtnlTsjpCtU8sBin1vazRdCu1yhcz6RHhPgHnGCmYVKTYkzQ91cywoIObvR0HIYcqgQSwqPm0dWN3DIwOXMqa3boFIXbad9FnNVd/sYeQePjWfbmoFWFiMR1E3YToNJNEdFdP0c83Ym2mwdFG9alpuGa6n3oZWlGMILnDmEgj0ltxqCmnNCGgByqh20HANlDGcNegEmp3kQgI/LWLbtet1eMAcJel3Pkl/sOQRIWg9VspiTGto3SrsdNm/6sIqkCrnTgK/pEV+ZgVXi+1kgVuUo08btOXMLrFjzAIQBTr8hCNMCy0wX56r6kHj9cX2xv18Pxz7208uhcIYQMh6HYb1eD33K2nCt3Funh2bDVk2rykAkAaXizpyI0rBR2RsxmVQaYywDuopl3S6oQceLSmUCLeJJZYUsh0x5jusRFnOgVtN6jWsqgjoH2dRmBTSi4wp+3+CCrDGkx56ltCHU/+dEtgB5f7lAVM/lnwdsPqFGrx36pQyEzvNXo5FhGqpMFmDAOf+2bYHv/MXaUNuY5vAyxNEgqT8lXQkCH5WB3IBE48oyhi+CKsvlSPRixpVxxEnAIZG/iU0yg2kPr3ZgNIwEaZsN6k4QWJeEe0sc6+jw5ORk42QpQKYxCSMSgJPdOYnCNf9ZRtqnVxUgzfpMpQEHNRnoDBajDAgSxngP9DFixDAZcQ4jwXg1NpaJ/JkiJpCGl0Ca9iHLBbfMdF5TaJQFQb7w99Bco5NEhEKmwUndAeNIuuolwxwOrypjlnxsni3uAIGDaGULOMsNiTmUCrG+sBcYS8VI7Ml8iUHBGgBpvV8jOIt4KrkDNCU0RM5og4O2UrNxiStYrK1iGWicIZVDldrDNajtJYu5h8FQzYHcIPIrGGYnG0DaOHxvJiLNE9ejKIwzjjHEpyaPPGa8np4BneWizgOFcP4sEbOxRKPnQKZR8cFw2WiTn5rcdu2rfUK8gkYqaEZpZQRfQ6ttJGGd0ciMd+pxLtZSLrdd+4UvVnLpo7NseLtzOsawxYjbODQMlaR0+964UwAEnPblmASyDmqWgMBydbCcuUSNYiNDUhXI920qipntNiQICIdfRBlUBppGdAWWY6Cl6gGzmATM/L9kpCOovR+JNA4gqwhCF8UCpNg99ZN5t8kEyGQatSERzWzFdN+yoFvqr9EUxtbhKGssoZJZajwxVTkMQeAkXwa4XGHPWNSdixUYY0FVg3nAiA2jJLGlDVNthEYsGnqJj6r3gRRYvOOHq7gQ5xlXlYCCIuggB1qeqFMoro8b1AeSYZbZbFJZhOF7HntmajoV1MuD9B5hoMONE0WhTf/jx+d0vC6JBNAWKwX6j80k4d0DclLQLQct+WQVoHrj48f/RtEqLhgMVw2oLsKddWpqw7zOBoM6jyRImwEI+xuplgtroFFEFnHRORWfjsPVJOOltgS9tu80nT0gPHersQCDPvoGpRbL2GaGVPGjaL8Sx5kcwkGQv7sKyJETVoA8Eq2KIBJhbRhO8mE2gVqF1MbhYlMUXcJy1+1TlhmyoC+K6bC4WYxyuTQOeU0cxkpCYqQd8A8Tf7ySJCgargGEuc5Sw5uDpEZYIsmJlE6bBTuAS0Ygax8Ix3q4WK1WC6iY/U35EYAgBSnZW/roizJh9T5EQyWT3Uz0BHBqokowlDg2JjHKKF7vLJKEAgpdn8J6RIWLEHRbAKGTFqMMCNbuBasSRjmQmiOScDDa1wga1mlSNDCQkwNhZTieZBUycFKG6iwyTaM8HeFihCAo7aK53A+UaqT3uzD2rEI4reLYKOUUSBDYqNAOpTP7XhDWj6GSP0fLrS1ZfGfKqgwJW7FmbC26hphLLYeg1yUgPXDopexudMglTbFJYaX6cEs020KF2lyhpNpyZfbmoHRLiRVknOUcilo1U1fJFcgwJOdwYzREEipEE4Vy4d1XNy3SS8sEtOSg1aZaV614MwUUI4gpFOiqRsJHTgbEqvx1mUawXvibaQba9HFxUJptbA1ZuQAh53gZUK8UpPcoXXDjjfhgRf0NXY8hD5lygYCdmIgY3myPGe76qq546F6QRUQXuBVDkd6PYfERKSCeLMZ0kVRhMW53GacNSSEiVimI5kB6l0ZovOwahz2+96NxuDkBWYVjqm7FeDmHhruqR3SgP0gjiAfY+q/zZTw3ng/b9RCy6NhnnHR3ydVpryH59PQHgsB4hO7sFepe3FrCBp8vDDtxUs2ZZsLZg+peNRyrH1PQcf5kE44n/UuzoBGuTu9XCxBc6sw0I8EqxAy3h/tXz86BrDs14jvmiqnsfsw0McRs7VYLZsYZ8kqBdHPWuc904gxgbeZrb7M8m3J9Ttkeope7B+Ag5y4QrrVwktA2s2lNblBMI885PUUOhVMIW79PI7t4kAhnFnUgJWsCd4as5HOcawAhh237CyBlmVA/uWUnK/YvEHpAapv5XYuSxMW+i4EY5xc7c7yugqpMIxVUCzSxrAPp6rSdapSpvk2F02ZrUIQBZ+dUSkxXAOkzfoaj95EUXkH1JAp45VRBLoSCc4rHWowDFHsauHaZj3Kmg+JOnLTZnAQ+SDeO6n5McobAqQsO+1ZQ9NFZEYQ1Fz/bE6TLIVRqZj7WmDpDqY+PnKQI9ewHgWwIbVFacD9dYjltmmntmOPAyRmlchPuBk5myt4D0vswqGlCglR+eYUdigSRYK65f/AskNK5Jc+HaXbK3gGyuz1wJJzpJerj2an/Yt2WqLSAYxRYF6C+pNL9wAncwjx6XQLy5OlhcpYDZ9gETk/bKkoEG3BYOqDCp4xj5TKDp2qkHED28PQQd0ryQMLWIMP64eXeULIEZojnWHhamxz7AGdu6fo9Gl2owc2tBiS5UKJ+kf/ianjabosA4FHdvsLlh3j9xMoFzp0gvLqYN3VOmgnL9y24q/HrlzBhhgkI/noZAkdMOhhiULCbWI+6ZSDMDEGTr35OT3YCjopoHZWSoCGqA2abaWl89krunpKoO3NoNRveLr8rQVM4wVRmLqhgKSh1xWyHwXZZ9+GCQJrN7TpOt/TmSqaghuPkQHiDwSMBrh9Ir6nc1VB/Z301xLmzfjGmqcbp4ArS5Asf3B/B4fzfB8WVnPnHxgsV2RnaEjPSGjDMOzIumd0SZlEhL0DQNrt6yzeCWx3mZFv3plb2Hgfsd7mPmFu1a+uuOz8EQeNt7S3eX3f6hQW2G3iFRUzXYHBwlYPb/sDr2w+48gOOhU8o3mof4Ea+2ileJJf3YqPbUAaa/aBLzGaT3/j+R2NvDLTz77nTBQdaD7viRk7Tg7vEV3CzvAsqPb+w7O9AWQ9tiRy8hiW7LX4pP9ce/uXvkGaTxxypfcBnBrv4FEhrPjnJbSYKfWr9hA8n8J3BoOk9MYn5p9mc4vnO/37HFxqtX/GJ09TznlQpwUHDkWcA0fDRFrw0gIMBICHKfgqrCUzTwyn+Cp9w8ec6fwJp7nGbWj96/e/qLgpcWUuK5MgHSL+1XtbwWc20ebdYze8VMNAUljFS+1V9UvWyhqd/cK3efDrxuvjUrpZ5JAakV0gKBk+G8gaoDnn1UjxHE8/e4BXhH/ySvztlUYHGsoQ0xR/Mg/xPNGVmSNwxsq03hWcByPmj8JDvN3xgx/MlPk14lFSDOe+ptss6Lj5N/FST7xKfQmqfyp4miseWn149DYQcvdq9SV4L5kD8+ejL3T+rtaOjGvz3g/Kl2tjefSm6S+T/wuFe+GII9EwAAAAASUVORK5CYII=',
  'gear': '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',
  'search': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEUmYJaj1fbS3NkaKENVWWVaq+OXXFAdGirupGd1jaMmfMZXMDAZHTWPoa3WUEJZdI38zZQ0TGm0hW6XssmoSjcTHTPbPi4SHDAJCmcqMkXdZDcrNEhdXmN0QTjd3d/zsYZMVGQ5gryboKI7QlR6w/QcYGo7QlBNVWX7wnvT06dpcoNuc4V7g4yhPSeEPUD7XSr7Yi66x70TJkYTGjMAAADcRjMVIjz8mGbhRi65x8QmHC7+onKGOTqSp7c0nOVHp+pOKC77hikvIjHsa0PTZUVvNzUvhszJ1tP3+PYoNEk6RFb2dkW0e2Y6oun5iFSPRjn7klsXRXSwdl4SOWavUzwxdrKyV0QzldpEmNfOWTrMWUX2dTipuLsSMlinusaWrcKAjuolAAAAYHRSTlP////x+v//4/////8L//////r///+p/18GWP+fFP8J/1H/E5n/DlGO/wYdWB3///////7+AP/+///////////////+/////////v////////////////////////////+tcqzQAAAOGUlEQVR42q2aC1/aShPGU64iIrVqbbX3c39vWbMSIRZJEwJHqSAFRBHw+3+L95ndXDYhaM/pmV+rqEn+eWZnZq/aiWJb9P/gKFs0f8iy2aPX//IfF5p2EiMd7HPOTeMfsKPX705OXqWBtoApcsPg/4AJVJFQq6BXJwdFwzA5d8q5QuHbt6+h4fM31fyf5J9SrFDIFR0BK75OU3RAaqzct43Ts79pp6dn/r2nG4UyofjBKmifnJbbwEXX1/1r2OkP2dnp1zKR9t+c/BIDwW28/OL9X3zc9Sm9EH2NLEIVLG7w4htV0RZxcu/P5N39Huz+Xn6Vxv6S9Xr9Pr3CV4UkQfumwQtSTr/HmP53jOkJGmAbDkj7AWjrZJ+bxYKQ04/ePfmcVRMPT2P4f7zvn25Dk7lPqashrre4yXNn5NyeeBPwUkB64jnf8x69fsFCzrw5eSMUFREHZ3DpNWFkgJ4+8azoN+s4/k29AmIv+8erE23r5ABZukFBjT/3g5z4npe+gx2uCwj/pvrMA+nXky1NCMqdIXXgnJDTfxTktm8Knm3bDsy2vcGNu47F6vUbB5LewXUHpumQoB50+pl93XskHHrtG892YqXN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',
  'plus': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEX22WfZn2ChXFHuoiRRpuQcM1I1SWQdT4RhUlbm14vsaELz8vAxMjbePiuuTDpqa25SXGxdKTDjYjtQWmsvOT9VOUJXirHvqYlEc5uxjmxbQy0uOU8SeXlxeogVFWqPl586RVk1gL6EOkEqNEeMlKGywsU4QlYA//9faJZ/f/8eKDwbJj5ud4l/0f+zvMb/0TYtmen7XSr8Yi0QJEYpe8QPHDkAAADkRy92xfX9whswhc0WIjyCzPktdrkrJi8KHUBGpef7mWojVoobR3n9pHc4RVk0k9z6wyYzZZBQJjJSOivbRjQpHDHqlzBckrqG0fxyNjY7oev7vBsROGZGUWZBTWPSUkT0eEn5uST5iFj2qYWJOzZouu/LTEEqa6WQRDfUrUNoAAAAYHRSTlP///////Hx/+7//wr5//8KWv//ngT///////+iAlEDIqj//1BRFWsBEAJ/uI//G//////+//4A//////7////+///////+///////////////////////////////////KNEFoAAAMFUlEQVR42rWaCUPayhaASUyA64KKVWttb2/v9u7bSUIITUwCpEWWeAVpQQTx//+Ld85smZCg3tZ3rFS2fDnLnDMzZwoNSV7B7x+/nxd13fK+XSy9eH7wnl1OSCH5822jsfPLuWe9gMBFzg92Go39PNArwOzip+xNEmaew08iFvzwt/A6OqBe5WlEMPCZYu/1ycmff02kz5+cvC7qyLIt/R0YKQP6BzFa8URrXlxcXOfLBf4QaYqHPFlqPWBZoX4gzEdB+439f4K6dlG7uG6+jCxPdDTg0U7j7wnox8b+rgeqnkiY5Pa+GdUL0US/UZ2oRu+BbusaYuC6S631lIyp1MY1Wbr8j1ZLW8KlTogzdoifKOgcOMUlwSxbyee/S1pa8/pPJB2BxQjoVQMGj10kJgJMrQvyMqjltUZJbxEEgQBhoKM+TcTA+0vkvQjq32g9/X3jDwC93dHhiYYcfI9EN0G+hHQxIsLyzn6j8KpxAAq9vqacVvOahNnFMs966H5uWhIPT5NcLQI13jV+LDRQIeKgFliNx3VWI7iq6/c6UTQhEkWdle/WnmR1XR/H5w6YDhQKT0ChJeUgqallvt/1O5FOEiZmtJDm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',
  'market': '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',
  'status': 'iVBORw0KGgoAAAANSUhEUgAAAGgAAABoCAMAAAAqwkWTAAABIFBMVEUhlvMSI0b9/f0NGTn+VyEZW5oAAAAbaK4XQ3YVOGYeg9YFHUQdesgRI0VKV3EkNVXo6u0UID4SI0UioP//Wx7EydEYMVcYTYUgjebR1ds4SGRsd4yNlqYAAH8RI0UAPDwqKUKjqbfKTCkccbuIPTO9wssAAFUTHToKJUURI0SxRi1tNzfZ3OFBTWh5g5YBDS4SJEYfiuBSMTvd4OU8Kz+DjZ6co7Gxt8IAAD8AAP8SHEIAKioQIUcaX6BgbIMwQF4ge8hXY3wgbrMgcrshgtJcaICGj6Cssb3dUSYAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACd8XfDAAAAYHRSTlP//v////8A////////zv////9R/////////////wK0BP///////wMOEon///////9w/////////wQBGwY9////////////////AAAAAAAAAAAAAAAAAAAAAAAAAAAAAACGn4ctAAAG8ElEQVR42s2aiXLjKBCGRTDWaVlyfNtJfE4Sx0cmx9zJ3Dv7/k+0DUiAbCFpfKi2q2YqcWQ+uml+oJFRVewK/t00bms1dJDVareNm6g5YYb88U21+rlxiY5kl43PrMld0FX16r6Gjmi1+yvFKQG6qDZiDD7YYlQDmt3x6D6mINsiB5llo5h1v+XRRfWaDw5GlvnWONjemhbiqMvryKnIo+sax3Qc40jmdDiqdq149PGGc+yjYRjK5qSbjzHoTZXFDRPjyEYY6ZJluUHz+pZxzPNjg85NRrqlWW4A7suJOIL0BSBG9YINECYn4ACJRa92c1E1PlQbLA+MExnLiEb1g3HBM9s5FcjhOX5hcIc6xsmsw10yeGo7pwM5PMWNT9QhyzihWdSlTwaLnFmoa8lfu6C9XpHvsRRvGGyy5uuoR2zsbYUEJLrdmeYrLJu0Rq1IblMxxlt+T3GdrVy22S2Q4TUGyhki06ZrmR9aW0LWCsbfKQuRbu4g1YxcNfUopv68PPNR8uujM7DgXd8FlJmrrbkgAn3+OqZtDjff1D8g/4zb3IeeWM5hIFhTMHrmDT4mnuu667PYxl/hqekBoHMT3PGXcXsrNWm+4fdn0gYuDsn+IAib+49sbYiVQTfRmWrvoUvWviACAZkrjQV4quj/qJUgPfaxbprkgQh26z2lqd5afRBytj5Qu3Hm60jZIFiy3L7SzNynSqCA6Axy+2N1oDTRywZBHtRlGy2fzhZbnS4Ol4v+H/nU7/SMyASBkiEZtzX1huxMlS7TDD8Qz61wmj5ngmzsisF+9PUyQydAXQxVUMcpS1sWCBJuKJIA2srYWnbAKTFSLTclITJAHsK+wkHKA45H9/FTT3UKSdIQ77aWAQJhfxQcNxRbPq8TH2oQnAaUxVqSVrvB04NMGbgA4dBUlgt5zsLSUUqKBamFd3Y6epCNv8pZGC8BToxxwSJWeypzNM691x2XtCBTju4aR1tYqq+s8dHD3Ww2exghl3nFv3o+DcWgLnfa04IsMVV7IonYwy66m1QqlWYT/pvMRq6ygSIhfhd96TtG3UIgSLmhDJwjt9AcE1uzMkPKZtrG7UCkuFkIRETKwVeI3DGhRbOSsOZkJL+tdK+/NZd0IFuE24+CwDabaLLFofYkd4UQ8CAe2GQ6aECya734L+xEMKmkGSXx3kA+jNNjpwFBmJbJnrHALZqpoIo8IrRFJPrJ5UIDsnB/K9bgkHun4TQXbnxGIKKHA9wuALLxq5gQLAKePnDURnEDnhCid8lBSgd1xRCNo8fpAUfnEHWJKkQUu4GQIS8X5AnZWkffR5kOMZd4jyy8EgL5kg8KcStObivO7VEGp/IQZzgRilJPNJkOMoU8RrlDh+ghg9OcuVELMl/9RNqlg2S32vxzkpFzzBax4kHU5/uA6hI0ywJNBGg76v8/0Esh0CKWcAjdX4BehDbWubRM/yYZesVBHk5J76cs0J0r0rsdFE9vCPQ8qVgFJiwXgk6skkERkCMkKFYsK3uQJrQjvEebVSuI1olpvqgKxepFEaGrxChbGIgoEqDVYNwrJKrgQLSsPMb7Abot0bnUpA5JCaV1jw1EABVYJuBjukaMfbEZJVnrxFOyIHJudH8CzC6ylIfu8xDOH+jFkdHUBu/OTauNOUX2DPAJ3iDyK1GN0aU45eRWl3WgDibf0h59+reZysmtJOlAjqOpuaHFlvY8UQ7q7gvS12Dd0YLuUNk2tbJ44LcMjnFUUFSVhz3+bDGZLGZ3I36esLvGkUFGfJxwxX/yKNg1jwKKOt3tIPUgRk+2nghs53AQnIyc6GjpkLa8LkOyogoDmJV7BUFmokTmmcQCI6anlNpCvO4h9OswkImhNhOSrLELqQz3RvjnIaAfmwEtkYW2pvLsWCF22boS9Dfm/iDKiUon1jStSK0WTvobsi/I3ESb3GEbg1fJgrpjstvJgSwF1dOnVS4IrplWosrzXKeZ1qZpAGaSjs0q0QOlojfW6FEuSO6OeeHZ57mNwpD/4Pafl0q5buhq9CgXBNNDKZHRxX086PPyPWr3fw+Ttc4BDjW6lz9Glloii205b7VavWDrU8iXsO3snXVQTVPLxHr7g7BeG4qkN637reZ5mN4rzprThSYsLTXh114WJnhGmYX8olpH5yT6rvWqN4C8R51urnrnX+vQ63VI5XVrl7IcsiK15RW41ilyUeUQXuQeDOci24LWeM0mVh4mvqgqdvXWZXLDJpDPrN522a82cQpevRW+TISCejvxlgjVI6/4ZeJfXY/SErHFLFkoLnI9WtqFb2lX2KVdypf2mkFpL06U9ypIaS+3lPe6TnkvIJX3SlWJL4mV9dpbqS/ylfVqYnkvW5749dH/AAi+kmvS4HVxAAAAAElFTkSuQmCC',
};
