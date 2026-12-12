import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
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
  const Contact(this.name, this.last, this.time, this.unread, this.color, this.online);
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
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          final user = snap.data;
          return user == null ? const AuthPage() : Gate(key: ValueKey(user.uid));
        },
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.contact, {super.key, this.radius = 28});
  final Contact contact;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: contact.color,
          child: Text(
            contact.name.substring(0, 1),
            style: TextStyle(
                fontSize: radius * 0.8, color: Colors.white, fontWeight: FontWeight.bold),
          ),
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
          Expanded(
            child: Text(title,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: ink)),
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

class Gate extends StatefulWidget {
  const Gate({super.key});

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  bool ready = false;
  bool busy = true;

  @override
  void initState() {
    super.initState();
    check(false);
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> check(bool tapped) async {
    setState(() => busy = true);
    try {
      await FirebaseAuth.instance.currentUser!.reload();
      final user = FirebaseAuth.instance.currentUser!;
      if (user.emailVerified) {
        await user.getIdToken(true);
        final email = user.email!.toLowerCase();
        final display = user.displayName ?? '';
        final name = display.isEmpty ? email.split('@').first : display;
        await db.collection('users').doc(user.uid).set({'name': name, 'search': searchKey(name)});
        await db.collection('emails').doc(email).set({'uid': user.uid, 'name': name});
        ready = true;
      } else if (tapped) {
        show('ولك لسا ما كبست الرابط! 😒 افتح إيميلك');
      }
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> resend() async {
    try {
      await FirebaseAuth.instance.currentUser!.sendEmailVerification();
      show('بعتنالك رابط التأكيد');
    } on FirebaseException catch (e) {
      show('ما زبط: ${e.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ready) return const HomePage();
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return Scaffold(
      body: Column(
        children: [
          const Header('لحظة، مين إنت؟ 🕵️'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'لازم تأكد إيميلك:\n$email\n\nإذا ما وصلك الرابط اضغط "ابعت الرابط"، وشوف مجلد Spam.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: busy ? null : () => check(true),
                  child: const Text('والله كبسته، فوتني 🙏'),
                ),
                TextButton(onPressed: resend, child: const Text('ابعت الرابط')),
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
        await result.user!.sendEmailVerification();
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
              IconButton.filledTonal(
                onPressed: () => FirebaseAuth.instance.signOut(),
                style: IconButton.styleFrom(backgroundColor: surface),
                icon: const Icon(Icons.logout, color: ink),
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
                return const Center(child: Text('ولا صاحب؟ 😢 كبّس على البحث ودوّرلك على حدا'));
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
        palette[uid.codeUnitAt(0) % palette.length], false);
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
                        Contact(r.value.isEmpty ? '؟' : r.value, '', '', 0, blue, false),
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
  Map<String, dynamic>? replying;
  Timer? clock;
  bool recording = false;
  int seconds = 0;
  String? playing;

  @override
  void initState() {
    super.initState();
    final ids = [me, widget.uid]..sort();
    messages = db.collection('chats').doc(ids.join('_')).collection('messages');
    stream = messages.orderBy('at', descending: true).limit(100).snapshots();
    final mine = friendDoc(me, widget.uid);
    reading = mine.snapshots().listen((d) {
      if (((d.data()?['unread'] as num?) ?? 0) > 0) mine.update({'unread': 0});
    });
    finished = player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => playing = null);
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    reading.cancel();
    finished.cancel();
    recorder.dispose();
    player.dispose();
    input.dispose();
    super.dispose();
  }

  void show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String preview(Map<String, dynamic> m) =>
      m['audio'] != null ? '🎤 رسالة صوتية' : '${m['text']}';

  Future<void> deliver(String summary, Map<String, dynamic> content) async {
    final reply = replying;
    if (mounted) setState(() => replying = null);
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
    final reactions = (m['reactions'] as Map?)?.values.join(' ') ?? '';
    final secs = (m['secs'] as num?)?.toInt() ?? 0;
    return Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: GestureDetector(
        onLongPress: () => options(id, m),
        child: Column(
          crossAxisAlignment: mine ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 280),
              margin: EdgeInsets.only(bottom: reactions.isEmpty ? 8 : 2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                color: mine ? blue : surface,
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
                  if (audio != null)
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
    );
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
