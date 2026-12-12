import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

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

const bg = Color(0xFF0F0B1E);
const surface = Color(0xFF1C1636);
const purple = Color(0xFF7C4DFF);
const pink = Color(0xFFFF4D8D);
const brand = LinearGradient(
  colors: [purple, pink],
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
        brightness: Brightness.dark,
        colorSchemeSeed: purple,
        scaffoldBackgroundColor: bg,
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          return snap.data == null ? const AuthPage() : const HomePage();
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
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 18, 20, 22),
      decoration: const BoxDecoration(
        gradient: brand,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

Future<void> saveProfile(User user, String name) {
  return FirebaseFirestore.instance.collection('users').doc(user.uid).set({'name': name});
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
      messenger.showSnackBar(const SnackBar(content: Text('اكتب اسمك')));
      return;
    }
    setState(() => busy = true);
    try {
      final auth = FirebaseAuth.instance;
      if (register) {
        final result = await auth.createUserWithEmailAndPassword(
            email: email.text.trim(), password: password.text);
        await result.user!.updateDisplayName(n);
        await saveProfile(result.user!, n);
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
                  child: Text(register ? 'إنشاء حساب' : 'دخول'),
                ),
                TextButton(
                  onPressed: () => setState(() => register = !register),
                  child: Text(register ? 'عندي حساب' : 'حساب جديد'),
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
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser!;
    final n = user.displayName;
    if (n != null && n.isNotEmpty) saveProfile(user, n);
  }

  @override
  Widget build(BuildContext context) {
    const pages = [ChatsPage(), CallsPage(), ReelsPage()];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        backgroundColor: surface,
        indicatorColor: purple,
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
  final users = FirebaseFirestore.instance.collection('users').snapshots();

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser!.uid;
    const palette = [Color(0xFF26A69A), Color(0xFFEC407A), Color(0xFF42A5F5), Color(0xFFFFA726)];
    return Column(
      children: [
        Header(
          'ولك الووو 👋',
          action: IconButton(
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout, color: Colors.white),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: users,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('خطأ: ${snap.error}'));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final others = snap.data!.docs.where((d) => d.id != me).toList();
              if (others.isEmpty) {
                return const Center(child: Text('لسا ما في حدا غيرك. خلي صاحبك يسجّل!'));
              }
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final d in others)
                    person(d.id, '${d.data()['name']}',
                        palette[d.id.codeUnitAt(0) % palette.length]),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget person(String uid, String name, Color color) {
    final c = Contact(name.isEmpty ? '؟' : name, '', '', 0, color, false);
    return Card(
      color: surface,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ListTile(
        leading: Avatar(c, radius: 26),
        title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ChatRoom(contact: c, uid: uid)),
        ),
      ),
    );
  }
}

class ChatRoom extends StatefulWidget {
  const ChatRoom({super.key, required this.contact, required this.uid});
  final Contact contact;
  final String uid;

  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> {
  final input = TextEditingController();

  final me = FirebaseAuth.instance.currentUser!.uid;
  late final CollectionReference<Map<String, dynamic>> messages;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> stream;

  @override
  void initState() {
    super.initState();
    final ids = [me, widget.uid]..sort();
    messages = FirebaseFirestore.instance
        .collection('chats')
        .doc(ids.join('_'))
        .collection('messages');
    stream = messages.orderBy('at', descending: true).limit(100).snapshots();
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    input.clear();
    try {
      await messages.add({'from': me, 'text': text, 'at': FieldValue.serverTimestamp()});
    } on FirebaseException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('ما انبعتت: ${e.code}')));
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Widget bubble(String text, bool mine) {
    return Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          gradient: mine ? brand : null,
          color: mine ? null : surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: const TextStyle(fontSize: 16, color: Colors.white)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.contact;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: surface,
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
                  final docs = snap.data?.docs ?? [];
                  return ListView(
                    reverse: true,
                    padding: const EdgeInsets.all(14),
                    children: [
                      for (final d in docs)
                        bubble('${d.data()['text']}', d.data()['from'] == me),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: input,
                      onSubmitted: (_) => send(),
                      decoration: InputDecoration(
                        hintText: 'اكتب رسالة...',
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
                  Container(
                    decoration: const BoxDecoration(gradient: brand, shape: BoxShape.circle),
                    child: IconButton(
                        onPressed: send,
                        icon: const Icon(Icons.send_rounded, color: Colors.white)),
                  ),
                ],
              ),
            ),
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
                    subtitle: Text(c.time, style: const TextStyle(color: Colors.white54)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                            onPressed: () => call(c, false),
                            icon: const Icon(Icons.call_rounded, color: Colors.greenAccent)),
                        IconButton(
                            onPressed: () => call(c, true),
                            icon: const Icon(Icons.videocam_rounded, color: pink)),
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
    return Scaffold(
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
                  round(muted ? Icons.mic_off : Icons.mic, muted ? purple : Colors.white24,
                      () => setState(() => muted = !muted)),
                  round(Icons.call_end, Colors.red, () => Navigator.pop(context)),
                  round(Icons.volume_up, speaker ? purple : Colors.white24,
                      () => setState(() => speaker = !speaker)),
                ],
              ),
              const SizedBox(height: 50),
            ],
          ),
        ),
      ),
    );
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
    return PageView.builder(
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
    );
  }
}
