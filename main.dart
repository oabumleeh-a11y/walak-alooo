import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:audioplayers/audioplayers.dart' hide Source;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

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

  static Future<void> load() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      all = manifest.listAssets();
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
    final wanted = {'receive': 'notify', 'ring': 'call'}[name] ?? name;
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
        file = File('${dir.path}/sfx2_$name.wav');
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
    // (start pitch, end pitch, seconds, noise amount)
    const ha = (520.0, 360.0, 0.11, 0.12);
    const gap = (0.0, 0.0, 0.06, 0.0);
    const thump = (150.0, 70.0, 0.11, 0.0);
    const beat = [thump, (0.0, 0.0, 0.07, 0.0), thump, (0.0, 0.0, 0.32, 0.0)];
    final List<(double, double, double, double)> notes = switch (name) {
      'send' => [(350.0, 1000.0, 0.12, 0.0)],
      'receive' => [(660.0, 660.0, 0.12, 0.0), (880.0, 880.0, 0.12, 0.0), (660.0, 1100.0, 0.22, 0.0)],
      'like' => [(420.0, 700.0, 0.07, 0.0), (800.0, 1500.0, 0.1, 0.0)],
      'heart' => [...beat, ...beat],
      'laugh' => [ha, gap, ha, gap, ha, gap, (480.0, 330.0, 0.11, 0.12), gap, (430.0, 280.0, 0.2, 0.12)],
      'kiss' => [(700.0, 2600.0, 0.16, 0.25), (0.0, 0.0, 0.03, 0.0), (1800.0, 500.0, 0.05, 0.8)],
      _ => [(520.0, 560.0, 0.35, 0.0), (0.0, 0.0, 0.12, 0.0), (520.0, 560.0, 0.35, 0.0)],
    };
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
        Sfx.play('react');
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
          Text(shown,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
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
        final name = display.isEmpty ? email.split('@').first : display;
        unawaited(db
            .collection('users')
            .doc(user.uid)
            .set({'name': name, 'search': searchKey(name)}, SetOptions(merge: true))
            .catchError((_) {}));
        unawaited(db
            .collection('emails')
            .doc(email)
            .set({'uid': user.uid, 'name': name}).catchError((_) {}));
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
          Sfx.play('receive');
          HapticFeedback.vibrate();
          if (ChatRoom.open != d.id && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(data['status'] == 'incoming'
                  ? '🤝 ${data['name']} بده يصير صاحبك'
                  : '📞 ولك الووو! ${data['name']}: ${data['last']}'),
            ));
          }
        }
        seen[d.id] = count;
      }
      first = false;
    }, onError: (_) {});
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
              if (docs.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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

class ChatRoom extends StatefulWidget {
  const ChatRoom({super.key, required this.contact, required this.uid, this.cleared});
  final Contact contact;
  final String uid;
  final Timestamp? cleared;

  static String? open;

  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> {
  static const emojis = ['👍', '❤️', '😂', '😘'];
  final input = TextEditingController();
  final me = FirebaseAuth.instance.currentUser!.uid;
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  late final CollectionReference<Map<String, dynamic>> messages;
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
    final ids = [me, widget.uid]..sort();
    messages = db.collection('chats').doc(ids.join('_')).collection('messages');
    stream = messages.orderBy('at', descending: true).limit(100).snapshots();
    final mine = friendDoc(me, widget.uid);
    reading = mine.snapshots().listen((d) {
      if (((d.data()?['unread'] as num?) ?? 0) > 0) mine.update({'unread': 0});
    });
    reacting = messages.orderBy('at', descending: true).limit(100).snapshots().listen((snap) {
      final now = <String, String?>{
        for (final d in snap.docs)
          d.id: (d.data()['reactions'] as Map?)?[widget.uid] as String?
      };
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

  @override
  void dispose() {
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
    if (m['image'] != null) return '📷 صورة';
    if (m['sticker'] != null) return '🤪 ملصق';
    if (m['clip'] != null) return '🔊 ${clipTitle('${m['clip']}')}';
    return '${m['text']}';
  }

  static const stickers = [
    '😂|متت ضحك',
    '🙄|يا زلمة!',
    '📞|ولك الووو',
    '🏃|جاي جاي',
    '😴|صحصح!',
    '🫡|على راسي',
    '☕|تعال عالقهوة',
    '😤|مطنشني؟',
  ];

  String clipTitle(String clip) =>
      {'laugh': 'ضحكة', 'kiss': 'بوسة', 'heart': 'دقات قلب'}[clip] ?? Media.title(clip);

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

  void pickSticker() {
    final all = [...Media.inside('stickers', Media.pictures), ...stickers];
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: GridView.count(
          crossAxisCount: 3,
          padding: const EdgeInsets.all(12),
          children: [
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
    );
  }

  void pickClip() {
    final all = [...Media.inside('clips', Media.audio), 'laugh', 'kiss', 'heart'];
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final clip in all)
              ListTile(
                leading: const Icon(Icons.volume_up, color: blue),
                title: Text(clipTitle(clip)),
                trailing: IconButton(
                    onPressed: () => Sfx.play(clip), icon: const Icon(Icons.play_arrow)),
                onTap: () {
                  Navigator.pop(sheet);
                  Sfx.play(clip);
                  deliver('🔊 ${clipTitle(clip)}', {'text': '', 'clip': clip});
                },
              ),
          ],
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
            item(sheet, Icons.emoji_emotions, 'ملصقات 🤪', pickSticker),
            item(sheet, Icons.library_music, 'تسجيلات مضحكة 🔊', pickClip),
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
          ],
        ),
      ),
    );
  }

  Widget bubble(String id, Map<String, dynamic> m) {
    final mine = m['from'] == me;
    final color = mine ? Colors.white : ink;
    final audio = m['audio'] as Blob?;
    final image = m['image'] as Blob?;
    final sticker = m['sticker'] as String?;
    final clip = m['clip'] as String?;
    final reactions = (m['reactions'] as Map?)?.values.join(' ') ?? '';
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
              margin: EdgeInsets.only(bottom: reactions.isEmpty ? 8 : 2),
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
                  if (image != null)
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
                  else if (sticker != null)
                    stickerFace(sticker)
                  else if (clip != null)
                    InkWell(
                      onTap: () => Sfx.play(clip),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.volume_up, size: 30, color: color),
                          const SizedBox(width: 10),
                          Flexible(
                              child: Text(clipTitle(clip),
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
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(reactions, style: const TextStyle(fontSize: 18)),
              ),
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
        Expanded(
          child: TextField(
            controller: input,
            onSubmitted: (_) => send(),
            decoration: InputDecoration(
              hintText: 'احكي، سامعينك... 👂',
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
            Text(c.name),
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
                    children: [for (final d in docs) bubble(d.id, d.data())],
                  );
                },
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
