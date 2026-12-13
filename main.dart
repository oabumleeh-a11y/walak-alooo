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
const blue = Color(0xFF0084FF);
const ink = Color(0xFF050505);
const grey = Color(0xFF65676B);
const brand = LinearGradient(
  colors: [blue, Color(0xFF00B2FF)],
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
      appBar: AppBar(title: const Text('أنا 😎')),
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
    const pages = [ChatsPage(), CallsPage(), ReelsPage()];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        backgroundColor: bg,
        indicatorColor: const Color(0xFFE7F3FF),
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_rounded), label: 'الدردشة'),
          NavigationDestination(icon: Icon(Icons.call_rounded), label: 'المكالمات'),
          NavigationDestination(icon: Icon(Icons.play_circle_fill_rounded), label: 'ريلز'),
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

  Widget circle(String uid, String label, bool ring, VoidCallback onTap, {Widget? badge}) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 78,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: ring ? blue : surface, width: 3),
                  ),
                  child: Avatar(
                      Contact(label.isEmpty ? '؟' : label, '', '', 0, blue, false, uid: uid),
                      radius: 26),
                ),
                if (badge != null) PositionedDirectional(end: 0, bottom: 0, child: badge),
              ],
            ),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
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
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          circle(
            me,
            'حالتي',
            mine,
            () => mine ? view(me, 'حالتي', sorted(me)) : compose(),
            badge: GestureDetector(
              onTap: compose,
              child: const CircleAvatar(
                  radius: 11,
                  backgroundColor: blue,
                  child: Icon(Icons.add, size: 17, color: Colors.white)),
            ),
          ),
          for (final uid in others)
            circle(
              uid,
              '${sorted(uid).last.data()['name']}',
              true,
              () => view(uid, '${sorted(uid).last.data()['name']}', sorted(uid)),
              badge: widget.friends.contains(uid)
                  ? null
                  : const Text('🌍', style: TextStyle(fontSize: 16)),
            ),
        ],
      ),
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
  late final AnimationController progress =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    progress.addStatusListener((s) {
      if (s == AnimationStatus.completed) next();
    });
    opened();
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
      markViewed(owner, d.id);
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
                      trailing: Text(clockTime(v.data()['at'] as Timestamp?),
                          style: const TextStyle(color: grey)),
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
                ),
            ],
          ),
        ),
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
          'ولك الووو 📞',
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
              final friendIds = [
                for (final d in docs)
                  if (d.data()['status'] == 'friend') d.id
              ];
              return Column(
                children: [
                  StatusStrip(friendIds),
                  Expanded(
                    child: docs.isEmpty
                        ? const SingleChildScrollView(
                            child: Column(
                              children: [
                                SizedBox(height: 40),
                                Logo(),
                                SizedBox(height: 16),
                                Text('ولا صاحب؟ 😢 كبّس على البحث ودوّرلك على حدا'),
                              ],
                            ),
                          )
                        : ListView(
                            padding: EdgeInsets.zero,
                            children: [for (final d in docs) person(d.id, d.data())],
                          ),
                  ),
                ],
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
        backgroundColor: blue,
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
            : null,
    );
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
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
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

  void attach() {
    Widget item(BuildContext sheet, IconData icon, String label, VoidCallback action) {
      return ListTile(
        leading: Icon(icon, color: blue),
        title: Text(label),
        onTap: () {
          Navigator.pop(sheet);
          action();
        },
      );
    }

    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            item(sheet, Icons.photo_camera, 'صوّر هلأ 📸', () => sendPhoto(ImageSource.camera)),
            item(sheet, Icons.photo, 'من المعرض 🖼️', () => sendPhoto(ImageSource.gallery)),
            item(sheet, Icons.videocam, 'صوّر فيديو 🎥', () => sendVideo(ImageSource.camera)),
            item(sheet, Icons.video_library, 'فيديو من المعرض 🎬',
                () => sendVideo(ImageSource.gallery)),
            item(sheet, Icons.attach_file, 'ملف 📎', sendFile),
            item(sheet, Icons.emoji_emotions, 'ملصقات 🤪', pickSticker),
          ],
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
        IconButton(onPressed: attach, icon: const Icon(Icons.add_circle, color: blue)),
        IconButton(onPressed: startRecording, icon: const Icon(Icons.mic, color: blue)),
        IconButton(onPressed: pickClip, icon: const Text('🤪', style: TextStyle(fontSize: 24))),
        Expanded(
          child: TextField(
            controller: input,
            onSubmitted: (_) => send(),
            decoration: InputDecoration(
              hintText: 'انطق هالجوهرة 💎',
              filled: true,
              fillColor: surface,
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        sendButton(Icons.send_rounded, send),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.contact;
    final reply = replying;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Avatar(c, radius: 18),
            const SizedBox(width: 10),
            Expanded(
              child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: about,
                builder: (context, snap) {
                  final bio = '${snap.data?.data()?['bio'] ?? ''}';
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name, overflow: TextOverflow.ellipsis),
                      if (bio.isNotEmpty)
                        Text(bio,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: grey)),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: stream,
                builder: (context, snap) {
                  if (snap.hasError) return Center(child: Text('خطأ: ${snap.error}'));
                  final since = widget.cleared;
                  final docs = (snap.data?.docs ?? []).where((d) {
                    final at = d.data()['at'] as Timestamp?;
                    return since == null || at == null || at.compareTo(since) > 0;
                  });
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
